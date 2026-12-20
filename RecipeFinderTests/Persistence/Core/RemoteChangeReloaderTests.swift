import Testing
import CoreData
import Foundation
import os
@testable import RecipeFinder

/// Data safety 2/4 slice 3b: lists re-read the store when another device's edits arrive through iCloud.
@MainActor
@Suite struct RemoteChangeReloaderTests {
    /// Counts reloads per list so a test can see every list was re-read, and how often.
    @MainActor final class Lists {
        var recipes = 0
        var plans = 0
        var checks = 0

        var reloads: [RemoteChangeReloader.Reload] {
            [.init(name: "recipes") { self.recipes += 1 }, .init(name: "plans") { self.plans += 1 }]
        }

        @MainActor final class Reports {
            var names: [String] = []
        }
    }

    /// Holds the outside-change check open until the test answers it.
    @MainActor final class Gate {
        private var continuation: CheckedContinuation<Bool, Never>?
        var isWaiting: Bool { continuation != nil }

        func answer() async -> Bool {
            await withCheckedContinuation { continuation = $0 }
        }

        func open(with answer: Bool) {
            continuation?.resume(returning: answer)
            continuation = nil
        }
    }

    @Test func anotherDevicesEditReloadsEveryList() async {
        let lists = Lists()
        let reloader = RemoteChangeReloader(delay: .zero, hasOutsideChanges: { true }, reloads: lists.reloads)

        reloader.storeChanged()
        await reloader.waitUntilIdle()

        #expect(lists.recipes == 1)
        #expect(lists.plans == 1)
    }

    @Test func thisDevicesOwnSaveReloadsNothing() async {
        let lists = Lists()
        let reloader = RemoteChangeReloader(delay: .zero, hasOutsideChanges: { false }, reloads: lists.reloads)

        reloader.storeChanged()
        await reloader.waitUntilIdle()

        #expect(lists.recipes == 0)
        #expect(lists.plans == 0)
    }

    @Test func aBurstOfStoreChangesReloadsOnce() async {
        let lists = Lists()
        let reloader = RemoteChangeReloader(
            delay: .milliseconds(50),
            hasOutsideChanges: { lists.checks += 1; return true },
            reloads: lists.reloads
        )

        reloader.storeChanged()
        reloader.storeChanged()
        reloader.storeChanged()
        await reloader.waitUntilIdle()

        #expect(lists.checks == 1)
        #expect(lists.recipes == 1)
    }

    @Test func aChangeAfterAReloadGetsItsOwnReload() async {
        let lists = Lists()
        let reloader = RemoteChangeReloader(delay: .zero, hasOutsideChanges: { true }, reloads: lists.reloads)

        reloader.storeChanged()
        await reloader.waitUntilIdle()
        reloader.storeChanged()
        await reloader.waitUntilIdle()

        #expect(lists.recipes == 2)
    }

    /// A test (or anything else) waiting after a pass has started — its check still running — waits for that pass's
    /// reloads too, not just for the pass to have begun.
    @Test func waitingAfterAPassStartedWaitsForItsReloads() async throws {
        let lists = Lists()
        let gate = Gate()
        let reloader = RemoteChangeReloader(
            delay: .zero, hasOutsideChanges: { await gate.answer() }, reloads: lists.reloads
        )

        reloader.storeChanged()
        try await Self.waitFor { gate.isWaiting }
        let waiter = Task { @MainActor in
            await reloader.waitUntilIdle()
            return lists.recipes
        }
        await Task.yield()
        gate.open(with: true)

        #expect(await waiter.value == 1)
    }

    @Test func aChangeDuringAPassGetsAPassAfterIt() async throws {
        let lists = Lists()
        let gate = Gate()
        let reloader = RemoteChangeReloader(
            delay: .zero, hasOutsideChanges: { lists.checks += 1; return await gate.answer() }, reloads: lists.reloads
        )

        reloader.storeChanged()
        try await Self.waitFor { gate.isWaiting }
        reloader.storeChanged()
        gate.open(with: true)
        try await Self.waitFor { gate.isWaiting }
        gate.open(with: true)
        await reloader.waitUntilIdle()

        #expect(lists.checks == 2)
        #expect(lists.recipes == 2)
    }

    /// Issue #16 follow-up: a step that holds the main thread is reported by its list's name, so the next freeze
    /// says which reload it was. Fast steps say nothing.
    @Test func aSlowReloadIsReportedByName() async {
        let reported = Lists.Reports()
        let reloader = RemoteChangeReloader(
            delay: .zero,
            hasOutsideChanges: { true },
            reloads: [
                .init(name: "kitchen") { try? await Task.sleep(for: .milliseconds(250)) },
                .init(name: "badges") {}
            ],
            reportSlowStep: { name, _ in reported.names.append(name) }
        )

        reloader.storeChanged()
        await reloader.waitUntilIdle()

        #expect(reported.names == ["kitchen"])
    }

    @Test func theStoresRemoteChangeNotificationSchedulesAReload() async throws {
        let center = NotificationCenter()
        let persistence = PersistenceController(inMemory: true)
        let coordinator = persistence.container.persistentStoreCoordinator
        let lists = Lists()
        let reloader = RemoteChangeReloader(delay: .zero, hasOutsideChanges: { true }, reloads: lists.reloads)
        reloader.observe(coordinator, in: center)

        center.post(name: .NSPersistentStoreRemoteChange, object: coordinator)
        try await Self.waitFor { lists.recipes == 1 }

        #expect(lists.recipes == 1)
    }

    @Test func anotherStoresNotificationIsIgnored() async throws {
        let center = NotificationCenter()
        let watched = PersistenceController(inMemory: true).container.persistentStoreCoordinator
        let other = PersistenceController(inMemory: true).container.persistentStoreCoordinator
        let lists = Lists()
        let reloader = RemoteChangeReloader(delay: .zero, hasOutsideChanges: { true }, reloads: lists.reloads)
        reloader.observe(watched, in: center)

        center.post(name: .NSPersistentStoreRemoteChange, object: other)
        try await Task.sleep(for: .milliseconds(200))
        await reloader.waitUntilIdle()

        #expect(lists.recipes == 0)
        #expect(!reloader.isReloadPending)
    }

    /// Polls for a condition the notification's main-actor hop makes true a moment after posting (2 s cap).
    private static func waitFor(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<200 where !condition() {
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}

/// Telling another device's edits (CloudKit's importer names its writes) from this app's own (never named).
@MainActor
@Suite struct OutsideChangeHistoryTests {
    private static let importer = "NSCloudKitMirroringDelegate.import"

    private static func addRecipe(named name: String, to persistence: PersistenceController, author: String?) throws {
        let context = persistence.container.viewContext
        context.transactionAuthor = author
        defer { context.transactionAuthor = nil }
        let recipe = NSEntityDescription.insertNewObject(forEntityName: "Recipe", into: context)
        recipe.setValue(name, forKey: "name")
        recipe.setValue(UUID(), forKey: "id")
        try context.save()
    }

    @Test func anICloudImportIsAnOutsideChange() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()

        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)

        #expect(await persistence.takeOutsideChanges())
    }

    @Test func thisAppsOwnSaveIsNotAnOutsideChange() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()

        try Self.addRecipe(named: "Soup from here", to: persistence, author: nil)

        #expect(await !persistence.takeOutsideChanges())
    }

    @Test func anOutsideChangeIsReportedOnce() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()
        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)

        #expect(await persistence.takeOutsideChanges())
        #expect(await !persistence.takeOutsideChanges())
    }

    @Test func importsBeforeTrackingStartedAreNotReported() async throws {
        let persistence = PersistenceController(inMemory: true)
        try Self.addRecipe(named: "Soup already on screen", to: persistence, author: Self.importer)

        persistence.startTrackingOutsideChanges()

        #expect(await !persistence.takeOutsideChanges())
    }

    @Test func anImportAfterThisAppsOwnSaveIsStillSeen() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()
        try Self.addRecipe(named: "Soup from here", to: persistence, author: nil)
        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)

        #expect(await persistence.takeOutsideChanges())
    }

    /// Checks run one after another (the history is read off the main thread now), so two at once report an import
    /// once and the checkpoint never moves back.
    @Test func twoChecksAtOnceReportAnImportOnce() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()
        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)

        async let first = persistence.takeOutsideChanges()
        async let second = persistence.takeOutsideChanges()
        let results = await [first, second]

        #expect(results.filter { $0 }.count == 1)
        #expect(await !persistence.takeOutsideChanges())
    }

    /// Issue #16: the history read runs on a background context, never the main thread (a first iCloud import is
    /// thousands of transactions). Fails if the read moves back onto the main thread's context.
    @Test func theHistoryIsReadOffTheMainThread() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()
        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)
        let readOnMain = OSAllocatedUnfairLock<[Bool]>(initialState: [])

        let changed = await persistence.takeOutsideChanges { checkpoint, entities, context in
            readOnMain.withLock { $0.append(Thread.isMainThread) }
            return PersistenceController.readHistory(after: checkpoint, appEntities: entities, in: context)
        }

        #expect(changed)
        #expect(readOnMain.withLock { $0 } == [false])
    }

    @Test func syncIsOffForAStoreOpenedWithoutICloud() {
        #expect(!PersistenceController(inMemory: true).isSyncing)
    }
}

/// Old store history is purged at launch so it can't grow forever (Data safety 2/4 slice 4a).
@MainActor
@Suite struct StoreHistoryPurgeTests {
    private static let importer = "NSCloudKitMirroringDelegate.import"

    private static func addRecipe(named name: String, to persistence: PersistenceController, author: String?) throws {
        let context = persistence.container.viewContext
        context.transactionAuthor = author
        defer { context.transactionAuthor = nil }
        let recipe = NSEntityDescription.insertNewObject(forEntityName: "Recipe", into: context)
        recipe.setValue(name, forKey: "name")
        recipe.setValue(UUID(), forKey: "id")
        try context.save()
    }

    private static func historyCount(in persistence: PersistenceController) throws -> Int {
        let request = NSPersistentHistoryChangeRequest.fetchHistory(after: Date.distantPast)
        let result = try persistence.container.viewContext.execute(request) as? NSPersistentHistoryResult
        return (result?.result as? [NSPersistentHistoryTransaction])?.count ?? 0
    }

    private static func recipeCount(in persistence: PersistenceController) throws -> Int {
        try persistence.container.viewContext.count(for: NSFetchRequest<NSManagedObject>(entityName: "Recipe"))
    }

    @Test func historyIsKeptForAWeek() {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

        #expect(PersistenceController.historyPurgeCutoff(now: now) == now.addingTimeInterval(-7 * 24 * 60 * 60))
    }

    @Test func historyBeforeTheCutoffIsRemoved() async throws {
        let persistence = PersistenceController(inMemory: true)
        try Self.addRecipe(named: "Old soup", to: persistence, author: nil)
        #expect(try Self.historyCount(in: persistence) > 0)

        let purged = await persistence.purgeHistory(before: Date().addingTimeInterval(60))

        #expect(purged)
        #expect(try Self.historyCount(in: persistence) == 0)
    }

    @Test func historyAfterTheCutoffIsKept() async throws {
        let persistence = PersistenceController(inMemory: true)
        try Self.addRecipe(named: "Fresh soup", to: persistence, author: nil)
        let before = try Self.historyCount(in: persistence)

        await persistence.purgeHistory(before: Date().addingTimeInterval(-60))

        #expect(before > 0)
        #expect(try Self.historyCount(in: persistence) == before)
    }

    @Test func purgingHistoryKeepsTheRecipes() async throws {
        let persistence = PersistenceController(inMemory: true)
        try Self.addRecipe(named: "Soup", to: persistence, author: nil)
        try Self.addRecipe(named: "Stew", to: persistence, author: nil)

        await persistence.purgeHistory(before: Date().addingTimeInterval(60))

        #expect(try Self.recipeCount(in: persistence) == 2)
    }

    @Test func anImportAfterAPurgeThatKeptTheCheckpointIsSeen() async throws {
        let persistence = PersistenceController(inMemory: true)
        try Self.addRecipe(named: "Old soup", to: persistence, author: nil)
        try await Task.sleep(for: .milliseconds(50))
        let cutoff = Date()
        try await Task.sleep(for: .milliseconds(50))
        try Self.addRecipe(named: "Soup from here", to: persistence, author: nil)
        persistence.startTrackingOutsideChanges()

        await persistence.purgeHistory(before: cutoff)
        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)

        #expect(await persistence.takeOutsideChanges())
        #expect(await !persistence.takeOutsideChanges())
    }

    @Test func aPurgedCheckpointReloadsOnceThenReadsOn() async throws {
        let persistence = PersistenceController(inMemory: true)
        persistence.startTrackingOutsideChanges()
        try Self.addRecipe(named: "Soup from here", to: persistence, author: nil)
        #expect(await !persistence.takeOutsideChanges())

        await persistence.purgeHistory(before: Date().addingTimeInterval(60))
        try Self.addRecipe(named: "Soup from the iPad", to: persistence, author: Self.importer)

        #expect(await persistence.takeOutsideChanges())
        #expect(await !persistence.takeOutsideChanges())
    }
}

/// Once sync has been on, CloudKit sends changes from the store's history, so the launch purge keeps everything it
/// hasn't sent yet: sync off, paused or failing to export for weeks loses nothing (Inbox 🔴 2026-11-14).
@MainActor
@Suite struct HistoryPurgeRuleTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let week = PersistenceController.historyKeptFor
    private let day: TimeInterval = 24 * 60 * 60

    @Test func aDeviceThatNeverSyncedPurgesAfterAWeek() {
        #expect(HistoryPurgeRule.cutoff(now: now, everSynced: false, lastExportStart: nil) == now.addingTimeInterval(-week))
    }

    @Test func aDeviceThatSyncedButNeverExportedKeepsAllHistory() {
        #expect(HistoryPurgeRule.cutoff(now: now, everSynced: true, lastExportStart: nil) == nil)
    }

    @Test func syncOffForAMonthKeepsEverythingSinceTheLastExport() {
        let lastExport = now.addingTimeInterval(-30 * day)
        #expect(HistoryPurgeRule.cutoff(now: now, everSynced: true, lastExportStart: lastExport) == lastExport)
    }

    @Test func aRecentExportStillKeepsTheLastWeek() {
        let lastExport = now.addingTimeInterval(-60)
        let cutoff = HistoryPurgeRule.cutoff(now: now, everSynced: true, lastExportStart: lastExport)
        #expect(cutoff == now.addingTimeInterval(-week))
    }

    @Test func onlyAFinishedSuccessfulExportCountsAsSent() {
        let start = now.addingTimeInterval(-10)
        #expect(HistoryPurgeRule.sentUpTo(isExport: true, succeeded: true, startDate: start, endDate: now) == start)
        #expect(HistoryPurgeRule.sentUpTo(isExport: true, succeeded: false, startDate: start, endDate: now) == nil)
        #expect(HistoryPurgeRule.sentUpTo(isExport: true, succeeded: false, startDate: start, endDate: nil) == nil)
        #expect(HistoryPurgeRule.sentUpTo(isExport: false, succeeded: true, startDate: start, endDate: now) == nil)
    }

    /// Owner #36: an import's start (no end date) must not count as finished, or Plan would relink mid-import.
    @Test func anImportIsStartedUntilItHasAnEndDate() {
        #expect(ICloudImportPhase.of(isImport: true, succeeded: false, endDate: nil) == .started)
        #expect(ICloudImportPhase.of(isImport: true, succeeded: true, endDate: now) == .ended(succeeded: true))
        #expect(ICloudImportPhase.of(isImport: true, succeeded: false, endDate: now) == .ended(succeeded: false))
        #expect(ICloudImportPhase.of(isImport: false, succeeded: true, endDate: now) == nil)
    }

    @Test func anOlderExportReportedLateDoesNotMoveTheMarkBack() throws {
        let storage = try TestFixtures.storage()
        HistoryPurgeRule.recordExport(startedAt: now, in: storage)
        HistoryPurgeRule.recordExport(startedAt: now.addingTimeInterval(-day), in: storage)

        #expect(HistoryPurgeRule.lastExportStart(in: storage) == now)
    }

    @Test func aNewerExportMovesTheMarkOn() throws {
        let storage = try TestFixtures.storage()
        HistoryPurgeRule.recordExport(startedAt: now.addingTimeInterval(-day), in: storage)
        HistoryPurgeRule.recordExport(startedAt: now, in: storage)

        #expect(HistoryPurgeRule.lastExportStart(in: storage) == now)
    }

    @Test func aDeviceWithSyncTurnedOffAfterAnExportPurgesOnlyWhatWasSent() throws {
        let storage = try TestFixtures.storage()
        storage.set(true, forKey: SyncPreference.everSyncedKey)
        let lastExport = now.addingTimeInterval(-20 * day)
        HistoryPurgeRule.recordExport(startedAt: lastExport, in: storage)

        #expect(HistoryPurgeRule.cutoff(now: now, in: storage) == lastExport)
    }

    @Test func aDeviceThatNeverSyncedPurgesFromStorage() throws {
        let storage = try TestFixtures.storage()
        #expect(HistoryPurgeRule.cutoff(now: now, in: storage) == now.addingTimeInterval(-week))
    }

    @Test func syncOnWithNoExportYetKeepsAllHistory() throws {
        let storage = try TestFixtures.storage()
        storage.set(true, forKey: SyncPreference.key)

        #expect(HistoryPurgeRule.cutoff(now: now, in: storage) == nil)
    }
}
