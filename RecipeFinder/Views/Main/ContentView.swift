import SwiftUI

private let logger = AppLogger.logger(category: "ContentView")

struct ContentView: View {
    @Environment(\.recipeStore) private var store
    @State private var selectedTab: AppTab = .launchDefault
    /// iPad sidebar selection; optional because `List(selection:)` can clear it.
    @State private var sidebarSelection: AppTab? = .launchDefault
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.badges) private var badgeManager
    @Environment(\.madeItPresenter) private var madeItPresenter
    @Environment(\.mealPlanning) private var mealPlanning
    @Environment(\.scenePhase) private var scenePhase
    /// The You sheet (avatar top right on every tab).
    @State private var showYou = false
    /// True from opening You until it has fully dismissed: a badge celebration waits for it, since a cover presented
    /// over (or mid-dismissal of) a sheet is silently dropped.
    @State private var youBusy = false
    /// Bumped when You closes, so the tab avatars reload a photo or name changed there.
    @State private var youProfileVersion = 0
    /// Set by "View all badges"; You opens once the badge reveal has fully closed.
    @State private var openYouAfterBadge = false
    /// Opens You on Badges, where the trophy shelf lives; cleared when You closes.
    @State private var showTrophyShelf = false
    /// Something to present once You has fully closed (a file to import, the timer, an error): a second sheet or
    /// alert raised while You is up is silently dropped.
    @State private var afterYou: (@MainActor () -> Void)?
    @State private var showAddRecipe = false
    /// A filter for Recipes to apply (tapping a recipe's cuisine); Recipes clears it once applied.
    @State private var recipeBrowseRequest: RecipeBrowseRequest?
    /// A recipe to open, or start cooking (Siri / Shortcuts); held here so it survives Recipes not existing yet.
    @State private var recipeOpenRequest: RecipeOpenRequest?
    /// A day whose week Plan should open on (the Sunday nudge's next week); Plan clears it once shown.
    @State private var planWeekRequest: Date?
    /// True from opening the "+" sheet until it has fully dismissed: a badge earned by the import waits for it, since a
    /// second sheet presented over (or mid-dismissal of) another is silently dropped.
    @State private var addRecipeBusy = false
    @State private var pendingFileImport: RecipeModel?
    @State private var fileImportError: String?
    /// The latest file being read — a newer tap cancels it so a slow earlier read can't replace the newer recipe.
    @State private var fileOpenTask: Task<Void, Never>?
    /// Held until the import sheet finishes dismissing — an alert raised while it's still up never appears.
    @State private var pendingFileSaveError: String?
    @State private var fileSaveError: String?


    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                iPadLayout
            } else {
                iPhoneLayout
            }
        }
        .onAppear {
            if store.recipes.isEmpty {
                store.load()
            }
        }
        // A renamed recipe (an edit, a sample refresh, or one synced from another device) renames its planned meals
        // and their reminders, whichever tab is open. A child view reads the recipes, so the root doesn't redraw.
        .background(PlanNamesFollowRecipes())
        // The Sunday nudge is one-shot: coming back re-arms it for the next empty week (after the last one fired).
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { mealPlanning.syncPlanNudge() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openDiscover)) { select(AppTab.destination(for: $0.name)) }
        .onReceive(NotificationCenter.default.publisher(for: .openRecipes)) {
            recipeBrowseRequest = RecipeBrowseRequest(userInfo: $0.userInfo)
            select(AppTab.destination(for: $0.name))
        }
        .onReceive(NotificationCenter.default.publisher(for: .openGroceries)) {
            GroceriesMode.rememberSide(openedBy: $0.userInfo?["type"] as? String)
            select(AppTab.destination(for: $0.name))
        }
        .onReceive(NotificationCenter.default.publisher(for: .openMealPlan)) {
            planWeekRequest = SundayPlanNudge.weekStart(from: $0.userInfo)
            select(AppTab.destination(for: $0.name))
        }
        .onReceive(NotificationCenter.default.publisher(for: .openRecipe)) {
            recipeOpenRequest = RecipeOpenRequest(userInfo: $0.userInfo)
            select(AppTab.destination(for: $0.name))
        }
        .onOpenURL { url in
            guard url.pathExtension.lowercased() == "recipefinderrecipe" else { return }
            // Read off the main actor: a file from iCloud Drive may still be downloading.
            fileOpenTask?.cancel()
            fileOpenTask = Task {
                do {
                    let recipe = try await Task.detached { try RecipeFileExporter.read(from: url) }.value
                    guard !Task.isCancelled else { return }
                    presentAfterYou { pendingFileImport = recipe }
                } catch {
                    guard !Task.isCancelled else { return }
                    // Surface the failure — tapping a shared recipe file that won't open must not be a silent no-op.
                    logger.error("Failed to open shared recipe file: \(error.localizedDescription)")
                    let message = (error as? RecipeFileError)?.errorDescription
                        ?? "This recipe file couldn't be read. If it's in iCloud Drive, let it finish downloading and try again."
                    presentAfterYou { fileImportError = message }
                }
            }
        }
        .errorAlert("Couldn't Open Recipe", message: $fileImportError)
        // A celebration waits for the Made it sheet: the same cook often unlocks a badge, and presenting both at once
        // left neither on screen.
        .fullScreenCover(item: Binding(
            get: {
                BadgeReveal.showing(
                    badgeManager.pendingCelebration,
                    isAnotherSheetUp: madeItPresenter.isBusy || addRecipeBusy || youBusy
                )
            },
            set: { if $0 == nil { badgeManager.dismissCelebration() } }
        ), onDismiss: {
            if openYouAfterBadge {
                openYouAfterBadge = false
                showTrophyShelf = true
                openYou()
            }
        }) { badge in
            BadgeRevealView(badge: badge, onDismiss: {
                badgeManager.dismissCelebration()
            }, onViewAllBadges: {
                openYouAfterBadge = true
                badgeManager.dismissCelebration()
            })
            // A queued badge swaps in under the same cover: a fresh view, or it kept the last one's closed state and
            // froze on screen with no medallion and no way to close.
            .id(badge)
        }
        .errorAlert("Couldn't Save Recipe", message: $fileSaveError)
        .sheet(isPresented: $showAddRecipe, onDismiss: { addRecipeBusy = false }) {
            ImportView()
        }
        .sheet(isPresented: $showYou, onDismiss: {
            youBusy = false
            showTrophyShelf = false
            youProfileVersion &+= 1
            let next = afterYou
            afterYou = nil
            next?()
        }) {
            YouView(startsOnBadges: showTrophyShelf)
        }
        .sheet(item: $pendingFileImport, onDismiss: {
            fileSaveError = pendingFileSaveError
            pendingFileSaveError = nil
        }) { recipe in
            RecipeFileImportSheet(recipe: recipe) { confirmed in
                saveImportedRecipe(confirmed)
            }
        }
    }

    private func saveImportedRecipe(_ recipe: RecipeModel) {
        guard store.add(recipe) else {
            logger.error("Failed to save imported recipe '\(recipe.name)'")
            pendingFileSaveError = "\"\(recipe.name)\" couldn't be saved. Please try again."
            return
        }
        select(.recipes)
    }

    private func openAddRecipe() {
        addRecipeBusy = true
        showAddRecipe = true
    }

    private func openYou() {
        youBusy = true
        showYou = true
    }

    /// Runs `present` now, or — while You is up — closes You and runs it once You has gone.
    private func presentAfterYou(_ present: @escaping @MainActor () -> Void) {
        guard showYou || youBusy else { return present() }
        afterYou = present
        showYou = false
    }

    /// A navigation request (notification tap, badge "earn it here", imported file) closes You so the tab shows.
    private func select(_ tab: AppTab?) {
        guard let tab else { return }
        showYou = false
        selectedTab = tab
        sidebarSelection = tab
    }

    private var iPhoneLayout: some View {
        // No backdrop here: each tab root draws its own AppBackground (their NavigationStacks are opaque, so one here never shows).
        ZStack {
            TabView(selection: $selectedTab) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    tabRoot(tab)
                        .tabItem { Label(tab.title, systemImage: tab.icon) }
                        .tag(tab)
                }
            }
            .tint(AppTheme.textColor())
            .onAppear {
                configureTabBarAppearance()
            }
            .onChange(of: ThemeStore.shared.theme) { _, _ in
                configureTabBarAppearance()
            }
            .onChange(of: colorScheme) { _, _ in
                configureTabBarAppearance()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    configureTabBarAppearance()
                }
            }
            .onChange(of: selectedTab) { _, _ in
                HapticManager.shared.selection()
            }
        }
    }

    private var iPadLayout: some View {
        NavigationSplitView {
            ZStack {
                AppBackground()

                List(AppTab.allCases, id: \.self, selection: $sidebarSelection) { tab in
                    Label(tab.title, systemImage: tab.icon)
                }
                .scrollContentBackground(.hidden)
                .appNavigationTitle("RecipeFinder")
            }
        } detail: {
            sidebarDetailView
        }
    }

    private var sidebarDetailView: some View {
        tabRoot(sidebarSelection ?? .launchDefault)
    }

    /// Each root shows the You avatar in its title header (`ScreenTitleHeader` reads `openYou`).
    private func tabRoot(_ tab: AppTab) -> some View {
        tabContent(tab)
            .environment(\.openYou, YouSheetAction(open: { openYou() }, profileVersion: youProfileVersion))
    }

    @ViewBuilder
    private func tabContent(_ tab: AppTab) -> some View {
        switch tab {
        case .discover: DiscoverView(onAddRecipe: openAddRecipe)
        case .recipes: RecipeSearchView(isLoading: store.isLoading, browseRequest: $recipeBrowseRequest,
                                           openRequest: $recipeOpenRequest,
                                           onAddRecipe: openAddRecipe)
        case .plan: MealPlanningView(weekRequest: $planWeekRequest)
        case .groceries: KitchenShoppingView()
        }
    }

    private func configureTabBarAppearance() {
        let appearance = UITabBarAppearance()
        
        let isDarkMode = colorScheme == .dark
        let textColor: UIColor = isDarkMode ? .white : .black
        let dimmedTextColor: UIColor = isDarkMode 
            ? UIColor.white.withAlphaComponent(0.6) 
            : UIColor.black.withAlphaComponent(0.6)
        
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: isDarkMode ? .systemMaterialDark : .systemMaterialLight)
        appearance.backgroundColor = isDarkMode
            ? UIColor(white: 0.1, alpha: 0.85)
            : UIColor(white: 0.95, alpha: 0.90)
        
        appearance.stackedLayoutAppearance.selected.iconColor = textColor
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: textColor,
            .font: UIFont.systemFont(ofSize: AppTheme.fontSize11, weight: .semibold)
        ]
        
        appearance.stackedLayoutAppearance.normal.iconColor = dimmedTextColor
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: dimmedTextColor,
            .font: UIFont.systemFont(ofSize: AppTheme.fontSize11, weight: .medium)
        ]
        
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
        
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .compactMap { $0.rootViewController }
            .forEach { updateTabBars(in: $0, with: appearance, textColor: textColor, dimmedColor: dimmedTextColor) }
    }
    
    private func updateTabBars(in viewController: UIViewController, with appearance: UITabBarAppearance, textColor: UIColor, dimmedColor: UIColor) {
        if let tabBarController = viewController as? UITabBarController {
            tabBarController.tabBar.standardAppearance = appearance
            tabBarController.tabBar.scrollEdgeAppearance = appearance
            tabBarController.tabBar.tintColor = textColor
            tabBarController.tabBar.unselectedItemTintColor = dimmedColor
        }
        
        viewController.children.forEach { updateTabBars(in: $0, with: appearance, textColor: textColor, dimmedColor: dimmedColor) }
        
        if let presented = viewController.presentedViewController {
            updateTabBars(in: presented, with: appearance, textColor: textColor, dimmedColor: dimmedColor)
        }
    }

}

#Preview {
    ContentView()
        .environment(\.managedObjectContext, PersistenceController.shared.container.viewContext)
}

/// Hands every recipe change to Plan (`followRecipeNames`); its own view so only it observes the recipe list.
private struct PlanNamesFollowRecipes: View {
    @Environment(\.recipeStore) private var store
    @Environment(\.mealPlanning) private var mealPlanning

    var body: some View {
        Color.clear
            .onChange(of: store.recipes, initial: true) { _, recipes in follow(recipes) }
            .onChange(of: store.isLoading) { _, _ in follow(store.recipes) }
    }

    private func follow(_ recipes: [RecipeModel]) {
        mealPlanning.followRecipeNames(recipes, relinkingByTitle: store.holdsWholeLibrary)
    }
}
