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
        if let course = wprmText(wprmClassPattern("wprm-recipe-course"), in: html) { result.category = course }
        if let cuisine = wprmText(wprmClassPattern("wprm-recipe-cuisine"), in: html) { applyCuisine(cuisine, to: &result) }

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

    /// A page's cuisine value sorted (owner #40): the first real cuisine, diet words as tags, the first course word.
    struct CuisineFields: Equatable {
        var cuisine: String?
        var dietTags: [String] = []
        var course: String?
    }

    /// Splits a cuisine value ("Vegetarian, Christmas, Italian, Mediterranean") into its parts, entities decoded. The
    /// first named cuisine stays so the Recipes filter groups it; course words ("Dinner") and occasions or descriptors
    /// ("Christmas", "Comfort Food", "Healthy") would show as a cuisine and count toward Globetrotter, so they don't.
    static func cuisineFields(_ raw: String) -> CuisineFields {
        var fields = CuisineFields()
        for entry in entries(of: decodeHTMLEntities(raw)) {
            if let tags = dietTags(entry) {
                for tag in tags where !fields.dietTags.contains(tag) { fields.dietTags.append(tag) }
            } else if isCourse(entry) {
                if fields.course == nil { fields.course = entry }
            } else if !isNotACuisine(entry), fields.cuisine == nil {
                fields.cuisine = entry
            }
        }
        return fields
    }

    static func cuisineName(_ raw: String) -> String? { cuisineFields(raw).cuisine }

    /// Sets cuisine and diet tags from a page's cuisine value; a course word fills the category only when the page
    /// gave none.
    static func applyCuisine(_ raw: String, to result: inout ParsedRecipe) {
        let fields = cuisineFields(raw)
        result.cuisine = fields.cuisine
        result.dietTags = fields.dietTags
        if result.category?.trimmed.isEmpty ?? true, let course = fields.course { result.category = course }
    }

    /// Whether a stored cuisine holds no cuisine at all, only courses, diets or occasions ("Dinner", "Lunch/Dinner",
    /// "Vegetarian, Christmas"); blank is not. No entity decoding: it runs for every recipe read, and the HTML
    /// importer behind `decodeHTMLEntities` is slow and main-only.
    static func isNonCuisineOnly(_ stored: String) -> Bool {
        let parts = entries(of: stored)
        return !parts.isEmpty && parts.allSatisfy { dietTags($0) != nil || isCourse($0) || isNotACuisine($0) }
    }

    private static func entries(of value: String) -> [String] {
        value.split(whereSeparator: { $0 == "," || $0 == ";" })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /// "Dinner", or a joined value whose every part is a course ("Lunch/Dinner", "Breakfast & Brunch");
    /// "Italian & Sicilian" stays a cuisine.
    private static func isCourse(_ entry: String) -> Bool { allParts(of: entry, in: courseWords) }

    /// Occasions and descriptors ("Christmas", "Quick & Easy", "Comfort Food", "Fusion").
    private static func isNotACuisine(_ entry: String) -> Bool { allParts(of: entry, in: nonCuisineWords) }

    private static func allParts(of entry: String, in words: Set<String>) -> Bool {
        parts(of: entry).allSatisfy(words.contains)
    }

    /// An entry's lowercased parts, split where pages join two values ("Lunch/Dinner", "Vegan & Gluten Free").
    private static func parts(of entry: String) -> [String] {
        entry.lowercased()
            .replacingOccurrences(of: " and ", with: "&")
            .split(whereSeparator: { $0 == "/" || $0 == "&" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// The diet tags an entry names when every part is a diet ("Vegan & Gluten-Free" → "Vegan", "Gluten Free"), else nil.
    private static func dietTags(_ entry: String) -> [String]? {
        let tags = parts(of: entry).map { dietWords[$0.replacingOccurrences(of: "-", with: " ")
            .split(separator: " ").joined(separator: " ")] }
        guard !tags.isEmpty, tags.allSatisfy({ $0 != nil }) else { return nil }
        return tags.compactMap { $0 }
    }

    /// Diets a page may file as a cuisine, keyed lowercased with hyphens as spaces; values are spelt as the editor's
    /// suggested tags ("Gluten Free", `NotesStepView`) so one diet is one tag facet. "Plant-based" is left out: it
    /// allows honey or eggs, so it can't stand for Vegan.
    private static let dietWords: [String: String] = [
        "vegetarian": "Vegetarian", "veggie": "Vegetarian", "vegan": "Vegan",
        "gluten free": "Gluten Free", "dairy free": "Dairy Free", "nut free": "Nut Free", "low carb": "Low Carb",
        "keto": "Keto", "ketogenic": "Keto",
    ]

    /// Occasions, seasons and descriptors pages put in their cuisine (compared lowercased, trimmed).
    private static let nonCuisineWords: Set<String> = [
        "healthy", "comfort food", "comfort", "fusion", "christmas", "easter", "thanksgiving", "halloween", "holiday",
        "holidays", "new year", "new year's eve", "valentine's day", "party", "party food", "summer", "winter",
        "autumn", "fall", "spring", "easy", "quick", "weeknight", "family", "family friendly", "kid friendly",
        "budget", "game day", "picnic", "international", "world", "other", "plant based", "plant-based",
    ]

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
