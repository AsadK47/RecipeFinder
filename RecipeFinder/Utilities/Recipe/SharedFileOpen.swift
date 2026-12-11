import Foundation

/// A shared `.recipefinderrecipe` opened while any sheet, cover or alert is up waits for it to close: SwiftUI drops a
/// sheet (or alert) presented over, or mid-dismissal of, another one silently, so the recipe never showed.
enum SharedFileOpen {
    /// One tap on a shared recipe file. Each tap is its own value, so tapping the same file again (an iCloud file whose
    /// first read failed mid-download) restarts the read instead of matching the one already held.
    struct HeldFile: Equatable, Sendable {
        let url: URL
        let tap: UUID
        static func == (lhs: HeldFile, rhs: HeldFile) -> Bool { lhs.url == rhs.url } // red proof: old URL identity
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
