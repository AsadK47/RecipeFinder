import Testing
import CoreData
import Foundation
import UIKit
@testable import RecipeFinder

/// Kaizen (d) recovery matrix: every way the recipe store can be found at launch × every way the device lets it be
/// read ends with an open store, and never with the cook's recipes gone — a healthy store opens in place with every
/// row, an unreadable one is moved aside byte for byte before a fresh store starts. The sync-on cells (account or
/// not) can't open CloudKit in a unit-test host, so their part — what a failed open does next — is the
/// `StoreOpenFallback` table below; `loadStore()` follows that table and nothing else.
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
        case .none:
            #expect(names.isEmpty)
            #expect(preserved.isEmpty)
        }
    }

    /// The sync dimension: a failed open waits for the unlock whenever the device is locked (sync on or off), opens
    /// without the mirror when only the mirror was attached, and moves the store aside only when it fails unlocked
    /// and unsynced. Every row is listed, so a new branch in `loadStore()` has to come through here.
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

    /// Moving the store aside is the only step that can hide recipes, so exactly one row of the table takes it.
    @Test func onlyAnUnlockedUnsyncedFailureMovesTheStoreAside() {
        let rows = [true, false].flatMap { locked in [true, false].map { (locked, $0) } }
        let movers = rows.filter { StoreOpenFallback.after(deviceLocked: $0.0, syncAttached: $0.1) == .moveAsideAndStartFresh }
        #expect(movers.count == 1)
        #expect(movers.first?.0 == false)
        #expect(movers.first?.1 == false)
    }

    // MARK: - Helpers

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
