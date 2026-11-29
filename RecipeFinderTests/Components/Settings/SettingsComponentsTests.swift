import Testing
import SwiftUI
@testable import RecipeFinder

@MainActor
@Suite("Settings rows and sections")
struct SettingsComponentsTests {

    // MARK: - SettingsRow defaults

    @Test("A row defaults to a chevron")
    func rowDefaultsToChevronAccessory() {
        #expect(SettingsRow(icon: "gear", title: "Title").accessory == .chevron)
    }

    @Test("A row defaults to no subtitle and no value")
    func rowDefaultsToNoSubtitleAndNoValue() {
        let sut = SettingsRow(icon: "gear", title: "Title")
        #expect(sut.subtitle == nil)
        #expect(sut.value == nil)
    }

    // MARK: - SettingsSection.Item

    @Test("A navigation item has a destination and no action")
    func navigationItemHasDestinationAndNoAction() {
        let item = SettingsSection.Item(row: SettingsRow(icon: "gear", title: "Title"), destination: Text("Destination"))
        #expect(item.destination != nil)
        #expect(item.action == nil)
    }

    @Test("An action item has an action and no destination")
    func actionItemHasActionAndNoDestination() {
        let item = SettingsSection.Item(row: SettingsRow(icon: "gear", title: "Title"), action: {})
        #expect(item.destination == nil)
        #expect(item.action != nil)
    }

    @Test("Items with the same row are still told apart")
    func itemsHaveUniqueIdentities() {
        let row = SettingsRow(icon: "gear", title: "Title")
        #expect(SettingsSection.Item(row: row, action: {}).id != SettingsSection.Item(row: row, action: {}).id)
    }
}
