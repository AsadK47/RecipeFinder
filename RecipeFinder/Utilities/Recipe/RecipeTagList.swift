import Foundation

/// Recipe tags: one tag per `nameKey`, the same rule restore, filter and Discover use. The editor adds and shows tags
/// with it, and every recipe save stores `shown(_:)`.
enum RecipeTagList {
    /// `tags` with `input` added (spacing tidied, case kept), or nil when `input` is blank or already a tag.
    static func adding(_ input: String, to tags: [String]) -> [String]? {
        let tag = input.spacingCollapsed
        guard !tag.isEmpty, !tags.contains(where: { $0.nameKey == tag.nameKey }) else { return nil }
        return tags + [tag]
    }

    /// The `suggestions` not already among `tags` by `nameKey`, in their own order.
    static func suggestions(_ suggestions: [String], excluding tags: [String]) -> [String] {
        let taken = Set(tags.map(\.nameKey))
        return suggestions.filter { !taken.contains($0.nameKey) }
    }

    /// `tags` as the editor shows them: spacing tidied, blanks dropped, one per `nameKey` (first spelling wins), so an
    /// older recipe holding "Vegan" twice gets unique row ids.
    static func shown(_ tags: [String]) -> [String] {
        var seen = Set<String>()
        return tags.map(\.spacingCollapsed).filter { !$0.isEmpty && seen.insert($0.nameKey).inserted }
    }

    /// `tags` without every tag sharing `tag`'s `nameKey`, since the editor shows those twins as one chip.
    static func removing(_ tag: String, from tags: [String]) -> [String] {
        tags.filter { $0.nameKey != tag.nameKey }
    }
}
