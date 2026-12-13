import Testing
import CoreData
import Foundation
import UIKit
@testable import RecipeFinder

/// Store-recovery durability: a corrupt/unreadable store must be moved aside and preserved, never silently deleted, so a failed migration can't wipe recipes — the app starts fresh but the original bytes stay on disk.
@MainActor
@Suite struct PersistenceRecoveryTests {

    @Test func corruptStoreIsPreservedNotDeleted() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        // A file that Core Data cannot open as a store → triggers recovery.
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        try Data("this is not a valid sqlite store".utf8).write(to: storeURL)

        let controller = PersistenceController(storeURL: storeURL, backupDirectory: directory.appendingPathComponent("StoreBackups"))

        // Recovery started a fresh, usable store...
        #expect(controller.isStoreLoaded)
        // ...and the unreadable original was preserved, not destroyed.
        let preserved = try FileManager.default
            .contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("RecipeModel.sqlite.corrupt-") }
        #expect(!preserved.isEmpty)
    }

    /// Before first unlock the store's file can't be read; that's a locked device, not a broken store, so it must
    /// stay where it is (moving it aside makes the library look empty after unlock).
    @Test func lockedDeviceLeavesTheStoreInPlace() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)

        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { false }, notificationCenter: NotificationCenter()
        )

        #expect(!controller.isStoreLoaded)
        #expect(FileManager.default.fileExists(atPath: storeURL.path))
        #expect(try Self.preservedCopies(in: directory).isEmpty)
    }

    /// Once the cook unlocks, the store is opened again; one that still won't open is recovered as before.
    @Test func unlockOpensTheStoreAgain() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()

        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

        #expect(controller.isStoreLoaded)
        #expect(try !Self.preservedCopies(in: directory).isEmpty)
    }

    /// A healthy store that was unreadable while locked opens in place after unlock — nothing is moved aside.
    @Test func unlockOpensAHealthyStoreInPlace() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let healthy = directory.appendingPathComponent("Healthy", isDirectory: true)
        try FileManager.default.createDirectory(at: healthy, withIntermediateDirectories: true)
        let healthyURL = healthy.appendingPathComponent("RecipeModel.sqlite")
        _ = PersistenceController(storeURL: healthyURL)
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()

        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        try FileManager.default.removeItem(at: storeURL)
        for sidecar in ["", "-wal", "-shm"] where FileManager.default.fileExists(atPath: healthyURL.path + sidecar) {
            try FileManager.default.copyItem(atPath: healthyURL.path + sidecar, toPath: storeURL.path + sidecar)
        }
        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

        #expect(controller.isStoreLoaded)
        #expect(try Self.preservedCopies(in: directory).isEmpty)
    }

    /// Readers that found the store closed at launch hear when it opens after unlock.
    @Test func unlockTellsWaitersTheStoreOpened() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        var openWhenHeard: [Bool] = []
        controller.whenStoreOpensLate { openWhenHeard.append(controller.isStoreLoaded) }

        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

        // Once, and only after the store is open — an early call would read it closed again.
        #expect(openWhenHeard == [true])
    }

    /// A late open is signalled once: further unlocks (every unlock posts the notification) don't reload the lists
    /// again, and a store that opened at launch never signals at all.
    @Test func lateOpenSignalsOnceAcrossRepeatedUnlocks() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        var heard = 0
        controller.whenStoreOpensLate { heard += 1 }
        let openAtLaunch = PersistenceController(inMemory: true, notificationCenter: center)
        var heardAtLaunch = 0
        openAtLaunch.whenStoreOpensLate { heardAtLaunch += 1 }

        device.isUnlocked = true
        for _ in 0..<3 {
            center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
        }

        #expect(controller.isStoreLoaded)
        #expect(heard == 1)
        #expect(heardAtLaunch == 0)
    }

    /// The library loads once the store opens after unlock, instead of staying empty until relaunch.
    /// Exemption: runs the real `RecipeStore.load()`, which reads/writes `LocalStore.shared` launch flags (same as
    /// `RecipeImageLocalizerTests.launchKeepsExistingImports`) — goes away with Inbox 🟡 RecipeStore `storage` seam.
    @Test func recipeStoreLoadsWhenTheStoreOpensAfterUnlock() async throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        let store = RecipeStore(persistence: controller)

        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
        for _ in 0..<1000 where store.isLoading {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(!store.isLoading)
    }

    /// The app coming back to the front opens a store still waiting for the unlock notification (it can arrive
    /// before the observer, or not at all), so the lists don't stay empty until the next unlock (owner #37).
    @Test func becomingActiveOpensAStoreStillWaitingForUnlock() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        var heard = 0
        controller.whenStoreOpensLate { heard += 1 }

        // Still locked: becoming active changes nothing and keeps waiting.
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        #expect(!controller.isStoreLoaded)
        #expect(heard == 0)

        // Unlocked, but the unlock notification never came: becoming active alone opens the store.
        device.isUnlocked = true
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        #expect(controller.isStoreLoaded)
        #expect(heard == 1)

        // Later unlocks and returns don't signal again.
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        #expect(heard == 1)
    }

    /// The sync switch read at launch was locked too (it read "off"), so it is read again just before the late open
    /// and the lists reload after it — never after a store that opened at launch.
    @Test func lateOpenReadsTheSyncSwitchAgainBeforeOpening() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()
        var events: [String] = []
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center,
            syncOnWhenOpenedLate: { events.append("read switch"); return false }
        )
        controller.whenStoreOpensLate { events.append("lists reload") }
        #expect(events.isEmpty)

        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

        #expect(controller.isStoreLoaded)
        #expect(events == ["read switch", "lists reload"])
    }

    /// A list manager that read nothing while the store was locked shows the store's rows once it reloads on the
    /// late open — the reload the app runs for every list (owner #37).
    @Test func shoppingListReloadShowsTheStoreAfterALateOpen() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let healthy = directory.appendingPathComponent("Healthy", isDirectory: true)
        try FileManager.default.createDirectory(at: healthy, withIntermediateDirectories: true)
        let healthyURL = healthy.appendingPathComponent("RecipeModel.sqlite")
        do {
            let writer = PersistenceController(storeURL: healthyURL)
            try CoreDataShoppingListStore(persistence: writer).replaceItems(with: [ShoppingListModel(name: "Milk")])
        }
        let storeURL = try Self.unreadableStore(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock()
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let manager = ShoppingListManager(
            storage: LocalStore(userDefaults: defaults),
            shoppingListStore: CoreDataShoppingListStore(persistence: controller)
        )
        controller.whenStoreOpensLate { manager.reload() }
        #expect(manager.items.isEmpty)

        try FileManager.default.removeItem(at: storeURL)
        for sidecar in ["", "-wal", "-shm"] where FileManager.default.fileExists(atPath: healthyURL.path + sidecar) {
            try FileManager.default.copyItem(atPath: healthyURL.path + sidecar, toPath: storeURL.path + sidecar)
        }
        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

        #expect(manager.items.map { $0.name } == ["Milk"])
    }

    @MainActor private final class DeviceLock {
        var isUnlocked = false
    }

    private static func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// A file Core Data can't open, standing in for a store the locked device won't let it read.
    private static func unreadableStore(in directory: URL) throws -> URL {
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        try Data("this is not a valid sqlite store".utf8).write(to: storeURL)
        return storeURL
    }

    private static func preservedCopies(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("RecipeModel.sqlite.corrupt-") }
    }
}
