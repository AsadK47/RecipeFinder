import CoreData
import Foundation

/// Store recovery: what a failed open does when the store itself is unreadable (Kaizen (d) recovery matrix).
extension PersistenceController {
    /// Moves an unreadable store aside (`.corrupt-<time>`, never deleted) and opens a fresh one.
    func attemptStoreRecovery() {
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
