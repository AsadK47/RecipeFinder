import Foundation

/// Adding tags in the recipe editor: one tag per name, the same rule restore, filter and Discover use.
enum RecipeTagList {
    /// `tags` with `input` added, or nil when `input` is blank or already a tag.
    static func adding(_ input: String, to tags: [String]) -> [String]? {
        let tag = input.trimmed
        guard !tag.isEmpty, !tags.contains(tag) else { return nil }
        return tags + [tag]
    }

    /// The `suggestions` not already among `tags`, in their own order.
    static func suggestions(_ suggestions: [String], excluding tags: [String]) -> [String] {
        suggestions.filter { !tags.contains($0) }
    }
}
