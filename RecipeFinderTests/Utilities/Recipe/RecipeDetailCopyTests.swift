import Testing
@testable import RecipeFinder

// Characterisation tests: pin the recipe detail's timer, cook-history (slice 2) and facts-card (slice 3) copy before
// those views moved out of RecipeDetailView+Content (Smell Batch A). Strings match what the screen showed before the move.
@Suite struct RecipeDetailCopyTests {

    @Test(arguments: [(30, "Start 30-min timer"), (90, "Start 90-min timer"), (1, "Start 1-min timer"),
                      (0, "Start a timer"), (-5, "Start a timer")])
    func timerStartTitle(minutes: Int, expected: String) {
        #expect(RecipeDetailCopy.timerStartTitle(minutes: minutes) == expected)
    }

    @Test(arguments: [(30, "Starts a 30 minute timer"), (0, "Start a cooking timer"), (-1, "Start a cooking timer")])
    func timerStartHint(minutes: Int, expected: String) {
        #expect(RecipeDetailCopy.timerStartHint(minutes: minutes) == expected)
    }

    @Test(arguments: [(0, "Not cooked yet"), (1, "Cooked 1 time"), (2, "Cooked 2 times"), (12, "Cooked 12 times")])
    func cookCountLabel(count: Int, expected: String) {
        #expect(RecipeDetailCopy.cookCount(count) == expected)
    }

    @Test(arguments: [(0, false), (1, true), (5, true)])
    func ratingShowsOnlyOnceCooked(count: Int, expected: Bool) {
        #expect(RecipeDetailCopy.showsRating(cookCount: count) == expected)
    }

    @Test("A recipe with no cook time offers lengths from a quick boil to a slow braise, shortest first")
    func noCookTimeOffersPresets() {
        let presets = RecipeDetailCopy.timerPresets
        #expect(presets == presets.sorted())
        #expect(presets.first == 5)
        #expect((presets.last ?? 0) >= 120)
    }

    @Test(arguments: [(5, "5 minutes"), (45, "45 minutes"), (60, "1 hour"), (120, "2 hours"), (90, "90 minutes")])
    func presetTitle(minutes: Int, expected: String) {
        #expect(RecipeDetailCopy.presetTitle(minutes: minutes) == expected)
    }

    // Design pass (6): the facts card is one neutral line — "10 + 50 min · Serves 8".
    @Test(arguments: [(10, 50, "10 + 50 min"), (0, 50, "50 min"), (10, 0, "10 min"),
                      (15, 90, "15 min + 1 hr 30 min"), (60, 120, "1 hr + 2 hr"), (45, 60, "45 min + 1 hr")])
    func timesLineReadsPrepPlusCook(prep: Int, cook: Int, expected: String) {
        #expect(RecipeDetailCopy.timesLine(prepMinutes: prep, cookMinutes: cook) == expected)
    }

    @Test func noTimesGiveNoLine() {
        #expect(RecipeDetailCopy.timesLine(prepMinutes: 0, cookMinutes: 0) == nil)
    }

    @Test(arguments: [(10, 50, "Prep 10 minutes, cook 50 minutes"), (0, 50, "Cook 50 minutes"),
                      (90, 0, "Prep 1 hr 30 min"), (0, 0, "No times set")])
    func timesLineSpeaksPrepAndCook(prep: Int, cook: Int, expected: String) {
        #expect(RecipeDetailCopy.timesAccessibilityLabel(prepMinutes: prep, cookMinutes: cook) == expected)
    }

    @Test(arguments: [(1, "Serves 1"), (8, "Serves 8")])
    func servesLabel(servings: Int, expected: String) {
        #expect(RecipeDetailCopy.serves(servings) == expected)
    }

    @Test(arguments: [(4, 4, nil), (8, 4, "×2"), (6, 4, "×1.5"), (1, 3, "×0.3"), (12, 4, "×3"), (5, 0, nil)] as [(Int, Int, String?)])
    func scaleNoteShowsWhenScaled(current: Int, base: Int, expected: String?) {
        #expect(RecipeDetailCopy.scaleNote(current: current, base: base) == expected)
    }

    @Test(arguments: [(4, 4, "Serves 4"), (8, 4, "Serves 8, recipe serves 4")])
    func servesValueSaysWhenScaled(current: Int, base: Int, expected: String) {
        #expect(RecipeDetailCopy.servesValue(current: current, base: base) == expected)
    }

    // Slice 4: grocery and re-import toasts moved out of RecipeDetailView into its +Actions extension.

    @Test(arguments: [(1, "1 ingredient added to Groceries"), (2, "2 ingredients added to Groceries"),
                      (12, "12 ingredients added to Groceries")])
    func batchAddedToast(count: Int, expected: String) {
        #expect(RecipeDetailCopy.addedToGroceries(.init(added: count)) == expected)
    }

    @Test(arguments: [(0, 1, "1 ingredient already at the limit in Groceries"),
                      (0, 3, "3 ingredients already at the limit in Groceries"),
                      (1, 2, "1 ingredient added to Groceries, 2 already at the limit"),
                      (0, 0, nil)] as [(Int, Int, String?)])
    func addedToastNamesWhatIsAtTheLimit(count: Int, atLimit: Int, expected: String?) {
        #expect(RecipeDetailCopy.addedToGroceries(.init(added: count, atLimit: atLimit)) == expected)
    }

    @Test("Spoonfuls of a food already to buy are named as listed, not added",
          arguments: [(.init(added: 8, alreadyListed: 1), "8 ingredients added to Groceries, 1 already listed"),
                      (.init(alreadyListed: 1), "1 ingredient already in Groceries"),
                      (.init(alreadyListed: 2, atLimit: 1), "2 ingredients already in Groceries, 1 already at the limit"),
                      (.init(added: 3, alreadyListed: 2, atLimit: 1),
                       "3 ingredients added to Groceries, 2 already listed, 1 already at the limit")]
              as [(RecipeShoppingList.AddResult, String)])
    func addedToastNamesWhatIsAlreadyListed(result: RecipeShoppingList.AddResult, expected: String) {
        #expect(RecipeDetailCopy.addedToGroceries(result) == expected)
    }

    @Test func collectionToastNamesWhatIsAlreadyListed() {
        let some = RecipeDetailCopy.addedToGroceries(
            perRecipe: [.init(added: 5), .init(added: 3, alreadyListed: 2), .init(alreadyListed: 1)])
        #expect(some == "8 ingredients from 2 recipes added, 3 already listed")
        let none = RecipeDetailCopy.addedToGroceries(perRecipe: [.init(alreadyListed: 2), .init(alreadyListed: 1)])
        #expect(none == "3 ingredients already in Groceries")
    }

    /// Each recipe's (added, at the limit) counts, and the toast.
    typealias CollectionCase = (recipes: [(Int, Int)], toast: String?)

    static let everydayCollections: [CollectionCase] = [
        ([(1, 0)], "1 ingredient from 1 recipe added"),
        ([(7, 0), (5, 0)], "12 ingredients from 2 recipes added"),
        ([], nil),
        ([(0, 0)], nil),
    ]

    static let collectionsAtTheLimit: [CollectionCase] = [
        ([(2, 1), (3, 0)], "5 ingredients from 2 recipes added, 1 already at the limit"),
        ([(2, 0), (0, 1)], "2 ingredients from 1 recipe added, 1 already at the limit"),
        ([(0, 1), (0, 1)], "2 ingredients already at the limit in Groceries"),
        ([(4, 0), (0, 0)], "4 ingredients from 1 recipe added"),
    ]

    private func collectionToast(_ recipes: [(Int, Int)]) -> String? {
        RecipeDetailCopy.addedToGroceries(
            perRecipe: recipes.map { RecipeShoppingList.AddResult(added: $0.0, atLimit: $0.1) }
        )
    }

    @Test(arguments: everydayCollections)
    func collectionToastKeepsItsWording(recipes: [(Int, Int)], toast: String?) {
        #expect(collectionToast(recipes) == toast)
    }

    @Test("A collection's toast names what's at the limit, and counts the recipes that changed the list",
          arguments: collectionsAtTheLimit)
    func collectionToastNamesWhatIsAtTheLimit(recipes: [(Int, Int)], toast: String?) {
        #expect(collectionToast(recipes) == toast)
    }

    @Test func reimportToastsUnchanged() {
        #expect(RecipeDetailCopy.reimportUnreadable == "Couldn't read a recipe from the original text")
        #expect(RecipeDetailCopy.reimportUnchanged == "Already matches the original")
    }
}
