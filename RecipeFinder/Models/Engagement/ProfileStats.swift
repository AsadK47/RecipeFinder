import Foundation

/// One number in Profile's stats row: the value big, the label small (Screen rule 8).
struct ProfileStat: Equatable, Identifiable {
    let id: String
    let value: Int
    let label: String

    var spoken: String { "\(value) \(label)" }
}

/// Profile's header (owner 2026-12-10 redesign): one stats row — dinners cooked · weeks in a row · recipes saved — and
/// "Cooking since <Month YYYY>". Dinners, not meals (owner's word; the app's success measure is dinners cooked,
/// PRODUCT.md), so a cake doesn't count; the cooking story's "meals cooked" milestones and the streak still count
/// every cook. Pure so the wording is pinned by tests.
enum ProfileStats {
    static func stats(recipes: [RecipeModel], streakWeeks: Int) -> [ProfileStat] {
        let dinners = recipes.filter(isDinner).reduce(0) { $0 + max($1.cookCount, 0) }
        // Saved = recipes you added — the same count as the Collector badges, so Profile and Badges agree (rule 4).
        let saved = recipes.filter { !$0.isSampleRecipe }.count
        return stats(dinners: dinners, streakWeeks: streakWeeks, saved: saved)
    }

    /// Imports keep the source's course name ("Dinner", "Main Course"), so a dinner is any of these, not only the
    /// bundled "Main" / "Soup" (challenger 2026-12-11: imported dinners counted 0).
    static let dinnerCourses: Set<String> = [
        "main", "mains", "main course", "main courses", "main dish", "main dishes", "dinner", "dinners", "supper",
        "entree", "entrée", "entrees", "entrées", "soup", "soups",
    ]

    static func isDinner(_ recipe: RecipeModel) -> Bool {
        dinnerCourses.contains(recipe.category.nameKey)
    }

    /// Zeros are left out (Screen rule 6), so a new cook sees no row at all.
    static func stats(dinners: Int, streakWeeks: Int, saved: Int) -> [ProfileStat] {
        [
            ProfileStat(id: "dinners", value: dinners, label: dinners == 1 ? "dinner cooked" : "dinners cooked"),
            ProfileStat(id: "streak", value: streakWeeks,
                        label: streakWeeks == 1 ? "week in a row" : "weeks in a row"),
            ProfileStat(id: "saved", value: saved, label: saved == 1 ? "recipe saved" : "recipes saved"),
        ].filter { $0.value > 0 }
    }

    /// The row as one VoiceOver phrase: "10 dinners cooked, 4 weeks in a row, 38 recipes saved".
    static func spoken(_ stats: [ProfileStat]) -> String {
        stats.map(\.spoken).joined(separator: ", ")
    }

    /// "Cooking since October 2026" from the first recorded cook; nil before one (a future-dated cook from a wrong
    /// clock doesn't count). British English month names whatever the device language, like the rest of the copy.
    static func cookingSince(cookDates: [Date], now: Date = Date(), calendar: Calendar = .current) -> String? {
        guard let first = cookDates.filter({ $0 <= now }).min() else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "LLLL yyyy"
        return "Cooking since " + formatter.string(from: first)
    }
}
