import Testing
import Foundation
@testable import RecipeFinder

/// Plan my week left open across midnight: the night on screen is over, so the deck moves to the first night from
/// today and a dish is never planned on a past night. Fixed UTC calendar.
@Suite struct PlanDeckMidnightTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        return cal
    }()

    /// Monday 16 Nov 2026 + `offset` days.
    private func day(_ offset: Int) -> Date {
        let monday = cal.date(from: DateComponents(year: 2026, month: 11, day: 16)) ?? Date()
        return cal.date(byAdding: .day, value: offset, to: monday) ?? monday
    }

    /// One minute past midnight on `day(offset)`.
    private func justAfterMidnight(_ offset: Int) -> Date {
        day(offset).addingTimeInterval(60)
    }

    private func recipe(_ name: String) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "0 min", cookingTime: "25 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private func makeDeck(days: [Date], recipes: [RecipeModel]) -> PlanDeck {
        PlanDeck(days: days, recipes: recipes, plannedThisWeek: [], expiringItemNames: [], seed: 7, calendar: cal)
    }

    @Test func pastNightOnScreenMovesToTodaysNight() {
        var deck = makeDeck(days: [day(2), day(3), day(4)], recipes: [recipe("Pasta"), recipe("Curry")])
        #expect(deck.current?.day == day(2))
        let changed = deck.dropPastNights(today: justAfterMidnight(3))
        #expect(changed)
        #expect(deck.current?.day == day(3))
    }

    @Test func sameDayKeepsTheCardOnScreen() {
        var deck = makeDeck(days: [day(2), day(3)], recipes: [recipe("Pasta"), recipe("Curry")])
        let before = deck.current
        let changed = deck.dropPastNights(today: day(2).addingTimeInterval(23 * 3600))
        #expect(!changed)
        #expect(deck.current == before)
    }

    @Test func laterNightOnScreenIsKept() {
        var deck = makeDeck(days: [day(4), day(5)], recipes: [recipe("Pasta"), recipe("Curry")])
        let before = deck.current
        let changed = deck.dropPastNights(today: justAfterMidnight(3))
        #expect(!changed)
        #expect(deck.current == before)
    }

    @Test func skipsEveryNightThatIsOver() {
        var deck = makeDeck(days: [day(1), day(2), day(3), day(4)], recipes: [recipe("Pasta")])
        let changed = deck.dropPastNights(today: justAfterMidnight(3))
        #expect(changed)
        #expect(deck.current?.day == day(3))
        #expect(deck.position.night == 3)
    }

    @Test func dishShownForThePastNightCanComeBackForToday() {
        let pasta = recipe("Pasta")
        var deck = makeDeck(days: [day(2), day(3)], recipes: [pasta])
        #expect(deck.current?.recipe.id == pasta.id)
        deck.dropPastNights(today: justAfterMidnight(3))
        #expect(deck.current?.recipe.id == pasta.id)
        #expect(deck.current?.day == day(3))
    }

    @Test func picksMadeBeforeMidnightAreKept() {
        var deck = makeDeck(days: [day(2), day(3), day(4)], recipes: [recipe("Pasta"), recipe("Curry"), recipe("Stew")])
        deck.plan()
        #expect(deck.current?.day == day(3))
        let changed = deck.dropPastNights(today: justAfterMidnight(4))
        #expect(changed)
        #expect(deck.current?.day == day(4))
        #expect(deck.picks.map(\.day) == [day(2)])
    }

    @Test func counterKeepsTheWeeksNightCount() {
        var deck = makeDeck(days: [day(1), day(2), day(3), day(4)], recipes: [recipe("Pasta")])
        deck.dropPastNights(today: justAfterMidnight(2))
        #expect(deck.position.night == 2)
        #expect(deck.position.of == 4)
    }

    // MARK: - Plan it after midnight

    @Test func planItOnANightThatIsOverPlansNothingAndShowsTonight() {
        var deck = makeDeck(days: [day(2), day(3)], recipes: [recipe("Pasta"), recipe("Curry")])
        let pick = deck.planCurrent(today: justAfterMidnight(3))
        #expect(pick == nil)
        #expect(deck.picks.isEmpty)
        #expect(deck.current?.day == day(3))
    }

    @Test func planItTheSameDayPlansTheCard() throws {
        var deck = makeDeck(days: [day(2), day(3)], recipes: [recipe("Pasta"), recipe("Curry")])
        let card = try #require(deck.current)
        let pick = deck.planCurrent(today: day(2).addingTimeInterval(22 * 3600))
        #expect(pick == PlanDeck.Pick(day: card.day, recipe: card.recipe))
        #expect(deck.picks == [PlanDeck.Pick(day: card.day, recipe: card.recipe)])
        #expect(deck.current?.day == day(3))
    }

    @Test func nightIsOverOnlyAfterItsMidnight() {
        let deck = makeDeck(days: [day(2)], recipes: [recipe("Pasta")])
        #expect(!deck.isNightOver(today: day(2).addingTimeInterval(23 * 3600 + 59 * 60)))
        #expect(deck.isNightOver(today: justAfterMidnight(3)))
    }

    @Test func everyNightOverFinishesTheDeck() {
        var deck = makeDeck(days: [day(2), day(3)], recipes: [recipe("Pasta")])
        let changed = deck.dropPastNights(today: justAfterMidnight(5))
        #expect(changed)
        #expect(deck.isFinished)
        #expect(deck.current == nil)
        #expect(deck.finishedCopy.title == "It's a new day")
        #expect(deck.finishedCopy.message == "Open Plan my week again to plan from tonight.")
    }

    @Test func droppedToTonightThenLeftOpenEndsOnTheUsualCopy() {
        var deck = makeDeck(days: [day(1), day(2), day(3)], recipes: [recipe("Pasta")])
        deck.dropPastNights(today: justAfterMidnight(2))
        deck.skipNight()
        deck.skipNight()
        #expect(deck.isFinished)
        #expect(deck.finishedCopy.title == "That's every dish for now")
    }

        @Test func finishedDeckIsLeftAlone() {
        var deck = makeDeck(days: [day(2)], recipes: [recipe("Pasta")])
        deck.plan()
        #expect(deck.isFinished)
        let changed = deck.dropPastNights(today: justAfterMidnight(5))
        #expect(!changed)
        #expect(deck.picks.count == 1)
    }
}
