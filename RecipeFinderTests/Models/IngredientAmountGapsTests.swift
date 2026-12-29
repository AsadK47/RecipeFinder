import Testing
@testable import RecipeFinder

/// Missing-amount detection drives the full-width "no amount" row and the "add your amounts" card on recipe detail.
@Suite("Ingredient amount gaps")
struct IngredientAmountGapsTests {

    private func ingredient(_ name: String, _ quantity: Double) -> Ingredient {
        Ingredient(baseQuantity: quantity, unit: "", name: name)
    }

    @Test("A core ingredient with no amount is a gap", arguments: ["self-raising flour", "boneless chicken thighs", "salt"])
    func coreIngredientWithoutAmountIsMissing(name: String) {
        #expect(ingredient(name, 0).isMissingAmount)
    }

    @Test("Ingredients that never need an amount are not gaps", arguments: [
        "salt and pepper", "fresh coriander, to garnish", "oil, for frying", "ice cubes", "icing sugar, to dust",
        "salt, to taste", "chilli flakes, optional", "lukewarm water, for dipping the rice paper"
    ])
    func amountOptionalIngredientsAreNotMissing(name: String) {
        #expect(!ingredient(name, 0).isMissingAmount)
    }

    @Test("An ingredient with an amount is never a gap")
    func ingredientWithAmountIsNotMissing() {
        #expect(!ingredient("flour", 300).isMissingAmount)
    }

    @Test("A saved line that says its amount after about is not a gap", arguments: ["about 2 onions", "approx. 200g flour"])
    func savedAboutLineIsNotMissing(name: String) {
        #expect(!ingredient(name, 0).isMissingAmount)
    }

    @Test("Mostly missing when at least half the ingredients lack a needed amount")
    func mostlyMissingThreshold() {
        let half = [ingredient("flour", 0), ingredient("sugar", 100)]
        let fewer = [ingredient("flour", 0), ingredient("sugar", 100), ingredient("eggs", 2)]
        let onlyOptional = [ingredient("salt, to taste", 0), ingredient("sugar", 100)]
        #expect(IngredientAmountGaps.isMostlyMissing(half))
        #expect(!IngredientAmountGaps.isMostlyMissing(fewer))
        #expect(!IngredientAmountGaps.isMostlyMissing(onlyOptional))
        #expect(!IngredientAmountGaps.isMostlyMissing([]))
    }

    @Test("An amount-less row offers Add amount only when editing is wired and the amount is needed")
    func addAmountButtonVisibility() {
        let flour = ingredient("flour", 0)
        let none: (quantity: String?, unit: String?) = (nil, nil)
        #expect(IngredientRowView.showsAddAmount(for: flour, amount: none, canEdit: true))
        #expect(!IngredientRowView.showsAddAmount(for: flour, amount: none, canEdit: false))
        #expect(!IngredientRowView.showsAddAmount(for: ingredient("salt, to taste", 0), amount: none, canEdit: true))
        #expect(!IngredientRowView.showsAddAmount(for: ingredient("flour", 300), amount: ("300", "g"), canEdit: true))
    }

    /// Several rows can offer "Add amount", so each button says which line it belongs to.
    @Test("The Add amount button names its line in VoiceOver, even when the line names no food", arguments: [
        ("chicken thighs, diced", "Add amount for Chicken Thighs"),
        ("frozen, thawed", "Add amount for Frozen, thawed"),
        ("frozen", "Add amount for Frozen"),
        ("canned, well-drained", "Add amount for Canned, well-drained"),
    ])
    func addAmountLabelNamesTheLine(name: String, expected: String) {
        #expect(IngredientRowView.addAmountLabel(for: ingredient(name, 0)) == expected)
    }
}

/// "Estimate amounts": the request the on-device model sees and how accepted estimates merge back. The FoundationModels
/// call itself is exempt (Apple framework internals) — tested here through the `IngredientAmountEstimating` seam.
@Suite("Ingredient amount estimates")
struct IngredientAmountEstimateTests {

    private let ingredients = [
        Ingredient(baseQuantity: 0, unit: "", name: "plain flour"),
        Ingredient(baseQuantity: 100, unit: "g", name: "caster sugar"),
        Ingredient(baseQuantity: 0, unit: "", name: "salt, to taste"),
        Ingredient(baseQuantity: 0, unit: "", name: "eggs")
    ]

    private func request(steps: [String] = ["Mix", "Bake"]) -> AmountEstimateRequest? {
        AmountEstimateRequest(recipeName: "Sponge", servings: 8, ingredients: ingredients, steps: steps)
    }

    @Test("No request when nothing is missing")
    func noRequestWithoutGaps() {
        let complete = [Ingredient(baseQuantity: 2, unit: "", name: "eggs")]
        #expect(AmountEstimateRequest(recipeName: "Eggs", servings: 1, ingredients: complete, steps: []) == nil)
    }

    @Test("Only real gaps are marked missing, not to-taste lines")
    func missingIndicesSkipOptional() throws {
        #expect(try #require(request()).missingIndices == [0, 3])
    }

    @Test("Prompt lists every ingredient numbered, with known amounts and gaps marked")
    func promptShape() throws {
        let prompt = try #require(request()).prompt
        #expect(prompt.contains("Recipe: Sponge (serves 8)"))
        #expect(prompt.contains("1. Plain flour — MISSING"))
        #expect(prompt.contains("2. Caster sugar — 100 g"))
        #expect(prompt.contains("3. Salt, to taste — no amount needed"))
        #expect(prompt.contains("4. Eggs — MISSING"))
        #expect(prompt.contains("Method:\n- Mix\n- Bake"))
    }

    @Test("Long methods are capped to fit the on-device context")
    func stepsCapped() throws {
        let steps = (1...20).map { "Step \($0)" }
        #expect(try #require(request(steps: steps)).steps.count == AmountEstimateRequest.maxSteps)
    }

    @Test("Accepted estimates fill gaps and keep the ingredient's id and name")
    func applyFillsGaps() {
        let result = AmountEstimateApplier.apply(
            [AmountEstimate(index: 0, quantity: 200, unit: " g "), AmountEstimate(index: 3, quantity: 3, unit: "")],
            to: ingredients
        )
        #expect(result[0].baseQuantity == 200)
        #expect(result[0].unit == "g")
        #expect(result[0].id == ingredients[0].id)
        #expect(result[0].displayName == ingredients[0].displayName)
        #expect(result[3].baseQuantity == 3)
    }

    @Test("Estimates never overwrite given amounts, optional lines, bad values or unknown rows", arguments: [
        AmountEstimate(index: 1, quantity: 500, unit: "g"),   // sugar already has 100 g
        AmountEstimate(index: 2, quantity: 1, unit: "tsp"),   // salt, to taste
        AmountEstimate(index: 0, quantity: 0, unit: "g"),
        AmountEstimate(index: 0, quantity: -5, unit: "g"),
        AmountEstimate(index: 0, quantity: .infinity, unit: "g"),
        AmountEstimate(index: 9, quantity: 1, unit: "")
    ])
    func applyIgnoresInvalid(estimate: AmountEstimate) {
        let result = AmountEstimateApplier.apply([estimate], to: ingredients)
        #expect(result.map(\.baseQuantity) == ingredients.map(\.baseQuantity))
        #expect(result.map(\.unit) == ingredients.map(\.unit))
    }

    @Test("First estimate for an ingredient wins")
    func firstEstimateWins() {
        let result = AmountEstimateApplier.apply(
            [AmountEstimate(index: 0, quantity: 200, unit: "g"), AmountEstimate(index: 0, quantity: 50, unit: "g")],
            to: ingredients
        )
        #expect(result[0].baseQuantity == 200)
    }

    @Test("Devices without the on-device model decline")
    func unavailableDeclines() async throws {
        let estimateRequest = try #require(request())
        #expect(try await UnavailableIngredientAmountEstimator().estimateAmounts(for: estimateRequest) == nil)
    }
}

/// The review sheet's rows: suggestions in, the user's edits out.
@Suite("Ingredient amount estimate review")
struct IngredientAmountEstimateDraftTests {

    private let ingredients = [
        Ingredient(baseQuantity: 0, unit: "", name: "plain flour"),
        Ingredient(baseQuantity: 100, unit: "g", name: "caster sugar"),
        Ingredient(baseQuantity: 0, unit: "", name: "eggs")
    ]

    private func draftRequest() throws -> AmountEstimateRequest {
        try #require(AmountEstimateRequest(recipeName: "Sponge", servings: 8, ingredients: ingredients, steps: []))
    }

    @Test("One row per gap, pre-filled from the first usable suggestion")
    func rowsPrefilled() throws {
        let rows = AmountEstimateDraft.rows(for: try draftRequest(), ingredients: ingredients, estimates: [
            AmountEstimate(index: 0, quantity: 0, unit: "g"),
            AmountEstimate(index: 0, quantity: 225, unit: " g "),
            AmountEstimate(index: 1, quantity: 50, unit: "g")
        ])
        #expect(rows.map(\.index) == [0, 2])
        #expect(rows[0].name == "Plain flour")
        #expect(rows[0].quantityText == "225")
        #expect(rows[0].unit == "g")
        #expect(rows[1].quantityText.isEmpty)   // no suggestion for eggs: left for the user
    }

    @Test("Edited rows become estimates; blank and unreadable ones stay missing", arguments: [
        ("200", 200.0), ("1.5", 1.5), ("1,5", 1.5), ("1 1/2", 1.5), ("", 0.0), ("lots", 0.0), ("0", 0.0)
    ])
    func estimatesFromEdits(text: String, expected: Double) {
        let row = AmountEstimateDraftRow(index: 0, name: "Plain flour", quantityText: text, unit: "g")
        let result = AmountEstimateDraft.estimates(from: [row])
        if expected > 0 {
            #expect(result == [AmountEstimate(index: 0, quantity: expected, unit: "g")])
        } else {
            #expect(result.isEmpty)
        }
    }

    @Test("Suggested amounts show as plain editable numbers", arguments: [
        (200.0, "200"), (1.5, "1.5"), (0.25, "0.25"), (0.333, "0.33")
    ])
    func editableText(quantity: Double, expected: String) {
        #expect(AmountEstimateDraft.editableText(quantity) == expected)
    }

    @Test("An edited amount is read as the recipe editor reads it", arguments: [
        ("1,500", "g", 1500.0), ("12,500", "ml", 12_500.0), ("1,250.5", "g", 1250.5), ("1,500", "", 1500.0),
        ("1,500", "kg", 1.5), ("1,500", " L ", 1.5), ("0,250", "l", 0.25), (",5", "tsp", 0.5), (" 1,5 ", "dl", 1.5),
        (" 1,500 ", "g", 1500.0), ("5,", "g", 5.0), ("1,500,", "g", 1500.0), ("١,٥٠٠", "g", 1500.0), ("½", "tsp", 0.5), ("1½", "tsp", 1.5)
    ])
    func editsReadLikeTheEditor(text: String, unit: String, expected: Double) {
        let row = AmountEstimateDraftRow(index: 0, name: "Plain flour", quantityText: text, unit: unit)
        #expect(AmountEstimateDraft.estimates(from: [row]) == [AmountEstimate(index: 0, quantity: expected, unit: unit)])
    }

    @Test("A suggestion never shows a bare point", arguments: [
        (1.999, "2"), (0.999, "1"), (2.001, "2"), (0.1, "0.1"), (10.5, "10.5"),
        (1_500.25, "1500.25")
    ])
    func suggestionsShowWholeNumbers(quantity: Double, expected: String) throws {
        #expect(try amountText(for: quantity, unit: "g") == expected)
    }

    @Test("A suggestion under a kilo or litre is in grams or millilitres, as the recipe page can show it", arguments: [
        (0.004, "kg", "4", "g"), (0.125, " Kilograms ", "125", "g"), (0.015, "l", "15", "ml"), (0.75, "litres", "750", "ml"),
        (1.0, "kg", "1", "kg"), (1.5, "l", "1.5", "l"), (0.5, "tsp", "0.5", "tsp")
    ])
    func smallKilosShowAsGrams(quantity: Double, unit: String, text: String, shownUnit: String) throws {
        let request = try draftRequest()
        let rows = AmountEstimateDraft.rows(for: request, ingredients: ingredients, estimates: [
            AmountEstimate(index: 0, quantity: quantity, unit: unit)
        ])
        #expect(rows.first?.quantityText == text)
        #expect(rows.first?.unit == shownUnit)
        let saved = AmountEstimateApplier.apply(AmountEstimateDraft.estimates(from: rows), to: ingredients)
        let shown = IngredientLineText.amount(for: saved[0], scaleFactor: 1, system: .metric)
        #expect(try #require(shown.quantity) != "0")
    }

    @Test("A suggestion too small to measure gives way to the next usable one", arguments: [0.004, 0.05, 0.099])
    func tinySuggestionGivesWay(quantity: Double) throws {
        let rows = AmountEstimateDraft.rows(for: try draftRequest(), ingredients: ingredients, estimates: [
            AmountEstimate(index: 0, quantity: quantity, unit: "tsp"),
            AmountEstimate(index: 0, quantity: 225, unit: "g")
        ])
        #expect(rows.first?.quantityText == "225")
        #expect(rows.first?.unit == "g")
    }

    private func amountText(for quantity: Double, unit: String) throws -> String? {
        AmountEstimateDraft.rows(for: try draftRequest(), ingredients: ingredients, estimates: [
            AmountEstimate(index: 0, quantity: quantity, unit: unit)
        ]).first?.quantityText
    }

    @Test("a suggestion past what a grocery line holds leaves the row blank", arguments: [
        (100_000.0, " g "), (1_000.0, "kg"), (1_000.0, ""), (1e20, "g"), (.infinity, "g"), (.nan, "g")
    ])
    func impossibleSuggestionsLeaveTheRowBlank(quantity: Double, unit: String) throws {
        #expect(try amountText(for: quantity, unit: unit) == "")
    }

    @Test("large real suggestions are kept", arguments: [
        (1_500.0, " g ", "1500"), (99_999.0, "ml", "99999"), (999.0, "", "999")
    ])
    func largeSuggestionsAreKept(quantity: Double, unit: String, expected: String) throws {
        #expect(try amountText(for: quantity, unit: unit) == expected)
    }

    @Test("an impossible suggestion gives way to the next usable one")
    func rowsSkipAnImpossibleSuggestion() throws {
        let rows = AmountEstimateDraft.rows(for: try draftRequest(), ingredients: ingredients, estimates: [
            AmountEstimate(index: 0, quantity: 100_000, unit: "g"),
            AmountEstimate(index: 0, quantity: 225, unit: "g")
        ])
        #expect(rows.first?.quantityText == "225")
    }

    @Test("The UI-test estimator suggests an amount for every gap")
    func fakeEstimatorFillsEveryGap() async throws {
        let estimates = try await FakeIngredientAmountEstimator().estimateAmounts(for: try draftRequest())
        #expect(estimates?.map(\.index) == [0, 2])
        #expect(FakeIngredientAmountEstimator().isAvailable)
        #expect(!UnavailableIngredientAmountEstimator().isAvailable)
    }
}
