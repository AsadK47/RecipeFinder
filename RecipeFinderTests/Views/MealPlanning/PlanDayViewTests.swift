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
        TestFixtures.recipe(name: name, prepTime: "0 min", cookingTime: "20 min", instructions: ["Cook"])
    }

    private func view(_ plans: [MealPlanModel], recipes: [RecipeModel] = [], isPast: Bool = false,
                      reading: LibraryReading = .read, box: Box = Box()) -> PlanDayView {
        PlanDayView(
            dinnerTitle: "Saturday's dinner", isPast: isPast,
            meals: PlanDay.meals(on: date, plans: plans, recipes: recipes, isPast: isPast),
            reading: reading,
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

    @Test("Every planned meal says the recipes are still loading, not gone", arguments: [MealTime.dinner, .breakfast])
    func aMealBeforeItsRecipeLoadsIsNotGone(mealTime: MealTime) throws {
        let plan = MealPlanModel(recipeId: UUID(), recipeName: "Porridge", date: date, mealTime: mealTime)
        let meal = try view([plan], reading: .loading).inspect()
            .find(viewWithAccessibilityIdentifier: "plan.meal.\(mealTime.rawValue)")
        #expect(try meal.accessibilityHint().string().hasPrefix("Your recipes are still loading."))
    }

    // MARK: - The week's button

    @Test func anUnreadLibraryLoadsAgainFromPlan() throws {
        var tapped: [String] = []
        let action = PlanMainAction(action: .tryAgain, onFill: { tapped.append("fill") }, onTryAgain: { tapped.append("load") })
        _ = try action.inspect().find(text: "Couldn't load your recipes")
        try action.inspect().find(button: "Try again").tap()
        #expect(tapped == ["load"])
    }

    @Test func fillTheWeekWaitsWhileRecipesLoad() throws {
        let button = { (action: PlanWeek.Action) in
            try PlanMainAction(action: action, onFill: {}, onTryAgain: {}).inspect().find(ViewType.Button.self)
        }
        #expect(try button(.waitForRecipes).isDisabled())
        #expect(try !button(.fillTheWeek).isDisabled())
        #expect(try button(.tryingAgain).isDisabled())
        #expect(try !button(.tryAgain).isDisabled())
    }

    /// The spinner hides the title, so the name comes from the label.
    @Test("A waiting button keeps its name for VoiceOver", arguments: [
        (PlanWeek.Action.waitForRecipes, "plan.planMyWeek", "Fill the week for me"),
        (.tryingAgain, "plan.tryingAgain", "Try again")
    ])
    func aWaitingButtonKeepsItsName(action: PlanWeek.Action, id: String, name: String) throws {
        let button = try PlanMainAction(action: action, onFill: {}, onTryAgain: {}).inspect()
            .find(viewWithAccessibilityIdentifier: id)
        #expect(try button.accessibilityLabel().string() == name)
    }
}
