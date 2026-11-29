import Foundation

/// Which link a paste hands to the link importer (the "+" sheet's paste box).
enum ClipboardRecipeLink {
    /// The first http(s) link in the pasted items — captions and messages often wrap the link in other words.
    static func url(in pasted: [String]) -> URL? {
        pasted.lazy.compactMap { RecipeWebLink.first(in: $0) }.first
    }
}
