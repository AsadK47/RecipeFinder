import Testing
import Foundation
@testable import RecipeFinder

/// `LocalStore` contract: typed accessors round-trip, every key lives in the `rf.` namespace, and `clearAll()` removes
/// only that namespace (Reset must never wipe unrelated defaults such as global `@AppStorage` settings).
/// Each test uses a throwaway `UserDefaults(suiteName:)` so parallel tests can't cross-talk.
@Suite struct LocalStoreTests {

    private func freshDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: UUID().uuidString))
    }

    // MARK: - Typed accessors round-trip

    @Test func decodable_roundTripsWhatSetEncodableWrote() throws {
        let store = LocalStore(userDefaults: try freshDefaults())
        store.setEncodable(["a", "b"], forKey: "list")
        #expect(store.decodable([String].self, forKey: "list") == ["a", "b"])
        #expect(store.decodable([String].self, forKey: "missing") == nil)
    }

    @Test func decodable_keepsCorruptBlobAside_soTheNextSaveCantDestroyIt() throws {
        let store = LocalStore(userDefaults: try freshDefaults())
        let garbage = Data("not json".utf8)
        store.set(garbage, forKey: "list")

        #expect(store.decodable([String].self, forKey: "list") == nil)
        store.setEncodable([String](), forKey: "list")   // what a manager does next

        #expect(store.data(forKey: "list.corrupt") == garbage)
    }

    @Test func string_roundTrips_andNilRemoves() throws {
        let store = LocalStore(userDefaults: try freshDefaults())

        store.set("hello", forKey: "k")
        #expect(store.string(forKey: "k") == "hello")

        store.set(nil as String?, forKey: "k")
        #expect(store.string(forKey: "k") == nil)
    }

    @Test func data_roundTrips_andNilRemoves() throws {
        let store = LocalStore(userDefaults: try freshDefaults())
        let bytes = Data([0x01, 0x02, 0x03])

        store.set(bytes, forKey: "k")
        #expect(store.data(forKey: "k") == bytes)

        store.set(nil as Data?, forKey: "k")
        #expect(store.data(forKey: "k") == nil)
    }

    @Test func setEncodable_storesJSONUnderNamespacedKey() throws {
        struct Item: Codable, Equatable { let id: Int; let name: String }
        let defaults = try freshDefaults()
        let store = LocalStore(userDefaults: defaults)
        let items = [Item(id: 1, name: "a"), Item(id: 2, name: "b")]

        store.setEncodable(items, forKey: "items")

        #expect(defaults.data(forKey: "rf.items") != nil)
        let stored = try #require(store.data(forKey: "items"))
        #expect(try JSONDecoder().decode([Item].self, from: stored) == items)
    }

    @Test func bool_defaultsFalse_andRoundTrips() throws {
        let store = LocalStore(userDefaults: try freshDefaults())

        #expect(store.bool(forKey: "flag") == false)
        store.set(true, forKey: "flag")
        #expect(store.bool(forKey: "flag") == true)
    }

    @Test func integer_defaultsZero_andRoundTrips() throws {
        let store = LocalStore(userDefaults: try freshDefaults())

        #expect(store.integer(forKey: "count") == 0)
        store.set(42, forKey: "count")
        #expect(store.integer(forKey: "count") == 42)
    }

    @Test func double_defaultsZero_andRoundTrips() throws {
        let store = LocalStore(userDefaults: try freshDefaults())

        #expect(store.double(forKey: "ratio") == 0)
        store.set(3.5, forKey: "ratio")
        #expect(store.double(forKey: "ratio") == 3.5)
    }

    @Test func object_roundTrips_andNilRemoves() throws {
        let store = LocalStore(userDefaults: try freshDefaults())
        let date = Date(timeIntervalSince1970: 1_000_000)

        store.set(date, forKey: "createdAt")
        #expect(store.object(forKey: "createdAt") as? Date == date)

        store.set(nil as Any?, forKey: "createdAt")
        #expect(store.object(forKey: "createdAt") == nil)
    }

    @Test func array_roundTrips() throws {
        let store = LocalStore(userDefaults: try freshDefaults())

        store.set(["a", "b"] as Any?, forKey: "list")
        #expect(store.array(forKey: "list") as? [String] == ["a", "b"])
    }

    @Test func removeObject_deletesTheValue() throws {
        let store = LocalStore(userDefaults: try freshDefaults())
        store.set("hello", forKey: "k")

        store.removeObject(forKey: "k")

        #expect(store.string(forKey: "k") == nil)
    }

    // MARK: - Namespace

    @Test func keysAreStoredUnderTheAppNamespace() throws {
        let defaults = try freshDefaults()
        let store = LocalStore(userDefaults: defaults)

        store.set("v", forKey: "note")

        #expect(defaults.string(forKey: "rf.note") == "v")
        #expect(defaults.object(forKey: "note") == nil)
    }

    // MARK: - clearAll

    @Test func clearAll_removesOwnedKeys_andLeavesUnrelatedDefaults() throws {
        let defaults = try freshDefaults()
        let store = LocalStore(userDefaults: defaults)
        store.set("x", forKey: "a")
        store.set(true, forKey: "b")
        defaults.set("Teal", forKey: "appTheme")   // global @AppStorage-style setting, not owned by the store

        store.clearAll()

        #expect(store.string(forKey: "a") == nil)
        #expect(store.bool(forKey: "b") == false)
        #expect(defaults.string(forKey: "appTheme") == "Teal")
    }

    @Test func clearAll_removesRecentWebSearches() throws {
        let defaults = try freshDefaults()
        let store = LocalStore(userDefaults: defaults)
        defaults.set("pasta\ncurry", forKey: "recentWebSearches")   // the search screen's global @AppStorage key

        store.clearAll()

        #expect(defaults.object(forKey: "recentWebSearches") == nil)
    }

    // MARK: - clearRetiredKeys (launch)

    /// Pinned literally: the old toolbar cook timer (retired 2026-12-06, one timer home) saved these, plus the
    /// retired screen choices `recipes.mode` / `today.eatAt` (vision reset 2026-11-29) and the never-read
    /// `appearanceMode` (superseded by `preferredColorScheme`).
    @Test func clearRetiredKeys_listsTheOldTimerKeys() {
        #expect(LocalStore.retiredKeys == [
            "recipeTimer.duration", "recipeTimer.remaining", "recipeTimer.isRunning",
            "recipeTimer.isPaused", "recipeTimer.endDate",
            "recipes.mode", "today.eatAt", "appearanceMode"
        ])
    }

    @Test func clearRetiredKeys_removesTheOldTimerState_andLeavesTheRest() throws {
        let defaults = try freshDefaults()
        let store = LocalStore(userDefaults: defaults)
        for key in LocalStore.retiredKeys { defaults.set(1, forKey: key) }
        defaults.set(true, forKey: "timerNotifications")
        store.set("kept", forKey: "list")

        store.clearRetiredKeys()

        for key in LocalStore.retiredKeys {
            #expect(defaults.object(forKey: key) == nil, "\(key) survived launch")
        }
        #expect(defaults.bool(forKey: "timerNotifications"))
        #expect(store.string(forKey: "list") == "kept")
    }

    // MARK: - clearPreferences (Reset, Privacy §4.3)

    /// Pinned literally so dropping or renaming a key (an existing cook's stored choice) fails here.
    @Test func clearPreferences_listsEverySetting() {
        #expect(LocalStore.unprefixedPreferenceKeys == [
            "preferredColorScheme", "keepScreenAwake", "measurementSystem", "webSearchEngine",
            "timerNotifications", "shoppingListReminders", "reminderTime", "skipRecipeDeleteConfirmation",
            "groceriesStoreFilter", "groceries.mode",
            "hasTickedIngredient", "ingredientPulseCount", "hasSeenAddRecipeTip"
        ])
    }

    /// Reset iterates `PreferenceKey`, so declaring a preference there is all it takes to have Reset clear it.
    @Test func clearPreferences_isEveryPreferenceKey() {
        #expect(LocalStore.unprefixedPreferenceKeys == Set(PreferenceKey.allCases.map(\.rawValue)))
        #expect(GroceriesMode.modeKey == PreferenceKey.groceriesMode.rawValue)
    }

    /// A retired key is cleared at launch, never re-declared as a live preference.
    @Test func retiredKeys_areNotLivePreferences() {
        #expect(LocalStore.retiredKeys.isDisjoint(with: LocalStore.unprefixedPreferenceKeys))
    }

    @MainActor @Test func clearPreferences_coversEveryListedKey_andLeavesTheRest() throws {
        let defaults = try freshDefaults()
        let store = LocalStore(userDefaults: defaults)
        for key in LocalStore.unprefixedPreferenceKeys { defaults.set("x", forKey: key) }
        defaults.set("Teal", forKey: ThemeStore.storageKey)
        store.set(true, forKey: SyncPreference.key)

        store.clearPreferences()

        for key in LocalStore.unprefixedPreferenceKeys {
            #expect(defaults.object(forKey: key) == nil, "\(key) survived Reset")
        }
        #expect(defaults.string(forKey: ThemeStore.storageKey) == "Teal")
        #expect(store.bool(forKey: SyncPreference.key))
    }

    /// Scans the app source so a new `@AppStorage` preference can't silently survive Reset: a literal key is refused
    /// (declare it in `PreferenceKey`, which Reset iterates) unless named exempt, and every constant-keyed one must be
    /// a `PreferenceKey` case or a known expression.
    @MainActor @Test func clearPreferences_coversEveryAppStorageKeyInTheApp() throws {
        let appDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("RecipeFinder")
        let exempt: Set<String> = [
            ThemeStore.storageKey             // Reset sets the theme itself
        ]
        let knownConstantKeys: Set<String> = [
            "GroceriesMode.modeKey",  // == PreferenceKey.groceriesMode.rawValue (pinned above)
            "RecentWebSearches.storageKey", "LocalStore.keyPrefix + SundayPlanNudge.settingKey",
            // Read-only mirror of the iCloud switch; kept through Reset (`SyncPreference.keptThroughReset`).
            "LocalStore.keyPrefix + SyncPreference.wantedKey"
        ]
        let preferenceExprs = Set(PreferenceKey.allCases.map { "PreferenceKey.\($0).rawValue" })
        let literal = try Regex(#"@AppStorage\("([^"]+)""#)
        let constant = try Regex(#"@AppStorage\(([^"\)][^\)]*)\)"#)
        let files = try #require(FileManager.default.enumerator(at: appDir, includingPropertiesForKeys: nil))
        var scanned = 0
        for case let url as URL in files where url.pathExtension == "swift" {
            let source = try String(contentsOf: url, encoding: .utf8)
            for match in source.matches(of: literal) {
                scanned += 1
                let key = String(source[try #require(match.output[1].range)])
                #expect(exempt.contains(key),
                        "\(url.lastPathComponent): @AppStorage(\"\(key)\") — declare it in PreferenceKey so Reset clears it")
            }
            for match in source.matches(of: constant) {
                scanned += 1
                let expr = String(source[try #require(match.output[1].range)])
                #expect(knownConstantKeys.contains(expr) || preferenceExprs.contains(expr),
                        "\(url.lastPathComponent): @AppStorage(\(expr)) — add it to a Reset list or this test")
            }
        }
        #expect(scanned > 10, "found too few @AppStorage keys — is the source path right?")
    }
}
