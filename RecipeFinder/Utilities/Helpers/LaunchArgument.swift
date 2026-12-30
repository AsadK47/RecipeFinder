import Foundation

/// The switches a UI test passes to the app (`XCUIApplication.launchArguments`). One list for both sides: the app
/// reads them here and the UI tests send them from here (this file is in both targets), so a renamed switch can't
/// leave one side behind. `tools/source-traps-check.py` fails on a switch typed as a string anywhere else.
enum LaunchArgument: String, CaseIterable, Sendable {
    /// Every UI test: animations off, onboarding skipped, launch state reset (`RecipeFinderApp.init`).
    case uiTesting = "-ui-testing"
    /// Onboarding in front of the tabs even under `uiTesting` (first-run shared-file test).
    case onboarding = "-ui-onboarding"
    /// Keeps a recipe file as if one was opened before onboarding.
    case sharedFile = "-ui-shared-file"
    /// The in-memory library reads as empty (`RecipeStore.libraryForUITesting`).
    case emptyLibrary = "-ui-empty-library"
    /// Every read of the library fails (`PersistenceController.fetchRows`).
    case unreadLibrary = "-ui-unread-library"
    /// The library loads, then every refresh of it fails (`RecipeStore.refresh`).
    case failedRefresh = "-ui-failed-refresh"
    /// Starts with milk avoided (`FoodPreferencesManager.prepareForUITesting`).
    case avoidMilk = "-ui-avoid-milk"
    /// Starts in Dark appearance.
    case dark = "-ui-dark"
    /// Starts in Light appearance.
    case light = "-ui-light"
    case showBadgeReveal = "-show-badge-reveal"
    case showOtherAppImportSummary = "-show-other-app-import-summary"
    case showLowConfidenceImport = "-show-low-confidence-import"
    case forceImportFailure = "-force-import-failure"
    case fakeAmountEstimates = "-fake-amount-estimates"
    /// Every link answers with `ShowcaseImportFixture`'s page.
    case importFixture = "-import-fixture"
    case seedShowcase = "-seed-showcase"
    case seedReimportRecipe = "-seed-reimport-recipe"
    case seedMissingAmountsRecipe = "-seed-missing-amounts-recipe"
    case seedTonightPlan = "-seed-tonight-plan"
    case seedStillGot = "-seed-still-got"
    case seedUseSoon = "-seed-use-soon"
    case seedCookbook = "-seed-cookbook"
    /// Starts with a finished "Rice" cooking timer waiting to be cleared (`CookingTimers.prepareForUITesting`).
    case seedDoneTimer = "-seed-done-timer"

    /// Whether this switch is among `arguments` (this process's own by default).
    func isPassed(in arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(rawValue)
    }

    /// The strings to launch with: `LaunchArgument.list(.uiTesting, .seedCookbook)`.
    static func list(_ switches: LaunchArgument...) -> [String] {
        switches.map(\.rawValue)
    }
}
