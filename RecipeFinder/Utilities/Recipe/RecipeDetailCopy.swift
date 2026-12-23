import Foundation

/// Copy for the recipe detail's timer button, cook-history card and facts card, kept pure so it is tested
/// (`RecipeDetailCopyTests`) rather than buried in view bodies.
enum RecipeDetailCopy {
    static func timerStartTitle(minutes: Int) -> String {
        minutes > 0 ? "Start \(minutes)-min timer" : "Start a timer"
    }

    static func timerStartHint(minutes: Int) -> String {
        minutes > 0 ? "Starts a \(minutes) minute timer" : "Start a cooking timer"
    }

    /// Lengths offered when the recipe has no cook time to start from.
    static let timerPresets = [5, 10, 15, 20, 30, 45, 60, 90, 120]

    static func presetTitle(minutes: Int) -> String {
        guard minutes >= 60, minutes % 60 == 0 else { return "\(minutes) minutes" }
        let hours = minutes / 60
        return hours == 1 ? "1 hour" : "\(hours) hours"
    }

    /// `atLimit` counts ingredients whose Groceries line already holds the most it can; nil when there's nothing to say.
    static func addedToGroceries(count: Int, atLimit: Int = 0) -> String? {
        switch (count, atLimit) {
        case (0, 0): nil
        case (0, _): "\(ingredients(atLimit)) already at the limit in Groceries"
        case (_, 0): "\(ingredients(count)) added to Groceries"
        default: "\(ingredients(count)) added to Groceries, \(atLimit) already at the limit"
        }
    }

    /// The toast for adding a collection, from one result per recipe; nil when there's nothing to say.
    static func addedToGroceries(perRecipe results: [RecipeShoppingList.AddResult]) -> String? {
        let added = results.reduce(0) { $0 + $1.added }
        let atLimit = results.reduce(0) { $0 + $1.atLimit }
        guard added > 0 else { return addedToGroceries(count: 0, atLimit: atLimit) }
        let recipes = results.filter { $0.added > 0 }.count
        let message = "\(ingredients(added)) from \(recipes == 1 ? "1 recipe" : "\(recipes) recipes") added"
        return atLimit > 0 ? "\(message), \(atLimit) already at the limit" : message
    }

    private static func ingredients(_ count: Int) -> String {
        count == 1 ? "1 ingredient" : "\(count) ingredients"
    }

    static let reimportUnreadable = "Couldn't read a recipe from the original text"
    static let reimportUnchanged = "Already matches the original"

    static func cookCount(_ count: Int) -> String {
        count == 0 ? "Not cooked yet" : "Cooked \(count) \(count == 1 ? "time" : "times")"
    }

    /// You rate what you've made, not a recipe you've never tried.
    static func showsRating(cookCount: Int) -> Bool {
        cookCount > 0
    }

    /// Prep + cook as one neutral line: "10 + 50 min", "15 min + 1 hr 30 min", or one time when only one is known;
    /// nil when neither is (Screen rule 6: no empty zeros).
    static func timesLine(prepMinutes: Int, cookMinutes: Int) -> String? {
        let times = [prepMinutes, cookMinutes].filter { $0 > 0 }
        guard !times.isEmpty else { return nil }
        if times.allSatisfy({ $0 < 60 }) {
            return times.map(String.init).joined(separator: " + ") + " min"
        }
        return times.map { DurationFormatter.label(minutes: $0, style: .short) }.joined(separator: " + ")
    }

    /// What VoiceOver reads for the times line, which drops the "prep"/"cook" labels to stay one line.
    static func timesAccessibilityLabel(prepMinutes: Int, cookMinutes: Int) -> String {
        var parts: [String] = []
        if prepMinutes > 0 { parts.append("Prep \(DurationFormatter.label(minutes: prepMinutes))") }
        if cookMinutes > 0 {
            parts.append("\(parts.isEmpty ? "Cook" : "cook") \(DurationFormatter.label(minutes: cookMinutes))")
        }
        guard !parts.isEmpty else { return "No times set" }
        return parts.joined(separator: ", ")
    }

    static func serves(_ servings: Int) -> String {
        "Serves \(servings)"
    }

    /// "×2", "×1.5" beside "Serves N" when this cook is scaled from the recipe's own servings; nil otherwise. Servings
    /// are saved, so without it a recipe scaled last week would read as if those were its amounts.
    static func scaleNote(current: Int, base: Int) -> String? {
        guard base > 0, current != base else { return nil }
        let factor = (Double(current) / Double(base) * 10).rounded() / 10
        let text = factor == factor.rounded() ? String(Int(factor)) : String(factor)
        return "×\(text)"
    }

    /// VoiceOver's value for the stepper: says when the amounts are scaled from the recipe's own servings.
    static func servesValue(current: Int, base: Int) -> String {
        current == base ? serves(current) : "\(serves(current)), recipe serves \(base)"
    }
}
