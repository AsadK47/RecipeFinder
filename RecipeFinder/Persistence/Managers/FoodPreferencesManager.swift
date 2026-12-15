import SwiftUI

/// Behavioural seam so views depend on this protocol, not the `FoodPreferencesManager` singleton, and tests can inject
/// a fake.
@MainActor
protocol FoodPreferencesManaging: AnyObject, Observable {
    var preferences: FoodPreferences { get }
    /// Whether Discover offers the one "Tailor your suggestions" card: on the first visit (until the app next opens),
    /// not dismissed, nothing chosen yet.
    var offersSuggestionCard: Bool { get }
    func save(_ preferences: FoodPreferences)
    func dismissSuggestionCard()
    /// The card appeared; from the next launch on it isn't offered again.
    func markSuggestionCardSeen()
}

private struct FoodPreferencesManagingKey: EnvironmentKey {
    // SwiftUI reads environment defaults on the main actor, so assuming main-actor isolation is safe.
    static var defaultValue: any FoodPreferencesManaging {
        MainActor.assumeIsolated { FoodPreferencesManager.shared }
    }
}

extension EnvironmentValues {
    /// Injected food preferences; defaults to the shared singleton, override with
    /// `.environment(\.foodPreferences, fake)` in tests/previews.
    var foodPreferences: any FoodPreferencesManaging {
        get { self[FoodPreferencesManagingKey.self] }
        set { self[FoodPreferencesManagingKey.self] = newValue }
    }
}

/// Owns the cook's food preferences. Kept in `LocalStore` (UserDefaults, the `rf.` namespace) only — not Core Data,
/// so they never sync through iCloud and never go in a backup file; Reset's `clearAll` removes the keys and
/// `removeAll()` the copy in memory (Privacy Policy 4.2 / 4.3).
@MainActor
@Observable
final class FoodPreferencesManager: FoodPreferencesManaging {
    static let shared = FoodPreferencesManager(storage: .shared)

    static let preferencesKey = "foodPreferences"
    static let cardDismissedKey = "foodPreferencesCardDismissed"
    static let cardSeenKey = "foodPreferencesCardSeen"

    private(set) var preferences: FoodPreferences = .empty
    private(set) var hasDismissedSuggestionCard = false
    /// Read once at load, so the card seen on this visit stays put until the app next opens.
    @ObservationIgnored private var cardSeenBeforeThisLaunch = false

    @ObservationIgnored private let storage: LocalStore

    init(storage: LocalStore) {
        self.storage = storage
        load()
    }

    var offersSuggestionCard: Bool {
        !hasDismissedSuggestionCard && !cardSeenBeforeThisLaunch && preferences.isEmpty
    }

    func markSuggestionCardSeen() {
        storage.set(true, forKey: Self.cardSeenKey)
    }

    func save(_ preferences: FoodPreferences) {
        self.preferences = preferences
        if preferences.isEmpty {
            storage.removeObject(forKey: Self.preferencesKey)
        } else {
            storage.setEncodable(preferences, forKey: Self.preferencesKey)
        }
    }

    func dismissSuggestionCard() {
        hasDismissedSuggestionCard = true
        storage.set(true, forKey: Self.cardDismissedKey)
    }

    /// Reset: forgets the preferences and the card's dismissal, on disk and in memory.
    func removeAll() {
        storage.removeObject(forKey: Self.preferencesKey)
        storage.removeObject(forKey: Self.cardDismissedKey)
        storage.removeObject(forKey: Self.cardSeenKey)
        load()
    }

    private func load() {
        preferences = storage.decodable(FoodPreferences.self, forKey: Self.preferencesKey) ?? .empty
        hasDismissedSuggestionCard = storage.bool(forKey: Self.cardDismissedKey)
        cardSeenBeforeThisLaunch = storage.bool(forKey: Self.cardSeenKey)
    }
}

#if DEBUG
extension FoodPreferencesManager {
    /// Screenshots start with milk avoided, so the Recipes "Fits you" chip and the cards' "Has milk" mark are looked at.
    static let avoidMilkArgument = "-ui-avoid-milk"

    /// UI-test launch: every run starts with no food preferences (a shot taps a dislike), or with milk avoided when
    /// `avoidMilkArgument` is passed. Runs before `shared` is first read, so it loads what this leaves.
    static func prepareForUITesting(arguments: [String], storage: LocalStore) {
        if arguments.contains(avoidMilkArgument) {
            storage.setEncodable(FoodPreferences(avoid: [.milk]), forKey: preferencesKey)
        } else {
            storage.removeObject(forKey: preferencesKey)
        }
    }
}
#endif
