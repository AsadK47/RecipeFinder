import Foundation

/// Finds the recipe page link in shared or pasted text. The link detector also matches email addresses
/// (`mailto:`) and other schemes, and a recipe imports from a web page, so everything but http(s) is skipped.
/// Pasted text must spell the scheme out: the detector also turns bare words like "nan.s" or "example.com" into
/// links, and the "+" paste box would then send a short recipe note to the link importer. Shared text (the share
/// extension and its inbox) also accepts a bare link that starts "www." or has a path ("bbcgoodfood.com/recipes/x"),
/// the way people type a link into a message.
enum RecipeWebLink {
    private static let schemes = ["http://", "https://"]

    /// The first http(s) link in `text`, or nil when it has none. `allowsBareLinks` also accepts a link typed
    /// without a scheme when it starts "www." or has a path.
    static func first(in text: String, allowsBareLinks: Bool = false) -> URL? {
        // The link detector only fails to build for an invalid type mask, which `.link` never is.
        guard !text.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        for match in detector.matches(in: text, options: [], range: range) {
            guard let matched = Range(match.range, in: text),
                  let url = match.url,
                  hasWebForm(String(text[matched]).lowercased(), url: url, allowsBareLinks: allowsBareLinks),
                  let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  let host = url.host, host.contains(".") else { continue }
            return url
        }
        return nil
    }

    private static func hasWebForm(_ matched: String, url: URL, allowsBareLinks: Bool) -> Bool {
        if schemes.contains(where: { matched.hasPrefix($0) }) { return true }
        guard allowsBareLinks, url.scheme?.lowercased() == "http" else { return false }
        return matched.hasPrefix("www.") || url.path.count > 1
    }
}
