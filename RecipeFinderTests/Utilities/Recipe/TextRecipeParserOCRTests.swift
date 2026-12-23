import Foundation
import Testing
@testable import RecipeFinder

/// OCR-specific parser improvements: ALL-CAPS title normalisation, wrapped-title merging, hour-denominated time extraction, and punctuation-less numbered steps classified as instructions.
@Suite struct TextRecipeParserOCRTests {

    // MARK: - Title: ALL CAPS → title case

    @Test func allCapsTitleConvertsToTitleCase() {
        let text = """
        CHICKEN TIKKA MASALA
        Ingredients
        - 2 chicken breasts
        - 1 onion
        Method
        1. Marinate and cook the chicken.
        """
        let result = TextRecipeParser.parse(text)
        #expect(result?.name == "Chicken Tikka Masala")
    }

    // MARK: - Title: wrapped OCR lines

    @Test func wrappedAllCapsTitleIsMerged() {
        // Vision OCR may split "CHICKEN TIKKA MASALA" into two observations.
        let text = """
        CHICKEN TIKKA
        MASALA
        Ingredients
        - 2 chicken breasts
        - 1 onion
        Method
        1. Cook the chicken.
        """
        let result = TextRecipeParser.parse(text)
        #expect(result?.name == "Chicken Tikka Masala")
    }

    @Test func wrappedLineWithDigitIsNotMergedIntoTitle() {
        // Second line has a digit → it's an ingredient, not a title continuation.
        let text = """
        SOUP
        2 carrots, sliced
        1 potato
        Ingredients
        - 1 onion
        Method
        1. Simmer everything for 20 minutes.
        """
        let result = TextRecipeParser.parse(text)
        // Title must not include the ingredient line.
        #expect(result?.name == "Soup")
    }

    // MARK: - Time extraction: hour units

    @Test(arguments: [
        ("Prep time: 1 hour\nCook time: 2 hours", 60, 120),
        ("Prep time: 1 hr\nCook time: 90 minutes", 60, 90),
        ("Prep 30 min\nCook 1 hour", 30, 60),
    ])
    func hourAwareTimeExtraction(text suffix: String, expectedPrep: Int, expectedCook: Int) {
        let full = """
        Roast Chicken
        Ingredients
        - 1 whole chicken
        Method
        1. Roast until cooked through.
        \(suffix)
        """
        let result = TextRecipeParser.parse(full)
        #expect(result?.prepTime == expectedPrep)
        #expect(result?.cookTime == expectedCook)
    }

    // The label regex once captured only `\d+`, so "1 1/2 hours" read as 1 min and "½ hour" as nothing.
    @Test(arguments: [
        ("Prep: 1 1/2 hours\nCook: 2 hours", 90, 120),
        ("Prep ½ hour\nCook 1½ hours", 30, 90),
        ("Prep time: 1.5 hours\nCook time: 3/4 hour", 90, 45),
        ("Prep: 1-1/2 hours\nCook: 2 ½ hrs", 90, 150),
        ("Prep 20 minutes\nCook 1 hr 30 min", 20, 90),
    ])
    func fractionalTimeAmounts(text suffix: String, expectedPrep: Int, expectedCook: Int) {
        let full = """
        Slow Lamb
        Ingredients
        - 1 lamb shoulder
        Method
        1. Roast low and slow.
        \(suffix)
        """
        let result = TextRecipeParser.parse(full)
        #expect(result?.prepTime == expectedPrep)
        #expect(result?.cookTime == expectedCook)
    }

    // The label regex stopped at a range's lower bound or a colon: "Cook 2-3 hours" read as 2 min, "1:30" as 1.
    @Test(arguments: [
        ("Prep time: 20 to 30 min\nCook 2-3 hours", 30, 180),
        ("Prep: 10–15 minutes\nCook time: 1:30", 15, 90),
        ("Prep 5\u{2011}10 mins\nCook time: 1:30 hours", 10, 90),
        // A unit on each side: the span went on to the right side, or "45 minutes to 1 hour" read 45.
        ("Prep time: 45 minutes to 1 hour\nCook 1 hr - 1 hr 15 min", 60, 75),
        ("Prep 45min-1hr\nCook time: 2 hours to 2 hours 30 minutes", 60, 150),
        // A step after the dash keeps the left side; a high-to-low pair adds up, as a bare time does.
        ("Prep 10 mins – 1 hr marinating\nCook 25 min - 15 min", 10, 40),
        ("Prep 5-10.\nCook 20 min", 10, 20),
        // A fraction on the right side: "1 - 1 1/2 hours" read 1, "45 minutes to 1½ hours" 45 (reviewer 2026-12-07).
        ("Prep 45 minutes to 1½ hours\nCook 1 - 1 1/2 hours", 90, 90),
        ("Prep 1 - 1½ hrs\nCook time: 30 min to 1¼ hr", 90, 75),
        ("Prep 1 - 1½ h\nCook 2 to 2 ½ hours", 90, 150),
        // A fraction on the left side: "1½ to 2 hrs" read 1 (no unit right after the fraction), as web labels read 120.
        ("Prep time: 1½ to 2 hrs\nCook 1 1/2 - 2 hours", 120, 120),
        ("Prep ½ to 1 hour\nCook 3/4 - 1 hr", 60, 60),
        ("Prep 1-1/2 to 2½ hours\nCook time: 1½–2 h", 150, 120),
        // A glyph on the right with words after it read the left glyph alone (challenger 2026-12-08).
        ("Prep ½ to ¾ hour plus chilling\nCook ¼ to ½ hour until golden", 45, 30),
        // A fraction with no time unit after it is not the range's end.
        ("Prep 5-10 1/2 cup\nCook 20 min", 10, 20),
        // Owner #39: two bare fractions read 1, and a next label after the range read 45.
        ("Prep 1/2 - 3/4 hour\nCook 20 min", 45, 20),
        ("Prep time: 45 minutes to 1 hour Cook time: 30 minutes", 60, 30),
        // A next label with no colon ended nothing, so the range read 45 (reviewer + challenger 2026-12-14).
        ("Prep 45 minutes to 1 hour Cook 30 minutes", 60, 30),
        ("Prep 1 hr 30-45 min | Cook 20 min", 105, 20),
        // Fifths and sixths: the label's glyph class held five glyphs (Smell 13).
        ("Prep ⅙ hour\nCook 1⅕ hours", 10, 72),
        ("Prep 1 - 1⅕ h\nCook ⅙ to ⅕ hour", 72, 12),
    ])
    func rangesAndClockTimes(text suffix: String, expectedPrep: Int, expectedCook: Int) {
        let full = """
        Slow Lamb
        Ingredients
        - 1 lamb shoulder
        Method
        1. Roast low and slow.
        \(suffix)
        """
        let result = TextRecipeParser.parse(full)
        #expect(result?.prepTime == expectedPrep)
        #expect(result?.cookTime == expectedCook)
    }

    // "h" before a digit has no word break, so "1h30" read as 1 min; a label also stopped before bare minutes after
    // hours ("1 hr 30 - 2 hrs" → 60). TimeExtractor reads both right; the label now hands it the whole span.
    @Test(arguments: [
        ("Prep 1h30\nCook time: 1 hr 30 - 2 hrs", 90, 120),
        ("Prep time: 1h30-2h\nCook time: 1h30", 120, 90),
        ("Prep: 1 hour 15\nCook 2h 30m", 75, 150),
        ("Prep 1 hr 30-45 min\nCook time: 1hr30 to 2 hrs", 105, 120),
        ("Prep 1 hr 30 to 45 min\nCook 1 hour 10 to 15 minutes", 105, 75),
        // A number with words after it is not the hour's minutes; nor is a range with words after it.
        ("Prep 1 hr 4 people\nCook time: 1h30m", 60, 90),
        ("Prep 1 hr 4-6 servings\nCook 1 hr 30 - 15 min resting", 60, 60),
        ("Prep 4h 1-2 times\nCook time: 1 hr 2. Preheat the oven", 240, 60),
        // Minutes glued to "h" are the hour's even before punctuation; a unit word needs a break after it here.
        ("Prep 1h30.\nCook time: 1 hour\n2 minced garlic cloves", 90, 60),
    ])
    func bareMinutesAfterHours(text suffix: String, expectedPrep: Int, expectedCook: Int) {
        let full = """
        Slow Lamb
        Ingredients
        - 1 lamb shoulder
        Method
        1. Roast low and slow.
        \(suffix)
        """
        let result = TextRecipeParser.parse(full)
        #expect(result?.prepTime == expectedPrep)
        #expect(result?.cookTime == expectedCook)
    }

    // A pasted web page keeps its no-break spaces (U+00A0, narrow U+202F); the label gaps are [ \t] only.
    @Test(arguments: [
        ("Prep time: 1\u{00A0}½ hours\nCook 45 min\u{00A0}–\u{00A0}1½ hrs", 90, 90),
        ("Prep\u{00A0}20\u{202F}min\nCook time: 1\u{00A0}hr\u{00A0}30\u{00A0}min", 20, 90),
    ])
    func noBreakSpaces(text suffix: String, expectedPrep: Int, expectedCook: Int) {
        let full = """
        Slow Lamb
        Ingredients
        - 1 lamb shoulder
        Method
        1. Roast low and slow.
        \(suffix)
        """
        let result = TextRecipeParser.parse(full)
        #expect(result?.prepTime == expectedPrep)
        #expect(result?.cookTime == expectedCook)
    }

    @Test func dashOnNextLineIsNotARange() {
        // [ \t] only: a bullet "- 2 onions" under a bare "Prep 10" is not "10-2".
        let text = """
        Onions
        Prep 10
        - 2 onions
        1. Slice the onions.
        2. Fry until soft.
        """
        #expect(TextRecipeParser.parse(text)?.prepTime == 10)
    }

    @Test func chapterTimestampsAreNotClockTimes() {
        // A video's chapter list: the label regex crosses the line break, but "05:30" is a timestamp, not 5½ hours.
        let text = """
        Quick Dal
        Ingredients
        - 200g red lentils
        Method
        1. Simmer the lentils.
        Intro
        02:10 Prep
        05:30 Cooking
        09:15 Serving
        """
        let result = TextRecipeParser.parse(text)
        #expect(result?.prepTime == 5)
        #expect(result?.cookTime == 9)
    }

    @Test func fractionAfterADashOnTheSameLineIsNotARange() {
        // "10-1/2 cup" is not "10 to 1": the range's upper bound can't run into a fraction.
        let text = """
        Rice
        Prep 10-1/2 cup rice
        - 1 cup rice
        1. Boil the rice.
        2. Drain and serve.
        """
        #expect(TextRecipeParser.parse(text)?.prepTime == 10)
    }

    @Test func fractionOnNextLineIsNotATime() {
        // [ \t] only: an ingredient's "1/2 cup" on the line after a bare "Prep 10" stays out of the time.
        let text = """
        Rice
        Prep 10
        1/2 cup rice
        1. Boil the rice.
        2. Drain and serve.
        """
        #expect(TextRecipeParser.parse(text)?.prepTime == 10)
    }

    @Test func glyphInMethodDoesNotHideTheLaterLabel() {
        // A bare "½" counts only before a time unit: "Cook ½ cup" in the method must not become a 1-minute cook.
        let text = """
        Onion Soup
        Ingredients
        - 4 onions
        Method
        1. Cook ½ cup onions until soft.
        2. Prep ¼ of the bread.
        Prep time: 10 min
        Cook time: 30 min
        """
        let result = TextRecipeParser.parse(text)
        #expect(result?.prepTime == 10)
        #expect(result?.cookTime == 30)
    }

    // MARK: - Numbered step without period/paren

    @Test func numberedStepWithoutPunctuationIsInstruction() {
        // "1 Heat…" and "2 Beat…" — OCR often drops the period.
        let text = """
        Omelette
        1 egg
        1 tbsp butter
        1 Heat a pan over medium heat.
        2 Beat the egg and pour in.
        """
        let result = TextRecipeParser.parse(text)
        #expect(result?.ingredients == ["1 egg", "1 tbsp butter"])
        #expect(result?.instructions?.count == 2)
    }

    /// Lines pasted under a title with no headings.
    private func pasted(_ lines: [String]) -> (ingredients: [String]?, instructions: [String]?) {
        let result = TextRecipeParser.parse((["Pasted Recipe"] + lines).joined(separator: "\n"))
        return (result?.ingredients, result?.instructions)
    }

    @Test("A capitalised food after its amount is an ingredient", arguments: [
        ["2 Zwiebeln"],
        ["1 Zwiebel", "2 Karotten", "3 Kartoffeln"],
        ["1 Prise Zucker", "1 Dose Tomaten in Stücken (400 g)"],
        ["2 Large Eggs, beaten", "200 g flour", "1 Egg to bind"],
        ["1 Zwiebel", "2 Karotten, geschält und in Scheiben geschnitten"],
    ])
    func capitalisedFoodIsAnIngredient(foods: [String]) {
        for steps in [["Alles klein schneiden.", "Bei mittlerer Hitze kochen."], ["Alles kochen."]] {
            let result = pasted(foods + steps)
            #expect(result.ingredients == foods)
            #expect(result.instructions == steps)
        }
    }

    @Test("Steps numbered without a full stop stay steps after capitalised foods", arguments: [
        ["1 Preheat oven", "2 Fry the onions until golden.", "3 Serve"],
        ["1 Preheat the oven to 180C fan", "2 Grease a tin"],
        ["1 Den Ofen auf 180 Grad vorheizen.", "2 Zwiebeln schneiden"],
        ["1. Heat the oil", "2 Fry onions", "3 Serve", "Rest it under foil."],
        // Five words and a full stop; six words and none.
        ["1 Brown beef", "2 Simmer until tender.", "Rest it under foil."],
        ["1 Brown beef", "2 Simmer it gently until tender", "Rest it under foil."],
        ["1 Fry onions, garlic and spices until soft", "2 Add stock, cover and simmer", "Rest it under foil."],
        // OCR lost step 3.
        ["1 Brown beef", "2 Add stock", "4 Simmer for two hours until tender.", "Rest it under foil."],
    ])
    func unpunctuatedStepsStaySteps(steps: [String]) {
        let result = pasted(["2 Zwiebeln", "1 Ei"] + steps)
        #expect(result.ingredients == ["2 Zwiebeln", "1 Ei"])
        for step in steps {
            let words = step.dropFirst(2).trimmingCharacters(in: .whitespaces)
            #expect(result.instructions?.contains { $0.contains(words) } == true)
        }
    }

    @Test("Short numbered lines at the end are the steps", arguments: [
        ([], []), (["A quick side dish."], []), (["Salt"], []), ([], ["Enjoy!"]), ([], ["Tip: rinse first"]),
        (["Method"], []), (["Pasted Recipe"], []),
    ] as [([String], [String])])
    func shortStepsAtTheEnd(before: [String], after: [String]) {
        let result = pasted(["200 g rice"] + before + ["1 Boil rice", "2 Drain", "3 Serve"] + after)
        #expect(result.ingredients == ["200 g rice"])
        for step in ["Boil rice", "Drain", "Serve"] {
            #expect(result.instructions?.contains { $0.contains(step) } == true)
        }
    }

    @Test("Short steps counted 1, 2, 3 below an amount stay steps whatever line closes the recipe", arguments: [
        "Enjoy your meal!", "Buon appetito!", "Recipe by Jane", "Leave to cool before serving",
    ])
    func shortStepsBeforeAClosingLine(closing: String) {
        let result = pasted(["200 g rice", "2 Eggs", "1 Boil rice", "2 Drain", "3 Serve", closing])
        #expect(result.ingredients == ["200 g rice", "2 Eggs"])
        for step in ["Boil rice", "Drain", "Serve"] {
            #expect(result.instructions?.contains { $0.contains(step) } == true)
        }
    }

    @Test func shortStepsWithAMisreadNumberStaySteps() {
        let result = pasted(["200 g flour", "1 Preheat oven", "2 Grease tin", "8 Mix flour",
                             "4 Bake for 30 minutes until golden."])
        #expect(result.ingredients == ["200 g flour"])
        #expect(result.instructions?.count == 4)
    }

    @Test func shortStepsWhoseNumbersRestartStaySteps() {
        let steps = ["1 Boil water", "2 Add pasta", "1 Grate cheese", "2 Sprinkle over"]
        let result = pasted(["200 g pasta", "50 g cheese"] + steps)
        #expect(result.ingredients == ["200 g pasta", "50 g cheese"])
        #expect(result.instructions == steps)
    }

    @Test("Foods counted 1, 2 below an amount stay foods when the numbered method follows", arguments: [
        ["1. Mehl sieben.", "2. Alles kochen."], ["1 Fry the onion.", "2 Add the rest and simmer."],
    ])
    func countedFoodsBeforeNumberedSteps(steps: [String]) {
        let foods = ["200 g Mehl", "1 Ei", "2 Karotten"]
        let result = pasted(foods + steps)
        #expect(result.ingredients == foods)
        #expect(result.instructions?.count == 2)
    }

    @Test func lastFoodBelowOthersIsNotAStep() {
        let result = pasted(["2 Onions", "1 Potato", "Boil.", "Mash.", "Serve."])
        #expect(result.ingredients == ["2 Onions", "1 Potato"])
        #expect(result.instructions == ["Boil.", "Mash.", "Serve."])
    }

    @Test func wrappedUnpunctuatedStepsStayWhole() {
        let result = pasted(["400 g tomatoes", "1 onion", "1 Fry the onion in", "butter until soft.",
                             "2 Add the tomatoes and", "simmer for 20 minutes.", "3 Blend until smooth and",
                             "serve with bread."])
        #expect(result.ingredients == ["400 g tomatoes", "1 onion"])
        #expect(result.instructions == ["1 Fry the onion in butter until soft.",
                                        "2 Add the tomatoes and simmer for 20 minutes.",
                                        "3 Blend until smooth and serve with bread."])
    }

    @Test func numberWrappedOntoItsOwnLineKeepsTheStep() {
        let result = pasted(["200 g Mehl", "1 Den Ofen auf", "180 Grad vorheizen.", "2 Teig kneten und backen."])
        #expect(result.ingredients == ["200 g Mehl"])
    }

    @Test func wrappedUnpunctuatedStepStaysAStep() {
        let result = pasted(["2 eggs", "1 Preheat oven to", "180C and grease a tin.", "2 Beat the eggs and pour them in."])
        #expect(result.instructions?.first?.contains("Preheat oven to") == true)
        #expect(result.ingredients?.contains { $0.contains("Preheat") } == false)
    }

    @Test func lowercaseAfterDigitRemainsIngredient() {
        // "2 cups flour" must still be an ingredient, not a numbered step.
        let text = """
        Pancakes
        2 cups flour
        1 cup milk
        1 egg
        1. Mix all ingredients together.
        2. Cook on a hot griddle.
        """
        let result = TextRecipeParser.parse(text)
        #expect(result?.ingredients?.contains("2 cups flour") == true)
        #expect(result?.ingredients?.contains("1 cup milk") == true)
    }
}
