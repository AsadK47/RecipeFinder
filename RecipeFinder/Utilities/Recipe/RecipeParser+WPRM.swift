import Foundation

/// WP Recipe Maker parsing for `RecipeParser`; extracts structured fields from `wprm-recipe-*` markup, falling back to text heuristics for instructions.
extension RecipeParser {

    static func extractWPRM(from html: String) -> ParsedRecipe? {
        guard html.contains("wprm-recipe") || html.contains("wp-recipe-maker") else {
            return nil
        }

        var result = ParsedRecipe()
        result.confidence = 0.95

        result.name = wprmText(#"class="wprm-recipe-name[^"]*">([^<]+)<"#, in: html)

        // WPRM markup is machine-generated, so its patterns stay case-sensitive (options: []).
        func capturedInt(_ pattern: String) -> Int? { firstCapture(pattern, in: html, options: []).flatMap { Int($0) } }
        result.prepTime = capturedInt(#"wprm-recipe-prep_time-minutes[^>]*>(\d+)<"#)
            ?? capturedInt(#"wprm-recipe-prep[^>]*?data-minutes="(\d+)""#)
        result.cookTime = capturedInt(#"wprm-recipe-cook_time-minutes[^>]*>(\d+)<"#)
            ?? capturedInt(#"wprm-recipe-cook[^>]*?data-minutes="(\d+)""#)
        result.servings = plausibleServings(capturedInt(#"wprm-recipe-servings[^>]*data-recipe="\d+"[^>]*>(\d+)<"#))
            ?? plausibleServings(capturedInt(#"wprm-recipe-servings[^>]*?data-servings="(\d+)""#))

        var ingredients: [String] = []

        let ingredientPattern = #"<li[^>]*class="[^"]*wprm-recipe-ingredient[^"]*"[^>]*>([\s\S]*?)</li>"#

        if let regex = try? NSRegularExpression(pattern: ingredientPattern, options: []) {
            let nsString = html as NSString
            let matches = regex.matches(in: html, options: [], range: NSRange(location: 0, length: nsString.length))

            for match in matches {
                let liContent = nsString.substring(with: match.range)

                var amount = ""
                var unit = ""
                var name = ""
                var notes = ""

                func field(_ pattern: String) -> String? { firstCapture(pattern, in: liContent, options: []) }

                // Capture the amount span's full inner HTML up to the sibling unit/name/notes span, so WPRM's nested fraction markup (1<span>1/4</span>) isn't truncated to "1" like the old ([^<]+).
                if let rawAmount = field(#"class="wprm-recipe-ingredient-amount"[^>]*>([\s\S]*?)</span>\s*<span[^>]*class="[^"]*wprm-recipe-ingredient-(?:unit|name|notes)"#) {
                    // Normalise spaces around fraction slashes: "1 / 4" → "1/4"
                    amount = inlineText(rawAmount).replacingOccurrences(of: #"\s*/\s*"#, with: "/", options: .regularExpression)
                }
                // Fallback for plain-text amounts with no sibling span (e.g. a bare <span>2</span></li>)
                if amount.isEmpty, let plain = field(#"class="wprm-recipe-ingredient-amount"[^>]*>([^<\s][^<]*)<"#) {
                    amount = plain.trimmingCharacters(in: .whitespaces)
                }
                unit = field(#"class="wprm-recipe-ingredient-unit"[^>]*>([\s\S]*?)</span>"#).map(inlineText) ?? ""
                name = field(#"class="wprm-recipe-ingredient-name"[^>]*>([\s\S]*?)</span>"#).map(inlineText) ?? ""
                notes = field(#"class="wprm-recipe-ingredient-notes[^"]*"[^>]*>([\s\S]*?)</span>"#).map(inlineText) ?? ""

                var fullIngredient = ""
                if !amount.isEmpty {
                    fullIngredient += amount + " "
                }
                if !unit.isEmpty {
                    fullIngredient += unit + " "
                }
                if !name.isEmpty {
                    fullIngredient += name
                }
                if !notes.isEmpty {
                    fullIngredient += ", " + notes
                }

                fullIngredient = decodeHTMLEntities(fullIngredient.trimmingCharacters(in: .whitespaces))

                if !fullIngredient.isEmpty && !ingredients.contains(fullIngredient) {
                    ingredients.append(fullIngredient)
                }
            }
        }

        result.ingredients = ingredients

        var instructions: [String] = []

        let instructionPattern = #"<li[^>]*class="[^"]*wprm-recipe-instruction[^"]*"[^>]*>([\s\S]*?)</li>"#

        if let regex = try? NSRegularExpression(pattern: instructionPattern, options: []) {
            let nsString = html as NSString
            let matches = regex.matches(in: html, options: [], range: NSRange(location: 0, length: nsString.length))

            for match in matches {
                let liContent = nsString.substring(with: match.range)

                let textPattern = #"wprm-recipe-instruction-text[^>]*>([\s\S]*?)</div>"#
                if let textRegex = try? NSRegularExpression(pattern: textPattern, options: []) {
                    let textMatches = textRegex.matches(in: liContent, options: [], range: NSRange(location: 0, length: (liContent as NSString).length))

                    if let textMatch = textMatches.first {
                        let textRange = textMatch.range(at: 1)
                        var instruction = (liContent as NSString).substring(with: textRange)

                        instruction = decodeHTMLEntities(inlineText(instruction)).trimmed

                        if !instruction.isEmpty && instruction.count >= 10 {
                            instructions.append(instruction)
                        }
                    }
                }
            }
        }

        result.instructions = instructions

        // Whole class token only: WPRM also has `wprm-recipe-cuisine-label` ("Cuisine:") and `-container` elements.
        if let cuisine = wprmText(wprmClassPattern("wprm-recipe-cuisine"), in: html) { result.cuisine = cuisineName(cuisine) }
        if let course = wprmText(wprmClassPattern("wprm-recipe-course"), in: html) { result.category = course }

        if result.name != nil && !result.ingredients.isEmpty && !result.instructions.isEmpty {
            return result
        }

        if result.name != nil && !result.ingredients.isEmpty {
            let text = cleanHTML(html)
            let lines = nonBlankLines(text)
            let fallbackInstructions = extractInstructions(from: text, lines: lines)

            if !fallbackInstructions.isEmpty {
                result.instructions = fallbackInstructions
                return result
            }
        }

        return nil
    }

    /// An element whose class list holds exactly `token`, up to its first text: `…class="wprm-recipe-cuisine x">Italian<`.
    static func wprmClassPattern(_ token: String) -> String {
        "class=\"(?:[^\"]*\\s)?\(token)(?:\\s[^\"]*)?\"[^>]*>([^<]+)<"
    }

    /// One cuisine from a page's value: entities decoded, the first named entry of a list ("Italian, Mediterranean"
    /// → "Italian") so the Recipes cuisine filter groups it with other Italian recipes. Course or meal words some
    /// sites put here ("Dinner", "Main Course") are skipped — they'd show as a cuisine and count toward Globetrotter;
    /// nil when nothing is left.
    static func cuisineName(_ raw: String) -> String? {
        decodeHTMLEntities(raw).split(whereSeparator: { $0 == "," || $0 == ";" })
            .lazy
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && !isCourse($0) }
    }

    /// Whether a stored cuisine is only courses ("Dinner", "Lunch/Dinner", "Dinner, Lunch"); blank is not. No entity
    /// decoding: it runs for every recipe read, and the HTML importer behind `decodeHTMLEntities` is slow and main-only.
    static func isCourseOnly(_ stored: String) -> Bool {
        let entries = stored.split(whereSeparator: { $0 == "," || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return !entries.isEmpty && entries.allSatisfy(isCourse)
    }

    /// "Dinner", or a joined value whose every part is a course ("Lunch/Dinner", "Breakfast & Brunch");
    /// "Italian & Sicilian" stays a cuisine.
    private static func isCourse(_ entry: String) -> Bool {
        entry.lowercased()
            .replacingOccurrences(of: " and ", with: "&")
            .split(whereSeparator: { $0 == "/" || $0 == "&" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .allSatisfy(courseWords.contains)
    }

    /// Courses and meals, not cuisines (compared lowercased, trimmed). The share extension compiles this file too.
    private static let courseWords: Set<String> = [
        "breakfast", "brunch", "lunch", "dinner", "supper", "main", "mains", "main course", "main courses",
        "main dish", "main dishes", "entree", "entrée", "entrees", "entrées", "starter", "starters", "appetizer",
        "appetizers", "appetiser", "appetisers", "side", "sides", "side dish", "side dishes", "dessert", "desserts",
        "snack", "snacks", "soup", "soups", "salad", "salads", "drink", "drinks", "beverage", "beverages", "main meal",
        "sweets", "cocktail", "cocktails",
    ]

    /// Text of the first element matching `pattern` (its text in the first `>…<`), entity-decoded and trimmed — one
    /// path for name/cuisine/course so none of them skips decoding ("Caf&eacute;").
    private static func wprmText(_ pattern: String, in html: String) -> String? {
        guard let match = html.range(of: pattern, options: .regularExpression) else { return nil }
        let matched = html[match]
        guard let content = matched.range(of: ">([^<]+)<", options: .regularExpression) else { return nil }
        let text = decodeHTMLEntities(String(matched[content].dropFirst().dropLast())).trimmed
        return text.isEmpty ? nil : text
    }
}
