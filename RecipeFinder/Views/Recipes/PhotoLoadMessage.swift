import Foundation

/// Alert copy for picked photos that couldn't be loaded (iCloud-only originals, unsupported formats), shared by the
/// photo manager and the Made it sheet so a failed pick is never silent.
enum PhotoLoadMessage {
    /// nil when every photo loaded.
    nonisolated static func text(failed: Int, of total: Int) -> String? {
        guard failed > 0 else { return nil }
        if failed >= total {
            return failed == 1
                ? "That photo couldn't be loaded. Please try another."
                : "Those \(failed) photos couldn't be loaded. Please try others."
        }
        let added = total - failed
        let rest = added == 1 ? "The other photo has been added." : "The other \(added) have been added."
        return "\(failed) of \(total) photos couldn't be loaded. \(rest)"
    }
}
