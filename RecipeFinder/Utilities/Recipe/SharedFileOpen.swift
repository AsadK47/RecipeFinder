import Foundation

/// A shared `.recipefinderrecipe` opened while any sheet, cover or alert is up waits for it to close: SwiftUI drops a
/// sheet (or alert) presented over, or mid-dismissal of, another one silently, so the recipe never showed.
enum SharedFileOpen {
    /// One tap on a shared recipe file. Each tap is its own value, so tapping the same file again (an iCloud file whose
    /// first read failed mid-download) restarts the read instead of matching the one already held.
    struct HeldFile: Equatable, Sendable {
        let url: URL
        let tap: UUID
    }

    /// Holds an opened URL when it is a shared recipe file; nil for anything else.
    static func hold(_ url: URL, tap: UUID = UUID()) -> HeldFile? {
        isRecipeFile(url) ? HeldFile(url: url, tap: tap) : nil
    }

    /// How often the wait looks again; short enough that the recipe follows the closing sheet without a visible gap.
    static let pollInterval: Duration = .milliseconds(300)
    /// Clear looks in a row before presenting: closing one modal often opens the next a SwiftUI update later (cooking
    /// mode → Made it → a badge reveal), and a single look can land in that gap.
    static let clearLooksNeeded = 2

    /// Returns once `isSheetUp` has reported nothing on screen `clearLooksNeeded` times in a row. Throws
    /// `CancellationError` when a newer file replaces this one.
    @MainActor
    static func waitUntilClear(
        isSheetUp: @MainActor () -> Bool,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) async throws {
        var clearLooks = 0
        while true {
            try Task.checkCancellation()
            clearLooks = isSheetUp() ? 0 : clearLooks + 1
            if clearLooks >= clearLooksNeeded { return }
            try await sleep(pollInterval)
        }
    }

    /// Whether anything is presented in a controller tree: a node's own presented modal, or any child's (a tab's,
    /// a navigation stack's), however deep.
    @MainActor
    static func isPresenting<Node>(_ node: Node, hasPresented: (Node) -> Bool, children: (Node) -> [Node]) -> Bool {
        hasPresented(node) || children(node).contains { isPresenting($0, hasPresented: hasPresented, children: children) }
    }

    /// Whether an opened URL is a shared recipe file; the app root holds these until a `ContentView` shows them.
    static func isRecipeFile(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == "recipefinderrecipe"
    }

    /// Reads the file off the main actor (one in iCloud Drive may still be downloading), then waits for any sheet to
    /// close, and returns what to show — the recipe, or a read failure to tell the user about. Returns nil when the
    /// file must stay held: a newer file replaced it or the view that would show it went away (cancelled), or the
    /// root holds a different file by now (a newer one can arrive before SwiftUI cancels this open).
    @MainActor
    static func readIfStillHeld<Value: Sendable>(
        _ file: HeldFile,
        read: @escaping @Sendable (URL) throws -> Value,
        held: @MainActor () -> HeldFile?,
        isSheetUp: @MainActor () -> Bool,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) async -> Result<Value, Error>? {
        let url = file.url
        let result: Result<Value, Error>
        do {
            result = .success(try await Task.detached { try read(url) }.value)
        } catch {
            result = .failure(error)
        }
        do {
            try await waitUntilClear(isSheetUp: isSheetUp, sleep: sleep)
        } catch {
            return nil
        }
        guard !Task.isCancelled, held() == file else { return nil }
        return result
    }

    /// The app keeps waiting while it isn't the active app (backgrounded mid-wait, or an incoming call): its modals are
    /// still presented even though nothing is drawn.
    static func isSheetUp(appActive: Bool, anyPresenting: Bool) -> Bool {
        !appActive || anyPresenting
    }
}

private let keeperLogger = AppLogger.logger(category: "SharedFileKeeper")

/// Keeps a held shared recipe file across launches until the cook has saved or cancelled it (owner #44): a file held
/// only in memory was lost when the app was closed mid-onboarding. A bookmark rather than the path, because a file
/// opened in place (Files, iCloud Drive) is reachable only through the access its URL carries, which a bookmark keeps.
struct SharedFileKeeper: Sendable {
    static let storageKey = "heldSharedRecipeFile"

    /// The bookmark, plus the path it resolved to, so the file that finished can clear it (and a newer one can't).
    struct Kept: Codable, Equatable {
        let bookmark: Data
        let path: String
    }

    let store: LocalStore
    let bookmark: @Sendable (URL) throws -> Data
    let resolve: @Sendable (Data) throws -> URL

    static let shared = SharedFileKeeper(
        store: .shared, bookmark: { try makeBookmark($0) }, resolve: { try resolveBookmark($0) }
    )

    /// An opened URL: held and kept when it is a shared recipe file; nil (and nothing kept) for anything else.
    func receive(_ url: URL) -> SharedFileOpen.HeldFile? {
        guard let file = SharedFileOpen.hold(url) else { return nil }
        keep(url)
        return file
    }

    /// Remembers `url` in place of any file kept before.
    func keep(_ url: URL) {
        do {
            store.setEncodable(Kept(bookmark: try bookmark(url), path: url.path), forKey: Self.storageKey)
        } catch {
            // Still held in memory; an older kept file must not come back in its place on the next launch.
            keeperLogger.error("Couldn't keep shared recipe file across launches: \(error.localizedDescription)")
            store.removeObject(forKey: Self.storageKey)
        }
    }

    /// Lets the kept file go once it was saved, cancelled or failed to read — unless a newer file has replaced it.
    func forget(_ url: URL) {
        guard let kept = store.decodable(Kept.self, forKey: Self.storageKey), kept.path == url.path else { return }
        store.removeObject(forKey: Self.storageKey)
    }

    /// The file kept by an earlier launch, held again; nil (and forgotten) when it can no longer be found.
    func restore(tap: UUID = UUID()) -> SharedFileOpen.HeldFile? {
        guard let kept = store.decodable(Kept.self, forKey: Self.storageKey) else {
            // An entry that no longer decodes would be logged and copied aside on every launch.
            if store.data(forKey: Self.storageKey) != nil { store.removeObject(forKey: Self.storageKey) }
            return nil
        }
        do {
            if let file = SharedFileOpen.hold(try resolve(kept.bookmark), tap: tap) {
                // Re-kept so the path `forget` compares is the one this launch resolved (a moved file, a stale bookmark).
                keep(file.url)
                return file
            }
        } catch {
            keeperLogger.error("Kept shared recipe file is gone: \(error.localizedDescription)")
        }
        store.removeObject(forKey: Self.storageKey)
        return nil
    }

    static func makeBookmark(_ url: URL) throws -> Data {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        return try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    static func resolveBookmark(_ data: Data) throws -> URL {
        var isStale = false
        return try URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &isStale)
    }
}
