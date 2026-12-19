import Foundation

private let logger = AppLogger.logger(category: "LocalStore")

/// The app's key-value store for managers' persisted state (shopping list, kitchen, badges, profile, seed flags…).
///
/// Every key is namespaced on disk as `"rf.<key>"`. The namespace is what makes `clearAll()` safe: Reset removes only
/// keys this store wrote, never unrelated defaults (global `@AppStorage` settings like `appTheme`, system or SDK keys).
/// Chosen over an explicit allow-list because a new manager key is covered automatically — an allow-list silently
/// misses keys someone forgets to register.
///
/// Thread-safe by construction (immutable `let`s delegating to the thread-safe `UserDefaults`); `@unchecked` only
/// because `UserDefaults` isn't SDK-`Sendable` — no unsynchronised mutable state here.
final class LocalStore: @unchecked Sendable {
    static let shared = LocalStore(userDefaults: .standard)

    /// On-disk namespace for every key this store owns.
    static let keyPrefix = "rf."

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
    }

    private func storedKey(_ key: String) -> String {
        Self.keyPrefix + key
    }

    func string(forKey key: String) -> String? {
        userDefaults.string(forKey: storedKey(key))
    }

    func set(_ value: String?, forKey key: String) {
        set(value as Any?, forKey: key)
    }

    func data(forKey key: String) -> Data? {
        userDefaults.data(forKey: storedKey(key))
    }

    func set(_ value: Data?, forKey key: String) {
        set(value as Any?, forKey: key)
    }

    /// Encodes a `Codable` to JSON and stores it, logging encode failures at the site (unlike a bare `try?`) so lost writes are diagnosable.
    func setEncodable<T: Encodable>(_ value: T, forKey key: String) {
        do {
            let data = try JSONEncoder().encode(value)
            set(data, forKey: key)
        } catch {
            logger.error("❌ Failed to encode \(String(describing: T.self)) for key \(key): \(error.localizedDescription)")
        }
    }

    /// Decodes JSON written by `setEncodable`. A blob that fails to decode is logged and copied to `"<key>.corrupt"`
    /// before returning nil — callers fall back to empty and their next save would otherwise destroy the only copy.
    func decodable<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            logger.error("❌ Failed to decode \(String(describing: T.self)) for key \(key), kept as \(key).corrupt: \(error.localizedDescription)")
            set(data, forKey: key + ".corrupt")
            return nil
        }
    }

    func bool(forKey key: String) -> Bool {
        userDefaults.bool(forKey: storedKey(key))
    }

    func set(_ value: Bool, forKey key: String) {
        userDefaults.set(value, forKey: storedKey(key))
    }

    func integer(forKey key: String) -> Int {
        userDefaults.integer(forKey: storedKey(key))
    }

    func set(_ value: Int, forKey key: String) {
        userDefaults.set(value, forKey: storedKey(key))
    }

    func double(forKey key: String) -> Double {
        userDefaults.double(forKey: storedKey(key))
    }

    func set(_ value: Double, forKey key: String) {
        userDefaults.set(value, forKey: storedKey(key))
    }

    func object(forKey key: String) -> Any? {
        userDefaults.object(forKey: storedKey(key))
    }

    /// nil removes the key, so optional setters never store an `NSNull`.
    func set(_ value: Any?, forKey key: String) {
        if let value {
            userDefaults.set(value, forKey: storedKey(key))
        } else {
            userDefaults.removeObject(forKey: storedKey(key))
        }
    }

    func array(forKey key: String) -> [Any]? {
        userDefaults.array(forKey: storedKey(key))
    }

    func removeObject(forKey key: String) {
        userDefaults.removeObject(forKey: storedKey(key))
    }

    /// Removes every key this store owns (the `rf.` namespace, plus `unprefixedUserDataKeys`) and nothing else, except
    /// `keeping` (never removed, so a crash mid-Reset can't lose them).
    func clearAll(keeping: Set<String> = []) {
        let kept = Set(keeping.map(storedKey))
        let ownedKeys = userDefaults.dictionaryRepresentation().keys.filter {
            $0.hasPrefix(Self.keyPrefix) && !kept.contains($0)
        }
        for key in ownedKeys {
            userDefaults.removeObject(forKey: key)
        }
        for key in Self.unprefixedUserDataKeys {
            userDefaults.removeObject(forKey: key)
        }
    }

    /// The cook's data kept under global `@AppStorage` keys outside the namespace (renaming would lose it); Reset
    /// clears these too so nothing is left behind.
    static let unprefixedUserDataKeys: Set<String> = [RecentWebSearches.storageKey]

    /// Settings and screen choices kept under global `@AppStorage` keys outside the namespace (`PreferenceKey`).
    /// Privacy §4.3 says Reset clears your preferences, so Reset removes these and each screen falls back to its
    /// default. The theme (`ThemeStore`) and the iCloud sync choice (`SyncPreference`, namespaced) are handled by Reset
    /// itself.
    static let unprefixedPreferenceKeys: Set<String> = Set(PreferenceKey.allCases.map(\.rawValue))

    /// Keys written by features that are gone, removed at launch so no stale state lingers: the old toolbar cook
    /// timer (retired 2026-12-06 when cooking got one timer home, `CookingTimers`), the screen choices `recipes.mode`
    /// and `today.eatAt` (vision reset 2026-11-29) and `appearanceMode` (never read; `preferredColorScheme` won).
    static let retiredKeys: Set<String> = [
        "recipeTimer.duration", "recipeTimer.remaining", "recipeTimer.isRunning",
        "recipeTimer.isPaused", "recipeTimer.endDate",
        "recipes.mode", "today.eatAt", "appearanceMode"
    ]

    /// Removes `retiredKeys`; run once per launch.
    func clearRetiredKeys() {
        for key in Self.retiredKeys {
            userDefaults.removeObject(forKey: key)
        }
    }

    /// Removes `unprefixedPreferenceKeys` (Reset). Separate from `clearAll` so clearing the cook's data never
    /// touches settings by accident.
    func clearPreferences() {
        for key in Self.unprefixedPreferenceKeys {
            userDefaults.removeObject(forKey: key)
        }
    }
}

/// Every setting or screen choice the app keeps under a global `@AppStorage` key (outside `LocalStore`'s `rf.`
/// namespace). Reset iterates `allCases` (`LocalStore.unprefixedPreferenceKeys`), so declaring a preference here is
/// what makes Reset clear it. Raw values are on-disk keys: renaming one loses every cook's stored choice.
enum PreferenceKey: String, CaseIterable, Sendable {
    case preferredColorScheme
    case keepScreenAwake
    case measurementSystem
    case webSearchEngine
    case timerNotifications
    case shoppingListReminders
    case reminderTime
    case skipRecipeDeleteConfirmation
    case groceriesStoreFilter
    case groceriesMode = "groceries.mode"
    case hasTickedIngredient
    case ingredientPulseCount
    case hasSeenAddRecipeTip
}
