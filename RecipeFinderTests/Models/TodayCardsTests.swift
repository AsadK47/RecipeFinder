import Testing
import Foundation
@testable import RecipeFinder

/// Design pass — Today (owner 2026-11-28): one context card under the hero (Prep ahead > Use it up > Plan tomorrow)
/// and one add card for a new cook, so Today fits one screen.
@Suite struct TodayCardsTests {

    private static func makeRecipe(_ name: String) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private func recipe(_ name: String) -> RecipeModel { Self.makeRecipe(name) }

    // Stored, not computed: each RecipeModel gets a fresh id, so a computed nudge never equals itself.
    private let prep = TodayNudge.prepAhead(PrepAheadNudge(recipe: TodayCardsTests.makeRecipe("Tikka"), mealTime: .dinner, cue: "Marinate"))
    private let useSoon = TodayNudge.useSoon(
        UseSoonPair(itemNames: ["Lemons"], daysLeft: 1, when: "tomorrow", recipe: TodayCardsTests.makeRecipe("Lemon pasta"))
    )

    // MARK: Context card

    @Test func prepAheadBeatsPlanTomorrow() {
        #expect(TodayContextCard.pick(nudge: prep, planTomorrow: recipe("Pie"), isNewUser: false) == .nudge(prep))
    }

    @Test func useItUpBeatsPlanTomorrow() {
        #expect(TodayContextCard.pick(nudge: useSoon, planTomorrow: recipe("Pie"), isNewUser: false) == .nudge(useSoon))
    }

    @Test func planTomorrowShowsWhenNothingIsPressing() {
        let pie = recipe("Pie")
        #expect(TodayContextCard.pick(nudge: nil, planTomorrow: pie, isNewUser: false) == .planTomorrow(pie))
    }

    @Test func aNewCookIsNotAskedToPlanTomorrowBeforeTheirFirstRecipe() {
        #expect(TodayContextCard.pick(nudge: nil, planTomorrow: recipe("Sample pie"), isNewUser: true) == nil)
    }

    @Test func nothingToShowMeansNoCard() {
        #expect(TodayContextCard.pick(nudge: nil, planTomorrow: nil, isNewUser: false) == nil)
    }

    // MARK: Add card

    @Test func aCopiedLinkIsTheNewCooksOneAddCard() {
        #expect(TodayAddCard.pick(clipboardOffered: true, isNewUser: true) == .clipboard)
    }

    @Test func aNewCookWithoutALinkGetsTheFirstRecipeCard() {
        #expect(TodayAddCard.pick(clipboardOffered: false, isNewUser: true) == .firstRecipe)
    }

    @Test func aReturningCookSeesACopiedLinkOnly() {
        #expect(TodayAddCard.pick(clipboardOffered: true, isNewUser: false) == .clipboard)
        #expect(TodayAddCard.pick(clipboardOffered: false, isNewUser: false) == nil)
    }
}
