import Testing
import SwiftUI
import ViewInspector
@testable import RecipeFinder

/// Plan's picked day (owner 2026-12-07, option A): every planned meal is on show and named with no tap, a free dinner
/// is one tap to the picker, and a past day offers nothing to fill.
@MainActor
@Suite struct PlanDayViewTests {

    /// Single-threaded under `@MainActor`; holds the meal an Add asked for.
    private final class Box: @unchecked Sendable { var added: MealTime? }

    private let date = Date(timeIntervalSince1970: 1_795_000_000)

    private func recipe(_ name: String) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "0 min", cookingTime: "20 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private func view(_ plans: [MealPlanModel], recipes: [RecipeModel] = [], isPast: Bool = false,
                      box: Box = Box()) -> PlanDayView {
        PlanDayView(
            dinnerTitle: "Saturday's dinner", isPast: isPast,
            meals: PlanDay.meals(on: date, plans: plans, recipes: recipes, isPast: isPast),
            onOpen: { _ in }, onCook: { _ in }, onAdd: { box.added = $0 }, onMoveTo: { _ in },
            onToggleRecurring: { _ in }, onEditReminder: { _ in }, onRemoveReminder: { _ in }, onTakeOff: { _ in }
        )
    }

    @Test func aPlannedBreakfastIsNamedOnTheDay() throws {
        let porridge = recipe("Porridge")
        let plan = MealPlanModel(recipeId: porridge.id, recipeName: porridge.name, date: date, mealTime: .breakfast)
        let row = try view([plan], recipes: [porridge]).inspect().find(viewWithAccessibilityIdentifier: "plan.meal.Breakfast")
        #expect(try row.accessibilityLabel().string() == "Breakfast · Porridge")
    }

    @Test func aFreeDinnerOpensThePickerForDinner() throws {
        let box = Box()
        try view([], box: box).inspect().find(viewWithAccessibilityIdentifier: "plan.add.Dinner").button().tap()
        #expect(box.added == .dinner)
    }

    @Test func aFreeLunchOpensThePickerForLunch() throws {
        let box = Box()
        try view([], box: box).inspect().find(viewWithAccessibilityIdentifier: "plan.add.Lunch").button().tap()
        #expect(box.added == .lunch)
    }

    @Test func aPastDayOffersNothingToFill() throws {
        let inspected = try view([], isPast: true).inspect()
        #expect((try? inspected.find(viewWithAccessibilityIdentifier: "plan.add.Dinner")) == nil)
        #expect((try? inspected.find(viewWithAccessibilityIdentifier: "plan.add.Breakfast")) == nil)
        _ = try inspected.find(text: "No dinner")
    }
}
