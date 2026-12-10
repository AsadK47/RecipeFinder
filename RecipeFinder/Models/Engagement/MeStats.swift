import Foundation

/// The Settings tab's header line under the name: "15 meals · 4-week streak". Badges have their own row near the bottom of the profile
/// (vision reset 2026-11-29), so the count is said there, once.
struct MeSummary: Equatable {
    let meals: Int
    let streakWeeks: Int
    /// The visible line; zeros are left out, and nothing yet is empty, so the header shows no line (Screen rule 6).
    let text: String
    /// The same counts as phrases for VoiceOver, which reads "·" as nothing and "4-week" oddly.
    let spoken: String

    var isEmpty: Bool { text.isEmpty }
}

/// Counts for the Settings tab's header — meals cooked and the week streak come from the same metrics the badges use, so the
/// header and the badge progress never disagree. "Meals", not "dinners": every cook counts, desserts and lunches
/// too. Pure so the wording is pinned by tests.
enum MeStats {
    static func summary(recipes: [RecipeModel], streakWeeks: Int) -> MeSummary {
        let metrics = BadgeMetrics.from(recipes: recipes, streakWeeks: streakWeeks)
        return summary(meals: metrics.recipesCooked, streakWeeks: metrics.weeklyStreak)
    }

    static func summary(meals: Int, streakWeeks: Int) -> MeSummary {
        let meals = max(meals, 0)
        let weeks = max(streakWeeks, 0)
        var shown: [String] = []
        var spoken: [String] = []
        if meals > 0 {
            shown.append(meals == 1 ? "1 meal" : "\(meals) meals")
            spoken.append(meals == 1 ? "1 meal cooked" : "\(meals) meals cooked")
        }
        if weeks > 0 {
            shown.append("\(weeks)-week streak")
            spoken.append("\(weeks) week streak")
        }
        return MeSummary(
            meals: meals, streakWeeks: weeks,
            text: shown.joined(separator: " · "), spoken: spoken.joined(separator: ", ")
        )
    }
}
