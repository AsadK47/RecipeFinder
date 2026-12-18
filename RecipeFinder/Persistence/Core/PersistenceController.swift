import CoreData
import Foundation
import UIKit

let persistenceLogger = AppLogger.logger(category: "PersistenceController")

/// Core Data stack owner; store lifecycle here, reads/writes/maintenance in focused extensions.
@MainActor
final class PersistenceController {
    static let shared = PersistenceController(
        backupDirectory: StoreBackup.defaultDirectory(),
        syncOn: SyncPreference.isOn(in: .shared),
        isProtectedDataAvailable: { UIApplication.shared.isProtectedDataAvailable },
        syncOnWhenOpenedLate: { SyncPreference.applyAtLaunch(in: .shared) }
    )

    let container: NSPersistentContainer
    private(set) var loadError: Error?
    private(set) var isStoreLoaded = false
    /// Where `takeOutsideChanges()` last stopped reading the store's history (`PersistenceController+RemoteChanges`).
    var lastHistoryToken: NSPersistentHistoryToken?
    /// The latest `takeOutsideChanges()` read; each waits for the one before so the checkpoint only moves forward.
    var outsideChangeCheck: Task<Bool, Never>?
    /// The latest `mergeSyncedRecipeCopies` pass; each waits for the one before so two never delete the same copies.
    var copyMerge: Task<Bool, Never>?

    /// False while the device is locked (before first unlock the store's file can't be read): a failed open then
    /// waits for the unlock instead of moving a healthy store aside.
    private let isProtectedDataAvailable: @MainActor () -> Bool
    private let notificationCenter: NotificationCenter
    private let backupDirectory: URL?
    /// Read again when the store opens after unlock: before first unlock the settings file is locked too, so the
    /// launch read saw sync off. Nil keeps the launch setting (tests).
    private let syncOnWhenOpenedLate: (@MainActor () -> Bool)?
    private var unlockObservers: [any NSObjectProtocol] = []
    /// Run once the store opens after unlock: whoever read it at launch saw nothing and gave up.
    private var lateOpenActions: [@MainActor () -> Void] = []
    /// The sync switch the store was last configured with; `retryWithoutSync` drops the mirror for this open only,
    /// so a fresh store after recovery attaches it again.
    private var syncRequested = false
    /// Opens the container's stores; tests stand in for CloudKit, which an unsigned test host can't reach.
    private let loadStores: StoreLoader
    typealias StoreLoader = @MainActor (
        NSPersistentContainer, @escaping (NSPersistentStoreDescription, (any Error)?) -> Void
    ) -> Void

    /// The open store file's identifier; a fresh file (recovery, reinstall) gets a new one.
    var storeFileID: String? {
        isStoreLoaded ? container.persistentStoreCoordinator.persistentStores.first?.identifier : nil
    }

    /// True when the open store is mirrored to iCloud (sync was on at launch and the store opened with it).
    var isSyncing: Bool {
        isStoreLoaded && container.persistentStoreDescriptions.first?.cloudKitContainerOptions != nil
    }

    enum Entity {
        static let recipe = "Recipe"
    }

    enum RecipeKey {
        static let id = "id"
        static let name = "name"
        static let category = "category"
        static let difficulty = "difficulty"
        static let prepTime = "prepTime"
        static let cookingTime = "cookingTime"
        static let baseServings = "baseServings"
        static let currentServings = "currentServings"
        static let ingredients = "ingredients"
        static let prePrepInstructions = "prePrepInstructions"
        static let instructions = "instructions"
        static let notes = "notes"
        static let imageName = "imageName"
        static let isFavorite = "isFavorite"
        static let isSampleRecipe = "isSampleRecipe"
        static let dietaryInfo = "dietaryInfo"
        static let tags = "tags"
        static let cookCount = "cookCount"
        static let lastCookedAt = "lastCookedAt"
        static let rating = "rating"
        static let cuisine = "cuisine"
        static let sourceText = "sourceText"
        static let photoNames = "photoNames"
    }

    /// `inMemory`: back store with `/dev/null` for tests (still SQLite so batch ops work).
    /// `backupDirectory`: where the store is copied before a model upgrade (`StoreBackup`); nil = no copy (tests),
    /// so only `.shared` writes to the real Application Support.
    /// `syncOn`: mirror the store to the cook's iCloud (`CloudSyncStore`); read once at launch. Never in tests.
    /// `isProtectedDataAvailable` / `notificationCenter`: whether the device is unlocked, and where its
    /// `protectedDataDidBecomeAvailable` arrives — injected so tests can lock and unlock.
    /// `syncOnWhenOpenedLate`: the sync switch, applied again before a late open (`openLateIfUnlocked`).
    /// `loadStores`: opens the stores; tests pass a stand-in for CloudKit.
    init(
        inMemory: Bool = false,
        storeURL: URL? = nil,
        backupDirectory: URL? = nil,
        syncOn: Bool = false,
        isProtectedDataAvailable: @escaping @MainActor () -> Bool = { true },
        notificationCenter: NotificationCenter = .default,
        syncOnWhenOpenedLate: (@MainActor () -> Bool)? = nil,
        loadStores: @escaping StoreLoader = { $0.loadPersistentStores(completionHandler: $1) }
    ) {
        self.loadStores = loadStores
        self.isProtectedDataAvailable = isProtectedDataAvailable
        self.syncOnWhenOpenedLate = inMemory ? nil : syncOnWhenOpenedLate
        self.notificationCenter = notificationCenter
        self.backupDirectory = inMemory ? nil : backupDirectory
        container = NSPersistentCloudKitContainer(name: "RecipeModel")
        if inMemory {
            container.persistentStoreDescriptions.first?.url = URL(fileURLWithPath: "/dev/null")
        } else if let storeURL {
            container.persistentStoreDescriptions.first?.url = storeURL
        }
        configureStore(syncOn: syncOn && !inMemory)
        if let backupDirectory = self.backupDirectory { backUpBeforeMigration(into: backupDirectory) }
        loadStore()
    }

    /// Copies the store aside when opening it is about to upgrade it. A failed copy is logged and the upgrade goes
    /// ahead: refusing to open would lock the cook out of every recipe, and recovery still preserves a store it
    /// can't open.
    private func backUpBeforeMigration(into directory: URL) {
        guard let storeURL = container.persistentStoreDescriptions.first?.url, storeURL.isFileURL,
              StoreBackup.needsMigration(storeURL: storeURL, model: container.managedObjectModel)
        else { return }
        do {
            if let folder = try StoreBackup.backUp(storeURL: storeURL, into: directory) {
                persistenceLogger.debug("💾 Store copied to \(folder.lastPathComponent) before upgrade")
            }
        } catch {
            persistenceLogger.error("❌ Store backup before upgrade failed: \(error.localizedDescription)")
        }
    }

    private func configureStore(syncOn: Bool) {
        syncRequested = syncOn
        guard let description = container.persistentStoreDescriptions.first else { return }
        CloudSyncStore.configure(description, syncOn: syncOn)

        // Lightweight migration; baseline is model v6+ (all-Binary `ingredients`). Pre-v6 Transformable can't migrate (see CoreDataMigrationTests) — app unreleased, and recovery preserves any store it can't open.
        description.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
        description.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)

        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergePolicy.mergeByPropertyObjectTrump
    }

    private func loadStore() {
        // Store loads synchronously, so set isStoreLoaded here (not a deferred Task): deferring left the flag false for one runloop turn, so launch-time fetchRecipes() returned [] and the list stayed empty for the session.
        loadStores(container) { [weak self] storeDescription, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                let storeURL = storeDescription.url?.absoluteString ?? "unknown location"

                if let error = error as NSError? {
                    persistenceLogger.error("❌ Failed to load persistent store: \(error.localizedDescription)")
                    persistenceLogger.error("❌ Error details: \(error.userInfo)")

                    self.loadError = error
                    self.isStoreLoaded = false
                    switch StoreOpenFallback.after(
                        deviceLocked: !self.isProtectedDataAvailable(),
                        syncAttached: self.syncWasAttached(to: storeDescription)
                    ) {
                    case .waitForUnlock: self.openAfterUnlock()
                    case .openWithoutSync: self.retryWithoutSync()
                    case .moveAsideAndStartFresh: self.attemptStoreRecovery()
                    }
                } else {
                    persistenceLogger.debug("✅ Core Data store loaded successfully at: \(storeURL)")
                    self.isStoreLoaded = true
                    self.loadError = nil
                }
            }
        }
    }

    /// True when both the failed open and the store's description had the iCloud mirror attached.
    private func syncWasAttached(to failed: NSPersistentStoreDescription) -> Bool {
        container.persistentStoreDescriptions.first?.cloudKitContainerOptions != nil
            && failed.cloudKitContainerOptions != nil
    }

    /// A store that won't open with the iCloud mirror attached (no iCloud account set-up issue, CloudKit refusing
    /// the model) is opened on this device alone instead of being moved aside: the store itself is fine, and
    /// recovery would hide every recipe.
    private func retryWithoutSync() {
        persistenceLogger.error("⚠️ Store wouldn't open with iCloud sync; opening it on this device only")
        container.persistentStoreDescriptions.first?.cloudKitContainerOptions = nil
        loadStore()
    }

    /// The device is locked, so the store's file is unreadable, not broken (a background launch before first
    /// unlock). Moving it aside would hide every recipe; open it again once the cook unlocks instead — on the unlock
    /// notification, or when the app next becomes active unlocked (the notification can come before the observer is
    /// added, and then never again until the next lock; owner #37).
    private func openAfterUnlock() {
        guard unlockObservers.isEmpty else { return }
        persistenceLogger.error("⚠️ Store unreadable while the device is locked; opening it after unlock")
        let names = [UIApplication.protectedDataDidBecomeAvailableNotification, UIApplication.didBecomeActiveNotification]
        unlockObservers = names.map { name in
            notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.openLateIfUnlocked() }
            }
        }
    }

    private func openLateIfUnlocked() {
        guard !unlockObservers.isEmpty, isProtectedDataAvailable() else { return }
        for observer in unlockObservers { notificationCenter.removeObserver(observer) }
        unlockObservers = []
        guard !isStoreLoaded else { return }
        // Nothing has read or written the store yet, so applying the switch now is the same as at launch.
        if let syncOnWhenOpenedLate { configureStore(syncOn: syncOnWhenOpenedLate()) }
        if let backupDirectory { backUpBeforeMigration(into: backupDirectory) }
        // Loads synchronously (recovery included), so the flag is final here.
        loadStore()
        guard isStoreLoaded else { return }
        for action in lateOpenActions { action() }
    }

    /// `action` runs each time the store opens late (after unlock), so readers that found it closed at launch
    /// read it again instead of showing an empty library until relaunch.
    func whenStoreOpensLate(_ action: @escaping @MainActor () -> Void) {
        lateOpenActions.append(action)
    }

    private func attemptStoreRecovery() {
        persistenceLogger.debug("🔄 Attempting to recover from Core Data store failure...")

        guard let storeURL = container.persistentStoreDescriptions.first?.url else {
            persistenceLogger.error("❌ Cannot recover: store URL not found")
            return
        }

        // Never destroy data: move the unreadable store (+ -wal/-shm sidecars, + its large photos) aside rather than delete, so a failed migration is recoverable. Only replace once originals are preserved.
        let backupSuffix = ".corrupt-\(Int(Date().timeIntervalSince1970))"
        var preservedMainStore = false
        for sidecar in ["", "-wal", "-shm"] {
            let source = URL(fileURLWithPath: storeURL.path + sidecar)
            guard FileManager.default.fileExists(atPath: source.path) else { continue }
            let destination = URL(fileURLWithPath: storeURL.path + backupSuffix + sidecar)
            do {
                try FileManager.default.moveItem(at: source, to: destination)
                if sidecar.isEmpty { preservedMainStore = true }
            } catch {
                persistenceLogger.error("❌ Failed to preserve store file \(source.lastPathComponent): \(error.localizedDescription)")
            }
        }

        // Couldn't move the main store aside: don't recreate over it — leave data intact for a later attempt.
        guard preservedMainStore else {
            persistenceLogger.error("❌ Could not preserve the unreadable store; leaving it in place to avoid data loss")
            self.isStoreLoaded = false
            return
        }

        StoreBackup.setAsideSupportFolder(of: storeURL, suffix: backupSuffix)
        persistenceLogger.error("⚠️ Unreadable store preserved as \(storeURL.lastPathComponent)\(backupSuffix); starting a fresh store")
        openFreshStore(withSync: syncRequested)
    }

    /// With sync on, the fresh store opens with the iCloud mirror again (the failed opens dropped it), so it pulls
    /// the cook's recipes back now instead of staying empty until relaunch; if the mirror won't attach, the fresh
    /// store opens on this device only.
    private func openFreshStore(withSync: Bool) {
        if let description = container.persistentStoreDescriptions.first {
            CloudSyncStore.configure(description, syncOn: withSync)
        }
        loadStores(container) { [weak self] _, error in
            MainActor.assumeIsolated {
                guard let self else { return }

                if let error {
                    if withSync {
                        persistenceLogger.error("⚠️ Fresh store wouldn't open with iCloud sync; opening it on this device only")
                        self.openFreshStore(withSync: false)
                        return
                    }
                    persistenceLogger.error("❌ Recovery failed: \(error.localizedDescription)")
                    self.loadError = error
                    self.isStoreLoaded = false
                } else {
                    persistenceLogger.debug("✅ Store recovered successfully")
                    self.isStoreLoaded = true
                    self.loadError = nil
                }
            }
        }
    }

    @discardableResult
    func ensureStoreIsReady() -> Bool {
        guard isStoreLoaded else {
            persistenceLogger.debug("⚠️ Store not loaded. Cannot perform operation.")
            return false
        }
        return true
    }
}

/// What a failed store open does next (Kaizen (d) recovery matrix). Order matters: a locked device also fails the
/// iCloud open, and retrying without sync then would turn sync off for the session; a store that fails only with
/// the mirror attached is fine on its own; only a store that fails unlocked and unsynced is moved aside
/// (`.corrupt-<time>`, never deleted) for a fresh one.
enum StoreOpenFallback: Equatable {
    case waitForUnlock
    case openWithoutSync
    case moveAsideAndStartFresh

    static func after(deviceLocked: Bool, syncAttached: Bool) -> StoreOpenFallback {
        if deviceLocked { return .waitForUnlock }
        if syncAttached { return .openWithoutSync }
        return .moveAsideAndStartFresh
    }
}
