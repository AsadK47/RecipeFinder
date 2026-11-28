import Testing
@testable import RecipeFinder

/// My recipes rows: name and time, difficulty only when it isn't Basic (design pass, Recipes tab).
@Suite struct RecipeRowFactsTests {

    private func recipe(difficulty: String, prep: String = "10 min", cook: String = "20 min") -> RecipeModel {
        RecipeModel(
            name: "Dal", category: "Main", difficulty: difficulty, prepTime: prep, cookingTime: cook, baseServings: 2,
            ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    @Test("Basic (and its import words) shows no difficulty", arguments: ["Basic", "Easy", "easy", "Beginner"])
    func basicIsHidden(difficulty: String) {
        #expect(RecipeRowFacts(recipe: recipe(difficulty: difficulty)).difficulty == nil)
    }

    @Test("harder levels show the app's own word", arguments: [
        ("Intermediate", "Intermediate"), ("Medium", "Intermediate"), ("Expert", "Expert"), ("Hard", "Expert")
    ])
    func harderLevelsShow(difficulty: String, expected: String) {
        #expect(RecipeRowFacts(recipe: recipe(difficulty: difficulty)).difficulty == expected)
    }

    @Test("a label that names no level isn't shown as a made-up level", arguments: ["", "Unknown", "Serves 4"])
    func unknownIsHidden(difficulty: String) {
        #expect(RecipeRowFacts(recipe: recipe(difficulty: difficulty)).difficulty == nil)
    }

    @Test func timeIsTheTotal() {
        let facts = RecipeRowFacts(recipe: recipe(difficulty: "Basic"))
        #expect(facts.time == DurationFormatter.label(minutes: 30))
    }

    @Test func noKnownTimeShowsNoTime() {
        #expect(RecipeRowFacts(recipe: recipe(difficulty: "Basic", prep: "", cook: "")).time == nil)
    }

    @Test func voiceOverReadsWhatTheRowShows() {
        let facts = RecipeRowFacts(recipe: recipe(difficulty: "Expert"))
        #expect(facts.accessibilityLabel(name: "Dal") == "Dal, \(DurationFormatter.label(minutes: 30)), Expert")
        let plain = RecipeRowFacts(recipe: recipe(difficulty: "Basic", prep: "", cook: ""))
        #expect(plain.accessibilityLabel(name: "Dal") == "Dal")
    }
}
