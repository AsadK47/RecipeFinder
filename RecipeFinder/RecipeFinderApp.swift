import CoreData
import SwiftUI
import TipKit
import UIKit

private let logger = AppLogger.logger(category: "RecipeFinderApp")

@main
struct RecipeFinderApp: App {

    /// Unit tests run inside this app; skipping its launch work and screens keeps them off CI's 3 CPUs.
    /// UI tests launch the app as a separate process without these variables, so they get the real app.
    private static let isHostingUnitTests: Bool = {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        return env["XCTestConfigurationFilePath"] != nil || env["XCTestBundlePath"] != nil
            || env["XCTestSessionIdentifier"] != nil
        #else
        false
        #endif
    }()

    init() {
        guard !Self.isHostingUnitTests else { return }
        // First, before anything opens the database: the Settings sync switch only takes effect at launch.
        SyncPreference.applyAtLaunch(in: .shared)
        // Hang and crash reports from earlier runs arrive through this (issue #16).
        DiagnosticReporter.shared.start()
        // State left by features that are gone (`LocalStore.retiredKeys`: old toolbar timer, retired screen choices).
        LocalStore.shared.clearRetiredKeys()

        #if DEBUG
        // UI-test launch hook; DEBUG-gated, and App.init is main-thread so assumeIsolated is safe.
        MainActor.assumeIsolated {
            if LaunchArgument.uiTesting.isPassed() {
                // Deterministic, flicker-free UI so element queries don't race animations.
                UIView.setAnimationsEnabled(false)
                // Groceries' To buy | At home is remembered too; every run starts on the shopping list.
                UserDefaults.standard.set(GroceriesMode.toBuy.rawValue, forKey: GroceriesMode.modeKey)
                // Cooking timers are saved across launches; every run starts with none on screen, or one that's done.
                CookingTimers.prepareForUITesting(arguments: ProcessInfo.processInfo.arguments, defaults: .standard)
                // Food preferences narrow Discover, Plan and Recipes; every run starts with none, or milk avoided.
                FoodPreferencesManager.prepareForUITesting(arguments: ProcessInfo.processInfo.arguments,
                                                           storage: .shared)
                // The theme shots change theme and appearance; every run starts on the defaults (or the asked-for mode).
                UserDefaults.standard.set(AppTheme.ThemeType.teal.rawValue, forKey: ThemeStore.storageKey)
                let args = ProcessInfo.processInfo.arguments
                let scheme = LaunchArgument.dark.isPassed(in: args) ? 2 : LaunchArgument.light.isPassed(in: args) ? 1 : 0
                UserDefaults.standard.set(scheme, forKey: PreferenceKey.preferredColorScheme.rawValue)
            }
            Self.prepareSharedFileForUITesting()
            if LaunchArgument.showBadgeReveal.isPassed() {
                BadgeManager.shared.showRevealForUITesting(.headChef)
            }
        }
        #endif

        try? Tips.configure([.displayFrequency(.daily)])
        configureAppearance()
        initializeDatabase()
        // App.init runs on the main thread.
        MainActor.assumeIsolated {
            Self.reloadOnICloudChanges()
            Self.reloadListsWhenStoreOpensLate()
            Self.purgeOldStoreHistory()
        }
    }

    #if DEBUG
    /// `-ui-shared-file` keeps a recipe file as if one was opened before onboarding; the first-run UI test relaunches
    /// with `-ui-onboarding` alone to see it survive. Any other UI-test run starts with no kept file.
    @MainActor private static func prepareSharedFileForUITesting() {
        let args = ProcessInfo.processInfo.arguments
        guard LaunchArgument.uiTesting.isPassed(in: args) else { return }
        if LaunchArgument.sharedFile.isPassed(in: args) {
            let url = URL.cachesDirectory.appending(path: "UI Test Soup.recipefinderrecipe")
            let recipe = RecipeModel(
                name: "UI Test Soup", category: "Main", difficulty: "Basic", prepTime: "5 minutes",
                cookingTime: "20 minutes", baseServings: 2,
                ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "onion")],
                prePrepInstructions: [], instructions: ["Simmer."], notes: ""
            )
            do {
                try RecipeFileExporter.write(recipe, to: url)
                SharedFileKeeper.shared.keep(url)
            } catch {
                logger.error("UI test shared file not written: \(error.localizedDescription)")
            }
        } else if !LaunchArgument.onboarding.isPassed(in: args) {
            LocalStore.shared.removeObject(forKey: SharedFileKeeper.storageKey)
        }
    }
    #endif

    /// A store that opened after unlock: every list read it closed at launch, and the iCloud reloader (which needs
    /// `isSyncing`) never started. `RecipeStore` reloads itself; the rest reload here (owner #37). The switch is read
    /// again before the late open (`PersistenceController.shared`), so a cook with sync on gets the mirror too.
    @MainActor private static func reloadListsWhenStoreOpensLate() {
        PersistenceController.shared.whenStoreOpensLate {
            Task { for reload in listReloads { await reload.run() } }
            reloadOnICloudChanges()
        }
    }

    /// Every list but the recipes, each re-read from the store.
    @MainActor private static var listReloads: [RemoteChangeReloader.Reload] {
        [
            .init(name: "collections") { CollectionManager.shared.reload() },
            .init(name: "meal plans") { MealPlanningManager.shared.reload() },
            .init(name: "shopping list") { ShoppingListManager.shared.reload() },
            .init(name: "kitchen") { KitchenInventoryManager.shared.reload() },
            .init(name: "badges") { BadgeManager.shared.reload() },
            .init(name: "cooking streak") { CookingStreakManager.shared.reload() },
            .init(name: "profile") { ProfileManager.shared.loadProfile() }
        ]
    }

    /// Keeps the store's history to the last week, unless iCloud still needs it (`HistoryPurgeRule`).
    @MainActor private static func purgeOldStoreHistory() {
        let persistence = PersistenceController.shared
        guard let cutoff = HistoryPurgeRule.cutoff(now: .now, in: .shared) else { return }
        Task { await persistence.purgeHistory(before: cutoff) }
    }

    /// Holds the export-event observer for the app's lifetime; nil while sync is off.
    @MainActor private static var exportObserver: NSObjectProtocol?

    /// Records each export CloudKit finishes, so the launch purge keeps what it hasn't sent (`HistoryPurgeRule`), and
    /// tells the recipe store where each import stands, so Plan relinks plans by title only after one (owner #36).
    @MainActor private static func recordICloudExports() {
        guard exportObserver == nil else { return }
        exportObserver = NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
        ) { notification in
            guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            if let phase = ICloudImportPhase.of(
                isImport: event.type == .import, succeeded: event.succeeded, endDate: event.endDate
            ) {
                MainActor.assumeIsolated { RecipeStore.shared.iCloudImport(phase) }
            }
            guard let sent = HistoryPurgeRule.sentUpTo(
                isExport: event.type == .export, succeeded: event.succeeded,
                startDate: event.startDate, endDate: event.endDate
            ) else { return }
            HistoryPurgeRule.recordExport(startedAt: sent, in: .shared)
        }
    }

    /// Holds the app's reloader for its lifetime; nil while sync is off.
    @MainActor private static var iCloudReloader: RemoteChangeReloader?

    /// With iCloud sync on, every list re-reads the store when another device's edits arrive.
    @MainActor private static func reloadOnICloudChanges() {
        let persistence = PersistenceController.shared
        guard persistence.isSyncing, iCloudReloader == nil else { return }
        persistence.startTrackingOutsideChanges()
        recordICloudExports()
        let reloader = RemoteChangeReloader(
            hasOutsideChanges: { await persistence.takeOutsideChanges() },
            // Starts the recipe fetch and returns; the fetch itself runs off the main thread.
            reloads: [.init(name: "recipes") { RecipeStore.shared.load() }] + listReloads
        )
        reloader.observe(persistence.container.persistentStoreCoordinator)
        iCloudReloader = reloader
        logger.info("iCloud sync on: lists reload when other devices' edits arrive")
    }
    
    var body: some Scene {
        // Keep trivial: SwiftUI may evaluate this closure off-main, so all MainActor state stays in AppRootView — reading it here crashes (dispatch_assert_queue_fail).
        WindowGroup {
            if Self.isHostingUnitTests {
                Color.clear
            } else {
                AppRootView()
            }
        }
    }
    
    private func initializeDatabase() {
        logger.debug("✅ Database initialized")
    }
    
    private func configureAppearance() {
        configureTabBar()
        configureNavigationBar()
        configureSearchBar()
    }
    
    private func configureTabBar() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemMaterial)
        
        let tabBarAppearance = UITabBar.appearance()
        tabBarAppearance.standardAppearance = appearance
        tabBarAppearance.scrollEdgeAppearance = appearance
    }
    
    private func configureNavigationBar() {
        let navBarAppearance = UINavigationBar.appearance()
        let appearance = Self.navigationBarAppearance()
        navBarAppearance.tintColor = AppTheme.navigationBarText
        navBarAppearance.standardAppearance = appearance
        navBarAppearance.compactAppearance = appearance
        navBarAppearance.scrollEdgeAppearance = appearance
    }

    /// The nav bar's look, built apart from the global proxy so tests can check its colours.
    static func navigationBarAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = AppTheme.navigationBarScrim
        
        appearance.titleTextAttributes = [
            .foregroundColor: AppTheme.navigationBarText,
            .font: UIFontMetrics(forTextStyle: .headline).scaledFont(
                for: UIFont.systemFont(ofSize: AppTheme.fontSize18, weight: .semibold)
            )
        ]

        appearance.largeTitleTextAttributes = [
            .foregroundColor: AppTheme.navigationBarText,
            .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(
                for: UIFont.systemFont(ofSize: AppTheme.fontSize34, weight: .bold)
            )
        ]
        
        appearance.backButtonAppearance.normal.titleTextAttributes = [.foregroundColor: AppTheme.navigationBarText]
        return appearance
    }
    
    private func configureSearchBar() {
        let textField = UITextField.appearance(whenContainedInInstancesOf: [UISearchBar.self])
        textField.backgroundColor = .white.withAlphaComponent(0.1)
        textField.tintColor = UIColor(red: 0.8, green: 0.2, blue: 0.6, alpha: 1.0)
        textField.textColor = .label
        textField.attributedPlaceholder = NSAttributedString(
            string: "",
            attributes: [.foregroundColor: UIColor.secondaryLabel]
        )
        
        UITextField.appearance().attributedPlaceholder = NSAttributedString(
            string: "",
            attributes: [.foregroundColor: UIColor.label.withAlphaComponent(0.6)]
        )
    }
}

/// Root view owning the app's top-level MainActor state. Kept out of the
/// WindowGroup closure on purpose — see the note in RecipeFinderApp.body.
struct AppRootView: View {
    let persistenceController = PersistenceController.shared
    /// Decided before the first frame: a ContentView shown and then swapped out raced a shared file's open.
    @State private var showOnboarding = AppRootView.needsOnboarding()
    /// A shared recipe file opened from AirDrop/Files/Messages. Held here, above the onboarding swap, so a first-run
    /// cold launch doesn't lose it, and kept on disk (`SharedFileKeeper`) so closing the app mid-onboarding doesn't
    /// either; `ContentView` shows it and clears it.
    @State private var openedFile: SharedFileOpen.HeldFile? = SharedFileKeeper.shared.restore()
    @AppStorage(PreferenceKey.preferredColorScheme.rawValue) private var colorSchemePreference: Int = 0
    @AppStorage(PreferenceKey.keepScreenAwake.rawValue) private var keepScreenAwake = false
    @Environment(\.scenePhase) private var scenePhase
    private let keepAwake = KeepAwakeSetting(write: { UIApplication.shared.isIdleTimerDisabled = $0 })

    private var preferredColorScheme: ColorScheme? {
        switch colorSchemePreference {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }

    var body: some View {
        Group {
            if showOnboarding {
                OnboardingView(onComplete: {
                    LocalStore.shared.set(true, forKey: "hasCompletedOnboarding")
                    withAnimation(.easeInOut(duration: AppTheme.animationDelayXShort)) {
                        showOnboarding = false
                    }
                })
                .ignoresSafeArea()
                .transition(.opacity)
            } else {
                ContentView(openedFile: $openedFile)
                    .environment(\.managedObjectContext, persistenceController.container.viewContext)
                    .transition(.opacity.combined(with: .scale(scale: AppTheme.transitionScaleDown)))
            }
        }
        .onOpenURL { url in
            if let file = SharedFileKeeper.shared.receive(url) { openedFile = file }
        }
        .onAppear {
            keepAwake.appBecameActive(settingOn: keepScreenAwake)
        }
        .onChange(of: keepScreenAwake) { _, isOn in keepAwake.switched(on: isOn) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { keepAwake.appBecameActive(settingOn: keepScreenAwake) }
        }
        .animation(.easeInOut(duration: AppTheme.animationDelayXShort), value: showOnboarding)
        .preferredColorScheme(preferredColorScheme)
    }

    /// First run shows onboarding once; UI tests skip it so the tab bar is reachable immediately.
    private static func needsOnboarding() -> Bool {
        #if DEBUG
        // The first-run shared-file UI test needs onboarding in front of the tabs.
        if LaunchArgument.onboarding.isPassed() { return true }
        if LaunchArgument.uiTesting.isPassed() { return false }
        #endif
        return !LocalStore.shared.bool(forKey: "hasCompletedOnboarding")
    }
}
