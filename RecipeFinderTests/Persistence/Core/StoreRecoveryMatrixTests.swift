import Testing
import CoreData
import Foundation
import UIKit
@testable import RecipeFinder

/// Kaizen (d) recovery matrix: every way the recipe store can be found at launch × every way the device lets it be
/// read ends with an open store and never deletes the cook's recipes — a healthy store opens in place with every row,
/// an unreadable one (with its -wal) is moved aside byte for byte before a fresh store starts. Sync on runs through
/// `loadStore()` on unreadable stores; CloudKit needs a signed host, so `FakeMirror` stands in for it wherever a
/// sync-on open would reach it. The iCloud account isn't an axis: with no account the store
/// still opens and the mirror waits, so no recovery path depends on it (`CloudSyncStore.hasICloudAccount`).
@MainActor
@Suite struct StoreRecoveryMatrixTests {

    enum StoreOnDisk: String, CaseIterable, CustomTestStringConvertible {
        case healthyWithRecipe, unreadable, none
        var testDescription: String { rawValue }
    }

    /// How the device lets the store be read: unlocked at launch, or locked at launch and then opened by the unlock
    /// notice or by the app becoming active (the notice can come before the observer — owner #37).
    enum Unlock: String, CaseIterable, CustomTestStringConvertible {
        case atLaunch, byUnlockNotice, byBecomingActive
        var testDescription: String { rawValue }
    }

    private static let recipeName = "Matrix Soup"
    /// What a locked device shows Core Data: a file it can't read. The real store replaces it at unlock.
    private static let lockedBytes = Data("locked: protected data unavailable".utf8)
    private static let unreadableBytes = Data("this is not a valid sqlite store".utf8)
    private static let unreadableWALBytes = Data("unreadable write-ahead log".utf8)

    @Test(arguments: StoreOnDisk.allCases, Unlock.allCases)
    func libraryOpensAndKeepsItsRecipes(store: StoreOnDisk, unlock: Unlock) throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        let healthyURL = try Self.healthyStoreWithRecipe(in: directory)
        let center = NotificationCenter()
        let device = DeviceLock(isUnlocked: unlock == .atLaunch)

        if unlock == .atLaunch {
            try Self.place(store, at: storeURL, healthyURL: healthyURL)
        } else {
            try Self.lockedBytes.write(to: storeURL)
        }
        let controller = PersistenceController(
            storeURL: storeURL, isProtectedDataAvailable: { device.isUnlocked }, notificationCenter: center
        )

        if unlock != .atLaunch {
            // Locked: nothing is opened, moved or changed — the file the device hid is still there as it was.
            #expect(!controller.isStoreLoaded)
            #expect(try Data(contentsOf: storeURL) == Self.lockedBytes)
            #expect(try Self.preservedCopies(in: directory).isEmpty)

            try FileManager.default.removeItem(at: storeURL)
            try Self.place(store, at: storeURL, healthyURL: healthyURL)
            device.isUnlocked = true
            let notice = unlock == .byUnlockNotice
                ? UIApplication.protectedDataDidBecomeAvailableNotification
                : UIApplication.didBecomeActiveNotification
            center.post(name: notice, object: nil)
        }

        #expect(controller.isStoreLoaded)
        let names = controller.fetchRecipes().map(\.name)
        let preserved = try Self.preservedCopies(in: directory)
        switch store {
        case .healthyWithRecipe:
            #expect(names == [Self.recipeName])
            #expect(preserved.isEmpty)
        case .unreadable:
            #expect(names.isEmpty)
            #expect(preserved.count == 1)
            let copy = try #require(preserved.first)
            #expect(try Data(contentsOf: directory.appendingPathComponent(copy)) == Self.unreadableBytes)
            #expect(try Data(contentsOf: directory.appendingPathComponent(copy + "-wal")) == Self.unreadableWALBytes)
        case .none:
            #expect(names.isEmpty)
            #expect(preserved.isEmpty)
        }
    }

    /// The sync dimension: a failed open waits for the unlock whenever the device is locked (sync on or off), opens
    /// without the mirror when only the mirror was attached, and moves the store aside only when it fails unlocked
    /// and unsynced. `syncOnUnreadableStoreRetriesLocallyThenStartsFreshWithSync` checks `loadStore()` takes these steps.
    @Test(arguments: [
        (deviceLocked: true, syncAttached: true, next: StoreOpenFallback.waitForUnlock),
        (deviceLocked: true, syncAttached: false, next: StoreOpenFallback.waitForUnlock),
        (deviceLocked: false, syncAttached: true, next: StoreOpenFallback.openWithoutSync),
        (deviceLocked: false, syncAttached: false, next: StoreOpenFallback.moveAsideAndStartFresh),
    ])
    func failedOpenTakesTheSafestNextStep(
        row: (deviceLocked: Bool, syncAttached: Bool, next: StoreOpenFallback)
    ) {
        #expect(StoreOpenFallback.after(deviceLocked: row.deviceLocked, syncAttached: row.syncAttached) == row.next)
    }

    /// Sync on, store unreadable: a locked failure keeps the mirror attached (it isn't the mirror's fault); unlocked,
    /// the open is retried without the mirror first, and only when that fails too is the store moved aside — the
    /// `.openWithoutSync` arm of `loadStore()` really runs. The fresh store then opens with the mirror again, so it
    /// pulls the cook's recipes back from iCloud instead of staying empty until relaunch; if the mirror refuses, the
    /// fresh store still opens on this device.
    @Test(arguments: Unlock.allCases, [FakeMirror.Outcome.works, .refuses])
    func syncOnUnreadableStoreRetriesLocallyThenStartsFreshWithSync(unlock: Unlock, mirror outcome: FakeMirror.Outcome) throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        let center = NotificationCenter()
        let device = DeviceLock(isUnlocked: unlock == .atLaunch)
        let mirror = FakeMirror(outcome)
        try Self.place(.unreadable, at: storeURL, healthyURL: storeURL)

        let controller = PersistenceController(
            storeURL: storeURL, syncOn: true, isProtectedDataAvailable: { device.isUnlocked },
            notificationCenter: center, syncOnWhenOpenedLate: { true }, loadStores: mirror.load
        )
        if unlock != .atLaunch {
            #expect(!controller.isStoreLoaded)
            #expect(controller.container.persistentStoreDescriptions.first?.cloudKitContainerOptions != nil)
            #expect(try Self.preservedCopies(in: directory).isEmpty)
            device.isUnlocked = true
            let notice = unlock == .byUnlockNotice
                ? UIApplication.protectedDataDidBecomeAvailableNotification
                : UIApplication.didBecomeActiveNotification
            center.post(name: notice, object: nil)
        }

        #expect(controller.isStoreLoaded)
        #expect(try Self.preservedCopies(in: directory).count == 1)
        // Unreadable with the mirror, unreadable without it, then the fresh store with the mirror (and, if the
        // mirror refuses, without it). A locked launch adds one failed open with the mirror before the unlock.
        let lockedOpen = unlock == .atLaunch ? [] : [true]
        switch outcome {
        case .works:
            #expect(mirror.opensWithMirror == lockedOpen + [true, false, true])
            #expect(controller.isSyncing)
        case .refuses:
            #expect(mirror.opensWithMirror == lockedOpen + [true, false, true, false])
            #expect(!controller.isSyncing)
        }
    }

    /// Sync off, store unreadable: recovery never attaches the mirror the cook turned off — not to the failed
    /// open, not to the fresh store.
    @Test func syncOffUnreadableStoreStartsFreshWithoutTheMirror() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        let mirror = FakeMirror(.works)
        try Self.place(.unreadable, at: storeURL, healthyURL: storeURL)

        let controller = PersistenceController(storeURL: storeURL, syncOn: false, loadStores: mirror.load)

        #expect(controller.isStoreLoaded)
        #expect(!controller.isSyncing)
        #expect(mirror.opensWithMirror == [false, false])
        #expect(try Self.preservedCopies(in: directory).count == 1)
    }

    /// Locked at launch the settings file is locked too, so sync reads off; read again after unlock it is on. The
    /// recovered fresh store follows the switch as read after unlock.
    @Test func freshStoreAfterALockedLaunchFollowsTheSwitchReadAtUnlock() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        let center = NotificationCenter()
        let device = DeviceLock(isUnlocked: false)
        let mirror = FakeMirror(.works)
        try Self.place(.unreadable, at: storeURL, healthyURL: storeURL)

        let controller = PersistenceController(
            storeURL: storeURL, syncOn: false, isProtectedDataAvailable: { device.isUnlocked },
            notificationCenter: center, syncOnWhenOpenedLate: { true }, loadStores: mirror.load
        )
        #expect(!controller.isStoreLoaded)
        device.isUnlocked = true
        center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

        #expect(controller.isStoreLoaded)
        #expect(controller.isSyncing)
        #expect(mirror.opensWithMirror == [false, true, false, true])
        #expect(try Self.preservedCopies(in: directory).count == 1)
    }

    // MARK: - Helpers

    /// Stands in for CloudKit, which the unsigned test host can't reach: an open with the mirror attached either
    /// opens the file as it is and keeps the mirror on (`works`), or is refused (`refuses`). Opens without the mirror
    /// are real. Records whether each open had the mirror attached.
    @MainActor final class FakeMirror {
        enum Outcome: String, CustomTestStringConvertible {
            case works, refuses
            var testDescription: String { rawValue }
        }

        private let outcome: Outcome
        private(set) var opensWithMirror: [Bool] = []
        init(_ outcome: Outcome) { self.outcome = outcome }

        func load(
            _ container: NSPersistentContainer, _ done: @escaping (NSPersistentStoreDescription, (any Error)?) -> Void
        ) {
            guard let description = container.persistentStoreDescriptions.first else {
                Issue.record("The container has no store description to open")
                return
            }
            let options = description.cloudKitContainerOptions
            opensWithMirror.append(options != nil)
            guard options != nil else {
                container.loadPersistentStores(completionHandler: done)
                return
            }
            if outcome == .refuses {
                done(description, NSError(domain: "FakeCloudKit", code: 1))
                return
            }
            description.cloudKitContainerOptions = nil
            var openError: (any Error)?
            container.loadPersistentStores { _, error in openError = error }
            description.cloudKitContainerOptions = options
            done(description, openError)
        }
    }

    @MainActor private final class DeviceLock {
        var isUnlocked: Bool
        init(isUnlocked: Bool) { self.isUnlocked = isUnlocked }
    }

    private static func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// A real store holding one recipe, written in its own folder so the matrix can copy it into place.
    private static func healthyStoreWithRecipe(in directory: URL) throws -> URL {
        let folder = directory.appendingPathComponent("Healthy", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("RecipeModel.sqlite")
        let writer = PersistenceController(storeURL: url)
        let recipe = RecipeModel(
            name: recipeName, category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "20 min",
            baseServings: 2, ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "onion")],
            prePrepInstructions: [], instructions: ["Simmer."], notes: ""
        )
        #expect(writer.saveRecipeModel(recipe))
        #expect(writer.fetchRecipes().map(\.name) == [recipeName])
        return url
    }

    private static func place(_ store: StoreOnDisk, at storeURL: URL, healthyURL: URL) throws {
        switch store {
        case .healthyWithRecipe:
            for sidecar in ["", "-wal", "-shm"] where FileManager.default.fileExists(atPath: healthyURL.path + sidecar) {
                try FileManager.default.copyItem(atPath: healthyURL.path + sidecar, toPath: storeURL.path + sidecar)
            }
        case .unreadable:
            try unreadableBytes.write(to: storeURL)
            try unreadableWALBytes.write(to: URL(fileURLWithPath: storeURL.path + "-wal"))
        case .none:
            break
        }
    }

    /// Main-store copies recovery moved aside (`RecipeModel.sqlite.corrupt-<time>`), sidecars left out.
    private static func preservedCopies(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("RecipeModel.sqlite.corrupt-") && !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") }
    }
}
