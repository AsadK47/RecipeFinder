import Foundation

/// Adding tags in the recipe editor: one tag per `nameKey`, the same rule restore, filter and Discover use.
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
}
