import Foundation

/// Me's header line under the name: "15 meals · 4-week streak · 6 badges". Each count lives here once on Me, so the
/// cookbook, taste and story cards don't repeat it.
struct MeSummary: Equatable {
    let meals: Int
    let streakWeeks: Int
    let badges: Int
    /// The visible line; zeros are left out (Screen rule 6).
    let text: String
    /// The same counts as phrases for VoiceOver, which reads "·" as nothing and "4-week" oddly.
    let spoken: String
}

/// Counts for Me's header — meals cooked and the week streak come from the same metrics the badges use, so the
/// header and the badge progress never disagree. "Meals", not "dinners": every cook counts, desserts and lunches
/// too. Pure so the wording is pinned by tests.
enum MeStats {
    static func summary(recipes: [RecipeModel], streakWeeks: Int, badges: Int) -> MeSummary {
        let metrics = BadgeMetrics.from(recipes: recipes, streakWeeks: streakWeeks)
        return summary(meals: metrics.recipesCooked, streakWeeks: metrics.weeklyStreak, badges: badges)
    }

    static func summary(meals: Int, streakWeeks: Int, badges: Int) -> MeSummary {
        let meals = max(meals, 0)
        let weeks = max(streakWeeks, 0)
        let badges = max(badges, 0)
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
        if badges > 0 {
            shown.append(badges == 1 ? "1 badge" : "\(badges) badges")
            spoken.append(badges == 1 ? "1 badge earned" : "\(badges) badges earned")
        }
        return MeSummary(
            meals: meals, streakWeeks: weeks, badges: badges,
            text: shown.isEmpty ? "Your badges" : shown.joined(separator: " · "),
            spoken: spoken.isEmpty ? "No badges yet" : spoken.joined(separator: ", ")
        )
    }
}
