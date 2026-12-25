import Foundation
import Testing
import UserNotifications
@testable import RecipeFinder

/// Pure parsing of the Settings reminder time (scheduling: `NotificationRequestTests` below).
@Suite struct GroceriesReminderTimeTests {

    @Test(arguments: [("10:00", 10, 0), ("07:45", 7, 45), ("23:59", 23, 59), ("0:05", 0, 5)])
    func parsesStoredTime(time: String, hour: Int, minute: Int) {
        let parsed = NotificationManager.hourAndMinute(from: time)
        #expect(parsed?.hour == hour)
        #expect(parsed?.minute == minute)
    }

    @Test(arguments: ["", "10", "24:00", "12:60", "ab:cd", "1:30 PM", "10:00:00"])
    func rejectsUnusableTime(time: String) {
        #expect(NotificationManager.hourAndMinute(from: time) == nil)
    }
}

/// Records what `NotificationManager` hands the notification center; nothing is scheduled and no prompt shows.
final class FakeNotificationCenter: @unchecked Sendable {
    private let lock = NSLock()
    private var addedRequests: [UNNotificationRequest] = []
    private var removedIdentifiers: [String] = []
    private var held: [UNNotificationRequest] = []
    private var permissionAsks = 0
    private var waiting: (@Sendable (Bool, (any Error)?) -> Void)?
    /// The cook's answer to the permission prompt.
    let grants: Bool
    /// What iOS reports when asked without prompting.
    let status: UNAuthorizationStatus

    /// The prompt stays open until `answerPrompt()`.
    let holdsPrompt: Bool

    /// What iOS holds is not told until `answerPending()`.
    let holdsPending: Bool
    private var waitingForPending: (@Sendable ([PendingNotification]) -> Void)?

    init(grants: Bool = true, status: UNAuthorizationStatus = .authorized, holdsPrompt: Bool = false,
         holdsPending: Bool = false) {
        self.holdsPrompt = holdsPrompt
        self.holdsPending = holdsPending
        self.grants = grants
        self.status = status
    }

    var added: [UNNotificationRequest] { lock.withLock { addedRequests } }
    var removed: [String] { lock.withLock { removedIdentifiers } }
    /// What iOS would still hold: a request replaces one with its identifier, and a removed one goes.
    var pending: [UNNotificationRequest] { lock.withLock { held } }
    var asks: Int { lock.withLock { permissionAsks } }

    func answerPrompt() {
        let done = lock.withLock { waiting }
        done?(grants, nil)
    }

    var isAskedForPending: Bool { lock.withLock { waitingForPending != nil } }

    func answerPending() {
        let done = lock.withLock { waitingForPending }
        done?(pending.map { PendingNotification($0) })
    }

    var client: NotificationCenterClient {
        NotificationCenterClient(
            add: { [self] request, done in
                lock.withLock {
                    addedRequests.append(request)
                    held.removeAll { $0.identifier == request.identifier }
                    held.append(request)
                }
                done(nil)
            },
            removePending: { [self] identifiers in
                lock.withLock {
                    removedIdentifiers.append(contentsOf: identifiers)
                    held.removeAll { identifiers.contains($0.identifier) }
                }
            },
            pending: { [self] done in
                guard holdsPending else { return done(pending.map { PendingNotification($0) }) }
                lock.withLock { waitingForPending = done }
            },
            requestAuthorization: { [self] done in
                lock.withLock {
                    permissionAsks += 1
                    if holdsPrompt { waiting = done }
                }
                if !holdsPrompt { done(grants, nil) }
            },
            authorizationStatus: { [self] done in
                done(status)
            }
        )
    }
}

/// What each scheduler hands the notification center: wording, tap-routing type, trigger time, and whether it asks
/// for permission first. Tap routing (`didReceive`) is exempt: `UNNotificationResponse` can't be built in a test.
@Suite struct NotificationRequestTests {
    let fake = FakeNotificationCenter()
    var manager: NotificationManager { NotificationManager(center: fake.client) }

    /// Sunday 23 Nov 2025, 18:00 in the test host's calendar (the manager reads `Calendar.current`).
    let sundayEvening: Date = {
        var parts = DateComponents()
        parts.year = 2025; parts.month = 11; parts.day = 23; parts.hour = 18; parts.minute = 0
        return Calendar.current.date(from: parts) ?? .distantPast
    }()

    private func calendarTrigger(_ request: UNNotificationRequest?) -> UNCalendarNotificationTrigger? {
        request?.trigger as? UNCalendarNotificationTrigger
    }

    @Test func planNudgeCarriesItsWordingTypeAndWeek() {
        manager.schedulePlanNudge(at: sundayEvening, identifier: SundayPlanNudge.identifier)

        #expect(fake.added.count == 1)
        let request = fake.added.first
        #expect(request?.identifier == SundayPlanNudge.identifier)
        #expect(request?.content.title == SundayPlanNudge.title)
        #expect(request?.content.body == SundayPlanNudge.body)
        let userInfo = request?.content.userInfo
        #expect(userInfo?["type"] as? String == NotificationKind.planNudge.rawValue)
        let monday = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: sundayEvening))
        #expect(SundayPlanNudge.weekStart(from: userInfo) == monday)
    }

    @Test func planNudgeFiresOnceAtTheExactMinute() {
        manager.schedulePlanNudge(at: sundayEvening, identifier: SundayPlanNudge.identifier)

        let trigger = calendarTrigger(fake.added.first)
        #expect(trigger?.repeats == false)
        let parts = trigger?.dateComponents
        #expect(parts?.year == 2025)
        #expect(parts?.month == 11)
        #expect(parts?.day == 23)
        #expect(parts?.hour == 18)
        #expect(parts?.minute == 0)
    }

    @Test func planNudgeDoesNotPromptForPermission() {
        manager.schedulePlanNudge(at: sundayEvening, identifier: SundayPlanNudge.identifier)
        #expect(fake.asks == 0)
    }

    @Test(arguments: [
        (1, "Cook something this week to keep your streak going."),
        (3, "Your 3-week cooking streak ends soon — cook this week to keep it.")
    ])
    func streakReminderWordingFollowsTheWeeks(weeks: Int, body: String) {
        manager.scheduleStreakReminder(weeks: weeks, at: sundayEvening, identifier: "streak")

        #expect(fake.added.count == 1)

        let request = fake.added.first
        #expect(request?.content.body == body)
        #expect(request?.content.userInfo["type"] as? String == NotificationKind.streak.rawValue)
        #expect(calendarTrigger(request)?.repeats == false)
        #expect(fake.asks == 1)
    }

    @Test func groceriesReminderOnRepeatsDailyAtTheChosenTime() {
        manager.syncGroceriesReminder(isOn: true, time: "07:45")

        #expect(fake.added.count == 1)

        let request = fake.added.first
        #expect(request?.identifier == NotificationManager.groceriesReminderIdentifier)
        #expect(request?.content.userInfo["type"] as? String == NotificationKind.groceriesReminder.rawValue)
        let trigger = calendarTrigger(request)
        #expect(trigger?.repeats == true)
        #expect(trigger?.dateComponents.hour == 7)
        #expect(trigger?.dateComponents.minute == 45)
        #expect(trigger?.dateComponents.day == nil)
        #expect(fake.asks == 1)
    }

    @Test(arguments: [(false, "07:45"), (true, "25:00")])
    func groceriesReminderOffOrUnreadableCancelsIt(isOn: Bool, time: String) {
        manager.syncGroceriesReminder(isOn: isOn, time: time)

        #expect(fake.added.isEmpty)
        #expect(fake.removed == [NotificationManager.groceriesReminderIdentifier])
        #expect(fake.asks == 0)
    }

    /// 19:00 today, so "the evening before" is decided by the test, not by when CI runs it.
    static func sevenPMToday() throws -> Date {
        try #require(Calendar.current.date(bySettingHour: 19, minute: 0, second: 0, of: Date()))
    }

    @Test func expiryNotifiesAtSixTheEveningBefore() throws {
        let now = try Self.sevenPMToday()
        let expiry = now.addingTimeInterval(3 * 24 * 60 * 60)
        let item = KitchenInventoryModel(name: "Coriander", category: .produce, quantity: 1, unit: "bunch",
                                         expiryDate: expiry)

        let identifier = manager.scheduleExpiryNotification(for: item, now: now)

        #expect(fake.added.count == 1)

        #expect(identifier == NotificationManager.expiryIdentifier(for: item.id))
        let request = fake.added.first
        #expect(request?.identifier == identifier)
        #expect(request?.content.body == "Coriander expires tomorrow — use it up tonight.")
        #expect(request?.content.userInfo["itemId"] as? String == item.id.uuidString)
        let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: expiry) ?? expiry
        let expected = Calendar.current.dateComponents([.year, .month, .day], from: dayBefore)
        let parts = calendarTrigger(request)?.dateComponents
        #expect(parts?.year == expected.year)
        #expect(parts?.month == expected.month)
        #expect(parts?.day == expected.day)
        #expect(parts?.hour == 18)
        #expect(fake.asks == 1)
    }

    @Test(arguments: [nil, -60.0 * 60, 12.0 * 60 * 60])
    func expiryWithNoDateOrNoEveningLeftSchedulesNothing(secondsFromNow: Double?) throws {
        let now = try Self.sevenPMToday()
        let expiry = secondsFromNow.map { now.addingTimeInterval($0) }
        let item = KitchenInventoryModel(name: "Milk", category: .produce, quantity: 1, unit: "l", expiryDate: expiry)

        #expect(manager.scheduleExpiryNotification(for: item, now: now) == nil)
        #expect(fake.added.isEmpty)
        #expect(fake.asks == 0)
    }

    /// Added at 19:00 for something that expires tomorrow night: that 18:00 has passed, so no reminder is scheduled.
    @Test func expiryAddedAfterSixTheDayBeforeSchedulesNothing() throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let now = try #require(calendar.date(bySettingHour: 19, minute: 0, second: 0, of: today))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let expiry = try #require(calendar.date(bySettingHour: 22, minute: 0, second: 0, of: tomorrow))
        let item = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "l", expiryDate: expiry)

        #expect(manager.scheduleExpiryNotification(for: item, now: now) == nil)
        #expect(fake.added.isEmpty)
        #expect(fake.asks == 0)
    }

    /// Added at 17:00 the day before: 18:00 is still ahead, so tonight's reminder is scheduled.
    @Test func expiryAddedBeforeSixTheDayBeforeStillNotifiesTonight() throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let now = try #require(calendar.date(bySettingHour: 17, minute: 0, second: 0, of: today))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let expiry = try #require(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow))
        let expected = try #require(calendar.date(bySettingHour: 18, minute: 0, second: 0, of: today))

        #expect(NotificationManager.expiryReminderDate(for: expiry, now: now) == expected)
    }

    /// Restoring on a new phone: the prompt is still open, and iOS may refuse a request added before the answer.
    @Test(arguments: [true, false])
    func restoredExpiriesWaitForThePermissionAnswer(grants: Bool) {
        let center = FakeNotificationCenter(grants: grants, holdsPrompt: true)
        let item = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "l",
                                         expiryDate: Date(timeIntervalSinceNow: 4 * 86_400))

        NotificationManager(center: center.client).scheduleExpiryNotifications(for: [item])
        #expect(center.asks == 1)
        #expect(center.added.isEmpty)

        center.answerPrompt()
        #expect(center.added.map { $0.identifier } == [NotificationManager.expiryIdentifier(for: item.id)])
    }

    @Test func cancellingAnExpiryRemovesItsIdentifier() {
        let id = UUID()
        manager.cancelExpiryNotification(for: id)
        #expect(fake.removed == [NotificationManager.expiryIdentifier(for: id)])
    }

    @Test func weeklyMealReminderMatchesWeekdayAndTime() {
        manager.scheduleMealReminder(mealName: "Dinner", recipeName: "Dal", date: sundayEvening,
                                     identifier: "meal-1", repeatsWeekly: true)

        #expect(fake.added.count == 1)

        let request = fake.added.first
        #expect(request?.content.body == "Time for Dinner: Dal")
        #expect(request?.content.userInfo["type"] as? String == NotificationKind.meal.rawValue)
        let trigger = calendarTrigger(request)
        #expect(trigger?.repeats == true)
        #expect(trigger?.dateComponents.weekday == Calendar.current.component(.weekday, from: sundayEvening))
        #expect(trigger?.dateComponents.hour == 18)
        #expect(trigger?.dateComponents.day == nil)
    }

    @Test func oneOffMealReminderFiresOnItsDate() {
        let id = manager.scheduleMealReminder(mealName: "Lunch", recipeName: "Soup", date: sundayEvening)

        #expect(fake.added.count == 1)

        let request = fake.added.first
        #expect(request?.identifier == id)
        let trigger = calendarTrigger(request)
        #expect(trigger?.repeats == false)
        #expect(trigger?.dateComponents.day == 23)
        #expect(trigger?.dateComponents.weekday == nil)
    }

    @Test func timerFiresAfterItsIntervalTaggedAsATimer() {
        let id = manager.scheduleTimerNotification(title: "Rice", body: "Done", timeInterval: 600)

        #expect(fake.added.count == 1)

        let request = fake.added.first
        #expect(request?.identifier == id)
        #expect(request?.content.userInfo["type"] as? String == NotificationKind.timer.rawValue)
        let trigger = request?.trigger as? UNTimeIntervalNotificationTrigger
        #expect(trigger?.timeInterval == 600)
        #expect(trigger?.repeats == false)
    }

    @Test(arguments: [true, false])
    func permissionAnswerReachesTheCaller(grants: Bool) async {
        let fake = FakeNotificationCenter(grants: grants)
        let answer = await NotificationManager(center: fake.client).requestPermission()
        #expect(answer == grants)
        #expect(fake.asks == 1)
    }

    /// Nothing schedules a daily cooking reminder (helpers deleted in c8daa10), so its tap route is gone too.
    @Test func retiredDailyReminderIsNotAKind() {
        #expect(NotificationKind(rawValue: "daily-reminder") == nil)
    }

    /// Exempt from the no-shared-state rule (RecipeFinderTests/CLAUDE.md): it reads which object the real center
    /// routes taps to. Building `.shared` sets that delegate and reads the permission status; it schedules nothing,
    /// removes nothing and never prompts, so no other test can see it.
    @Test func sharedInstanceRoutesTaps() {
        // Built before the delegate is read: `#expect` reads its left side first, so this failed when no test had built it yet.
        let shared = NotificationManager.shared
        #expect(UNUserNotificationCenter.current().delegate === shared)
    }
}

/// "Notifications are off" where a reminder is set (owner #34): shown on a definite no only, worded per reminder,
/// fed by iOS's answer read without prompting. The note's layout is exempt (pure UI).
@MainActor
@Suite struct NotificationsOffNoteTests {

    @Test func showsWhenIOSSaysNo() {
        #expect(NotificationsOffNote.isShown(.denied))
    }

    @Test(arguments: [UNAuthorizationStatus.notDetermined, .authorized, .provisional, .ephemeral])
    func staysAwayWhenAReminderCanStillArrive(status: UNAuthorizationStatus) {
        #expect(!NotificationsOffNote.isShown(status))
    }

    @Test func titleIsTheOwnersWords() {
        #expect(NotificationsOffNote.title == "Notifications are off")
    }

    @Test(arguments: [NotificationsOffNote.Reminder.meal, .useBy, .timer])
    func eachReminderPointsAtSettings(reminder: NotificationsOffNote.Reminder) {
        #expect(reminder.message.contains("Settings"))
    }

    @Test func eachReminderHasItsOwnLine() {
        let lines = Set([NotificationsOffNote.Reminder.meal, .useBy, .timer].map(\.message))
        #expect(lines.count == 3)
    }

    @Test(arguments: [UNAuthorizationStatus.denied, .authorized, .notDetermined])
    func managerReportsIOSAnswerWithoutAsking(status: UNAuthorizationStatus) async {
        let fake = FakeNotificationCenter(status: status)
        let manager = NotificationManager(center: fake.client)

        #expect(await manager.authorizationStatus() == status)
        #expect(fake.asks == 0)
    }
}
