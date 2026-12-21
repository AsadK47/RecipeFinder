import Foundation
import OSLog

/// `AppLogger` isn't compiled into the share extension, so this file builds its own logger.
private let logger = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "com.recipefinder.app", category: "RecipeParser"
)

/// Schema.org JSON-LD parsing for `RecipeParser` — the highest-confidence path (embedded `application/ld+json` Recipe data parsed directly).
extension RecipeParser {

    /// True when the page embeds schema.org Recipe data — drives the in-app browser's "Recipe found ✓" badge.
    static func hasRecipeData(html: String) -> Bool {
        extractJSONLD(from: html) != nil
    }

    static func extractJSONLD(from html: String) -> ParsedRecipe? {
        let pattern = #"<script[^>]*type=["\']application/ld\+json["\'][^>]*>([\s\S]*?)</script>"#

        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }

        let nsString = html as NSString
        let matches = regex.matches(in: html, options: [], range: NSRange(location: 0, length: nsString.length))

        for (index, match) in matches.enumerated() {
            guard match.numberOfRanges > 1 else { continue }

            let jsonRange = match.range(at: 1)
            let jsonString = nsString.substring(with: jsonRange)

            let json: Any
            do {
                json = try JSONSerialization.jsonObject(with: Data(jsonString.utf8))
            } catch {
                // Pages often carry broken JSON-LD beside the good block; skip it and try the next one.
                logger.debug("Skipped malformed JSON-LD block \(index, privacy: .public) of \(matches.count, privacy: .public): \(error)")
                continue
            }

            if let recipe = parseRecipeFromJSON(json) {
                return recipe
            }
        }

        return nil
    }

    /// Match "Recipe" as a bare token or full schema.org URL, case-insensitively — real sites use all these forms.
    private static func isRecipeType(_ item: [String: Any]) -> Bool {
        func matchesRecipe(_ type: String) -> Bool {
            let token = type.split(separator: "/").last.map(String.init) ?? type
            return token.caseInsensitiveCompare("Recipe") == .orderedSame
        }
        if let type = item["@type"] as? String {
            return matchesRecipe(type)
        } else if let types = item["@type"] as? [String] {
            return types.contains(where: matchesRecipe)
        }
        return false
    }

    /// Recursively locate the Recipe node wherever JSON-LD hides it: top-level, in `@graph`, in an array, or under `mainEntity` (Yoast/WordPress shape).
    private static func findRecipeDict(in json: Any) -> [String: Any]? {
        if let dict = json as? [String: Any] {
            if isRecipeType(dict) { return dict }
            if let mainEntity = dict["mainEntity"], let found = findRecipeDict(in: mainEntity) {
                return found
            }
            if let graph = dict["@graph"], let found = findRecipeDict(in: graph) {
                return found
            }
            return nil
        }
        if let array = json as? [Any] {
            for element in array {
                if let found = findRecipeDict(in: element) { return found }
            }
        }
        return nil
    }

    private static func parseRecipeFromJSON(_ json: Any) -> ParsedRecipe? {
        guard let data = findRecipeDict(in: json) else {
            return nil
        }

        var result = ParsedRecipe()
        result.confidence = 0.95

        if let name = data["name"] as? String {
            result.name = decodeHTMLEntities(name.trimmed)
        }

        if let description = data["description"] as? String {
            result.description = decodeHTMLEntities(description.trimmed)
        }

        if let ingredientsArray = data["recipeIngredient"] as? [Any] {
            result.ingredients = ingredientsArray.compactMap { ingredient in
                if let str = ingredient as? String {
                    return decodeHTMLEntities(str.trimmed)
                } else if let dict = ingredient as? [String: Any], let text = dict["text"] as? String {
                    return decodeHTMLEntities(text.trimmed)
                }
                return nil
            }.filter { !$0.isEmpty }
        } else if let single = data["recipeIngredient"] as? String {
            let decoded = decodeHTMLEntities(single.trimmed)
            if !decoded.isEmpty { result.ingredients = [decoded] }
        }

        if let instructionsData = data["recipeInstructions"] as? [Any] {
            result.instructions = flattenInstructionSteps(from: instructionsData)
        } else if let instructionsObject = data["recipeInstructions"] as? [String: Any] {
            result.instructions = flattenInstructionSteps(from: [instructionsObject])
        } else if let instructionsString = data["recipeInstructions"] as? String {
            let steps = instructionsString.components(separatedBy: .newlines)
                .map { decodeHTMLEntities($0.trimmed) }
                .filter { !$0.isEmpty }
            result.instructions = steps
        }

        if let prepTime = data["prepTime"] as? String {
            result.prepTime = parseISO8601Duration(prepTime)
        }

        if let cookTime = data["cookTime"] as? String {
            result.cookTime = parseISO8601Duration(cookTime)
        }

        if let yield = data["recipeYield"] as? String {
            result.servings = extractServingsFromYield(yield)
        } else if let yieldInt = data["recipeYield"] as? Int {
            result.servings = plausibleServings(yieldInt)
        } else if let yieldArray = data["recipeYield"] as? [Any], let first = yieldArray.first {
            if let str = first as? String {
                result.servings = extractServingsFromYield(str)
            } else if let num = first as? Int {
                result.servings = plausibleServings(num)
            }
        }

        if let category = data["recipeCategory"] as? String {
            result.category = category
        } else if let categoryArray = data["recipeCategory"] as? [String], let first = categoryArray.first {
            result.category = first
        }

        if let cuisine = data["recipeCuisine"] as? String {
            applyCuisine(cuisine, to: &result)
        } else if let cuisineArray = data["recipeCuisine"] as? [String] {
            applyCuisine(cuisineArray.joined(separator: ","), to: &result)
        }

        if let imageString = data["image"] as? String {
            result.imageURL = imageString
        } else if let imageDict = data["image"] as? [String: Any], let url = imageDict["url"] as? String {
            result.imageURL = url
        } else if let imageArray = data["image"] as? [Any] {
            if let first = imageArray.first as? String {
                result.imageURL = first
            } else if let first = imageArray.first as? [String: Any], let url = first["url"] as? String {
                result.imageURL = url
            }
        }

        // Return if we have at minimum a name + ingredients (instructions are a bonus)
        if result.name != nil && !result.ingredients.isEmpty {
            return result
        }

        return nil
    }

    /// Recursively extracts step strings from `recipeInstructions`, handling flat `HowToStep` arrays, `HowToSection` containers, and mixed nesting without collapsing step boundaries.
    private static func flattenInstructionSteps(from items: [Any]) -> [String] {
        var steps: [String] = []
        for item in items {
            if let str = item as? String {
                let decoded = decodeHTMLEntities(str.trimmed)
                if !decoded.isEmpty { steps.append(decoded) }
            } else if let dict = item as? [String: Any] {
                let typeStr: String
                if let t = dict["@type"] as? String {
                    typeStr = t
                } else if let ts = dict["@type"] as? [String] {
                    typeStr = ts.first ?? ""
                } else {
                    typeStr = ""
                }

                if typeStr == "HowToSection", let subItems = dict["itemListElement"] as? [Any] {
                    steps.append(contentsOf: flattenInstructionSteps(from: subItems))
                } else if let text = dict["text"] as? String {
                    // HowToStep (or any dict with a "text" field). Keep any non-empty step — these are
                    // author-marked instructions, so a short one ("Serve hot.", "Stir.") is real, not noise.
                    let decoded = decodeHTMLEntities(text.trimmed)
                    if !decoded.isEmpty { steps.append(decoded) }
                } else if let subItems = dict["itemListElement"] as? [Any] {
                    // Generic itemListElement fallback (unknown @type)
                    steps.append(contentsOf: flattenInstructionSteps(from: subItems))
                }
            }
        }
        return steps
    }

    static func parseISO8601Duration(_ duration: String) -> Int? {
        // Full ISO-8601 duration (date + time parts); date part needed for forms like "P0DT0H30M" that a "PT"-only pattern dropped. Seconds matched but ignored for whole minutes.
        let pattern = #"^P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$"#

        let trimmed = duration.trimmed
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return nil
        }

        let nsString = trimmed as NSString
        guard let match = regex.firstMatch(in: trimmed, options: [], range: NSRange(location: 0, length: nsString.length)) else {
            return nil
        }

        func value(at index: Int) -> Int {
            guard index < match.numberOfRanges else { return 0 }
            let range = match.range(at: index)
            guard range.location != NSNotFound else { return 0 }
            // Clamp so a garbage duration (e.g. "P916000000000000W") can't overflow the minute arithmetic below.
            return min(Int(nsString.substring(with: range)) ?? 0, 1_000_000)
        }

        let weeks = value(at: 1)
        let days = value(at: 2)
        let hours = value(at: 3)
        let minutes = value(at: 4)

        let totalMinutes = ((weeks * 7 + days) * 24 + hours) * 60 + minutes
        return totalMinutes > 0 ? totalMinutes : nil
    }

    static func extractServingsFromYield(_ yieldString: String) -> Int? {
        let pattern = #"(\d+)"#
        if let range = yieldString.range(of: pattern, options: .regularExpression),
           let servings = Int(yieldString[range]) {
            return plausibleServings(servings)
        }
        return nil
    }
}
