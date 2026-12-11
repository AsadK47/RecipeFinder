import Foundation

/// A shared `.recipefinderrecipe` opened while any sheet, cover or alert is up waits for it to close: SwiftUI drops a
/// sheet presented over (or mid-dismissal of) another one silently, so the recipe never showed.
enum SharedFileOpen {
    /// How often the wait looks again; short enough that the recipe follows the closing sheet without a visible gap.
    static let pollInterval: Duration = .milliseconds(300)

    /// Returns once `isSheetUp` reports nothing on screen. Throws `CancellationError` when a newer file replaces this one.
    @MainActor
    static func waitUntilClear(
        isSheetUp: @MainActor () -> Bool,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) async throws {
        while isSheetUp() {
            try await sleep(pollInterval)
        }
        try Task.checkCancellation()
    }
}
