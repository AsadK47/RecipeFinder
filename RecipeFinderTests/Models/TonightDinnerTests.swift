import Testing
import Foundation
@testable import RecipeFinder

/// Discover's one slim line ("Tonight: X · Cook"): tonight's planned dinner while it's still to cook.
@Suite struct TonightDinnerTests {

    private let cal = Calendar.current
    private let now = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: Date()) ?? Date()

    private func recipe(_ name: String, lastCookedAt: Date? = nil) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "10 min", cookingTime: "20 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: "",
            lastCookedAt: lastCookedAt
        )
    }

    private func plan(_ recipe: RecipeModel, _ time: MealTime = .dinner, completed: Bool = false) -> MealPlanModel {
        MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: now, mealTime: time, isCompleted: completed)
    }

    @Test func aPlannedDinnerShows() {
        let dal = recipe("Dal")
        #expect(TonightDinner.toCook(plans: [plan(dal)], recipes: [dal], calendar: cal) == dal)
    }

    @Test func nothingPlannedShowsNothing() {
        #expect(TonightDinner.toCook(plans: [], recipes: [recipe("Dal")], calendar: cal) == nil)
    }

    @Test(arguments: [MealTime.breakfast, .lunch])
    func otherMealsAreNotTonight(time: MealTime) {
        let oats = recipe("Oats")
        #expect(TonightDinner.toCook(plans: [plan(oats, time)], recipes: [oats], calendar: cal) == nil)
    }

    @Test func aTickedDinnerIsDone() {
        let dal = recipe("Dal")
        #expect(TonightDinner.toCook(plans: [plan(dal, completed: true)], recipes: [dal], calendar: cal) == nil)
    }

    /// Cooked from the recipe page without Made it on the plan still counts, matching Plan.
    @Test func aDinnerCookedTodayIsDone() {
        let dal = recipe("Dal", lastCookedAt: now)
        #expect(TonightDinner.toCook(plans: [plan(dal)], recipes: [dal], calendar: cal) == nil)
    }

    @Test func aPlanWhoseRecipeIsGoneHasNothingToCook() {
        let gone = recipe("Gone")
        #expect(TonightDinner.toCook(plans: [plan(gone)], recipes: [recipe("Other")], calendar: cal) == nil)
    }

    @Test func theOpenDinnerWinsOverACookedOne() {
        let done = recipe("Done", lastCookedAt: now), open = recipe("Open")
        #expect(TonightDinner.toCook(plans: [plan(done), plan(open)], recipes: [done, open], calendar: cal) == open)
    }
}
