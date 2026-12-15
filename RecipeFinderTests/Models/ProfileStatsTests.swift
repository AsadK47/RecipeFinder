import Foundation
import Testing
@testable import RecipeFinder

/// Profile's header: the stats row (dinners cooked · weeks in a row · recipes saved) and "Cooking since <Month YYYY>".
@Suite("ProfileStats")
struct ProfileStatsTests {

    private func recipe(_ name: String, cookCount: Int = 0, category: String = "Main", sample: Bool = false,
                        favourite: Bool = false) -> RecipeModel {
        RecipeModel(
            name: name, category: category, difficulty: "Easy", prepTime: "10 min", cookingTime: "20 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: "",
            isFavorite: favourite, isSampleRecipe: sample, cookCount: cookCount
        )
    }

    @Test("the row reads dinners cooked, weeks in a row, recipes saved — in that order")
    func order() {
        let stats = ProfileStats.stats(dinners: 10, streakWeeks: 4, saved: 38)
        #expect(stats.map(\.value) == [10, 4, 38])
        #expect(stats.map(\.label) == ["dinners cooked", "weeks in a row", "recipes saved"])
    }

    @Test("one of a thing reads singular")
    func singular() {
        let stats = ProfileStats.stats(dinners: 1, streakWeeks: 1, saved: 1)
        #expect(stats.map(\.label) == ["dinner cooked", "week in a row", "recipe saved"])
    }

    @Test("a zero is left out rather than shown (Screen rule 6)", arguments: [
        (5, 0, 0, ["dinners cooked"]),
        (0, 3, 0, ["weeks in a row"]),
        (0, 0, 2, ["recipes saved"]),
        (0, 0, 0, []),
        (-2, -1, 0, []),
    ])
    func zerosHidden(dinners: Int, weeks: Int, saved: Int, expected: [String]) {
        #expect(ProfileStats.stats(dinners: dinners, streakWeeks: weeks, saved: saved).map(\.label) == expected)
    }

    @Test("VoiceOver hears the whole row as phrases")
    func spoken() {
        #expect(ProfileStats.spoken(ProfileStats.stats(dinners: 10, streakWeeks: 1, saved: 0))
                == "10 dinners cooked, 1 week in a row")
    }

    @Test("dinners count every cook of a main or soup, repeats and cooked starters included — not cakes")
    func dinnersAreMains() {
        let recipes = [recipe("Dal", cookCount: 3), recipe("Soup", cookCount: 2, category: "Soup", sample: true),
                       recipe("Cake", cookCount: 4, category: "Baking"), recipe("Pie")]
        let stats = ProfileStats.stats(recipes: recipes, streakWeeks: 0)
        #expect(stats.first { $0.id == "dinners" }?.value == 5)
    }

    @Test("an imported dinner counts whatever the source calls the course", arguments: [
        "Dinner", "Main Course", "main dish", " Mains ", "Entrée", "Supper", "SOUP", "Main Meal",
    ])
    func importedCourses(category: String) {
        let stats = ProfileStats.stats(recipes: [recipe("Imported", cookCount: 2, category: category)], streakWeeks: 0)
        #expect(stats.first { $0.id == "dinners" }?.value == 2)
    }

    @Test("not dinners: desserts, sides, breakfasts, drinks", arguments: [
        "Dessert", "Side", "Breakfast", "Drink", "", "Starter", "Lunch", "Snack",
    ])
    func notDinners(category: String) {
        #expect(!RecipeCourse.isDinner(recipe("X", category: category)))
    }

    @Test("a negative cook count from bad data counts as zero")
    func negativeCookCount() {
        let stats = ProfileStats.stats(recipes: [recipe("Dal", cookCount: -3), recipe("Pie", cookCount: 2)],
                                       streakWeeks: 0)
        #expect(stats.first { $0.id == "dinners" }?.value == 2)
    }

    @Test("saved = recipes you added, the Collector badges' count — not starters, hearted or not")
    func savedRecipes() {
        let recipes = [recipe("Mine"), recipe("Starter", sample: true),
                       recipe("Loved starter", sample: true, favourite: true)]
        let stats = ProfileStats.stats(recipes: recipes, streakWeeks: 0)
        #expect(stats.first { $0.id == "saved" }?.value == 1)
        #expect(stats.first { $0.id == "saved" }?.value == BadgeMetrics.from(recipes: recipes, streakWeeks: 0)
            .recipesCollected)
    }

    @Test("the streak is the cook log's weeks in a row")
    func streak() {
        let stats = ProfileStats.stats(recipes: [], streakWeeks: 6)
        #expect(stats.map(\.id) == ["streak"])
        #expect(stats.first?.value == 6)
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }

    @Test("Cooking since names the month of the first cook, in British English")
    func cookingSince() throws {
        let cooks = [try day(2026, 11, 23), try day(2026, 10, 26), try day(2026, 12, 2)]
        #expect(ProfileStats.cookingSince(cookDates: cooks, now: try day(2026, 12, 11), calendar: calendar)
                == "Cooking since October 2026")
    }

    @Test("Cooking since gives the Gregorian year on a Buddhist-calendar phone")
    func cookingSinceGregorianYear() throws {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = calendar.timeZone
        #expect(ProfileStats.cookingSince(cookDates: [try day(2026, 10, 26)], now: try day(2026, 12, 11),
                                          calendar: buddhist) == "Cooking since October 2026")
    }

    @Test("no cook yet (or only a future-dated one) → no line")
    func cookingSinceEmpty() throws {
        #expect(ProfileStats.cookingSince(cookDates: [], calendar: calendar) == nil)
        #expect(ProfileStats.cookingSince(cookDates: [try day(2027, 1, 1)], now: try day(2026, 12, 11),
                                          calendar: calendar) == nil)
    }
}
