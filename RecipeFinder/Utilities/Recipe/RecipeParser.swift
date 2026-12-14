
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Parses recipe data from HTML: structured data first (JSON-LD, then WP Recipe Maker), falling back to free-text heuristics. Strategies live in focused RecipeParser+* extensions.
struct RecipeParser {

    struct ParsedRecipe {
        var name: String?
        var description: String?
        var ingredients: [String] = []
        var instructions: [String] = []
        var prepTime: Int?
        var cookTime: Int?
        var servings: Int?
        var difficulty: String?
        var cuisine: String?
        /// Diet words a page put in its cuisine ("Vegetarian"), in `DietaryInfo.activeTags` spelling.
        var dietTags: [String] = []
        var category: String?
        var imageURL: String?
        var confidence: Double = 0.0
    }

    static func parse(html: String) -> ParsedRecipe {
        var result = ParsedRecipe()
        var confidenceScore = 0.0
        let maxScore = 8.0

        // Structured strategies, most reliable first; the first hit wins and borrows og:image if it has no image.
        let structured: [(String) -> ParsedRecipe?] = [
            extractJSONLD, extractWPRM, extractMicrodata,
            extractRDFa,     // RDFa Lite (vocab/typeof/property) — see RecipeParser+RDFa.
            extractDOMList,  // Generic semantic-list fallback (BBC Good Food etc.) before free-text heuristics.
        ]
        for strategy in structured {
            if var found = strategy(html) {
                if found.imageURL == nil { found.imageURL = extractOGImage(from: html) }
                return found
            }
        }

        let text = cleanHTML(html)
        let lines = nonBlankLines(text)

        if let name = extractRecipeName(from: html, text: text) {
            result.name = name
            confidenceScore += 1.0
        }

        if let description = extractDescription(from: text, lines: lines) {
            result.description = description
            confidenceScore += 0.5
        }

        if let prepTime = extractTime(from: text, type: .prep) {
            result.prepTime = prepTime
            confidenceScore += 1.0
        }

        if let cookTime = extractTime(from: text, type: .cook) {
            result.cookTime = cookTime
            confidenceScore += 1.0
        }

        if let servings = extractServings(from: text) {
            result.servings = servings
            confidenceScore += 1.0
        }

        let ingredients = extractIngredients(from: text, lines: lines)
        if !ingredients.isEmpty {
            result.ingredients = ingredients
            confidenceScore += 1.5
        }

        let instructions = extractInstructions(from: text, lines: lines)
        if !instructions.isEmpty {
            result.instructions = instructions
            confidenceScore += 1.5
        }

        if let difficulty = extractDifficulty(from: text) {
            result.difficulty = difficulty
            confidenceScore += 0.5
        }

        // Social/caption fallback: TikTok/Instagram pages carry no recipe body text, but the creator's caption lives in og:description.
        if result.ingredients.isEmpty, let caption = extractMetaContent(property: "og:description", from: html) {
            let capLines = nonBlankLines(caption)
            let capIngredients = extractIngredients(from: caption, lines: capLines)
            if !capIngredients.isEmpty {
                result.ingredients = capIngredients
                result.instructions = extractInstructions(from: caption, lines: capLines)
                // On social pages the body title is junk ("loading…"); og:title is the real name.
                if let ogTitle = extractMetaContent(property: "og:title", from: html)?.trimmed, !ogTitle.isEmpty {
                    result.name = ogTitle
                }
                confidenceScore += 1.5
            }
        }

        result.imageURL = extractOGImage(from: html)
        result.confidence = confidenceScore / maxScore
        return result
    }

    // MARK: - Section headers

    /// Top-level ingredient headers. Kept apart from sub-section headers because the HTML text path treats a
    /// repeat top-level header as the end of the recipe, which a "For the sauce" sub-heading must not trigger.
    static let ingredientSectionHeaderWords = [
        "ingredients", "you will need", "you'll need", "what you need", "what you'll need",
        // Alternative terms used on international and content-creator recipe sites
        "material", "materials",
        // Other languages (tester feedback 2026-11-16); digits and brackets drop out, so "材料（2人分）" is "材料 人分".
        "ingrédients", "ingredientes", "ingredienti", "zutaten", "材料", "材料 人分", "材料 人前", "المكونات", "المقادير",
        "ingrédients pour personnes", "zutaten für personen", "ingredientes para personas", "ingredienti per persone"
    ]
    static let ingredientSubsectionHeaderWords = [
        "garnish", "for the garnish", "to serve", "to garnish",
        "marinade", "for the marinade", "sauce", "for the sauce",
        "filling", "for the filling", "dough", "for the dough",
        "batter", "for the batter", "topping", "toppings",
        "frosting", "icing", "glaze", "crust", "base", "coating"
    ]
    /// Every ingredient header, shared by the HTML and pasted-text parsers so the vocabularies can't drift.
    static let ingredientHeaderWords = ingredientSectionHeaderWords + ingredientSubsectionHeaderWords
    static let instructionHeaderWords = [
        "instructions", "method", "directions", "steps", "preparation",
        "direction",          // singular — seen in some scraped recipes
        "before you start",   // bosh.tv recipe format
        "how to make", "how to", "procedure",
        "steps to make it", "how to make it", "cooking instructions", "recipe instructions",
        "to cook", "to prepare", "to make", "make it",
        "cooking order",      // used on some Chinese/Korean recipe sites
        "method of preparation",
        "préparation", "étapes", "zubereitung", "anleitung", "preparación", "elaboración", "instrucciones", "pasos",
        "modo de preparación", "preparazione", "procedimento", "modo de preparo", "modo de fazer", "preparo",
        "作り方", "手順", "طريقة التحضير", "طريقة العمل", "الطريقة"
    ]

    /// Whole-line match after reducing to letters/spaces, so "INGREDIENTS 👇"/"Method:" match but a longer phrase like "Ingredients you'll need for the base" doesn't.
    static func isHeader(_ line: String, in words: [String]) -> Bool {
        let normalized = normalizedHeader(line)
        guard !normalized.isEmpty else { return false }
        return words.contains { normalizedHeader($0) == normalized }
    }

    static func normalizedHeader(_ line: String) -> String {
        let lettersAndSpaces = String(String.UnicodeScalarView(
            line.unicodeScalars.map { CharacterSet.letters.contains($0) ? $0 : " " }
        ))
        return lettersAndSpaces
            .lowercased()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Shared utilities

    /// `html` without its `<tag …>…</tag>` blocks (tag names in any case, `</tag >` too). Once an opening tag has no
    /// close, no later one can either, so the scan stops there and the rest stays as text — a lazy regex rescanned to the
    /// page's end from every later opening tag, quadratic on a page cut off inside a `<script>`.
    static func removingBlocks(_ tag: String, from html: String) -> String {
        let source = html as NSString
        let options: NSString.CompareOptions = [.regularExpression, .caseInsensitive]
        var kept = ""
        var cursor = 0
        while true {
            let open = source.range(of: "<\(tag)\\b[^>]*>", options: options,
                                    range: NSRange(location: cursor, length: source.length - cursor))
            guard open.location != NSNotFound else { break }
            let body = NSMaxRange(open)
            let close = source.range(of: "</\(tag)\\s*>", options: options,
                                     range: NSRange(location: body, length: source.length - body))
            guard close.location != NSNotFound else { break }
            kept += source.substring(with: NSRange(location: cursor, length: open.location - cursor))
            cursor = NSMaxRange(close)
        }
        return kept + source.substring(from: cursor)
    }

    static func cleanHTML(_ html: String) -> String {
        var text = html

        // Tag names are case-insensitive and a close tag may carry space before its ">" (`</TD >`), so every rule below
        // matches both — `<SCRIPT>` text would otherwise leak into the page text and `<BR>` would glue two lines.
        let tagOptions: String.CompareOptions = [.regularExpression, .caseInsensitive]
        text = removingBlocks("script", from: text)
        text = removingBlocks("style", from: text)

        text = text.replacingOccurrences(of: "<br\\b[^>]*>", with: "\n", options: tagOptions)
        text = text.replacingOccurrences(of: "</p\\s*>", with: "\n\n", options: tagOptions)
        // Cells in a row, and a term with its definition, stay on one line ("200g flour", "Difficulty Easy") but never glue
        // ("Serves4", "Prep time20 mins"). Label regexes like `extractDifficulty`'s don't cross a line break, so the source
        // newline after a cell goes too — before block closes become breaks, or "</td></tr>" would swallow the row's break.
        text = text.replacingOccurrences(of: "</(t[dh]|dt)\\s*>\\s*", with: " ", options: tagOptions)
        // Turn every block-level close into a line break so headings/list items stay on their own lines — including minified pages with no source newlines, which the line-based heuristics otherwise miss.
        text = text.replacingOccurrences(
            of: "</(div|li|h[1-6]|ul|ol|tr|section|article|header|table|blockquote|dl|dd)\\s*>",
            with: "\n",
            options: tagOptions
        )
        // HTML5 lets a page omit those closes (`<td>200g<td>flour`, `<dt>Prep time<dd>20 mins`), so the next cell's
        // opening tag implies them: a row or term starts a line unless a close already broke it, a cell is a space.
        // The lookbehind skips spaces between a close's break and the tag ("</tr> <tr>"), or rows would gain a blank line.
        text = text.replacingOccurrences(of: "(?<!\n[ \t]{0,40})<(tr|dt)\\b[^>]*>", with: "\n", options: tagOptions)
        text = text.replacingOccurrences(of: "<(t[dh]|dd)\\b[^>]*>", with: " ", options: tagOptions)

        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)

        // Preserve line structure: `decodeHTMLEntities`' NSAttributedString importer collapses newlines, which would flatten the page and defeat the line-based heuristics.
        text = text.replacingOccurrences(of: "\n", with: " \u{2424} ")
        text = decodeHTMLEntities(text)
        text = text.replacingOccurrences(of: "\\s*\u{2424}\\s*", with: "\n", options: .regularExpression)

        text = text.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\n\\s*\\n\\s*\\n+", with: "\n\n", options: .regularExpression)

        return text.trimmed
    }

    /// An element's inner HTML as one line of text: tags become spaces (so "a</a>b" can't glue into "ab" and
    /// 1<span>1/4</span> reads "1 1/4"), whitespace collapses, ends trimmed. Entities are left to the caller.
    static func inlineText(_ innerHTML: String) -> String {
        innerHTML.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmed
    }

    /// Group 1 of every match of `pattern` (case-insensitive, `.` spans newlines by default) — the one regex-capture
    /// helper for the HTML strategies, instead of hand-rolled NSRegularExpression/NSRange blocks per field.
    static func allCaptures(
        _ pattern: String,
        in text: String,
        options: NSRegularExpression.Options = [.caseInsensitive, .dotMatchesLineSeparators]
    ) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            guard match.numberOfRanges > 1 else { return nil }
            let range = match.range(at: 1)
            guard range.location != NSNotFound else { return nil }
            return ns.substring(with: range)
        }
    }

    static func firstCapture(
        _ pattern: String,
        in text: String,
        options: NSRegularExpression.Options = [.caseInsensitive, .dotMatchesLineSeparators]
    ) -> String? {
        allCaptures(pattern, in: text, options: options).first
    }

    /// Non-blank lines of `text` — the split every text strategy starts from.
    static func nonBlankLines(_ text: String) -> [String] {
        text.components(separatedBy: .newlines).filter { !$0.isBlank }
    }

    /// A yield every parser accepts: 1–100. Rejects "Serves: 0" and "Makes 999999" typos that would poison scaling.
    static func plausibleServings(_ value: Int?) -> Int? {
        value.flatMap { (1...100).contains($0) ? $0 : nil }
    }

    /// Every vulgar-fraction glyph the parsers recognise — one list so no path silently misses "⅕" etc.
    /// (IngredientLineParser.normaliseUnicodeFractions maps each of these; a test keeps the two in step.)
    static let unicodeFractionCharacters = "¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚"

    /// Every list/checkbox glyph sites and captions prepend to rows (bullets, dashes, arrows, WPRM "▢" boxes) — one set so every
    /// parser strips the same markers. Emoji bullets are TextRecipeParser-only (captions).
    static let listMarkerCharacters = "•-*▪▫◦‣·∙●○▶►➤➥➢▢□☐◻◽◾◼"

    /// Regex fragments for duration unit words, so every time pattern accepts the same spellings (TimeExtractor only checks the
    /// "h" prefix). Single letters are deliberately left out: a site that wants "2h"/"45m" appends `|h` / `|m` behind a `\b`,
    /// otherwise a bare "m" would start matching "medium".
    static let hoursUnitPattern = "(?:hours?|hrs?|heures?|horas?)"
    static let minutesUnitPattern = "(?:minutes?|mins?|minutos?|minuti|minuten)"

    /// Drops one leading list marker and the whitespace after it; lines without one are returned unchanged.
    static func droppingLeadingListMarker(_ line: String) -> String {
        guard let first = line.first, listMarkerCharacters.contains(first) else { return line }
        return String(line.dropFirst().drop(while: \.isWhitespace))
    }

    static func decodeHTMLEntities(_ text: String) -> String {
        // NSAttributedString decodes named + numeric HTML entities (&eacute; → é, &amp; → &, &#233; → é).
        let wrapped = "<html><body>\(text)</body></html>"
        let decoded: String
        if let data = wrapped.data(using: .utf8),
           let attributed = try? NSAttributedString(
               data: data,
               options: [.documentType: NSAttributedString.DocumentType.html,
                         .characterEncoding: String.Encoding.utf8.rawValue],
               documentAttributes: nil) {
            decoded = attributed.string
        } else {
            decoded = text
        }

        var result = decoded

        let numericPattern = "&#(\\d+);"
        if result.contains("&#"), let regex = try? NSRegularExpression(pattern: numericPattern, options: []) {
            var replacements: [(NSRange, String)] = []
            let nsString = result as NSString
            let matches = regex.matches(in: result, options: [], range: NSRange(location: 0, length: nsString.length))

            for match in matches {
                let numberRange = match.range(at: 1)
                let numberStr = nsString.substring(with: numberRange)

                if let charCode = Int(numberStr),
                   charCode > 0,
                   charCode < 0x10FFFF,
                   let unicode = UnicodeScalar(charCode) {
                    let char = String(Character(unicode))
                    replacements.append((match.range, char))
                }
            }

            // Apply NSString-side: NSRange offsets are UTF-16, so mixing them with grapheme-based String.index mis-slices or crashes on non-BMP input (emoji before an entity).
            let mutable = NSMutableString(string: result)
            for (range, replacement) in replacements.reversed() {
                mutable.replaceCharacters(in: range, with: replacement)
            }
            result = mutable as String
        }

        return result
    }

    static func extractOGImage(from html: String) -> String? {
        let pattern = #"<meta[^>]+property=["\']og:image["\'][^>]+content=["\']([^"\']+)["\']"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           let range = Range(match.range(at: 1), in: html) {
            return String(html[range])
        }
        // Also handle reversed attribute order: content first, property second
        let patternReversed = #"<meta[^>]+content=["\']([^"\']+)["\'][^>]+property=["\']og:image["\']"#
        if let regex = try? NSRegularExpression(pattern: patternReversed, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           let range = Range(match.range(at: 1), in: html) {
            return String(html[range])
        }
        return nil
    }

    /// Content of an OpenGraph meta tag (e.g. `og:description`, `og:title`) — the caption TikTok/Instagram expose when the page has no recipe body text. Handles either attribute order; entities decoded (so `&#10;` → newline).
    static func extractMetaContent(property: String, from html: String) -> String? {
        let patterns = [
            "<meta[^>]+property=[\"']\(property)[\"'][^>]*\\scontent=\"([^\"]*)\"",
            "<meta[^>]+content=\"([^\"]*)\"[^>]*property=[\"']\(property)[\"']"
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
               let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
               let range = Range(match.range(at: 1), in: html) {
                let decoded = decodeMetaPreservingNewlines(String(html[range]))
                if !decoded.isBlank {
                    return decoded
                }
            }
        }
        return nil
    }

    /// Decode a meta/caption value while keeping line breaks — plain `decodeHTMLEntities` flattens newlines, which destroys the caption's ingredient/step structure. Mirrors `cleanHTML`'s newline-protection trick.
    private static func decodeMetaPreservingNewlines(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "&#10;", with: "\n")
            .replacingOccurrences(of: "&#13;", with: "\n")
            .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        t = t.replacingOccurrences(of: "\n", with: " \u{2424} ")
        t = decodeHTMLEntities(t)
        return t.replacingOccurrences(of: "\\s*\u{2424}\\s*", with: "\n", options: .regularExpression)
    }
}
