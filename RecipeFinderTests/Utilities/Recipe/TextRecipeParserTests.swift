import Testing
import XCTest
@testable import RecipeFinder

final class TextRecipeParserTests: XCTestCase {

    // MARK: - Section-header format

    func testParsesHeaderedRecipe() {
        let text = """
        Chicken Curry

        Ingredients:
        - 2 chicken breasts
        - 1 onion
        - 2 tbsp curry powder

        Method:
        1. Dice the onion and fry until soft.
        2. Add the chicken and brown.
        3. Stir in the curry powder and simmer.
        """

        let result = TextRecipeParser.parse(text)

        XCTAssertEqual(result?.name, "Chicken Curry")
        XCTAssertEqual(result?.ingredients, ["2 chicken breasts", "1 onion", "2 tbsp curry powder"])
        XCTAssertEqual(result?.instructions?.count, 3)
        XCTAssertEqual(result?.instructions?.first, "Dice the onion and fry until soft.")
    }


    /// Regression (scanned page): OCR interleaves a SERVES/TIME/Prep/Cook sidebar and GARNISH header into the ingredients — sidebar lines must not become ingredients, garnish items stay, servings/times extract. Mirrors RecipeFinder/Images/PhotoRecipe.jpeg.
    func testFencesSidebarMetadataAndGarnishHeader() {
        let text = """
        Sweet & Sour Prawns

        Ingredients
        2 tablespoons cornflour
        220g tin of pineapple chunks in juice
        GARNISH
        1 spring onion, julienned
        SERVES
        2
        TIME
        Prep 20 minutes
        Cook 20 minutes

        Method
        Mix the cornflour and water.
        Stir-fry everything together.
        """

        let result = TextRecipeParser.parse(text)
        let ingredients = result?.ingredients ?? []

        XCTAssertTrue(ingredients.contains("2 tablespoons cornflour"))
        XCTAssertTrue(ingredients.contains("1 spring onion, julienned"))   // garnish item kept
        XCTAssertFalse(ingredients.contains("2"))                          // stray servings number dropped
        // GARNISH is kept as a group header line ("Garnish:"), never an ingredient.
        XCTAssertEqual(ingredients.compactMap(IngredientSections.title(ofHeaderLine:)), ["Garnish"])
        XCTAssertFalse(IngredientSections.ingredientLines(ingredients).contains { line in
            line.range(of: #"(?i)^(garnish|serves|time|prep|cook)\b"#, options: .regularExpression) != nil
        }, "sidebar/metadata lines must not appear as ingredients")
        XCTAssertEqual(result?.servings, 2)
        XCTAssertEqual(result?.prepTime, 20)
        XCTAssertEqual(result?.cookTime, 20)
    }

    /// Footnotes/asides ("Note:", a "*"-glued footnote) must not become an
    /// ingredient or a step — but a spaced "* " bullet is a real ingredient.
    func testDropsNotesAndFootnotesButKeepsAsteriskBullets() {
        let text = """
        Test Dish
        Ingredients:
        * 2 eggs
        - 1 cup flour
        *chef's secret: use room-temp eggs
        Instructions:
        1. Mix and cook.
        Note: Best served fresh.
        """

        let result = TextRecipeParser.parse(text)
        let ingredients = result?.ingredients ?? []
        let instructions = result?.instructions ?? []

        XCTAssertEqual(ingredients, ["2 eggs", "1 cup flour"])  // spaced "* " bullet kept; glued "*" footnote dropped
        XCTAssertEqual(instructions, ["Mix and cook."])         // "Note:" aside dropped
    }

    func testStripsBulletsAndStepNumbers() {
        let text = """
        Pasta

        Ingredients
        • 200g spaghetti
        * 1 clove garlic

        Steps
        Step 1: Boil the spaghetti.
        2) Fry the garlic.
        """

        let result = TextRecipeParser.parse(text)

        XCTAssertEqual(result?.ingredients, ["200g spaghetti", "1 clove garlic"])
        XCTAssertEqual(result?.instructions, ["Boil the spaghetti.", "Fry the garlic."])
    }

    // MARK: - Metadata

    func testRejectsImplausibleServings() {
        let text = """
        Beef Stew
        Serves: 0

        Ingredients:
        - 500g beef

        Method:
        1. Brown the beef and simmer.
        """
        XCTAssertNil(TextRecipeParser.parse(text)?.servings)
    }

    func testExtractsServingsAndTimes() {
        let text = """
        Beef Stew
        Serves: 6
        Prep time: 20 minutes
        Cooking time: 90 minutes

        Ingredients:
        - 500g beef

        Method:
        1. Brown the beef and simmer.
        """

        let result = TextRecipeParser.parse(text)

        XCTAssertEqual(result?.servings, 6)
        XCTAssertEqual(result?.prepTime, 20)
        XCTAssertEqual(result?.cookTime, 90)
        XCTAssertEqual(result?.ingredients, ["500g beef"])
    }

    func testMetadataLinesAreNotIngredientsOrInstructions() {
        let text = """
        Soup

        Ingredients:
        Serves 4
        - 1 leek

        Method:
        1. Simmer the leek.
        """

        let result = TextRecipeParser.parse(text)

        XCTAssertEqual(result?.ingredients, ["1 leek"])
    }

    // MARK: - Headerless format (caption-style)

    func testParsesHeaderlessCaptionStyleText() {
        let text = """
        Midnight Garlic Noodles
        200g noodles
        4 cloves garlic
        2 tbsp soy sauce
        1. Cook the noodles per the packet.
        2. Fry the garlic gently, then toss everything together.
        """

        let result = TextRecipeParser.parse(text)

        XCTAssertEqual(result?.name, "Midnight Garlic Noodles")
        XCTAssertEqual(result?.ingredients?.count, 3)
        XCTAssertEqual(result?.instructions?.count, 2)
    }

    // MARK: - Rejection

    func testRejectsNonRecipeText() {
        XCTAssertNil(TextRecipeParser.parse("Hey, are we still on for dinner tomorrow?"))
    }

    func testRejectsTextWithIngredientsButNoInstructions() {
        let text = """
        Shopping
        - 2 apples
        - 1 loaf of bread
        """
        XCTAssertNil(TextRecipeParser.parse(text))
    }
}

@Suite("TextRecipeParser decimals")
struct TextRecipeParserDecimalTests {
    @Test("Decimal amounts aren't stripped as numbered-list markers")
    func decimalAmountsSurvive() {
        let text = """
        Aloo Gosht

        Ingredients
        0.44 cup neutral oil
        1.75 tbsp ghee

        Method
        1. Heat the oil and ghee.
        """
        let result = TextRecipeParser.parse(text)
        // Regression: "1.75" lost its "1." to the numbered-step stripper and imported as 75 tbsp.
        #expect(result?.ingredients == ["0.44 cup neutral oil", "1.75 tbsp ghee"])
        #expect(result?.instructions == ["Heat the oil and ghee."])
    }
}

/// Times after a label, read from pasted text (`TextRecipeParser`) and web text (`RecipeParser.extractTime`).
@Suite("Commas in labelled times")
struct LabelledTimeCommaTests {
    private func pasted(_ timeLine: String) -> RecipeWizardView.PrefilledRecipeData? {
        TextRecipeParser.parse("""
        Beef Stew
        \(timeLine)

        Ingredients
        1,500 g beef
        2 onions

        Method
        1. Brown the beef.
        2. Add the onions and simmer.
        """)
    }

    static let amounts: [(String, Int)] = [
        ("1,440 minutes", 1440),
        ("1,5 hours", 90),
        ("1,5 h", 90),
        ("0,5 hours", 30),
        ("1,25 hours", 75),
        ("1,25-1,5 hours", 90),
        ("1-1,5 hours", 90),
        ("1,5 to 2 hours", 120),
        ("1,000 to 1,440 minutes", 1440),
        ("1,5 hours to 2,5 hours", 150),
    ]

    @Test("Pasted text reads the whole amount", arguments: amounts)
    func pastedAmountReadsWhole(amount: String, minutes: Int) {
        #expect(pasted("Cook time: \(amount)")?.cookTime == minutes)
        #expect(pasted("Prep time: \(amount)")?.prepTime == minutes)
    }

    @Test("Web text reads the whole amount", arguments: amounts + [
        ("between 1,5 and 2 hours", 120),
        ("1,440 minutesYield: 4", 1440),
    ])
    func webAmountReadsWhole(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)", type: .cook) == minutes)
    }

    @Test("Another language's label reads the whole amount", arguments: [
        ("Kochzeit: 1,5 Stunden", 90), ("Kochzeit: 1,25 Std.", 75), ("Kochzeit: 1,440 Minuten", 1440),
        ("Kochzeit: 24,5 Stunden", 1470),
        ("Cuisson : 1,5 h", 90), ("Cottura: 1,5 ore", 90), ("Cocción: 1,5 horas", 90),
        ("Cuisson\u{00A0}: 1,5\u{00A0}h", 90),
    ])
    func foreignAmountReadsWhole(line: String, minutes: Int) {
        #expect(pasted(line)?.cookTime == minutes)
    }

    @Test func foreignPrepReadsWhole() {
        #expect(pasted("Zubereitungszeit: 1,5 Stunden")?.prepTime == 90)
    }

    @Test("A comma that isn't in a time's amount leaves the first number, as before", arguments: [
        ("Cook time: 20,30 minutes", 20), ("Kochzeit: 20,30 Minuten", 20),
        ("Cook 1,500 g beef", 1), ("Backzeit: 45,180 °C", 45),
    ])
    func otherCommasKeepTheFirstNumber(line: String, minutes: Int) {
        #expect(pasted(line)?.cookTime == minutes)
    }

    @Test("A list comma with no space after it leaves the labelled time", arguments: [
        ("Prep 30,1 hour cook", 30),
        ("Prep 30,2 hours cook", 30),
        ("Prep 30,2-3 hours cook", 30),
        ("Prep 5,1 hour cook", 5),
        ("Prep 5,1 hr cook", 5),
        ("Prep 10-15,1 hour chill", 15),
        ("Zubereitungszeit: 30,2 Stunden", 30),
    ])
    func listCommaLeavesTheLabelledTime(line: String, minutes: Int) {
        #expect(pasted(line)?.prepTime == minutes)
    }
}

/// A page's stat box often puts the number and its unit in separate blocks, which `cleanHTML` turns into two lines.
@Suite("Labelled times with the unit on the next line")
struct LabelledTimeNextLineUnitTests {
    static let amounts: [(String, Int)] = [
        ("2\nhours", 120),
        ("2\nhrs", 120),
        ("1\nhour", 60),
        ("45\nminutes", 45),
        ("1 1/2\nhours", 90),
        ("1½\nhours", 90),
        ("2-3\nhours", 180),
        ("1,5\nhours", 90),
        ("1,440\nminutes", 1440),
        ("2\nhours - 30 minutes", 150),
        ("2\nhours (plus resting)", 120),
    ]

    @Test("Web text reads the unit", arguments: amounts)
    func webReadsUnit(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)\nServes 4", type: .cook) == minutes)
        #expect(RecipeParser.extractTime(from: "Prep time\n\(amount)\nServes 4", type: .prep) == minutes)
    }

    @Test("Pasted text reads the unit", arguments: amounts)
    func pastedReadsUnit(amount: String, minutes: Int) {
        #expect(pastedCookTime("Cook time: \(amount)") == minutes)
    }

    @Test("A stat box's number and unit in separate blocks read as one time")
    func statBoxReadsWhole() {
        let text = RecipeParser.cleanHTML("<div>Cook time</div><div>2</div><div>hours</div><div>Serves 4</div>")
        #expect(RecipeParser.extractTime(from: text, type: .cook) == 120)
    }

    @Test("A marked-up time broken over two source lines reads its unit")
    func microdataReadsUnit() {
        let html = """
        <div itemscope itemtype="https://schema.org/Recipe"><h1 itemprop="name">Beef Stew</h1>
        <span itemprop="prepTime">1,5
            hours</span>
        <span itemprop="cookTime">2
            hours</span>
        <li itemprop="recipeIngredient">500 g beef</li></div>
        """
        let recipe = RecipeParser.extractMicrodata(from: html)
        #expect(recipe?.prepTime == 90)
        #expect(recipe?.cookTime == 120)
    }

    @Test("A next line that isn't a time unit leaves the number as it is", arguments: [
        ("Cook time: 20\nHeat the oven", 20),
        ("Cook time: 20\n2 onions", 20),
        ("Cook time: 20\nMedium heat", 20),
        ("Cook time: 1,5\nHeat the oven", 1),
    ])
    func otherNextLineIsNoUnit(line: String, minutes: Int) {
        #expect(pastedCookTime(line) == minutes)
    }

    @Test("A next line that starts a plan's hour is a heading, not the unit", arguments: [
        "Hour 1: brown the beef", "Hour 1 - brown the beef", "Hours: Mon-Fri 9-5", "Hour-by-hour plan",
    ])
    func hourHeadingIsNoUnit(heading: String) {
        for gap in ["\n", "\n\n"] {
            let text = "Cook time: 45\(gap)\(heading)"
            #expect(pastedCookTime(text) == 45)
            #expect(RecipeParser.extractTime(from: text, type: .cook) == 45)
        }
    }

    @Test("An hour and its minutes split over lines read as one time", arguments: [
        ("1\nhour\n30\nminutes", 90),
        ("1\n\nhour\n\n30\n\nminutes", 90),
        ("2\nhrs\n15\nmins", 135),
        ("1\nhour\n30 minutes", 90),
        ("1\nhour\n30\nminutes (plus resting)", 90),
    ])
    func splitHourKeepsItsMinutes(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)", type: .cook) == minutes)
        #expect(RecipeParser.extractTime(from: "Prep time\n\(amount)\nServes 4", type: .prep) == minutes)
        #expect(pastedCookTime("Cook time: \(amount)") == minutes)
    }

    @Test("Web text: minutes that aren't the split hour's stay out", arguments: [
        ("1\nhour\n30 minutes resting", 60),
        ("1\nhour\n90\nminutes", 60),
        ("1\nhour\n30\nMint leaves", 60),
        ("1\nhour\nServes\n4", 60),
        ("1 hour\n30 minutes", 60),
        ("1-2\nhours\n30\nminutes", 120),
    ])
    func otherMinutesStayOut(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)", type: .cook) == minutes)
    }

    @Test("Web text: a between range takes its unit from the next line", arguments: [
        ("between 1 and 2\nhours", 120),
        ("between 20 and 30\nminutes", 30),
        ("between 45 minutes and 1\nhour", 60),
    ])
    func betweenReadsUnit(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)\nServes 4", type: .cook) == minutes)
    }

    @Test("A between range with no unit after it is no time")
    func betweenWithoutUnitReadsNothing() {
        #expect(RecipeParser.extractTime(from: "Cook time: between 2 and 3\nHeat the oven", type: .cook) == nil)
    }

    @Test("A clock under its label reads with its unit", arguments: [
        ("1:30\nhours", 90),
        ("1:30 hours", 90),
        ("1:30\nhrs", 90),
        ("1:30 h", 90),
        ("1:30 hours (plus resting)", 90),
        ("10:00\nminutes", 10),
    ])
    func clockUnderItsLabelReads(clock: String, minutes: Int) {
        #expect(pastedCookTime("Cook time:\n\(clock)") == minutes)
        #expect(RecipeParser.extractTime(from: "Cook time:\n\(clock)\nServes 4", type: .cook) == minutes)
    }

    @Test("A video chapter under a label is no clock", arguments: [
        "05:30 Cooking", "05:30\nHour 1: brown the beef", "05:30 Hour-long braise", "05:30\nHeat the oven",
    ])
    func chapterIsNoClock(chapter: String) {
        #expect(pastedCookTime("Cook\n\(chapter)") == 5)
    }

    @Test("Web text: a clock keeps its hours when the next line isn't its unit", arguments: [
        "Min. temperature 63 °C", "Mint leaves", "Minutes: 90", "Serves 4",
    ])
    func clockKeepsHoursBeforeOtherLine(line: String) {
        #expect(RecipeParser.extractTime(from: "Cook time: 1:30\n\(line)", type: .cook) == 90)
    }

    private func pastedCookTime(_ timeLine: String) -> Int? {
        TextRecipeParser.parse("""
        Beef Stew
        \(timeLine)

        Ingredients
        500 g beef
        2 onions

        Method
        1. Brown the beef.
        2. Add the onions and simmer.
        """)?.cookTime
    }
}
