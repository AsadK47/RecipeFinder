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
    @Environment(\.kitchen) private var kitchen
    @Environment(\.scenePhase) private var scenePhase
    /// Set by "View all badges"; the Settings tab opens Badges once the badge reveal has fully closed.
    @State private var openBadgesAfterReveal = false
    /// Asks the Settings tab to push Badges, where the trophy shelf lives; the tab clears it.
    @State private var badgesRequest = false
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
    /// A shared `.recipefinderrecipe` the app root holds (`AppRootView`); cleared only once it is shown, so a file
    /// opened on a first-run cold launch survives onboarding replacing this view.
    @Binding private var openedFile: SharedFileOpen.HeldFile?
    @State private var pendingFileImport: RecipeModel?
    /// The file behind the import sheet; let go from disk (`SharedFileKeeper`) once the sheet closes, saved or not.
    @State private var shownFileURL: URL?
    private let fileKeeper: SharedFileKeeper
    /// True from showing a shared file's import sheet until it has fully dismissed: saving switches to Recipes while
    /// the sheet is still closing, and a badge the save earned must wait for it (`BadgeReveal.isHeld`).
    @State private var fileImportBusy = false
    @State private var fileImportError: String?
    /// Held until the import sheet finishes dismissing — an alert raised while it's still up never appears.
    @State private var pendingFileSaveError: String?
    @State private var fileSaveError: String?
    /// True once nothing else was presented after a celebration became due (`BadgeReveal.clearedAfterWaiting`); false
    /// again when none is pending or the cook leaves Settings, so the reveal waits for whatever sheet is up then.
    @State private var badgeRevealCleared = false

    init(openedFile: Binding<SharedFileOpen.HeldFile?> = .constant(nil), fileKeeper: SharedFileKeeper = .shared) {
        _openedFile = openedFile
        self.fileKeeper = fileKeeper
    }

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
        // A task, not `onChange`: it also runs for a launch that starts active, or tabs shown after onboarding.
        .task(id: scenePhase) {
            if scenePhase == .active { await kitchen.catchUpReminders() }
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
        .onReceive(NotificationCenter.default.publisher(for: .openAddRecipe)) { _ in openAddRecipe() }
        .onReceive(NotificationCenter.default.publisher(for: .openMealPlan)) {
            planWeekRequest = SundayPlanNudge.weekStart(from: $0.userInfo)
            select(AppTab.destination(for: $0.name))
        }
        .onReceive(NotificationCenter.default.publisher(for: .openRecipe)) {
            recipeOpenRequest = RecipeOpenRequest(userInfo: $0.userInfo)
            select(AppTab.destination(for: $0.name))
        }
        // A shared recipe file the app root holds; a newer file, or this view going away, cancels and restarts it.
        .task(id: openedFile) { await openHeldFile() }
        .errorAlert("Couldn't Open Recipe", message: $fileImportError)
        // A celebration waits for the Made it, "+" and file import sheets and for Settings (`BadgeReveal.isHeld`): two
        // modals at once left neither on screen.
        .fullScreenCover(item: Binding(
            get: { badgeToReveal },
            set: { if $0 == nil { badgeManager.dismissCelebration() } }
        ), onDismiss: {
            if openBadgesAfterReveal {
                openBadgesAfterReveal = false
                badgesRequest = true
                select(.settings)
            }
        }) { badge in
            BadgeRevealView(badge: badge, onDismiss: {
                badgeManager.dismissCelebration()
            }, onViewAllBadges: {
                openBadgesAfterReveal = true
                badgeManager.dismissCelebration()
            })
            // A queued badge swaps in under the same cover: a fresh view, or it kept the last one's closed state and
            // froze on screen with no medallion and no way to close.
            .id(badge)
        }
        // Re-gated on leaving Settings too: a notification tap can switch tabs with a Settings sheet still up.
        .task(id: [badgeManager.pendingCelebration != nil, shownTab == .settings]) {
            badgeRevealCleared = false
            badgeRevealCleared = await BadgeReveal.clearedAfterWaiting(
                due: badgeManager.pendingCelebration != nil, isSheetUp: { isAnySheetUp() }
            )
        }
        .errorAlert("Couldn't Save Recipe", message: $fileSaveError)
        .sheet(isPresented: $showAddRecipe, onDismiss: { addRecipeBusy = false }) {
            ImportView()
        }
        .sheet(item: $pendingFileImport, onDismiss: {
            fileImportBusy = false
            // Cancelled: let it go. A failed save keeps it, so a relaunch can offer it again.
            if let shownFileURL, pendingFileSaveError == nil { fileKeeper.forget(shownFileURL) }
            shownFileURL = nil
            fileSaveError = pendingFileSaveError
            pendingFileSaveError = nil
        }) { recipe in
            RecipeFileImportSheet(recipe: recipe) { confirmed in
                saveImportedRecipe(confirmed)
            }
        }
    }

    /// Shows the held file once no other sheet is up (a second sheet would be dropped silently), then lets it go.
    private func openHeldFile() async {
        guard let file = openedFile else { return }
        guard let read = await SharedFileOpen.readIfStillHeld(
            file, read: { try RecipeFileExporter.read(from: $0) }, held: { openedFile }, isSheetUp: { isAnySheetUp() }
        ) else { return } // Stays held: a newer file replaced it, or this view went away (onboarding).
        openedFile = nil
        switch read {
        case .success(let recipe):
            shownFileURL = file.url
            fileImportBusy = true
            pendingFileImport = recipe
        case .failure(let error):
            fileKeeper.forget(file.url)
            // Surface the failure — tapping a shared recipe file that won't open must not be a silent no-op.
            logger.error("Failed to open shared recipe file: \(error.localizedDescription)")
            fileImportError = (error as? RecipeFileError)?.errorDescription
                ?? "This recipe file couldn't be read. If it's in iCloud Drive, let it finish downloading and try again."
        }
    }

    private func saveImportedRecipe(_ recipe: RecipeModel) {
        guard store.add(recipe) else {
            logger.error("Failed to save imported recipe '\(recipe.name)'")
            pendingFileSaveError = "\"\(recipe.name)\" couldn't be saved. Please try again."
            return
        }
        // Let go now, not when the sheet finishes closing: the app closed in between would offer it again.
        if let shownFileURL { fileKeeper.forget(shownFileURL) }
        select(.recipes)
    }

    private func openAddRecipe() {
        addRecipeBusy = true
        showAddRecipe = true
    }

    /// Whether a sheet, cover or alert is on screen anywhere (a tab's, this view's own, one raised by a child
    /// controller), a badge reveal is about to show, or the app isn't active (its modals are still presented).
    private func isAnySheetUp() -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let anyPresenting = scenes
            .flatMap { $0.windows }
            .compactMap { $0.rootViewController }
            .contains { root in
                SharedFileOpen.isPresenting(root, hasPresented: { $0.presentedViewController != nil }, children: { $0.children })
            }
        return SharedFileOpen.isSheetUp(
            appActive: scenes.contains { $0.activationState == .foregroundActive },
            // Made it, "+" and file import sheets hand off across a frame gap; their own flags cover it exactly.
            anyPresenting: anyPresenting || madeItPresenter.isBusy || addRecipeBusy || fileImportBusy
                || isBadgeRevealDue
        )
    }

    /// The badge reveal's own rule: a celebration that will present on the next update counts as a sheet up.
    private var isBadgeRevealDue: Bool { badgeToReveal != nil }

    /// The celebration to show now, or nil while it waits (`BadgeReveal.isHeld`).
    private var badgeToReveal: BadgeType? {
        BadgeReveal.showing(
            badgeManager.pendingCelebration,
            isAnotherSheetUp: BadgeReveal.isHeld(
                madeItBusy: madeItPresenter.isBusy,
                addingRecipe: addRecipeBusy,
                importingFile: fileImportBusy,
                onSettings: shownTab == .settings
            ),
            cleared: badgeRevealCleared
        )
    }

    /// The tab on screen: the sidebar's on iPad, the tab bar's on iPhone.
    private var shownTab: AppTab {
        horizontalSizeClass == .regular ? (sidebarSelection ?? .launchDefault) : selectedTab
    }

    /// A navigation request (notification tap, badge "earn it here", imported file) shows its tab.
    private func select(_ tab: AppTab?) {
        guard let tab else { return }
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

    @ViewBuilder
    private func tabRoot(_ tab: AppTab) -> some View {
        switch tab {
        case .discover: DiscoverView(onAddRecipe: openAddRecipe)
        case .recipes: RecipeSearchView(isLoading: store.isLoading, browseRequest: $recipeBrowseRequest,
                                           openRequest: $recipeOpenRequest,
                                           onAddRecipe: openAddRecipe)
        case .plan: MealPlanningView(weekRequest: $planWeekRequest)
        case .groceries: KitchenShoppingView()
        case .settings: SettingsTabView(badgesRequest: $badgesRequest)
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

/// Hands every recipe change to Plan (`followRecipeNames`) and the plan's recipes back to the store; its own view so
/// only it observes the recipe list and plans.
private struct PlanNamesFollowRecipes: View {
    @Environment(\.recipeStore) private var store
    @Environment(\.mealPlanning) private var mealPlanning

    var body: some View {
        Color.clear
            .onChange(of: store.recipes, initial: true) { _, recipes in follow(recipes) }
            .onChange(of: store.isLoading) { _, _ in follow(store.recipes) }
            // iCloud's import landing makes the library whole: plans linked by title only can relink now.
            .onChange(of: store.holdsWholeLibrary) { _, _ in follow(store.recipes) }
            // A planned built-in without a picture stays in Recipes and search (`PicturelessRecipes`).
            .onChange(of: mealPlanning.plannedRecipeIDs, initial: true) { _, ids in store.plannedRecipeIDs = ids }
    }

    private func follow(_ recipes: [RecipeModel]) {
        mealPlanning.followRecipeNames(recipes, relinkingByTitle: store.holdsWholeLibrary)
    }
}
