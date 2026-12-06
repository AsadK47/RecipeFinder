import SwiftUI

/// Behavioural seam so views depend on this protocol, not the `CookingStreakManager` singleton, and tests can inject a fake.
@MainActor
protocol CookingStreakTracking: AnyObject, Observable {
    var streak: CookingStreak { get }
    /// Every recorded cook, in no promised order — Me's cooking story sorts them for its milestones.
    var recordedCookDates: [Date] { get }
    /// Records a cook; returns `true` if it extended the weekly streak (a new week was counted), so the UI can celebrate.
    @discardableResult func recordCook(on date: Date) -> Bool
    func reload()
}

extension CookingStreakTracking {
    /// Record a cook at the current moment. (A protocol requirement can't carry a default arg.)
    @discardableResult func recordCookToday() -> Bool { recordCook(on: Date()) }
}

private struct CookingStreakTrackingKey: EnvironmentKey {
    static var defaultValue: any CookingStreakTracking {
        MainActor.assumeIsolated { CookingStreakManager.shared }
    }
}

extension EnvironmentValues {
    /// Injected cooking-streak tracker; defaults to the shared singleton, override with `.environment(\.cookingStreak, fake)`.
    var cookingStreak: any CookingStreakTracking {
        get { self[CookingStreakTrackingKey.self] }
        set { self[CookingStreakTrackingKey.self] = newValue }
    }
}

private let streakLogger = AppLogger.logger(category: "CookingStreakManager")

/// Owns the cook-date log and derives the weekly cooking streak. Recording is called from the
/// single cook choke point (`RecipeDetailView.recordCook`, which cooking-mode's finish also routes through).
@MainActor
@Observable
final class CookingStreakManager: CookingStreakTracking {
    static let shared = CookingStreakManager()

    private(set) var streak: CookingStreak = .empty

    @ObservationIgnored private let storage: LocalStore
    @ObservationIgnored private let reminders: any StreakReminderScheduling
    @ObservationIgnored private let saveKey = "cookDatesLog"
    @ObservationIgnored private let wipePendingKey = "cookDatesWipePending"
    @ObservationIgnored private let reminderId = "cooking-streak-lapse"
    /// Observed: Me's cooking story reads it, and a merged cook can leave `streak` unchanged.
    private var cookDates: [Date] = []
    @ObservationIgnored private let cookDateStore: any CookDateStoring
    /// False when the store can't be used this launch (move, read, write or a Reset wipe failed): read/write the blob
    /// instead and unmark it, so the next launch moves whatever the store is missing.
    @ObservationIgnored private var usesEntities = false
    /// The store file of this device's last load with iCloud sync on (`StoreFileIdentifying`).
    @ObservationIgnored private let loadedStoreFileKey = "syncedStoreFile.cookDatesLog"
    /// Set once a load with sync on succeeds. After that an empty store was emptied on another device (a Reset), so
    /// a reload follows it instead of moving the kept copy back in.
    @ObservationIgnored private var hasLoadedSharedStore = false

    private init() {
        self.storage = .shared
        self.cookDateStore = CoreDataCookDateStore(persistence: .shared)
        self.reminders = NotificationManager.shared
        load()
    }

    init(
        storage: LocalStore,
        cookDateStore: any CookDateStoring,
        reminders: any StreakReminderScheduling = NotificationManager.shared
    ) {
        self.storage = storage
        self.cookDateStore = cookDateStore
        self.reminders = reminders
        load()
    }

    @discardableResult
    func recordCook(on date: Date = Date()) -> Bool {
        let weeksBefore = streak.currentWeeks
        cookDates.append(date)
        persist(added: [date])
        recompute()
        return streak.currentWeeks > weeksBefore
    }

    func reload() {
        load()
    }

    /// Every recorded cook date, for backups.
    var recordedCookDates: [Date] { cookDates }

    /// Restores cook dates from a backup: unions with what's here (same instant counted once), never removes.
    func merge(cookDates incoming: [Date]) {
        let known = Set(cookDates)
        let added = Array(Set(incoming).subtracting(known)).sorted()
        guard !added.isEmpty else { return }
        cookDates = (cookDates + added).sorted()
        persist(added: added)
        recompute()
    }

    /// Erase & Reset: removes every stored cook. The wipe is recorded first, so if the store can't delete now the next
    /// launch finishes it — an erased history never comes back.
    func removeAllCookDates() {
        storage.removeObject(forKey: saveKey)
        storage.set(true, forKey: wipePendingKey)
        load()
    }

    private func load() {
        guard finishPendingWipe() else {
            usesEntities = false
            cookDates = storage.decodable([Date].self, forKey: saveKey) ?? []
            recompute()
            return
        }
        usesEntities = migrateBlob() != .failed
        if usesEntities {
            do {
                cookDates = try cookDateStore.fetchCookDates()
                let syncing = SyncPreference.isOn(in: storage)
                // An empty store emptied elsewhere (a Reset on another device) is followed: the kept copy is
                // emptied below rather than moved back in, which would bring the cooks back to every device.
                if cookDates.isEmpty, !(syncing && emptiedElsewhere()),
                   storage.decodable([Date].self, forKey: saveKey)?.isEmpty == false {
                    // The store came back empty (e.g. recovery replaced an unreadable one) but the kept copy has
                    // cooks: move them in again rather than show an empty streak.
                    streakLogger.error("⚠️ Cook-date store is empty but the old copy isn't; moving it again")
                    storage.removeObject(forKey: LegacyBlobMigration.flagKey(for: saveKey))
                    usesEntities = migrateBlob() != .failed
                    cookDates = try cookDateStore.fetchCookDates()
                }
                if syncing, usesEntities {
                    markSharedStoreLoaded()
                    // The store holds other devices' cooks and deletes: the kept copy follows it, so a later recovery
                    // or unreadable store can't bring back cooks a Reset elsewhere erased.
                    if storage.decodable([Date].self, forKey: saveKey) != cookDates {
                        storage.setEncodable(cookDates, forKey: saveKey)
                    }
                }
            } catch {
                streakLogger.error("❌ Failed to read cook dates, using the old copy: \(error.localizedDescription)")
                usesEntities = false
            }
        }
        if !usesEntities {
            cookDates = storage.decodable([Date].self, forKey: saveKey) ?? []
        }
        recompute()
    }

    /// An empty store is recovery (a fresh file) unless it's the very file this device last loaded with sync on.
    private func emptiedElsewhere() -> Bool {
        guard !hasLoadedSharedStore else { return true }
        guard let file = cookDateStore.storeFileID else { return false }
        return file == storage.string(forKey: loadedStoreFileKey)
    }

    private func markSharedStoreLoaded() {
        hasLoadedSharedStore = true
        if let file = cookDateStore.storeFileID { storage.set(file, forKey: loadedStoreFileKey) }
    }

    private func migrateBlob() -> BlobMigrationResult {
        LegacyBlobMigration.run(
            blobKey: saveKey, as: Date.self, storage: storage,
            fetch: { try cookDateStore.fetchCookDates() },
            insert: { try cookDateStore.addCookDates($0) }
        )
    }

    /// True when no Reset wipe is outstanding.
    private func finishPendingWipe() -> Bool {
        guard storage.bool(forKey: wipePendingKey) else { return true }
        do {
            try cookDateStore.deleteAllCookDates()
            storage.removeObject(forKey: wipePendingKey)
            return true
        } catch {
            streakLogger.error("❌ Failed to delete cook dates, will retry next launch: \(error.localizedDescription)")
            return false
        }
    }

    /// Writes the store and, for this release, keeps the old copy current too, so losing the store loses nothing.
    private func persist(added: [Date]) {
        storage.setEncodable(cookDates, forKey: saveKey)
        guard usesEntities else {
            // Unmarking makes the next launch move these cooks into the store (only the ones it lacks).
            storage.removeObject(forKey: LegacyBlobMigration.flagKey(for: saveKey))
            return
        }
        do {
            try cookDateStore.addCookDates(added)
        } catch {
            streakLogger.error("❌ Failed to save cook dates, kept in the old copy: \(error.localizedDescription)")
            usesEntities = false
            storage.removeObject(forKey: LegacyBlobMigration.flagKey(for: saveKey))
        }
    }

    private func recompute() {
        streak = CookingStreak.compute(cookDates: cookDates)
        syncReminder()
    }

    /// Cancels any pending lapse nudge, then schedules a fresh one only when the streak is at risk.
    /// Cooking this week clears the at-risk state, so the reminder is cancelled; a new week re-arms it.
    private func syncReminder() {
        reminders.cancelNotification(identifier: reminderId)
        if let fire = CookingStreak.lapseReminder(for: streak, now: Date()) {
            reminders.scheduleStreakReminder(weeks: streak.currentWeeks, at: fire, identifier: reminderId)
        }
    }
}
