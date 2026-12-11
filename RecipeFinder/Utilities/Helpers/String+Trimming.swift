import Foundation

/// The one place whitespace trimming lives — use instead of `trimmingCharacters(in: .whitespacesAndNewlines)`.
/// Foundation-only and compiled into the share extension too, because the shared parsers use it.
extension StringProtocol {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isBlank: Bool {
        trimmed.isEmpty
    }

    /// Identity key for "is this the same named thing?" — lowercased, with outer spacing dropped and inner runs of
    /// spaces/tabs/newlines made one space, so " Eggs", "eggs" and "Fish  pie"/"fish pie" are one item each.
    /// (Not `IngredientNameFormatter.matchKey`, which also strips qualifiers for fuzzy ingredient matching.)
    var nameKey: String {
        spacingCollapsed.lowercased()
    }

    /// Outer spacing dropped and inner runs of spaces/tabs/newlines made one space, case kept — a name to show.
    var spacingCollapsed: String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
