import Testing
import Foundation
@testable import RecipeFinder

@MainActor
@Suite("ThemeStore")
struct ThemeStoreTests {


    @Test("Defaults to teal when nothing is stored")
    func defaultsToTeal() throws {
        #expect(ThemeStore(defaults: try TestFixtures.defaults()).theme == .teal)
    }

    @Test("Reads the theme saved by earlier versions under the same key")
    func readsStoredTheme() throws {
        let defaults = try TestFixtures.defaults()
        defaults.set("Teal", forKey: ThemeStore.storageKey)
        #expect(ThemeStore(defaults: defaults).theme == .teal)
    }

    @Test("A theme saved under an old name opens as its new theme and is saved under the new name")
    func migratesOldName() throws {
        let defaults = try TestFixtures.defaults()
        defaults.set("Purple", forKey: ThemeStore.storageKey)
        #expect(ThemeStore(defaults: defaults).theme == .plum)
        #expect(defaults.string(forKey: ThemeStore.storageKey) == "Plum")
    }

    @Test("Gold and Yellow both become Honey")
    func goldAndYellowMerge() throws {
        for old in ["Gold", "Yellow"] {
            let defaults = try TestFixtures.defaults()
            defaults.set(old, forKey: ThemeStore.storageKey)
            #expect(ThemeStore(defaults: defaults).theme == .honey)
        }
    }

    @Test("Unknown stored value falls back to teal")
    func unknownFallsBack() throws {
        let defaults = try TestFixtures.defaults()
        defaults.set("Chartreuse", forKey: ThemeStore.storageKey)
        #expect(ThemeStore(defaults: defaults).theme == .teal)
    }

    @Test("Changing the theme persists it across relaunch")
    func persistsChange() throws {
        let defaults = try TestFixtures.defaults()
        ThemeStore(defaults: defaults).theme = .honey
        #expect(ThemeStore(defaults: defaults).theme == .honey)
    }

    @Test("The app-wide accent follows the selected theme (was hard-coded teal)")
    func accentFollowsTheme() {
        let store = ThemeStore.shared
        let original = store.theme
        defer { store.theme = original }
        store.theme = .plum
        #expect(AppTheme.accentColor == AppTheme.accentColor(for: .plum))
    }
}
