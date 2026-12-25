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

    /// Building the manager touches no reminder; missing ones are set once the app is on screen (`catchUpReminders`).
    @Test func aLaunchSetsNoReminders() {
        store.inventory = [Self.row("Milk", useByInDays: 4)]
        _ = manager()
        #expect(added.isEmpty)
        #expect(center.removed.isEmpty)
        #expect(center.asks == 0)
    }
}

/// Coming back to the app compares the dates here with what iOS holds (`KitchenInventoryManager.catchUpReminders`), so
/// a reminder missed once (an edit synced as the app closed, notifications allowed later) isn't missed for good.
@MainActor
@Suite struct KitchenReminderCatchUpTests {
    private let storage: LocalStore
    private let store = InMemoryKitchenStore()

    init() throws {
        storage = try TestFixtures.storage()
        storage.set(true, forKey: SyncPreference.key)
    }

    private func manager(_ center: FakeNotificationCenter) -> KitchenInventoryManager {
        TestManagers.kitchen(storage: storage, kitchenStore: store, center: center)
    }

    private static func row(_ name: String, useByInDays days: Int?) -> KitchenInventoryModel {
        KitchenInventoryModel(name: name, category: .dairy, quantity: 1, unit: "",
                              expiryDate: days.map { Date(timeIntervalSinceNow: Double($0) * 86_400) })
    }

    private static func reminderID(_ row: KitchenInventoryModel) -> String {
        NotificationManager.expiryIdentifier(for: row.id)
    }

    private static func hold(_ rows: [KitchenInventoryModel], in center: FakeNotificationCenter) {
        let notifications = NotificationManager(center: center.client)
        for row in rows { notifications.syncExpiryNotification(for: row) }
    }

    /// Something else the app set (a meal, a timer), which use-by reminders share iOS's limit with.
    private static func holdOthers(_ count: Int, in center: FakeNotificationCenter) {
        let notifications = NotificationManager(center: center.client)
        for number in 0..<count {
            notifications.scheduleTimerNotification(title: "Pasta", body: "Done", timeInterval: 600, identifier: "timer-\(number)")
        }
    }

    @Test(arguments: [UNAuthorizationStatus.authorized, .provisional])
    func aDateWithNoReminderGetsOneWithoutAPrompt(status: UNAuthorizationStatus) async {
        let center = FakeNotificationCenter(status: status)
        let milk = Self.row("Milk", useByInDays: 4)
        store.inventory = [milk, Self.row("Rice", useByInDays: nil), Self.row("Ham", useByInDays: -2)]

        await manager(center).catchUpReminders()

        #expect(center.pending.map { $0.identifier } == [Self.reminderID(milk)])
        #expect(center.asks == 0)
    }

    @Test func aReminderWithNoFoodGoesAndOthersStay() async {
        let center = FakeNotificationCenter()
        let eaten = Self.row("Milk", useByInDays: 4)
        Self.hold([eaten], in: center)
        Self.holdOthers(1, in: center)

        await manager(center).catchUpReminders()

        #expect(center.removed == [Self.reminderID(eaten)])
        #expect(center.pending.map { $0.identifier } == ["timer-0"])
    }

    /// The date or the name moved on while the reminder stayed behind.
    @Test(arguments: [(6, "Milk"), (4 + 365, "Milk"), (4, "Oat milk")])
    func anOutOfDateReminderIsReplaced(days: Int, name: String) async throws {
        let center = FakeNotificationCenter()
        var milk = Self.row("Milk", useByInDays: 4)
        Self.hold([milk], in: center)
        milk.expiryDate = Self.row(name, useByInDays: days).expiryDate
        milk.name = name
        store.inventory = [milk]

        await manager(center).catchUpReminders()

        let request = try #require(center.pending.first)
        #expect(center.pending.count == 1)
        #expect(request.content.body == "\(name) expires tomorrow — use it up tonight.")
        let trigger = request.trigger as? UNCalendarNotificationTrigger
        #expect(trigger?.nextTriggerDate() == NotificationManager.expiryReminderDate(for: milk.expiryDate, now: Date.now))
    }

    /// The date the cook replaced comes back beside the new one after a restore: only the new one rings.
    @Test func aReplacedDateGetsNoReminder() async {
        let center = FakeNotificationCenter()
        let milk = KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: Date(timeIntervalSinceNow: -86_400))
        let old = Self.row("Milk", useByInDays: 4)
        let set = UseByDate.setting(Self.row("Milk", useByInDays: 9).expiryDate, for: milk, in: [], now: Date.now).row
        store.items = [milk]
        store.inventory = [set, old]

        await manager(center).catchUpReminders()

        #expect(center.pending.map { $0.identifier } == [Self.reminderID(set)])
    }

    /// At home shows a date from an earlier purchase as its own row, and a new date set on it there rings.
    @Test func aDateSetOnALeftoverRowKeepsItsReminder() async throws {
        let center = FakeNotificationCenter()
        store.items = [KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: Date(timeIntervalSinceNow: 60))]
        store.inventory = [Self.row("Milk", useByInDays: 4)]
        let sut = manager(center)
        let leftover = try #require(sut.inventoryItems.first)
        sut.setUseBy(Self.row("Milk", useByInDays: 6).expiryDate, forTracked: leftover)
        #expect(center.pending.count == 1)

        await sut.catchUpReminders()

        #expect(center.pending.map { $0.identifier } == [Self.reminderID(leftover)])
    }

    @Test func aFoodRemovedWhileIOSAnswersGetsNoReminder() async throws {
        let center = FakeNotificationCenter(holdsPending: true)
        store.inventory = [Self.row("Milk", useByInDays: 4)]
        let sut = manager(center)
        let milk = try #require(sut.inventoryItems.first)

        let catchUp = Task { await sut.catchUpReminders() }
        while !center.isAskedForPending { await Task.yield() }
        sut.removeInventoryItem(milk)
        center.answerPending()
        await catchUp.value

        #expect(center.pending.isEmpty)
    }

    /// Neither the database nor the kept copy opened: the foods may well be there, so their reminders stay.
    @Test func aKitchenThatCannotBeReadKeepsItsReminders() async {
        let center = FakeNotificationCenter()
        let milk = Self.row("Milk", useByInDays: 4)
        Self.hold([milk], in: center)
        store.failReads = true

        await manager(center).catchUpReminders()

        #expect(center.pending.map { $0.identifier } == [Self.reminderID(milk)])
    }

    /// The same day a month on is another evening.
    @Test func aReminderAMonthOffIsAnother() {
        let requests = [1, 2].map { month in
            UNNotificationRequest(identifier: "expiry-milk", content: UNNotificationContent(), trigger: UNCalendarNotificationTrigger(
                dateMatching: DateComponents(year: 2030, month: month, day: 28, hour: 18), repeats: false
            ))
        }
        #expect(PendingNotification(requests[0]) != PendingNotification(requests[1]))
    }

    /// It runs every time the app comes to the front, so a second pass changes nothing.
    @Test func remindersThatAreRightAreLeftAlone() async {
        let center = FakeNotificationCenter()
        store.inventory = [Self.row("Milk", useByInDays: 4), Self.row("Cream", useByInDays: 5)]
        let sut = manager(center)
        await sut.catchUpReminders()
        #expect(center.added.count == 2)

        await sut.catchUpReminders()

        #expect(center.added.count == 2)
        #expect(center.removed.isEmpty)
    }

    /// Nothing can ring, so nothing is set; allowing notifications brings the cook back here through Settings.
    @Test(arguments: [UNAuthorizationStatus.denied, .notDetermined])
    func nothingIsSetWhileNotificationsAreOff(status: UNAuthorizationStatus) async {
        let center = FakeNotificationCenter(status: status)
        store.inventory = [Self.row("Milk", useByInDays: 4)]

        await manager(center).catchUpReminders()

        #expect(center.added.isEmpty)
        #expect(center.asks == 0)
    }

    /// iOS holds 64 per app: past that the soonest dates ring, a later one gives up its place, and meals and timers
    /// keep theirs.
    @Test func theSoonestDatesRingWhenThereAreTooMany() async {
        let center = FakeNotificationCenter()
        let rows = (0..<70).map { Self.row("Food \($0)", useByInDays: 73 - $0) }
        store.inventory = rows
        Self.hold([rows[0]], in: center)
        Self.holdOthers(4, in: center)

        await manager(center).catchUpReminders()

        let held = Set(center.pending.map { $0.identifier })
        #expect(held.count == 64)
        #expect(held == Set(rows.suffix(60).map(Self.reminderID) + (0..<4).map { "timer-\($0)" }))
        #expect(center.removed == [Self.reminderID(rows[0])])
    }
}
