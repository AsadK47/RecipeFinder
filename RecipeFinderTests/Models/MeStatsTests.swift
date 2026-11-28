import Foundation
import Testing
@testable import RecipeFinder

/// Me's header line: "15 meals · 4-week streak · 6 badges ›" — what it counts, and the zeros it hides.
@Suite("MeStats")
struct MeStatsTests {

    private func recipe(_ name: String, cookCount: Int = 0, cuisine: String? = nil,
                        category: String = "Main", sample: Bool = false) -> RecipeModel {
        RecipeModel(
            name: name, category: category, difficulty: "Easy", prepTime: "10 min", cookingTime: "20 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: "",
            isSampleRecipe: sample, cookCount: cookCount, cuisine: cuisine
        )
    }

    @Test("the line reads meals, then streak, then badges", arguments: [
        (15, 4, 6, "15 meals · 4-week streak · 6 badges"),
        (1, 1, 1, "1 meal · 1-week streak · 1 badge"),
    ])
    func line(meals: Int, weeks: Int, badges: Int, expected: String) {
        #expect(MeStats.summary(meals: meals, streakWeeks: weeks, badges: badges).text == expected)
    }

    @Test("a zero is left out rather than shown", arguments: [
        (0, 0, 3, "3 badges"),
        (5, 0, 2, "5 meals · 2 badges"),
        (0, 3, 0, "3-week streak"),
    ])
    func zerosHidden(meals: Int, weeks: Int, badges: Int, expected: String) {
        #expect(MeStats.summary(meals: meals, streakWeeks: weeks, badges: badges).text == expected)
    }

    @Test("nothing yet → the line still names where it goes")
    func allZero() {
        let summary = MeStats.summary(meals: 0, streakWeeks: 0, badges: 0)
        #expect(summary.text == "Your badges")
        // Heard as seen: VoiceOver says what the line shows.
        #expect(summary.spoken == "Your badges")
    }

    @Test("negative counts from bad data count as zero")
    func negativesClampToZero() {
        #expect(MeStats.summary(meals: -2, streakWeeks: -1, badges: 4).text == "4 badges")
    }

    @Test("VoiceOver hears each part as a phrase, zeros left out", arguments: [
        (15, 4, 6, "15 meals cooked, 4 week streak, 6 badges earned"),
        (1, 0, 1, "1 meal cooked, 1 badge earned"),
    ])
    func spoken(meals: Int, weeks: Int, badges: Int, expected: String) {
        #expect(MeStats.summary(meals: meals, streakWeeks: weeks, badges: badges).spoken == expected)
    }

    @Test("meals counts every cook, repeats and cooked starter recipes included")
    func mealsCountRepeats() {
        let summary = MeStats.summary(recipes: [recipe("Dal", cookCount: 3), recipe("Soup", cookCount: 2, sample: true),
                                                recipe("Pie")], streakWeeks: 0, badges: 0)
        #expect(summary.meals == 5)
    }

    @Test("the line matches the badge counts for the same library")
    func matchesBadgeMetrics() {
        let recipes = [recipe("Dal", cookCount: 4, cuisine: "Indian"), recipe("Cake", cookCount: 1, category: "Baking")]
        let metrics = BadgeMetrics.from(recipes: recipes, streakWeeks: 6)
        let summary = MeStats.summary(recipes: recipes, streakWeeks: 6, badges: 2)
        #expect(summary.meals == metrics.recipesCooked)
        #expect(summary.streakWeeks == metrics.weeklyStreak)
        #expect(summary.badges == 2)
    }
}
