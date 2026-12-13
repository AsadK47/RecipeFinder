import Testing
import Foundation
@testable import RecipeFinder

/// One-tap common dislikes (owner #29): which chip a typed word is, the other names each chip skips and the
/// near-misses it leaves in, toggling, and the matcher leaving recipes out through them.
@Suite("CommonDislike")
struct CommonDislikeTests {

    private static func names(_ dislike: String, in line: String) -> Bool {
        CommonDislike.matches(dislike: dislike, line: CommonDislike.Line(line))
    }

    private static func recipe(_ name: String, _ ingredients: [String]) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "10 minutes", cookingTime: "20 minutes",
            baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    @Test("the seven chips, in the owner's order")
    func chips() {
        #expect(CommonDislike.allCases.map(\.title)
            == ["Mushrooms", "Coriander", "Olives", "Blue cheese", "Anchovies", "Aubergine", "Spicy"])
    }

    @Test("a typed word is its chip, any case or number", arguments: [
        ("mushroom", CommonDislike.mushrooms as CommonDislike?),
        ("  Mushrooms ", .mushrooms),
        ("BLUE CHEESE", .blueCheese),
        ("anchovy", .anchovies),
        ("olive", .olives),
        ("spicy", .spicy),
        ("cheese", nil),
        ("blue", nil),
        ("capers", nil),
        ("olive oil", nil),
        ("coriander seeds", nil),
        ("", nil)
    ])
    func typedWord(text: String, expected: CommonDislike?) {
        #expect(CommonDislike(dislike: text) == expected)
    }

    @Test("a chip skips the other names a recipe uses", arguments: [
        ("Coriander", "fresh cilantro, chopped"),
        ("Coriander", "a handful of coriander leaves"),
        ("Aubergine", "2 eggplants"),
        ("Aubergine", "baby aubergines"),
        ("Mushrooms", "dried porcini"),
        ("Mushrooms", "chestnut mushrooms"),
        ("Blue cheese", "crumbled Stilton"),
        ("Blue cheese", "gorgonzola dolce"),
        ("Olives", "pitted kalamata olives"),
        ("Olives", "black olive tapenade"),
        ("Anchovies", "anchovy fillets"),
        ("Spicy", "2 green chillies"),
        ("Spicy", "1 tsp cayenne pepper"),
        ("Spicy", "scotch bonnet, deseeded"),
        ("Spicy", "spicy sausage"),
        ("Spicy", "1 tbsp Sichuan peppercorns")
    ])
    func otherNames(dislike: String, line: String) {
        #expect(Self.names(dislike, in: line))
    }

    @Test("a chip leaves in what isn't it", arguments: [
        ("Olives", "2 tbsp extra virgin olive oil"),
        ("Coriander", "1 tsp ground coriander"),
        ("Coriander", "coriander seeds, toasted"),
        ("Spicy", "sweet chilli sauce, to serve"),
        ("Spicy", "1 tsp Kashmiri chilli powder"),
        ("Spicy", "1 tsp Kashmiri red chilli powder"),
        ("Spicy", "sriracha sauce, optional"),
        ("Spicy", "red pepper flakes, to serve"),
        ("Mushrooms", "button onions"),
        ("Blue cheese", "cheddar cheese"),
        ("Aubergine", "courgette")
    ])
    func nearMisses(dislike: String, line: String) {
        #expect(!Self.names(dislike, in: line))
    }

    @Test("a near-miss doesn't hide the real thing on the same line")
    func nearMissAndRealThing() {
        #expect(Self.names("Olives", in: "olive oil and green olives"))
        #expect(Self.names("Coriander", in: "ground coriander and fresh coriander leaves"))
    }

    @Test("a near-miss never spans a comma", arguments: [
        ("Olives", "black olives, oil-cured"),
        ("Coriander", "coriander, seeds from 1 pomegranate"),
        ("Spicy", "sweet, chilli-glazed carrots")
    ])
    func commaSplitsNearMiss(dislike: String, line: String) {
        #expect(Self.names(dislike, in: line))
        #expect(!FoodPreferenceMatcher.fits(Self.recipe("Dinner", [line]), FoodPreferences(dislikes: [dislike])))
    }

    @Test("a line splits into its clauses")
    func clauses() {
        #expect(CommonDislike.clauses(of: "olives, oil-cured (pitted)") == [["olives"], ["oil", "cured"], ["pitted"]])
        #expect(CommonDislike.clauses(of: " , ").isEmpty)
    }

    @Test("taking a phrase out leaves a gap, so its neighbours don't join up")
    func removingLeavesGap() {
        let words = IngredientWordMatcher.words(in: "blue olive oil cheese")
        #expect(CommonDislike.removing(["olive oil"], from: words) == ["blue", "", "cheese"])
        #expect(!CommonDislike.matches(dislike: "Blue cheese", textWords: words))
    }

    @Test("a typed dislike that isn't a chip matches its own words")
    func typedOther() {
        #expect(Self.names("capers", in: "1 tbsp capers"))
        #expect(!Self.names("ham", in: "graham crackers"))
    }

    @Test("tapping a chip adds its word, tapping again removes every spelling")
    func toggle() {
        var prefs = FoodPreferences(dislikes: ["capers"])
        prefs.toggleDislike(.blueCheese)
        #expect(prefs.dislikes == ["capers", "Blue cheese"])
        #expect(prefs.dislikes(.blueCheese))
        prefs.toggleDislike(.blueCheese)
        #expect(prefs.dislikes == ["capers"])

        var typed = FoodPreferences(dislikes: ["mushroom", "Mushrooms", "olives"])
        #expect(typed.dislikes(.mushrooms))
        typed.toggleDislike(.mushrooms)
        #expect(typed.dislikes == ["olives"])
        #expect(!typed.dislikes(.mushrooms))
    }

    @Test("typing a chip's word while the chip is on adds nothing, so the summary names it once")
    func typedChipWordOnce() {
        var prefs = FoodPreferences()
        prefs.toggleDislike(.mushrooms)
        let added = prefs.addDislike("mushroom")
        #expect(!added)
        #expect(prefs.dislikes == ["Mushrooms"])
        #expect(prefs.summary == "Without: mushrooms")
        let olive = prefs.addDislike("olive")
        #expect(olive)
        #expect(prefs.dislikes(.olives))
    }

    @Test("typed words that are chips show on the chips, not twice")
    func otherDislikes() {
        let prefs = FoodPreferences(dislikes: ["mushroom", "capers", "Spicy", "liver"])
        #expect(prefs.otherDislikes == ["capers", "liver"])
        #expect(prefs.cleanDislikes.count == 4)
    }

    @Test("the feed leaves out a recipe a chip names by another word, and keeps olive-oil dishes")
    func matcher() {
        let noCoriander = FoodPreferences(dislikes: ["Coriander"])
        #expect(!FoodPreferenceMatcher.fits(Self.recipe("Tacos", ["tortillas", "cilantro"]), noCoriander))
        #expect(FoodPreferenceMatcher.fits(Self.recipe("Dal", ["red lentils", "ground coriander"]), noCoriander))

        let noOlives = FoodPreferences(dislikes: ["Olives"])
        #expect(FoodPreferenceMatcher.fits(Self.recipe("Pasta", ["spaghetti", "olive oil", "garlic"]), noOlives))
        #expect(!FoodPreferenceMatcher.fits(Self.recipe("Puttanesca", ["spaghetti", "black olives"]), noOlives))

        let noHeat = FoodPreferences(dislikes: ["Spicy"])
        #expect(!FoodPreferenceMatcher.fits(Self.recipe("Curry", ["chicken", "2 green chillies"]), noHeat))
        #expect(FoodPreferenceMatcher.fits(Self.recipe("Stew", ["beef", "carrots"]), noHeat))
    }
}
