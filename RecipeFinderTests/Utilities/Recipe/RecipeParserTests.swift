import XCTest
import Testing
@testable import RecipeFinder

final class RecipeParserTests: XCTestCase {

    // MARK: - JSON-LD parsing

    func testParse_jsonLD_extractsName() {
        let html = jsonLDHTML(name: "Spaghetti Carbonara")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Spaghetti Carbonara")
    }

    func testParse_jsonLD_extractsIngredients() {
        let html = jsonLDHTML(ingredients: ["200g spaghetti", "3 eggs", "100g pancetta"])
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.ingredients, ["200g spaghetti", "3 eggs", "100g pancetta"])
    }

    func testParse_jsonLD_extractsInstructions() {
        let instructions = ["Boil the pasta until al dente.", "Mix eggs and cheese together."]
        let html = jsonLDHTML(instructions: instructions)
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.instructions, instructions)
    }

    func testParse_jsonLD_extractsPrepTime_ISO8601() {
        let html = jsonLDHTML(prepTime: "PT15M")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.prepTime, 15)
    }

    func testParse_jsonLD_extractsCookTime_ISO8601() {
        let html = jsonLDHTML(cookTime: "PT30M")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.cookTime, 30)
    }

    func testParse_jsonLD_extractsCookTime_hoursAndMinutes() {
        let html = jsonLDHTML(cookTime: "PT1H30M")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.cookTime, 90)
    }

    func testParse_jsonLD_extractsServings_fromString() {
        let html = jsonLDHTML(recipeYield: "\"4 servings\"")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.servings, 4)
    }

    func testParse_jsonLD_extractsServings_fromInt() {
        let html = jsonLDHTML(recipeYield: "6")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.servings, 6)
    }

    func testParse_jsonLD_highConfidence() {
        let html = jsonLDHTML(name: "Pasta")
        let result = RecipeParser.parse(html: html)
        XCTAssertGreaterThan(result.confidence, 0.9)
    }

    func testParse_jsonLD_htmlEntitiesDecoded_inName() {
        let html = jsonLDHTML(name: "Caf&eacute; Latte")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Café Latte")
    }

    func testParse_jsonLD_htmlEntitiesDecoded_ampersand() {
        let html = jsonLDHTML(name: "Mac &amp; Cheese")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Mac & Cheese")
    }

    // MARK: - @graph schema

    func testParse_jsonLDGraph_extractsRecipe() {
        let html = jsonLDGraphHTML(name: "Risotto")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Risotto")
    }

    // MARK: - @type as array (e.g. Smitten Kitchen / WordPress)

    func testParse_jsonLD_typeArray_extractsName() {
        let html = jsonLDHTML_typeArray(name: "Braised Leeks")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Braised Leeks")
    }

    func testParse_jsonLD_typeArray_extractsIngredients() {
        let html = jsonLDHTML_typeArray(ingredients: ["1 bundle leeks", "Olive oil"])
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.ingredients, ["1 bundle leeks", "Olive oil"])
    }

    func testParse_jsonLD_graphTypeArray_extractsRecipe() {
        let html = jsonLDGraphHTML_typeArray(name: "Lentil Soup")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Lentil Soup")
    }

    // MARK: - Recipe with no instructions still succeeds

    func testParse_jsonLD_noInstructions_stillReturnsRecipe() {
        let html = jsonLDHTML_noInstructions(name: "Simple Salad", ingredients: ["Lettuce", "Dressing"])
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Simple Salad")
        XCTAssertFalse(result.ingredients.isEmpty)
        // Instructions being empty is acceptable — we don't fail the parse
    }

    // MARK: - Empty / garbage HTML

    func testParse_emptyHTML_returnsEmptyResult() {
        let result = RecipeParser.parse(html: "")
        XCTAssertNil(result.name)
        XCTAssertTrue(result.ingredients.isEmpty)
        XCTAssertTrue(result.instructions.isEmpty)
    }

    func testParse_htmlWithNoRecipe_lowConfidence() {
        let result = RecipeParser.parse(html: "<html><body><p>Hello world</p></body></html>")
        XCTAssertLessThan(result.confidence, 0.5)
    }

    // MARK: - Free-text section headers

    // "Procedure" was only known to the pasted-text parser; the HTML text path now shares its header words.
    func testParse_textPath_procedureHeader_yieldsInstructions() {
        let html = """
        <html><head><title>Lemon Cake</title></head><body>
        <h1>Lemon Cake</h1>
        <h2>Ingredients</h2>
        <p>2 cups flour</p>
        <p>1 cup sugar</p>
        <p>3 large eggs</p>
        <h2>Procedure</h2>
        <p>Mix the flour and sugar in a large bowl until combined.</p>
        <p>Beat in the eggs and bake for 30 minutes at 180 degrees.</p>
        </body></html>
        """
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.instructions, [
            "Mix the flour and sugar in a large bowl until combined.",
            "Beat in the eggs and bake for 30 minutes at 180 degrees."
        ])
        XCTAssertFalse(result.ingredients.contains { $0.localizedCaseInsensitiveContains("procedure") })
    }

    // MARK: - Image URL extraction

    func testParse_jsonLD_extractsImageURL_fromStringValue() {
        let html = jsonLDHTML(image: "\"https://example.com/pasta.jpg\"")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.imageURL, "https://example.com/pasta.jpg")
    }

    func testParse_jsonLD_extractsImageURL_fromObjectWithURL() {
        let html = jsonLDHTML(image: "{\"@type\":\"ImageObject\",\"url\":\"https://example.com/risotto.jpg\"}")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.imageURL, "https://example.com/risotto.jpg")
    }

    func testParse_jsonLD_extractsImageURL_fromArray() {
        let html = jsonLDHTML(image: "[\"https://example.com/first.jpg\",\"https://example.com/second.jpg\"]")
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.imageURL, "https://example.com/first.jpg")
    }

    func testParse_ogImage_extractsImageURL_whenNoJSONLD() {
        let html = """
        <html><head>
        <meta property="og:image" content="https://example.com/og-image.jpg" />
        </head><body></body></html>
        """
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.imageURL, "https://example.com/og-image.jpg")
    }

    func testParse_noImage_returnsNilImageURL() {
        let html = jsonLDHTML()
        let result = RecipeParser.parse(html: html)
        XCTAssertNil(result.imageURL)
    }

    func testParse_jsonLDWinsOverOGImage_whenBothPresent() {
        let ogHTML = """
        <html><head>
        <meta property="og:image" content="https://example.com/og.jpg" />
        </head><body>
        \(jsonLDHTML(image: "\"https://example.com/jsonld.jpg\""))
        </body></html>
        """
        let result = RecipeParser.parse(html: ogHTML)
        XCTAssertEqual(result.imageURL, "https://example.com/jsonld.jpg")
    }

    // MARK: - WPRM parsing

    /// Regression: WPRM renders fractions as nested `<span>`s; the old `([^<]+)` stopped at the first `<`, so "1/4 cup" became "1 cup".
    func testParse_wprm_fractionInNestedSpan_preservesFraction() {
        let html = wprmHTML(
            ingredients: [wprmIngredientLI(fractionAmount: ("1", "4"), unit: "cup", name: "neutral oil", notes: "such as grapeseed or avocado oil")],
            instructions: ["Heat a medium pot over medium-high heat and add the oil."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertFalse(result.ingredients.isEmpty, "Expected at least one ingredient")
        let oil = result.ingredients.first ?? ""
        XCTAssertTrue(oil.hasPrefix("1/4"), "Expected amount '1/4', got '\(oil)'")
        XCTAssertTrue(oil.contains("cup"), "Expected unit 'cup' in '\(oil)'")
        XCTAssertTrue(oil.contains("neutral oil"), "Expected name 'neutral oil' in '\(oil)'")
    }

    func testParse_wprm_fractionInNestedSpan_doesNotProduce1Cup() {
        // Explicit guard: the buggy output "1 cup neutral oil" must not appear
        let html = wprmHTML(
            ingredients: [wprmIngredientLI(fractionAmount: ("1", "4"), unit: "cup", name: "neutral oil")],
            instructions: ["Heat a medium pot over medium-high heat and add the oil."]
        )
        let result = RecipeParser.parse(html: html)
        let oil = result.ingredients.first ?? ""
        XCTAssertNotEqual(oil, "1 cup neutral oil", "Bug regression: 1/4 must not collapse to '1 cup'")
    }

    func testParse_wprm_plainTextAmount_stillWorks() {
        let html = wprmHTML(
            ingredients: [wprmIngredientLI(plainAmount: "2", unit: "tbsp", name: "ghee")],
            instructions: ["Melt the ghee in a pan over medium heat until fragrant."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertFalse(result.ingredients.isEmpty)
        XCTAssertEqual(result.ingredients.first, "2 tbsp ghee")
    }

    func testParse_wprm_unicodeFractionAmount_stillWorks() {
        // WPRM sometimes emits Unicode fractions directly (e.g. ¼ for 1/4)
        let html = wprmHTML(
            ingredients: [wprmIngredientLI(plainAmount: "¼", unit: "cup", name: "ghee")],
            instructions: ["Melt the ghee in a pan over medium heat until fragrant."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertFalse(result.ingredients.isEmpty)
        let ghee = result.ingredients.first ?? ""
        XCTAssertTrue(ghee.hasPrefix("¼"), "Expected '¼' prefix, got '\(ghee)'")
    }

    func testParse_wprm_mixedNumberAmount() {
        // "1 1/2 cups" — whole number before fraction span
        let html = wprmHTML(
            ingredients: [wprmIngredientLI(mixedAmount: ("1", "1", "2"), unit: "cups", name: "water")],
            instructions: ["Add water to the pot and bring to a boil over high heat."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertFalse(result.ingredients.isEmpty)
        let water = result.ingredients.first ?? ""
        // Should contain both the whole part and the fraction
        XCTAssertTrue(water.contains("1/2") || water.contains("1 1/2"), "Expected '1 1/2' in '\(water)'")
    }

    func testParse_wprm_extractsNameAndCuisine() {
        let html = wprmHTML(
            name: "Aloo Gosht",
            cuisine: "Pakistani",
            course: "Main Course",
            ingredients: [wprmIngredientLI(plainAmount: "1", unit: "lb", name: "lamb")],
            instructions: ["Sear the lamb in oil over high heat for five to six minutes."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Aloo Gosht")
        XCTAssertEqual(result.cuisine, "Pakistani")
        XCTAssertEqual(result.category, "Main Course")
    }

    func testParse_wprm_decodesEntitiesInCuisineAndCourse() {
        let html = wprmHTML(
            name: "Caf&eacute; Au Lait Cake",
            cuisine: "Caf&eacute;",
            course: "Dessert &amp; Snacks",
            ingredients: [wprmIngredientLI(plainAmount: "1", unit: "cup", name: "flour")],
            instructions: ["Whisk everything together and bake for thirty minutes."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.name, "Café Au Lait Cake")
        XCTAssertEqual(result.cuisine, "Café")
        XCTAssertEqual(result.category, "Dessert & Snacks")
    }

    func testIsIngredientLine_recognisesEveryFractionGlyph() {
        for glyph in RecipeParser.unicodeFractionCharacters {
            XCTAssertTrue(RecipeParser.isIngredientLine("\(glyph) onion"), "missed \(glyph)")
        }
    }

    // The text path and IngredientLineParser share RecipeParser.listMarkerCharacters; WPRM "▢" used to survive the text path.
    func testCheckboxMarker_treatedAsIngredientOnTextPathAndByLineParser() {
        XCTAssertTrue(RecipeParser.isIngredientLine("▢ 2 eggs"))
        let lines = ["Ingredients", "▢ 2 eggs", "▢ 1 cup flour"]
        XCTAssertEqual(RecipeParser.extractIngredients(from: lines.joined(separator: "\n"), lines: lines), ["2 eggs", "1 cup flour"])

        let parsed = IngredientLineParser.parse("▢ 2 eggs")
        XCTAssertEqual(parsed.quantity, 2)
        XCTAssertEqual(parsed.name, "eggs")
    }

    func testFractionGlyphs_allNormalisedByIngredientLineParser() {
        for glyph in RecipeParser.unicodeFractionCharacters {
            XCTAssertNotEqual(IngredientLineParser.normaliseUnicodeFractions(String(glyph)), String(glyph), "\(glyph) not mapped")
        }
    }

    func testParse_jsonLD_rejectsImplausibleServings() {
        for yield in ["0", "999999", "\"0 servings\"", "[\"250 cookies\"]"] {
            XCTAssertNil(RecipeParser.parse(html: jsonLDHTML(recipeYield: yield)).servings, "accepted \(yield)")
        }
        XCTAssertEqual(RecipeParser.parse(html: jsonLDHTML(recipeYield: "\"Serves 6\"")).servings, 6)
    }

    func testParse_wprm_extractsCookTime() {
        let html = wprmHTML(
            cookMinutes: 135,
            ingredients: [wprmIngredientLI(plainAmount: "1", unit: "lb", name: "lamb")],
            instructions: ["Cook the lamb with spices for two hours until tender."]
        )
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.cookTime, 135)
    }

    // MARK: - JSON-LD HowToSection nesting

    /// Regression: sections were previously collapsed with `.joined(separator: " ")`, turning
    /// multiple steps into a single long string and losing all step boundaries.
    func testParse_jsonLD_howToSection_flattensIntoIndividualSteps() {
        let html = jsonLDHTML_howToSections(sections: [
            ("Stovetop Method", [
                "Heat oil in a large pot over medium-high heat until shimmering.",
                "Add the lamb and sear for six to seven minutes, stirring occasionally."
            ]),
            ("Finishing", [
                "Stir in yogurt and add the potatoes with two cups of water.",
                "Simmer for twenty-five minutes until potatoes are fork tender."
            ])
        ])
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.instructions.count, 4, "Expected 4 individual steps, got \(result.instructions.count): \(result.instructions)")
    }

    func testParse_jsonLD_howToSection_eachStepIsIndependent() {
        let step1 = "Heat oil in a large pot over medium-high heat until shimmering."
        let step2 = "Add the lamb and sear for six to seven minutes, stirring occasionally."
        let html = jsonLDHTML_howToSections(sections: [("Method", [step1, step2])])
        let result = RecipeParser.parse(html: html)
        XCTAssertTrue(result.instructions.contains(step1), "Step 1 missing from \(result.instructions)")
        XCTAssertTrue(result.instructions.contains(step2), "Step 2 missing from \(result.instructions)")
    }

    func testParse_jsonLD_howToSection_doesNotJoinStepsIntoOneString() {
        let step1 = "Heat oil in a large pot over medium-high heat until shimmering."
        let step2 = "Add the lamb and sear for six to seven minutes, stirring occasionally."
        let html = jsonLDHTML_howToSections(sections: [("Method", [step1, step2])])
        let result = RecipeParser.parse(html: html)
        // If steps were joined, there would be exactly one instruction containing both texts
        let wronglyJoined = result.instructions.first(where: { $0.contains(step1) && $0.contains(step2) })
        XCTAssertNil(wronglyJoined, "Steps must not be joined into a single instruction string")
    }

    func testParse_jsonLD_mixedFlatAndSectionSteps() {
        // Some recipes have a flat HowToStep followed by a HowToSection
        let html = """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "Recipe",
          "name": "Mixed Instructions Recipe",
          "recipeIngredient": ["1 cup flour"],
          "recipeInstructions": [
            { "@type": "HowToStep", "text": "Preheat oven to 350 degrees Fahrenheit before you begin." },
            {
              "@type": "HowToSection",
              "name": "Make the dough",
              "itemListElement": [
                { "@type": "HowToStep", "text": "Combine flour and butter until the mixture resembles breadcrumbs." },
                { "@type": "HowToStep", "text": "Add water gradually and mix until a smooth dough forms." }
              ]
            }
          ]
        }
        </script>
        </head><body></body></html>
        """
        let result = RecipeParser.parse(html: html)
        XCTAssertEqual(result.instructions.count, 3, "Expected 3 steps (1 flat + 2 from section), got \(result.instructions.count)")
    }

    // MARK: - Real-world fixture: Aloo Gosht (teaforturmeric.com)

    /// JSON-LD fixture mirroring teaforturmeric.com (WPRM) schema.org/Recipe; checks key ingredients parse verbatim, including the fractions behind the "1/4 → 1 cup" regression.
    func testParse_alooGosht_jsonLD_ingredientsPreservedVerbatim() {
        let result = RecipeParser.parse(html: alooGoshtJSONLDHTML())
        XCTAssertEqual(result.name, "Aloo Gosht (Mutton/Lamb and Potato Curry)")
        XCTAssertTrue(result.ingredients.contains("1/4 cup neutral oil, such as grapeseed or avocado oil"),
                      "1/4 cup oil missing or mangled in: \(result.ingredients)")
        XCTAssertTrue(result.ingredients.contains("1 tbsp ghee, sub butter"),
                      "ghee missing in: \(result.ingredients)")
        XCTAssertTrue(result.ingredients.contains("1/2 tsp turmeric powder"),
                      "turmeric missing in: \(result.ingredients)")
    }

    func testParse_alooGosht_jsonLD_metadata() {
        let result = RecipeParser.parse(html: alooGoshtJSONLDHTML())
        XCTAssertEqual(result.cookTime, 135)   // PT2H15M
        XCTAssertEqual(result.servings, 4)
        XCTAssertEqual(result.cuisine, "Pakistani")
        XCTAssertEqual(result.category, "Main Course")
    }

    func testParse_alooGosht_jsonLD_instructionCount() {
        let result = RecipeParser.parse(html: alooGoshtJSONLDHTML())
        // Stovetop: 8 steps, Instant Pot: 5 steps = 13 total
        XCTAssertEqual(result.instructions.count, 13,
                       "Expected 13 steps from two HowToSection blocks, got \(result.instructions.count)")
    }

    func testParse_alooGosht_jsonLD_noIngredientHasWrongAmount() {
        let result = RecipeParser.parse(html: alooGoshtJSONLDHTML())
        for ingredient in result.ingredients {
            XCTAssertFalse(ingredient == "1 cup neutral oil",
                           "Bug: '1/4 cup' was mis-parsed as '1 cup'")
        }
    }

    // MARK: - Additional test helpers

    /// Builds a minimal WPRM-style HTML page.
    private func wprmHTML(
        name: String = "Test Recipe",
        cuisine: String? = nil,
        course: String? = nil,
        cookMinutes: Int? = nil,
        servings: Int = 4,
        ingredients: [String] = [],
        instructions: [String] = []
    ) -> String {
        let cuisineSpan = cuisine.map { "<span class=\"wprm-recipe-cuisine\">\($0)</span>" } ?? ""
        let courseSpan = course.map { "<span class=\"wprm-recipe-course\">\($0)</span>" } ?? ""
        let cookSpan = cookMinutes.map { "<span class=\"wprm-recipe-cook_time-minutes\">\($0)</span>" } ?? ""
        let ingredientItems = ingredients.joined(separator: "\n")
        let instructionItems = instructions.map {
            "<li class=\"wprm-recipe-instruction\"><div class=\"wprm-recipe-instruction-text\">\($0)</div></li>"
        }.joined(separator: "\n")

        return """
        <html><head><title>\(name)</title></head><body>
        <div class="wprm-recipe-container" id="wprm-recipe-1">
          <span class="wprm-recipe-name">\(name)</span>
          \(cuisineSpan)\(courseSpan)\(cookSpan)
          <span class="wprm-recipe-servings" data-recipe="1" data-servings="\(servings)">\(servings)</span>
          <ul class="wprm-recipe-ingredients">
            \(ingredientItems)
          </ul>
          <ol class="wprm-recipe-instructions">
            \(instructionItems)
          </ol>
        </div>
        </body></html>
        """
    }

    /// WPRM `<li>` for a plain text amount (no nested fraction spans).
    private func wprmIngredientLI(plainAmount: String, unit: String = "", name: String, notes: String = "") -> String {
        let unitSpan = unit.isEmpty ? "" : "<span class=\"wprm-recipe-ingredient-unit\">\(unit)</span>"
        let notesSpan = notes.isEmpty ? "" : "<span class=\"wprm-recipe-ingredient-notes\">\(notes)</span>"
        return """
        <li class="wprm-recipe-ingredient">
          <span class="wprm-recipe-ingredient-amount">\(plainAmount)</span>
          \(unitSpan)
          <span class="wprm-recipe-ingredient-name">\(name)</span>
          \(notesSpan)
        </li>
        """
    }

    /// WPRM `<li>` where the amount is a pure fraction rendered in nested spans (e.g. 1/4).
    /// This is the structure that triggered the "1/4 → 1 cup" regression.
    private func wprmIngredientLI(fractionAmount: (numerator: String, denominator: String), unit: String = "", name: String, notes: String = "") -> String {
        let unitSpan = unit.isEmpty ? "" : "<span class=\"wprm-recipe-ingredient-unit\">\(unit)</span>"
        let notesSpan = notes.isEmpty ? "" : "<span class=\"wprm-recipe-ingredient-notes\">\(notes)</span>"
        return """
        <li class="wprm-recipe-ingredient">
          <span class="wprm-recipe-ingredient-amount"><span class="wprm-recipe-fraction"><span class="wprm-recipe-fraction-numerator">\(fractionAmount.numerator)</span><span class="wprm-recipe-fraction-slash">/</span><span class="wprm-recipe-fraction-denominator">\(fractionAmount.denominator)</span></span></span>
          \(unitSpan)
          <span class="wprm-recipe-ingredient-name">\(name)</span>
          \(notesSpan)
        </li>
        """
    }

    /// WPRM `<li>` for a mixed number amount (whole + fraction spans), e.g. "1 1/2 cups".
    private func wprmIngredientLI(mixedAmount: (whole: String, numerator: String, denominator: String), unit: String = "", name: String) -> String {
        let unitSpan = unit.isEmpty ? "" : "<span class=\"wprm-recipe-ingredient-unit\">\(unit)</span>"
        return """
        <li class="wprm-recipe-ingredient">
          <span class="wprm-recipe-ingredient-amount">\(mixedAmount.whole)<span class="wprm-recipe-fraction"><span class="wprm-recipe-fraction-numerator">\(mixedAmount.numerator)</span><span class="wprm-recipe-fraction-slash">/</span><span class="wprm-recipe-fraction-denominator">\(mixedAmount.denominator)</span></span></span>
          \(unitSpan)
          <span class="wprm-recipe-ingredient-name">\(name)</span>
        </li>
        """
    }

    /// JSON-LD with `recipeInstructions` as an array of `HowToSection` objects.
    private func jsonLDHTML_howToSections(sections: [(name: String, steps: [String])]) -> String {
        let sectionsJSON = sections.map { section in
            let stepsJSON = section.steps.map { step in
                "{\"@type\":\"HowToStep\",\"text\":\"\(step)\"}"
            }.joined(separator: ",")
            return """
            {
              "@type": "HowToSection",
              "name": "\(section.name)",
              "itemListElement": [\(stepsJSON)]
            }
            """
        }.joined(separator: ",")

        return """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "Recipe",
          "name": "Sectioned Recipe",
          "recipeIngredient": ["1 cup flour", "2 eggs"],
          "recipeInstructions": [\(sectionsJSON)]
        }
        </script>
        </head><body></body></html>
        """
    }

    /// Realistic Aloo Gosht JSON-LD (teaforturmeric.com/WPRM schema.org/Recipe) with two HowToSection blocks (Stovetop + Instant Pot) and fractional amounts.
    private func alooGoshtJSONLDHTML() -> String {
        """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org/",
          "@type": "Recipe",
          "name": "Aloo Gosht (Mutton/Lamb and Potato Curry)",
          "description": "A traditional Pakistani-style Mutton/Lamb and Potato Curry. Make this recipe with lamb or goat over stovetop or Instant Pot.",
          "image": "https://www.teaforturmeric.com/wp-content/uploads/2016/11/Aloo-Gosht-13-1.jpg",
          "author": { "@type": "Person", "name": "Izzah Cheema" },
          "datePublished": "2022-03-11",
          "cookTime": "PT2H15M",
          "recipeYield": "4 servings",
          "recipeCategory": "Main Course",
          "recipeCuisine": "Pakistani",
          "recipeIngredient": [
            "1/4 cup neutral oil, such as grapeseed or avocado oil",
            "1 tbsp ghee, sub butter",
            "1-1.2 lb bone-in goat or lamb meat, cut into ~2\\u201d pieces",
            "1 3/4 tsp kosher salt, divided",
            "6-7 garlic cloves, crushed or finely chopped",
            "1 inch ginger, crushed or finely chopped",
            "1 medium yellow onion, finely chopped",
            "2 small tomatoes, roughly pur\\u00e9ed",
            "1-2 small green chili peppers",
            "2 green cardamom pods",
            "3 whole cloves",
            "1/2 tsp cumin seeds",
            "1.5-2 tsp coriander powder",
            "1/2-1 tsp cumin powder",
            "1/2 tsp red chili powder",
            "1/2 tsp turmeric powder",
            "1/4 tsp ground black pepper",
            "1 tbsp plain whole-milk yogurt, whisked",
            "2 small russet potatoes, peeled and cut into 1.5-2\\u201d cubes",
            "1/2 tsp garam masala",
            "2 tbsp cilantro leaves, chopped"
          ],
          "recipeInstructions": [
            {
              "@type": "HowToSection",
              "name": "Stovetop Method",
              "itemListElement": [
                { "@type": "HowToStep", "text": "Heat a medium Dutch oven over medium-high heat. Add oil and ghee. Once hot, add meat and 3/4 tsp salt. Saut\\u00e9 for 6-7 minutes until seared." },
                { "@type": "HowToStep", "text": "Add garlic and ginger and saut\\u00e9 for another minute until no longer raw." },
                { "@type": "HowToStep", "text": "Add onion, tomatoes, green chili, whole spices, ground spices, and remaining 1 tsp salt. Add 1 to 1 1/4 cups water and bring to a boil." },
                { "@type": "HowToStep", "text": "Reduce heat to a gentle simmer. Cover and cook for 1 hour 30 minutes until meat is fully cooked and breaks when pressed with a wooden spoon." },
                { "@type": "HowToStep", "text": "Increase heat to high and saut\\u00e9 out remaining moisture for 5-7 minutes. Continue to saut\\u00e9 (bhunai) for another 5-6 minutes until oil separates." },
                { "@type": "HowToStep", "text": "Reduce heat to low and stir in yogurt. Add potatoes and 2 to 2 1/4 cups water." },
                { "@type": "HowToStep", "text": "Bring to a boil, then reduce to a simmer. Cover and cook for 23-25 minutes until potatoes are fork tender. Taste and adjust salt." },
                { "@type": "HowToStep", "text": "Uncover and simmer until oil rises to top, about 2-3 minutes. Garnish with garam masala and cilantro. Serve with roti, paratha, naan, or basmati rice." }
              ]
            },
            {
              "@type": "HowToSection",
              "name": "Instant Pot Method",
              "itemListElement": [
                { "@type": "HowToStep", "text": "Select Saut\\u00e9-More/High on the Instant Pot. Add oil, ghee, meat, and 3/4 tsp salt. Saut\\u00e9 5 minutes. Add garlic, ginger, onion, tomatoes, chili, spices, and remaining salt." },
                { "@type": "HowToStep", "text": "Add up to 1/4 cup water if needed. Moisture should cover at least 1/3 of the meat." },
                { "@type": "HowToStep", "text": "Cancel Saut\\u00e9. Pressure Cook on High for 20 minutes. Natural release for 10 minutes. Meat should break when pressed." },
                { "@type": "HowToStep", "text": "Select Saut\\u00e9-More/High. Saut\\u00e9 out moisture for 5-7 minutes then continue bhunai for 5-6 minutes until oil separates." },
                { "@type": "HowToStep", "text": "Cancel Saut\\u00e9. Stir in yogurt. Add potatoes and 2 cups water. Pressure Cook on High for 5-6 minutes. Natural release 5 minutes. Garnish and serve." }
              ]
            }
          ]
        }
        </script>
        </head><body></body></html>
        """
    }

    // MARK: - Idempotency

    func testParse_calledTwice_returnsSameResult() {
        let html = jsonLDHTML(name: "Tacos", ingredients: ["tortilla", "beef"])
        let first = RecipeParser.parse(html: html)
        let second = RecipeParser.parse(html: html)
        XCTAssertEqual(first.name, second.name)
        XCTAssertEqual(first.ingredients, second.ingredients)
        XCTAssertEqual(first.confidence, second.confidence)
    }

    // MARK: - Helpers

    private func jsonLDHTML(
        name: String = "Test Recipe",
        ingredients: [String] = ["1 cup flour"],
        instructions: [String] = ["Mix everything together and bake for 30 minutes."],
        prepTime: String = "PT10M",
        cookTime: String = "PT20M",
        recipeYield: String = "4",
        image: String? = nil
    ) -> String {
        let ingredientsJSON = ingredients.map { "\"\($0)\"" }.joined(separator: ", ")
        let instructionsJSON = instructions.map { "{\"@type\":\"HowToStep\",\"text\":\"\($0)\"}" }.joined(separator: ", ")
        let imageJSON = image.map { ",\n          \"image\": \($0)" } ?? ""

        return """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "Recipe",
          "name": "\(name)",
          "recipeIngredient": [\(ingredientsJSON)],
          "recipeInstructions": [\(instructionsJSON)],
          "prepTime": "\(prepTime)",
          "cookTime": "\(cookTime)",
          "recipeYield": \(recipeYield)\(imageJSON)
        }
        </script>
        </head><body></body></html>
        """
    }

    private func jsonLDGraphHTML(name: String) -> String {
        """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@graph": [
            { "@type": "WebSite", "name": "Food Blog" },
            {
              "@type": "Recipe",
              "name": "\(name)",
              "recipeIngredient": ["2 cups arborio rice"],
              "recipeInstructions": [{"@type":"HowToStep","text":"Toast the rice in butter for two minutes."}]
            }
          ]
        }
        </script>
        </head><body></body></html>
        """
    }

    /// JSON-LD where "@type" is an array — as used by Smitten Kitchen and other WordPress sites.
    private func jsonLDHTML_typeArray(
        name: String = "Test Recipe",
        ingredients: [String] = ["1 cup flour"],
        instructions: [String] = ["Mix everything together and bake for 30 minutes."]
    ) -> String {
        let ingredientsJSON = ingredients.map { "\"\($0)\"" }.joined(separator: ", ")
        let instructionsJSON = instructions.map { "{\"@type\":\"HowToStep\",\"text\":\"\($0)\"}" }.joined(separator: ", ")
        return """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": ["Recipe"],
          "name": "\(name)",
          "recipeIngredient": [\(ingredientsJSON)],
          "recipeInstructions": [\(instructionsJSON)]
        }
        </script>
        </head><body></body></html>
        """
    }

    /// JSON-LD @graph where the Recipe node has "@type" as an array.
    private func jsonLDGraphHTML_typeArray(name: String) -> String {
        """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@graph": [
            { "@type": ["WebSite"], "name": "Food Blog" },
            {
              "@type": ["Recipe"],
              "name": "\(name)",
              "recipeIngredient": ["1 cup lentils"],
              "recipeInstructions": [{"@type":"HowToStep","text":"Simmer lentils until tender."}]
            }
          ]
        }
        </script>
        </head><body></body></html>
        """
    }

    /// JSON-LD with no recipeInstructions field at all.
    private func jsonLDHTML_noInstructions(name: String, ingredients: [String]) -> String {
        let ingredientsJSON = ingredients.map { "\"\($0)\"" }.joined(separator: ", ")
        return """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "Recipe",
          "name": "\(name)",
          "recipeIngredient": [\(ingredientsJSON)]
        }
        </script>
        </head><body></body></html>
        """
    }
}

// MARK: - DOM-list fallback header filtering

@Suite("RecipeParser DOM-list header filtering")
struct RecipeParserDOMListHeaderTests {

    private func html(items: [String]) -> String {
        let lis = items.map { "<li class=\"recipe-ingredient\">\($0)</li>" }.joined()
        return "<html><head><title>Pasta Bake</title></head><body><ul>\(lis)</ul></body></html>"
    }

    @Test("Header-only lines from the shared vocabulary are dropped")
    func dropsHeaderLines() throws {
        let result = try #require(RecipeParser.extractDOMList(from: html(items: [
            "Ingredients", "For the sauce:", "200g pasta", "Method", "Advertisement", "1 onion"
        ])))
        #expect(result.ingredients == ["200g pasta", "1 onion"])
    }

    @Test("Ingredients containing a header word are kept (exact-line match only)")
    func keepsIngredientsContainingHeaderWords() throws {
        let result = try #require(RecipeParser.extractDOMList(from: html(items: [
            "400g tomato sauce", "1 pizza base", "Sauce"
        ])))
        #expect(result.ingredients == ["400g tomato sauce", "1 pizza base"])
    }
}

/// Tester feedback 1: an imported cuisine is one clean name the Recipes cuisine filter can group.
@Suite struct ImportedCuisineTests {

    private func jsonLD(cuisine: String) -> String {
        """
        <html><head><script type="application/ld+json">
        {"@context":"https://schema.org","@type":"Recipe","name":"Lasagne",
         "recipeIngredient":["500 g beef mince","12 lasagne sheets"],
         "recipeInstructions":["Brown the mince, layer with sheets and sauce, then bake for 40 minutes."],
         "recipeCuisine":\(cuisine)}
        </script></head><body></body></html>
        """
    }

    private func wprm(cuisineMarkup: String) -> String {
        """
        <html><body><div class="wprm-recipe-container">
          <span class="wprm-recipe-name">Lasagne</span>
          \(cuisineMarkup)
          <ul class="wprm-recipe-ingredients"><li class="wprm-recipe-ingredient"><span class="wprm-recipe-ingredient-amount">500</span> <span class="wprm-recipe-ingredient-unit">g</span> <span class="wprm-recipe-ingredient-name">beef mince</span></li></ul>
          <ol class="wprm-recipe-instructions"><li class="wprm-recipe-instruction"><div class="wprm-recipe-instruction-text">Brown the mince, layer with sheets and sauce, then bake.</div></li></ol>
        </div></body></html>
        """
    }

    @Test(arguments: [
        ("\"Italian\"", "Italian"),
        ("\"Italian, Mediterranean\"", "Italian"),
        ("\"Italian &amp; Sicilian\"", "Italian & Sicilian"),
        ("[\"  \", \"Italian\"]", "Italian"),
        ("\"  Italian \"", "Italian"),
    ])
    func jsonLDCuisineIsOneCleanName(value: String, expected: String) {
        #expect(RecipeParser.parse(html: jsonLD(cuisine: value)).cuisine == expected)
    }

    @Test func blankJSONLDCuisineIsLeftEmpty() {
        #expect(RecipeParser.parse(html: jsonLD(cuisine: "\"  \"")).cuisine == nil)
    }

    /// Real WPRM pages wrap the value in a container with a "Cuisine:" label; the label must not become the cuisine.
    @Test func wprmLabelIsNotTheCuisine() {
        let markup = """
        <div class="wprm-recipe-block-container wprm-recipe-cuisine-container">\
        <span class="wprm-recipe-details-label wprm-recipe-cuisine-label">Cuisine: </span>\
        <span class="wprm-recipe-cuisine wprm-block-text-normal">Italian, Mediterranean</span></div>
        <div class="wprm-recipe-course-container"><span class="wprm-recipe-course-label">Course: </span>\
        <span class="wprm-recipe-course wprm-block-text-normal">Main Course</span></div>
        """
        let result = RecipeParser.parse(html: wprm(cuisineMarkup: markup))
        #expect(result.cuisine == "Italian")
        #expect(result.category == "Main Course")
    }

    @Test(arguments: ["Italian, Mediterranean", "Caf&eacute;, Bistro", " , "])
    func cuisineNameTakesTheFirstNamedEntry(raw: String) {
        let expected: String? = switch raw {
        case "Italian, Mediterranean": "Italian"
        case "Caf&eacute;, Bistro": "Café"
        default: nil
        }
        #expect(RecipeParser.cuisineName(raw) == expected)
    }

    /// A course or meal in `recipeCuisine` ("Dinner", "Main Course") isn't a cuisine: it would show in the cuisine
    /// filter and count toward Globetrotter. The next named entry stands in when there is one.
    @Test(arguments: [
        ("Dinner", nil), ("Main Course", nil), ("main dish", nil), ("  DESSERT ", nil), ("Breakfast", nil),
        ("Side Dish", nil), ("Appetizer", nil), ("Snack", nil), ("Soup", nil), ("Drinks", nil),
        ("Dinner, Italian", "Italian"), ("Main Course, Dinner, Thai", "Thai"), ("Dinner; Italian", "Italian"),
        ("Lunch/Dinner", nil), ("Breakfast & Brunch", nil), ("Appetizers and Snacks, Greek", "Greek"),
        ("Italian & Sicilian", "Italian & Sicilian"),
    ] as [(String, String?)])
    func courseWordsAreNotACuisine(raw: String, expected: String?) {
        #expect(RecipeParser.cuisineName(raw) == expected)
    }

    @Test(arguments: ["American", "Indian", "Soul Food", "Middle Eastern", "Tex-Mex"])
    func realCuisinesAreKept(raw: String) {
        #expect(RecipeParser.cuisineName(raw) == raw)
    }

    @Test func jsonLDCuisineArraySkipsCourseWords() {
        #expect(RecipeParser.parse(html: jsonLD(cuisine: "[\"Dinner\", \"Mexican\"]")).cuisine == "Mexican")
        #expect(RecipeParser.parse(html: jsonLD(cuisine: "\"Main Course\"")).cuisine == nil)
    }

    @Test func wprmCourseWordIsNotTheCuisine() {
        let markup = "<span class=\"wprm-recipe-cuisine\">Dinner</span>"
        #expect(RecipeParser.parse(html: wprm(cuisineMarkup: markup)).cuisine == nil)
    }

    /// Owner #40: diets, occasions and descriptors in `recipeCuisine` aren't cuisines. Diet words become diet tags,
    /// occasions and descriptors are dropped, the first real cuisine stays.
    @Test(arguments: [
        ("Vegetarian", nil, ["Vegetarian"]), ("Healthy", nil, []), ("Christmas", nil, []),
        ("Comfort Food", nil, []), ("Fusion", nil, []), ("Quick & Easy", nil, []),
        ("Vegan, Gluten-Free, Thai", "Thai", ["Vegan", "Gluten Free"]),
        ("Christmas, British", "British", []), ("dairy-free; Keto", nil, ["Dairy Free", "Keto"]),
        ("Vegetarian, Indian, Vegetarian", "Indian", ["Vegetarian"]), ("Low Carb", nil, ["Low Carb"]),
        ("Vegan & Gluten Free", nil, ["Vegan", "Gluten Free"]), ("Vegetarian/Vegan", nil, ["Vegetarian", "Vegan"]),
        ("Plant-Based", nil, []),
        ("Italian", "Italian", []), ("Soul Food", "Soul Food", []), ("Tex-Mex", "Tex-Mex", []),
    ] as [(String, String?, [String])])
    func dietAndOccasionWordsAreNotACuisine(raw: String, cuisine: String?, diets: [String]) {
        let fields = RecipeParser.cuisineFields(raw)
        #expect(fields.cuisine == cuisine)
        #expect(fields.dietTags == diets)
        #expect(RecipeParser.cuisineName(raw) == cuisine)
    }

    @Test func jsonLDCuisineDietWordsBecomeDietTags() {
        let result = RecipeParser.parse(html: jsonLD(cuisine: "[\"Vegetarian\", \"Healthy\", \"Mexican\"]"))
        #expect(result.cuisine == "Mexican")
        #expect(result.dietTags == ["Vegetarian"])
    }

    /// A course word in `recipeCuisine` fills an empty category; a page's own `recipeCategory` wins.
    @Test func cuisineCourseWordFillsAnEmptyCategory() {
        #expect(RecipeParser.parse(html: jsonLD(cuisine: "\"Dessert, French\"")).category == "Dessert")
        let markup = "<span class=\"wprm-recipe-course\">Main Course</span><span class=\"wprm-recipe-cuisine\">Dinner, Vegan</span>"
        let wprmResult = RecipeParser.parse(html: wprm(cuisineMarkup: markup))
        #expect(wprmResult.category == "Main Course")
        #expect(wprmResult.cuisine == nil)
        #expect(wprmResult.dietTags == ["Vegan"])
        let courseOnly = RecipeParser.parse(html: wprm(cuisineMarkup: "<span class=\"wprm-recipe-cuisine\">Dinner</span>"))
        #expect(courseOnly.category == "Dinner")
    }

    @Test func pageCategoryWinsOverACuisineCourseWord() {
        let html = jsonLD(cuisine: "\"Dessert\", \"recipeCategory\": \"Main\"")
        #expect(RecipeParser.parse(html: html).category == "Main")
    }
}

@Suite("RecipeParser extractDifficulty")
struct RecipeParserDifficultyTests {

    @Test(
        "A difficulty label is read whole by the one Difficulty parser",
        arguments: [
            ("Difficulty: Medium-hard", "Intermediate"),
            ("Difficulty level: Expert", "Expert"),
            ("Skill level: Not for beginners", "Intermediate"),
            ("Serves 4\nLevel: easy\nPrep 10 mins", "Basic"),
            ("Difficulty: Challenging", "Expert"),
            ("Difficulty: easy\nSpice level: hard", "Basic"),
            ("Difficulty Easy\nServes 4", "Basic"),
            ("Serves 4 Difficulty: Hard", "Expert"),
            ("Serves 4 | Difficulty - Easy", "Basic"),
            ("Serves 4 Difficulty Easy", "Basic"),
            ("Prep 10 mins Difficulty Easy", "Basic")
        ]
    )
    func readsTheWholeLabel(text: String, expected: String) {
        #expect(RecipeParser.extractDifficulty(from: text) == expected)
    }

    @Test(
        "Text that names no difficulty level gives none",
        arguments: ["Spice level: hard", "Difficulty: Hardly any effort", "Sea level: 2 m", "No label here"]
    )
    func noLevelGivesNil(text: String) {
        #expect(RecipeParser.extractDifficulty(from: text) == nil)
    }

    @Test(
        "Prose that mentions difficulty mid-line is not a label",
        arguments: [
            "The difficulty is it's easy to overcook",
            "Watch the heat: the difficulty here is keeping it simple",
            "No real difficulty level here, just hard work",
            "Difficulty aside, this is easy",
            "Levelling the cake is easy",
            "Level up your easy dinners"
        ]
    )
    func proseMentionIsNotALabel(text: String) {
        #expect(RecipeParser.extractDifficulty(from: text) == nil)
    }

    @Test(
        "A label's value stops where the line's next field starts",
        arguments: [
            ("Difficulty: Easy 2 hard-boiled eggs", "Basic"),
            ("Difficulty: Easy Spice level: hard", "Basic"),
            ("Difficulty: Easy Prep time: 10 mins, hard boil the eggs", "Basic"),
            ("Difficulty: EasyServes 4 with hard cheese", "Basic"),
            ("Skill level: Not for beginners Serves: 4", "Intermediate"),
            ("Difficulty: Medium-hard Cook Time: 20 mins", "Intermediate"),
            ("Difficulty: 1 - Easy", "Basic"),
            ("Difficulty: 3/5 Medium", "Intermediate"),
            ("Difficulty: 2/5 – Easy", "Basic"),
            ("Skill level: 1 (Beginner)", "Basic"),
            ("Difficulty: Level 2 (easy)", "Basic"),
            ("Difficulty: Not too hard: a weeknight dish", "Intermediate")
        ]
    )
    func valueStopsAtTheNextField(text: String, expected: String) {
        #expect(RecipeParser.extractDifficulty(from: text) == expected)
    }
}
