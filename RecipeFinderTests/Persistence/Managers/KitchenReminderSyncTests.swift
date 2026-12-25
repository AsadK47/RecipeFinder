import Foundation
import Testing
import UserNotifications
@testable import RecipeFinder

/// Use-by reminders after iCloud brings another device's edits (`KitchenInventoryManager.reload`): each date here rings
/// once, and one taken away elsewhere doesn't ring. The other device is the store's rows changing under the manager.
@MainActor
@Suite struct KitchenReminderSyncTests {
    private let storage: LocalStore
    private let store = InMemoryKitchenStore()
    private let center = FakeNotificationCenter()

    init() throws {
        storage = try TestFixtures.storage()
        storage.set(true, forKey: SyncPreference.key)
    }

    private func manager() -> KitchenInventoryManager {
        TestManagers.kitchen(storage: storage, kitchenStore: store, center: center)
    }

    /// From 3 days on, 18:00 the evening before is always ahead, so the row is due a reminder.
    private static func date(inDays days: Int?) -> Date? {
        days.map { Date(timeIntervalSinceNow: Double($0) * 86_400) }
    }

    private static func row(_ name: String, useByInDays days: Int?) -> KitchenInventoryModel {
        KitchenInventoryModel(name: name, category: .dairy, quantity: 1, unit: "", expiryDate: date(inDays: days))
    }

    private static func reminderID(_ row: KitchenInventoryModel) -> String {
        NotificationManager.expiryIdentifier(for: row.id)
    }

    private var added: [String] { center.added.map { $0.identifier } }

    @Test func aFoodRemovedOnAnotherDeviceLosesItsReminder() {
        let milk = Self.row("Milk", useByInDays: 4)
        let cream = Self.row("Cream", useByInDays: 5)
        store.inventory = [milk, cream]
        let sut = manager()

        store.inventory = [cream]
        sut.reload()

        #expect(center.removed == [Self.reminderID(milk)])
        #expect(added.isEmpty)
    }

    /// An empty phone's first import too. Nothing was tapped here, so no permission prompt shows.
    @Test func aDateSetOnAnotherDeviceRingsHereWithoutAPrompt() throws {
        let sut = manager()
        let milk = Self.row("Milk", useByInDays: 4)

        store.inventory = [milk, Self.row("Rice", useByInDays: nil), Self.row("Ham", useByInDays: -2)]
        sut.reload()

        #expect(added == [Self.reminderID(milk)])
        #expect(center.removed == [Self.reminderID(store.inventory[2])])
        let trigger = center.added.first?.trigger as? UNCalendarNotificationTrigger
        let evening = try #require(NotificationManager.expiryReminderDate(for: milk.expiryDate, now: Date.now))
        #expect(trigger?.nextTriggerDate() == evening)
        #expect(center.asks == 0)
    }

    /// Setting a date writes a new row, so the old row's reminder goes and the new one's comes.
    @Test func aDateChangedOnAnotherDeviceMovesTheReminder() throws {
        let milk = KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: Date(timeIntervalSinceNow: -86_400))
        let old = Self.row("Milk", useByInDays: 4)
        store.items = [milk]
        store.inventory = [old]
        let sut = manager()

        let changed = UseByDate.setting(Self.date(inDays: 9), for: milk, in: [old], now: Date.now)
        store.inventory = changed.inventory
        sut.reload()

        #expect(center.removed == [Self.reminderID(old)])
        #expect(added == [Self.reminderID(changed.row)])
    }

    /// The same row, edited. A new date replaces the pending request by its identifier; cancelling first could take the
    /// new one away, because iOS doesn't promise the order.
    @Test(arguments: [(9, true), (nil, false), (-2, false)] as [(Int?, Bool)])
    func aTrackedRowRedatedOnAnotherDevice(newDays: Int?, rings: Bool) {
        var oats = Self.row("Oats", useByInDays: 4)
        oats.minimumQuantity = 1
        store.inventory = [oats]
        let sut = manager()

        oats.expiryDate = Self.date(inDays: newDays)
        store.inventory = [oats]
        sut.reload()

        #expect(added == (rings ? [Self.reminderID(oats)] : []))
        #expect(center.removed == (rings ? [] : [Self.reminderID(oats)]))
    }

    @Test func aFoodRenamedOnAnotherDeviceRingsUnderItsNewName() {
        var milk = Self.row("Milk", useByInDays: 4)
        store.inventory = [milk]
        let sut = manager()

        milk.name = "Oat milk"
        store.inventory = [milk]
        sut.reload()

        #expect(center.added.map { $0.content.body } == ["Oat milk expires tomorrow — use it up tonight."])
    }

    /// iCloud reloads often, so rows whose date and name stay leave their reminders alone.
    @Test func otherChangesLeaveTheRemindersAlone() {
        var milk = Self.row("Milk", useByInDays: 4)
        store.inventory = [milk]
        let sut = manager()

        milk.quantity = 3
        store.inventory = [milk]
        store.items = [KitchenItem(name: "Flour", category: "Baking")]
        sut.reload()

        #expect(sut.inventoryItems == [milk])
        #expect(added.isEmpty)
        #expect(center.removed.isEmpty)
    }

    /// The same backup restored on two devices can leave two rows with one id; the first sets the reminder.
    @Test(arguments: [nil, 9])
    func aSecondRowWithTheSameIDLeavesTheReminderAlone(copyDays: Int?) {
        let milk = Self.row("Milk", useByInDays: 4)
        var copy = milk
        copy.expiryDate = Self.date(inDays: copyDays)
        store.inventory = [milk]
        let sut = manager()

        store.inventory = [milk, copy]
        sut.reload()
        sut.reload()

        #expect(added.isEmpty)
        #expect(center.removed.isEmpty)
    }

    /// Bought again on another device: the date left from the earlier purchase no longer counts.
    @Test func aDateFromAnEarlierPurchaseStopsRinging() {
        let milk = Self.row("Milk", useByInDays: 4)
        store.inventory = [milk]
        let sut = manager()

        store.items = [KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: Date(timeIntervalSinceNow: 60))]
        sut.reload()

        #expect(center.removed == [Self.reminderID(milk)])
        #expect(added.isEmpty)
    }

    /// Reminders were set when the dates were, so a launch sets none again.
    @Test func aLaunchSetsNoReminders() {
        store.inventory = [Self.row("Milk", useByInDays: 4)]
        _ = manager()
        #expect(added.isEmpty)
        #expect(center.removed.isEmpty)
        #expect(center.asks == 0)
    }
}
