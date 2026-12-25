import Foundation
import UserNotifications

private let logger = AppLogger.logger(category: "Notification")

/// The userInfo "type" a notification is tagged with; the tap handler routes on it.
enum NotificationKind: String {
    case timer
    case meal
    case expiry
    case streak
    case groceriesReminder = "groceries-reminder"
    case planNudge = "plan-nudge"
}

/// A request iOS still holds: what it takes to tell whether a reminder is there and still says the right thing.
struct PendingNotification: Equatable, Sendable {
    let identifier: String
    let body: String
    /// Year, month, day and hour alone: iOS may hand back a trigger's components with more filled in.
    let firesAt: DateComponents?

    init(_ request: UNNotificationRequest) {
        identifier = request.identifier
        body = request.content.body
        firesAt = (request.trigger as? UNCalendarNotificationTrigger).map { trigger in
            let parts = trigger.dateComponents
            return DateComponents(year: parts.year, month: parts.month, day: parts.day, hour: parts.hour)
        }
    }
}

/// The calls `NotificationManager` makes on the notification center, so tests can read each request it builds
/// (content, trigger, identifier) without scheduling real notifications or prompting for permission.
struct NotificationCenterClient: Sendable {
    let add: @Sendable (UNNotificationRequest, @escaping @Sendable ((any Error)?) -> Void) -> Void
    let removePending: @Sendable ([String]) -> Void
    /// Every request iOS still holds for this app, whatever set it.
    let pending: @Sendable (@escaping @Sendable ([PendingNotification]) -> Void) -> Void
    let requestAuthorization: @Sendable (@escaping @Sendable (Bool, (any Error)?) -> Void) -> Void
    /// iOS's current answer for this app, read without prompting.
    let authorizationStatus: @Sendable (@escaping @Sendable (UNAuthorizationStatus) -> Void) -> Void

    static let system = NotificationCenterClient(
        add: { request, done in
            UNUserNotificationCenter.current().add(request) { error in done(error) }
        },
        removePending: { identifiers in
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        },
        pending: { done in
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                done(requests.map { PendingNotification($0) })
            }
        },
        requestAuthorization: { done in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
                done(granted, error)
            }
        },
        authorizationStatus: { done in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                done(settings.authorizationStatus)
            }
        }
    )
}

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate, Sendable {
    /// The app's one instance is the center's delegate (tap routing); test instances never are.
    static let shared: NotificationManager = {
        let manager = NotificationManager(center: .system)
        UNUserNotificationCenter.current().delegate = manager
        manager.checkAuthorizationStatus()
        return manager
    }()

    private let center: NotificationCenterClient

    init(center: NotificationCenterClient) {
        self.center = center
        super.init()
    }
    
    func requestPermission(completion: @escaping @Sendable (Bool) -> Void) {
        center.requestAuthorization { granted, error in
            Task { @MainActor in
                if let error = error {
                    logger.error("❌ Notification permission error: \(error.localizedDescription)")
                } else if granted {
                    logger.debug("✅ Notification permission granted")
                } else {
                    logger.debug("⚠️ Notification permission denied")
                }
                completion(granted)
            }
        }
    }
    
    /// The async form, for callers that act on the answer (a switch that must not stay on when iOS says no).
    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            requestPermission { continuation.resume(returning: $0) }
        }
    }

    /// Every request iOS still holds for this app.
    func pendingNotifications() async -> [PendingNotification] {
        await withCheckedContinuation { continuation in
            center.pending { continuation.resume(returning: $0) }
        }
    }

    /// iOS's current answer, read without prompting, so a screen setting a reminder can say when it won't arrive.
    func authorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            center.authorizationStatus { continuation.resume(returning: $0) }
        }
    }

    /// Asks for permission in context (the system only prompts the first time; afterwards it returns the saved
    /// choice), then schedules. Replaces the old ask-on-every-launch prompt.
    private func addAskingPermissionFirst(_ request: UNNotificationRequest, failureLabel: String) {
        requestPermission { _ in }
        // Scheduled regardless of the answer: iOS delivers it only if notifications are allowed when it fires.
        add(request, failureLabel: failureLabel)
    }

    /// The single path every request is added through, so no failure goes unlogged.
    private func add(_ request: UNNotificationRequest, failureLabel: String, successMessage: String? = nil) {
        center.add(request) { error in
            if let error = error {
                logger.error("❌ Failed to schedule \(failureLabel): \(error.localizedDescription)")
            } else if let successMessage {
                logger.debug("✅ \(successMessage)")
            }
        }
    }

    private func schedule(
        id: String,
        content: UNNotificationContent,
        trigger: UNNotificationTrigger?,
        failureLabel: String,
        successMessage: String? = nil
    ) {
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        add(request, failureLabel: failureLabel, successMessage: successMessage)
    }

    /// Exact-minute components for a one-shot calendar trigger.
    private static func oneShotComponents(for date: Date) -> DateComponents {
        Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    private static let expiryPrefix = "expiry-"

    /// iOS keeps at most this many pending requests per app, meals and timers included.
    static let pendingLimit = 64

    static func expiryIdentifier(for itemId: UUID) -> String {
        expiryPrefix + itemId.uuidString
    }

    func checkAuthorizationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { @Sendable settings in
            let authStatus = settings.authorizationStatus
            let alertSetting = settings.alertSetting
            let soundSetting = settings.soundSetting
            let badgeSetting = settings.badgeSetting
            
            Task { @MainActor in
                logger.debug("📱 Notification Status: \(authStatus.rawValue)")
                logger.debug("   - Alert: \(alertSetting.rawValue)")
                logger.debug("   - Sound: \(soundSetting.rawValue)")
                logger.debug("   - Badge: \(badgeSetting.rawValue)")
            }
        }
    }
    
    @discardableResult
    func scheduleTimerNotification(
        title: String,
        body: String,
        timeInterval: TimeInterval,
        identifier: String? = nil
    ) -> String {
        let notificationId = identifier ?? "timer-\(UUID().uuidString)"
        
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.badge = 1
        
        content.userInfo = ["type": NotificationKind.timer.rawValue, "identifier": notificationId]
        
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: timeInterval,
            repeats: false
        )
        schedule(
            id: notificationId,
            content: content,
            trigger: trigger,
            failureLabel: "notification",
            successMessage: "Notification scheduled: \(title) in \(timeInterval)s"
        )
        
        return notificationId
    }
    
    @discardableResult
    func scheduleMealReminder(
        mealName: String,
        recipeName: String,
        date: Date,
        identifier: String? = nil,
        repeatsWeekly: Bool = false
    ) -> String {
        let notificationId = identifier ?? "meal-\(UUID().uuidString)"
        
        let content = UNMutableNotificationContent()
        content.title = "🍽️ Meal Reminder"
        content.body = "Time for \(mealName): \(recipeName)"
        content.sound = .default
        content.badge = 1
        content.userInfo = ["type": NotificationKind.meal.rawValue, "identifier": notificationId]
        
        // Weekly repeat matches on weekday+time only; a one-off fires at the exact date.
        let dateComponents = repeatsWeekly
            ? Calendar.current.dateComponents([.weekday, .hour, .minute], from: date)
            : Self.oneShotComponents(for: date)
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: repeatsWeekly
        )
        schedule(
            id: notificationId,
            content: content,
            trigger: trigger,
            failureLabel: "meal reminder",
            successMessage: "Meal reminder scheduled for \(date)"
        )
        
        return notificationId
    }
    
    /// One-shot weekly cooking-streak lapse nudge (fires once at `date`); delivered only if the user has granted notifications.
    func scheduleStreakReminder(weeks: Int, at date: Date, identifier: String) {
        let content = UNMutableNotificationContent()
        content.title = "🔥 Keep your streak!"
        content.body = weeks <= 1
            ? "Cook something this week to keep your streak going."
            : "Your \(weeks)-week cooking streak ends soon — cook this week to keep it."
        content.sound = .default
        content.userInfo = ["type": NotificationKind.streak.rawValue, "identifier": identifier]

        let trigger = UNCalendarNotificationTrigger(dateMatching: Self.oneShotComponents(for: date), repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        addAskingPermissionFirst(request, failureLabel: "streak reminder")
    }

    /// The opt-in Sunday planning nudge (`SundayPlanNudge`); a tap opens Plan.
    func schedulePlanNudge(at date: Date, identifier: String) {
        let content = UNMutableNotificationContent()
        content.title = SundayPlanNudge.title
        content.body = SundayPlanNudge.body
        content.sound = .default
        var userInfo: [String: Any] = SundayPlanNudge.userInfo(firingAt: date)
        userInfo["type"] = NotificationKind.planNudge.rawValue
        content.userInfo = userInfo

        let trigger = UNCalendarNotificationTrigger(dateMatching: Self.oneShotComponents(for: date), repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        add(request, failureLabel: "Sunday plan nudge")
    }

    static let groceriesReminderIdentifier = "daily-groceries-reminder"

    /// The Settings "Groceries Reminders" toggle: a repeating daily nudge at the chosen time, or none when off.
    /// Re-adding with the same identifier replaces the previous time.
    func syncGroceriesReminder(isOn: Bool, time: String) {
        guard isOn, let clock = Self.hourAndMinute(from: time) else {
            cancelNotification(identifier: Self.groceriesReminderIdentifier)
            return
        }
        let content = UNMutableNotificationContent()
        content.title = "🛒 Groceries"
        content.body = "Picking up food today? Your list is ready."
        content.sound = .default
        content.userInfo = ["type": NotificationKind.groceriesReminder.rawValue]

        var components = DateComponents()
        components.hour = clock.hour
        components.minute = clock.minute
        let request = UNNotificationRequest(
            identifier: Self.groceriesReminderIdentifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        )
        addAskingPermissionFirst(request, failureLabel: "groceries reminder")
    }

    /// Parses the stored "HH:mm" reminder time; nil for anything out of range.
    static func hourAndMinute(from time: String) -> (hour: Int, minute: Int)? {
        let parts = time.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
        return (hour: hour, minute: minute)
    }

    func cancelNotification(identifier: String) {
        center.removePending([identifier])
        logger.debug("🗑️ Canceled notification: \(identifier)")
    }
    
    // MARK: - Pantry expiry notifications

    @discardableResult
    func scheduleExpiryNotification(for item: KitchenInventoryModel, now: Date = Date()) -> String? {
        guard let request = Self.expiryRequest(for: item, now: now) else { return nil }
        addAskingPermissionFirst(request, failureLabel: "expiry notification")
        return request.identifier
    }

    /// Many at once (a restored backup), asking for permission once for all of them, and not at all when none is due.
    /// Added after the answer, whatever it is: a restore is often a new phone's first ask, and iOS may refuse requests
    /// while the prompt is open.
    func scheduleExpiryNotifications(for items: [KitchenInventoryModel], now: Date = Date()) {
        let due = items.filter { Self.expiryReminderDate(for: $0.expiryDate, now: now) != nil }
        guard !due.isEmpty else { return }
        center.requestAuthorization { [self] _, error in
            if let error { logger.error("❌ Notification permission error: \(error.localizedDescription)") }
            for item in due {
                guard let request = Self.expiryRequest(for: item, now: now) else { continue }
                add(request, failureLabel: "expiry notification")
            }
        }
    }

    /// The reminder for a date that came from another device: set again, or taken away when none is due. Never asks for
    /// permission, because nothing was tapped here. A new date replaces the pending request by its identifier rather
    /// than after a cancel: iOS doesn't promise the two run in order.
    func syncExpiryNotification(for item: KitchenInventoryModel, now: Date = Date()) {
        guard let request = Self.expiryRequest(for: item, now: now) else {
            cancelExpiryNotification(for: item.id)
            return
        }
        add(request, failureLabel: "expiry notification")
    }

    /// Makes the use-by reminders iOS holds (`pending`) the ones these foods are due: adds the missing, replaces those
    /// with an old date or name, and takes away the rest. The soonest go first into the room other reminders leave.
    /// Never asks for permission, because nothing was tapped. `leftAlone` are foods whose reminder, if any, stays as is.
    func matchExpiryNotifications(
        to items: [KitchenInventoryModel], leftAlone: Set<UUID>, pending: [PendingNotification], now: Date = Date()
    ) {
        let leftAloneIDs = Set(leftAlone.map(Self.expiryIdentifier))
        let matched = pending.map(\.identifier).filter { $0.hasPrefix(Self.expiryPrefix) && !leftAloneIDs.contains($0) }
        let others = pending.count - matched.count
        let due = items
            .compactMap { item in Self.expiryReminderDate(for: item.expiryDate, now: now).map { (item: item, evening: $0) } }
            .sorted { $0.evening < $1.evening }
            .prefix(max(0, Self.pendingLimit - others))
            .compactMap { Self.expiryRequest(for: $0.item, now: now) }

        let dueIDs = Set(due.map(\.identifier))
        let stale = matched.filter { !dueIDs.contains($0) }
        if !stale.isEmpty { center.removePending(stale) }

        for request in due where !pending.contains(PendingNotification(request)) {
            add(request, failureLabel: "expiry notification")
        }
    }

    private static func expiryRequest(for item: KitchenInventoryModel, now: Date) -> UNNotificationRequest? {
        guard let notifyDate = expiryReminderDate(for: item.expiryDate, now: now) else { return nil }

        let content = UNMutableNotificationContent()
        content.title = "Expiring Tomorrow"
        content.body = "\(item.name) expires tomorrow — use it up tonight."
        content.sound = .default
        content.userInfo = ["type": NotificationKind.expiry.rawValue, "itemId": item.id.uuidString]

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour], from: notifyDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: expiryIdentifier(for: item.id), content: content, trigger: trigger)
    }

    /// 18:00 the evening before expiry, so the cook can plan dinner — nil when there is no date or that evening has
    /// already passed (an item added after 18:00 the day before would otherwise get a past trigger and no alert).
    static func expiryReminderDate(for expiryDate: Date?, now: Date, calendar: Calendar = .current) -> Date? {
        guard let expiryDate,
              let dayBefore = calendar.date(byAdding: .day, value: -1, to: expiryDate),
              let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: dayBefore),
              evening > now else { return nil }
        return evening
    }

    func cancelExpiryNotification(for itemId: UUID) {
        center.removePending([Self.expiryIdentifier(for: itemId)])
    }
}

extension NotificationManager {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
        
        logger.debug("📬 Received notification while app is foreground: \(notification.request.content.title)")
    }
    
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let rawType = userInfo["type"] as? String ?? "unknown"
        
        logger.debug("👆 User tapped notification of type: \(rawType)")
        
        switch NotificationKind(rawValue: rawType) {
        case .timer:
            // Opening the app is enough: a finished timer shows as a Done pill where it was started (kept across launches).
            break
            
        case .meal, .planNudge:
            NotificationCenter.default.post(
                name: .openMealPlan,
                object: nil,
                userInfo: userInfo
            )
            
        case .expiry, .groceriesReminder:
            NotificationCenter.default.post(
                name: .openGroceries,
                object: nil,
                userInfo: userInfo
            )

        case .streak, nil:
            break
        }
        
        completionHandler()
    }
}

extension UNAuthorizationStatus {
    var description: String {
        switch self {
        case .notDetermined: return "Not Determined"
        case .denied: return "Denied"
        case .authorized: return "Authorized"
        case .provisional: return "Provisional"
        case .ephemeral: return "Ephemeral"
        @unknown default: return "Unknown"
        }
    }
}
