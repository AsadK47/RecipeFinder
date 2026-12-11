import Foundation

/// A shared `.recipefinderrecipe` opened while any sheet, cover or alert is up waits for it to close: SwiftUI drops a
/// sheet (or alert) presented over, or mid-dismissal of, another one silently, so the recipe never showed.
enum SharedFileOpen {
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

    /// Whether a finished open may show `url` and let it go: only while the root still holds that same file. A newer
    /// file can arrive before SwiftUI cancels the older open, and clearing then would lose the newer one.
    static func mayShow(_ url: URL, held: URL?) -> Bool {
        held == url
    }

    /// Reads the file off the main actor (one in iCloud Drive may still be downloading), then waits for any sheet to
    /// close. A read failure comes back as `.failure` to show the user. Throws `CancellationError` when a newer file
    /// replaces it or the view that would show it goes away (first-run onboarding swaps `ContentView` out), so the
    /// caller keeps the URL held.
    @MainActor
    static func readWhenClear<Value: Sendable>(
        _ url: URL,
        read: @escaping @Sendable (URL) throws -> Value,
        isSheetUp: @MainActor () -> Bool,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) async throws -> Result<Value, Error> {
        let result: Result<Value, Error>
        do {
            result = .success(try await Task.detached { try read(url) }.value)
        } catch {
            result = .failure(error)
        }
        try await waitUntilClear(isSheetUp: isSheetUp, sleep: sleep)
        return result
    }

    /// The app keeps waiting while it isn't the active app (backgrounded mid-wait, or an incoming call): its modals are
    /// still presented even though nothing is drawn.
    static func isSheetUp(appActive: Bool, anyPresenting: Bool) -> Bool {
        !appActive || anyPresenting
    }
}
