import Testing
import Foundation
@testable import RecipeFinder

/// Every "amount name" ingredient line — share text, print, editor prefill — reads the name as written and drops a
/// zero amount, like the recipe screen (bug 2026-11-28: share/print showed "0 Salt And Pepper, To Taste").
@Suite("Ingredient line text")
struct IngredientLineTextTests {

    private func recipe(_ ingredients: [Ingredient]) -> RecipeModel {
        TestFixtures.recipe(name: "Soup", prepTime: "5 minutes", ingredients: ingredients, instructions: ["Simmer."])
    }

    private let toTaste = Ingredient(baseQuantity: 0, unit: "", name: "salt and pepper, to taste")

    @Test("Share text drops a zero amount and keeps the name as written")
    func shareTextLine() {
        let text = recipe([toTaste, Ingredient(baseQuantity: 200, unit: "g", name: "plain flour")]).shareText
        #expect(text.contains("• Salt and pepper, to taste\n"))
        #expect(text.contains("• 200 g Plain flour"))
        #expect(!text.contains("0 Salt"))
    }

    @Test("Print drops a zero amount and keeps the name as written")
    func printLine() {
        let html = RecipePrintFormatter.html(for: recipe([toTaste]))
        #expect(html.contains("<li>Salt and pepper, to taste</li>"))
    }

    @Test("Edit prefill reads back to the same amounts, units and names", arguments: [
        Ingredient(baseQuantity: 0, unit: "", name: "salt and pepper, to taste"),
        Ingredient(baseQuantity: 200, unit: "g", name: "plain flour"),
        Ingredient(baseQuantity: 1.0 / 3.0, unit: "cup", name: "sugar"),
        Ingredient(baseQuantity: 0, unit: "pinch", name: "nutmeg"),
        // No amount, a number in the name: the line must not let the parser lift "200g" out as the amount.
        Ingredient(baseQuantity: 0, unit: "", name: "rice, about 200g"),
        // The spice, as bundled Kothu Roti / Pho Ga write it: the name is a unit word.
        Ingredient(baseQuantity: 8, unit: "", name: "cloves"),
        // A decimal amount (F10): a grouping comma ("1,250.3") read back as "1.250.3" and lost the amount.
        Ingredient(baseQuantity: 1250.3, unit: "g", name: "plain flour"),
        // A fraction on a 3+ digit amount: "250½" read back as "250 1/2" and saved ½ g (bug 2026-12-15).
        Ingredient(baseQuantity: 250.5, unit: "g", name: "plain flour"),
        // Below the formatter's 2 decimals: "0" saved 0.
        Ingredient(baseQuantity: 0.004, unit: "kg", name: "saffron")
    ])
    func editPrefillRoundTrips(original: Ingredient) throws {
        let lines = RecipeWizardView.PrefilledRecipeData(recipe: recipe([original])).ingredients ?? []
        let items = IngredientTextBlock.items(from: lines.joined(separator: "\n"))
        let saved = try #require(RecipeWizardBuilder.makeIngredients(from: items).first)
        #expect(abs(saved.baseQuantity - original.baseQuantity) < 1e-9)
        #expect(saved.unit == original.unit)
        #expect(saved.displayName == original.displayName)
        #expect(saved.writtenName == original.writtenName)
    }

    @Test("A decimal amount reads with a point and no grouping (F10)", arguments: [
        (1250.3, "1250.3"), (1.2, "1.2"), (0.1, "0.1"), (12345.67, "12345.67")
    ])
    func decimalAmountDigits(value: Double, expected: String) {
        #expect(FractionFormatter.format(value) == expected)
    }

    private func shown(_ quantity: Double, _ unit: String, _ name: String, _ system: MeasurementSystem) -> String {
        IngredientLineText.text(IngredientLineText.amount(
            for: Ingredient(baseQuantity: quantity, unit: unit, name: name), scaleFactor: 1, system: system))
    }

    // Bug 2026-12-23: 0.05 kg read "0 kg", and 0.1 kg "⅛ kg" (125 g).
    @Test("Part of a kilo or litre is in grams or millilitres", arguments: [
        (0.05, "kg", "50 g"), (0.004, "kg", "4 g"), (0.1, " Kilograms ", "100 g"), (0.3, "kg", "300 g"),
        (0.015, "l", "15 ml"), (0.35, "litres", "350 ml"),
        (0.5, "kg", "500 g"), (0.33, "l", "330 ml"), (0.02, "kg", "20 g"), (1, "kg", "1 kg"), (1.5, "l", "1½ L")
    ])
    func partKilosReadInGrams(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "stock", .metric) == expected)
    }

    @Test("Changing the servings moves from grams to kilos once")
    func servingsChangeUnitOnce() {
        let squash = Ingredient(baseQuantity: 1.5, unit: "kg", name: "butternut squash")
        let units = (1...12).map {
            IngredientLineText.amount(for: squash, scaleFactor: Double($0) / 8, system: .metric).unit
        }
        #expect(units == Array(repeating: "g", count: 5) + Array(repeating: "kg", count: 7))
    }

    // Bug 2026-12-23: bundled recipes read "0 tsp" red pepper flakes, and in Imperial "½ oz" (14 g) for 1 g of baking soda.
    @Test("A tiny amount reads as what it is", arguments: [
        (0.06, "tsp", MeasurementSystem.metric, "1/16 tsp"), (0.0625, "tsp", .imperial, "1/16 tsp"),
        (0.08, "tsp", .metric, "1/16 tsp"), (0.1, "tsp", .metric, "⅛ tsp"),
        (0.04, "tsp", .metric, "1 pinch"), (0.004, "tsp", .metric, "1 pinch"),
        (1, "g", .imperial, "1 g"), (0.3, "g", .imperial, "⅓ g"), (3, "g", .imperial, "3 g"),
        (0.001, "kg", .imperial, "1 g"), (28, "g", .imperial, "1 oz"), (7, "g", .imperial, "7 g"),
        (11, "g", .imperial, "11 g"), (12, "g", .imperial, "½ oz")
    ] as [(Double, String, MeasurementSystem, String)])
    func tinyAmountsStillRead(quantity: Double, unit: String, system: MeasurementSystem, expected: String) {
        #expect(shown(quantity, unit, "baking soda", system) == expected)
    }

    // Typed, or the compiler gives up on the mixed rows (CI 51277794136).
    private static let tinyShares: [(Double, String, String, MeasurementSystem, String)] = [
        (0.0417, "tsp", "salt", .metric, "1 pinch"),
        (0.0417, "Teaspoons", "salt", .imperial, "1 pinch"),
        (0.0417, "tsp", "vanilla extract", .metric, "1 pinch"),
        (0.049, "tsp", "salt", .metric, "1 pinch"),
        (0.05, "tsp", "salt", .metric, "1/16 tsp"),
        (0.0417, "tbsp", "red paste food colouring", .metric, "⅛ tsp"),
        (0.0625, "tbsp", "salt", .imperial, "¼ tsp"),
        (0.01, "tbsp", "salt", .metric, "1 pinch"),
        (0.0417, "cup", "cabbage", .metric, "2 tsp"),
        (0.0625, "cups", "cabbage", .metric, "1 tbsp"),
        (0.09, "cup", "cabbage", .metric, "1½ tbsp"),
        (0.0001, "cup", "cabbage", .imperial, "1 pinch"),
        (0.1, "cup", "cabbage", .metric, "⅛ cup"),
        (0.06, "cup", "cabbage", .metric, "1 tbsp"),
        (0.125, "cup", "cabbage", .metric, "⅛ cup")
    ]

    // Bug 2026-12-23: ¼ tsp for 6 set to 1 serving read "0.04 tsp", ½ cup for 26 "0.02 cup" and ¼ onion "0.04".
    @Test("A share too small for its spoon or cup reads in one a cook has", arguments: tinyShares)
    func tinySharesReadInSpoons(quantity: Double, unit: String, name: String, system: MeasurementSystem, expected: String) {
        #expect(shown(quantity, unit, name, system) == expected)
    }

    @Test("A tiny share of a counted food reads as a sixteenth when that is nearest", arguments: [
        (0.0417, "", "1/16"), (0.03125, "", "1/16"), (0.0417, "bunch", "1/16 bunch"),
        (0.03, "", "0.03"), (0.04, "g", "0.04 g")
    ])
    func tinyCountReadsAsSixteenth(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "onion", .metric) == expected)
    }

    @Test("A damaged amount never turns into a pinch", arguments: [1e-9, 0, -0.04])
    func damagedAmountIsNoPinch(quantity: Double) {
        #expect(shown(quantity, "tsp", "salt", .metric) == "tsp")
    }

    // Typed, or the compiler gives up on the mixed rows (CI 51277794136).
    private static let partSpoons: [(Double, String, MeasurementSystem, String)] = [
        (1.0 / 6.0, "tbsp", .metric, "½ tsp"), (0.125, "tbsp", .imperial, "⅜ tsp"), (0.1, "tbsp", .metric, "⅓ tsp"),
        (0.25, "tbsp", .metric, "¾ tsp"), (0.33, "Tablespoons", .imperial, "1 tsp"), (0.375, "tbsp", .metric, "1¼ tsp"),
        (0.43, "tbsp", .metric, "1¼ tsp"),
        (0.25, "pinch", .metric, "1 pinch"), (0.75, "pinches", .imperial, "1 pinch"), (0.9, "pinch", .metric, "1 pinch"),
        (0.04, "pinch", .metric, "1 pinch")
    ]

    // Bug 2026-12-23: 1 tbsp for 6 set to 1 serving read "⅛ tbsp", which no spoon measures, and 1 pinch for 4 "¼ pinch".
    @Test("Under half a tablespoon reads in teaspoons, and part of a pinch as a pinch", arguments: partSpoons)
    func partSpoonsReadInSmallerOnes(quantity: Double, unit: String, system: MeasurementSystem, expected: String) {
        #expect(shown(quantity, unit, "olive oil", system) == expected)
    }

    @Test("Half a tablespoon and a whole pinch keep their unit", arguments: [
        (0.4375, "tbsp", "½ tbsp"), (0.5, "tbsp", "½ tbsp"), (0.75, "tbsp", "¾ tbsp"), (1, "tbsp", "1 tbsp"),
        (1, "pinch", "1 pinch"), (1.5, "pinch", "1½ pinch")
    ])
    func wholeSpoonsKeepTheirUnit(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "olive oil", .metric) == expected)
    }

    @Test("A damaged part of a tablespoon or pinch shows no amount", arguments: ["tbsp", "pinch"])
    func damagedPartSpoonHasNoAmount(unit: String) {
        #expect(shown(1e-9, unit, "salt", .metric) == unit)
    }

    @Test("Every bundled spoon and cup reads without a decimal at one serving")
    func oneServingReadsInSpoons() {
        let recipes = BundledRecipeCatalog.load()
        #expect(recipes.count > 300)
        var decimals: [String] = []
        for recipe in recipes where recipe.baseServings > 1 {
            for ingredient in recipe.ingredients
            where ["tsp", "tbsp", "cup"].contains(UnitConversion.canonicalUnit(ingredient.unit)) {
                for system in MeasurementSystem.allCases {
                    let amount = IngredientLineText.amount(
                        for: ingredient, scaleFactor: 1 / Double(recipe.baseServings), system: system)
                    let text = IngredientLineText.text(amount)
                    if text.contains(".") { decimals.append("\(recipe.name): \(text) \(ingredient.name)") }
                }
            }
        }
        #expect(decimals.isEmpty, "\(decimals.count) decimals: \(decimals.prefix(10))")
    }

    // Bug 2026-12-23: only converted amounts need rounding, but ⅓ cup of milk read "¼ cup" and 125 ml "130 ml".
    @Test("An amount already in the chosen system reads as the recipe wrote it", arguments: [
        (0.33, "cup", MeasurementSystem.imperial, "⅓ cup"), (2.0 / 3.0, "cups", .imperial, "⅔ cup"),
        (0.25, "cup", .imperial, "¼ cup"), (0.2475, "cup", .imperial, "¼ cup"), (1, "cup", .imperial, "1 cup"), (1.5, "cups", .imperial, "1½ cups"),
        (0.33, "lb", .imperial, "⅓ lb"), (0.25, "lb", .imperial, "¼ lb"), (1, "lbs", .imperial, "1 lb"),
        (0.25, "oz", .imperial, "¼ oz"), (0.75, "ounces", .imperial, "¾ oz"), (8, "oz", .imperial, "8 oz"),
        (0.1, "oz", .imperial, "⅛ oz"), (15.9, "oz", .imperial, "1 lb"), (16, "oz", .imperial, "1 lb"), (24, "oz", .imperial, "1½ lb"),
        (125, "ml", .metric, "125 ml"), (22, "ml", .metric, "22 ml"), (375, "ml", .metric, "375 ml")
    ] as [(Double, String, MeasurementSystem, String)])
    func writtenSystemIsKept(quantity: Double, unit: String, system: MeasurementSystem, expected: String) {
        #expect(shown(quantity, unit, "milk", system) == expected)
    }

    @Test("The unit is plural only when the number shown is over 1", arguments: [
        (1.1, "milk", "1 cup"), (1.1, "cabbage", "1 cup"), (1.25, "milk", "1¼ cups"), (1.9, "cabbage", "2 cups")
    ])
    func unitFollowsTheNumberShown(cups: Double, name: String, expected: String) {
        #expect(shown(cups, "cup", name, .imperial) == expected)
    }

    @Test("Under a quarter pound or cup steps down to ounces or spoons", arguments: [
        (0.1, "lb", "1⅔ oz"), (0.125, "lb", "2 oz"), (0.2, "pounds", "3¼ oz"),
        (0.125, "cup", "2 tbsp"), (0.2, "cups", "3¼ tbsp"), (0.05, "cup", "2⅓ tsp")
    ])
    func smallPoundsAndCupsStepDown(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "milk", .imperial) == expected)
    }

    @Test("A small cup of a solid steps down to spoons too")
    func smallSolidCupStepsDown() {
        #expect(shown(0.125, "cup", "cabbage", .imperial) == "2 tbsp")
    }

    @Test("Converted amounts still round to what a cook measures", arguments: [
        (4, "cups", MeasurementSystem.metric, "950 ml"), (450, "g", .imperial, "1 lb"), (25, "g", .imperial, "1 oz"),
        (237, "ml", .imperial, "1 cup"), (60, "ml", .imperial, "¼ cup")
    ])
    func convertedAmountsStillRound(quantity: Double, unit: String, system: MeasurementSystem, expected: String) {
        #expect(shown(quantity, unit, "milk", system) == expected)
    }

    // Typed, or the compiler gives up on the mixed rows (CI 51277794136).
    private static let nearestMeasures: [(Double, String, MeasurementSystem, String)] = [
        (14.5, "oz", .imperial, "14½ oz"), (10.5, "ounces", .imperial, "10½ oz"), (14.2, "oz", .imperial, "14 oz"),
        (411, "g", .imperial, "14½ oz"), (300, "g", .imperial, "10½ oz"),
        (18, "oz", .imperial, "1⅛ lb"), (1.125, "lb", .imperial, "1⅛ lb"), (1.33, "lb", .imperial, "1⅓ lb"),
        (500, "g", .imperial, "1 lb"),
        (80, "ml", .imperial, "⅓ cup"), (160, "ml", .imperial, "⅔ cup"), (400, "ml", .imperial, "1⅔ cups"),
        (120, "ml", .imperial, "½ cup"), (14.5, "ml", .imperial, "1 tbsp"), (12.5, "cups", .imperial, "12½ cups"),
        (13.9, "ml", .imperial, "1 tbsp"), (13.8, "ml", .imperial, "2¾ tsp"),
        (6, "kg", .imperial, "13¼ lb"), (4600, "g", .imperial, "10¼ lb"),
        (10.5, "kg", .metric, "10½ kg"), (10.5, "tbsp", .metric, "10½ tbsp"), (10.5, "l", .metric, "10½ L"),
        (9.75, "oz", .imperial, "9¾ oz"), (15.7, "oz", .imperial, "15½ oz"), (15.75, "oz", .imperial, "1 lb"),
        (10.125, "lb", .imperial, "10¼ lb")
    ]

    // Bug 2026-12-23: 14.5 oz read "15 oz", 18 oz "1¼ lb" (20 oz) and 80 ml "¼ cup" (60 ml).
    @Test("An amount reads as the nearest measure a cook has", arguments: nearestMeasures)
    func nearestMeasureIsShown(quantity: Double, unit: String, system: MeasurementSystem, expected: String) {
        #expect(shown(quantity, unit, "milk", system) == expected)
    }

    // Bug 2026-12-23: 510 g read "1 lb" while a written 18 oz, the same weight, read "1⅛ lb".
    @Test("Grams in Imperial read to the nearest eighth or third of a pound", arguments: [
        (510, "1⅛ lb"), (600, "1⅓ lb"), (750, "1⅔ lb"), (1500, "3⅓ lb"), (2000, "4⅜ lb"),
        (504, "1⅛ lb"), (46_450, "100 lb")
    ])
    func convertedPoundsReadInEighths(grams: Double, expected: String) {
        #expect(shown(grams, "g", "chicken thighs", .imperial) == expected)
    }

    @Test("Half a kilo still reads as a pound, and pounds from 10 keep their quarters", arguments: [
        (454, "1 lb"), (500, "1 lb"), (503, "1 lb"), (440, "15½ oz"), (900, "2 lb"), (1000, "2¼ lb"), (5950, "13 lb")
    ])
    func convertedPoundsKeepRoundWeights(grams: Double, expected: String) {
        #expect(shown(grams, "g", "chicken thighs", .imperial) == expected)
    }

    // Typed, or the compiler gives up on the mixed rows (CI 51277794136).
    private static let kilosAndLitres: [(Double, String, String)] = [
        (1.1, "kg", "1⅛ kg"), (1.2, "kg", "1¼ kg"), (1.4, "kilograms", "1⅜ kilograms"), (1.9, "kg", "1⅞ kg"), (2.1, "kg", "2⅛ kg"),
        (5.1, "kg", "5⅛ kg"),
        (1.1, "l", "1⅛ L"), (1.6, "litres", "1⅝ litres"),
        (2.5, "lb", "1⅛ kg"), (3, "lb", "1⅜ kg"), (5, "cups", "1⅛ L"),
        (1.05, "kg", "1 kg"), (1.25, "kg", "1¼ kg"), (1.33, "l", "1⅓ L"), (9.95, "kg", "10 kg")
    ]

    // Bug 2026-12-23: 1.1 kg of chicken wings read "1 kg", 100 g short.
    @Test("Kilos and litres read to the nearest eighth or third", arguments: kilosAndLitres)
    func kilosAndLitresReadInEighths(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "milk", .metric) == expected)
    }

    @Test("Grams, millilitres and counted foods under 10 step in quarters", arguments: [
        (1.1, "g", "1 g"), (1.1, "ml", "1 ml"), (1.1, "", "1")
    ])
    func smallMeasuresStepInQuarters(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "garlic", .metric) == expected)
    }

    @Test("Grams, millilitres and counted foods stay whole from 10", arguments: [
        (12.4, "g", "12 g"), (22.5, "ml", "23 ml"), (10.5, "", "11")
    ])
    func wholeFromTen(quantity: Double, unit: String, expected: String) {
        #expect(shown(quantity, unit, "garlic", .metric) == expected)
    }

    @Test("Share and print show an amount under a hundredth", arguments: [
        (0.004, "0.004 kg Saffron"), (1.0 / 300.0, "0.0033 kg Saffron"), (0.05, "0.05 kg Saffron"),
        (1e-300, "kg Saffron")
    ])
    func writtenTinyAmount(quantity: Double, expected: String) {
        let saffron = Ingredient(baseQuantity: quantity, unit: "kg", name: "saffron")
        #expect(IngredientLineText.writtenLine(for: saffron) == expected)
    }

    @Test("The written amount is unscaled and unconverted, and empty when there is none", arguments: [
        (Ingredient(baseQuantity: 2, unit: "cup", name: "milk"), "2 cups Milk"),
        (Ingredient(baseQuantity: 0.5, unit: "l", name: "stock"), "½ L Stock"),
        (Ingredient(baseQuantity: 3, unit: "", name: "eggs"), "3 Eggs"),
        (Ingredient(baseQuantity: 0, unit: "pinch", name: "nutmeg"), "pinch Nutmeg"),
        (Ingredient(baseQuantity: 0, unit: "", name: "salt and pepper, to taste"), "Salt and pepper, to taste")
    ])
    func writtenLine(ingredient: Ingredient, expected: String) {
        #expect(IngredientLineText.writtenLine(for: ingredient) == expected)
    }

    @Test("The editor line keeps the stored unit and name and drops a zero amount", arguments: [
        (Ingredient(baseQuantity: 2, unit: "cup", name: "milk"), "2 cup milk"),
        (Ingredient(baseQuantity: 0, unit: "", name: "salt and pepper, to taste"), "salt and pepper, to taste"),
        (Ingredient(baseQuantity: 0, unit: "", name: "rice, about 200g"), "0 rice, about 200g")
    ])
    func editorLine(ingredient: Ingredient, expected: String) {
        #expect(IngredientLineText.editorLine(for: ingredient) == expected)
    }

    // MARK: - A saved line that keeps its amount in the name

    /// Imports before 2026-12-28 kept "about 2 onions" whole as the name, with no amount. Typed, or Xcode gives up on the list's type.
    private static let savedAboutLines: [(name: String, scale: Double, line: String)] = [
        ("about 2 onions", 3, "6 Onions"), ("About 2 onions, sliced", 2, "4 Onions, sliced"), ("~2 carrots", 0.5, "1 Carrots"),
        ("approx. 3 eggs", 2, "6 Eggs"), ("about 200g flour", 2, "400 g Flour"), ("roughly 2-3 tomatoes", 2, "6 Tomatoes"),
        ("about 1½ cucumbers", 2, "3 Cucumbers"), ("about 1 and 1/2 onions", 2, "3 Onions"), ("about 3 or so onions", 2, "6 Onions"),
        // The note in brackets is the cook's: it stays.
        ("about 2 onions (red), sliced", 3, "6 Onions, sliced (red)"),
        ("about 2 onions (red (big)), sliced", 3, "6 Onions, sliced (red (big))"), ("about 2 onions (red", 3, "6 Onions (red"),
        ("about 200g or so flour", 3, "600 g Flour"), ("about 1 and 1/2kg beef", 2, "3 kg Beef"),
        ("about 2 to 3 tbsp stock", 2, "6 tbsp Stock"), ("about 2 onions, or so", 3, "6 Onions"),
        // How big to cut it, or how thick, is the same for any amount.
        ("about 500g chicken thighs, cut into 1-inch pieces", 2, "1000 g Chicken thighs, cut into 1-inch pieces"),
        ("about 2 steaks (2.5 cm thick)", 2, "4 Steaks (2.5 cm thick)"), ("about 4 8 inch tortillas", 2, "About 4 8 inch tortillas"),
        // At the recipe's own servings the line reads as saved.
        ("about 2 onions", 1, "About 2 onions"), ("about 2 onions (red), sliced", 1, "About 2 onions (red), sliced"),
        // A number that says which food, or its size, isn't how many.
        ("about 80/20 ground beef", 3, "About 80/20 ground beef"), ("about 12in baguette", 3, "About 12in baguette"),
        ("about 93/7 ground beef", 3, "About 93/7 ground beef"), ("about 12 inch baguette", 3, "About 12 inch baguette"),
        ("about 6 inches flour tortillas", 3, "About 6 inches flour tortillas"), ("about 6-8 inch tortillas", 3, "About 6-8 inch tortillas"),
        ("about 4 8in tortillas", 3, "About 4 8in tortillas"), ("about 12 16/20 prawns", 3, "About 12 16/20 prawns"),
        ("about 1 1/2 to 2 cups stock", 3, "About 1 1/2 to 2 cups stock"), ("about 180 degree water", 3, "About 180 degree water"),
        ("about 5 spice powder", 3, "About 5 spice powder"), ("about 12 month aged cheddar", 3, "About 12 month aged cheddar"),
        // A second number the scaling would leave behind: the whole line stays, so the two never disagree.
        ("about 1 or 2 onions", 3, "About 1 or 2 onions"), ("about 1 and a half cups milk", 3, "About 1 and a half cups milk"),
        ("about 1 lb 2 oz carrots", 3, "About 1 lb 2 oz carrots"), ("about 1/2 cup (120 ml) milk", 3, "About 1/2 cup (120 ml) milk"),
        ("about 2 (14 oz) cans tomatoes", 2, "About 2 (14 oz) cans tomatoes"),
        ("about 70% dark chocolate", 3, "About 70% dark chocolate"), ("about 5cm piece ginger", 3, "About 5cm piece ginger"),
        ("roughly chopped parsley", 3, "Roughly chopped parsley"), ("onions, about 2", 3, "Onions, about 2"), ("about 2", 3, "About 2"),
    ]

    @Test("A saved line that opens with about scales as Groceries does", arguments: savedAboutLines)
    func savedAboutLineScales(name: String, scale: Double, line: String) {
        let saved = Ingredient(baseQuantity: 0, unit: "", name: name)
        #expect(IngredientLineText.line(for: saved, scaleFactor: scale, system: .metric) == line)
    }

    @Test("A saved line that has its own amount keeps its name when it scales")
    func savedAboutLineWithAnAmount() {
        let saved = Ingredient(baseQuantity: 2, unit: "tbsp", name: "around the world spice mix")
        #expect(IngredientLineText.line(for: saved, scaleFactor: 2, system: .metric) == "4 tbsp Around the world spice mix")
    }

    @Test("A saved unit, or a name too long to be a food, keeps the line as saved")
    func unreadableAboutLinesStay() {
        let pinch = Ingredient(baseQuantity: 0, unit: "pinch", name: "about 2 onions")
        #expect(IngredientLineText.shown(pinch, scaleFactor: 3).writtenName == "about 2 onions")
        let long = "about 2 " + String(repeating: "onion ", count: 60)
        #expect(IngredientLineText.shown(Ingredient(baseQuantity: 0, unit: "", name: long), scaleFactor: 3).writtenName == long)
    }

    @Test("The recipe row shows the scaled food without its old amount, and keeps its id")
    func shownIngredientDropsTheOldAmount() {
        let saved = Ingredient(baseQuantity: 0, unit: "", name: "about 2 onions, sliced")
        let shown = IngredientLineText.shown(saved, scaleFactor: 3)
        #expect(shown.displayParts.name == "Onions")
        #expect(shown.displayParts.note == "sliced")
        #expect(shown.id == saved.id)
    }

    @Test("The amount-estimate prompt reads the written amount")
    func estimatePromptAmount() throws {
        let request = try #require(AmountEstimateRequest(recipeName: "Soup", servings: 2, ingredients: [
            Ingredient(baseQuantity: 0, unit: "", name: "plain flour"),
            Ingredient(baseQuantity: 2, unit: "cup", name: "milk"),
            Ingredient(baseQuantity: 0, unit: "", name: "about 200g butter")
        ], steps: []))
        #expect(request.prompt.contains("2. Milk — 2 cups"))
        #expect(request.prompt.contains("3. About 200g butter — 200 g"))
    }

    // MARK: - Saving an edit keeps untouched lines exactly (bug 2026-11-28: "egg (large)" → "egg", "tins" → "can")

    /// Opens the editor on `recipe` and saves; `throughTextBox` opens the ingredients box twice (each visit seeds it
    /// and the box re-reads its text), `editText` then changes the box's text, `edit` changes the rows directly.
    private func saveUnchanged(
        _ recipe: RecipeModel, throughTextBox: Bool = false,
        edit: (inout [RecipeWizardView.IngredientItem]) -> Void = { _ in }, editText: ((String) -> String)? = nil
    ) -> [Ingredient] {
        let prefill = RecipeWizardView.PrefilledRecipeData(recipe: recipe)
        var items = prefill.ingredientItems
        if throughTextBox || editText != nil {
            for _ in 0..<2 { items = IngredientTextBlock.items(from: IngredientTextBlock.text(from: items), reusing: items) }
        }
        if let editText {
            items = IngredientTextBlock.items(from: editText(IngredientTextBlock.text(from: items)), reusing: items)
        }
        edit(&items)
        return RecipeWizardBuilder.makeIngredients(from: items, keeping: prefill.storedIngredients)
    }

    private func same(_ lhs: Ingredient, _ rhs: Ingredient) -> Bool {
        lhs.id == rhs.id && lhs.baseQuantity == rhs.baseQuantity && lhs.unit == rhs.unit
            && lhs.writtenName == rhs.writtenName && lhs.section == rhs.section
    }

    @Test("An untouched line saves back exactly", arguments: [
        Ingredient(baseQuantity: 1, unit: "", name: "egg (large)"),
        Ingredient(baseQuantity: 2, unit: "tins", name: "chopped tomatoes"),
        Ingredient(baseQuantity: 0, unit: "", name: "pinch of salt"),
        Ingredient(baseQuantity: 0, unit: "", name: "1/2 lemon"),
        Ingredient(baseQuantity: 0, unit: "", name: "2 eggs"),
        Ingredient(baseQuantity: 4, unit: "", name: "8-inch tortillas"),
        Ingredient(baseQuantity: 8, unit: "", name: "cloves"),
        Ingredient(baseQuantity: 200, unit: "g", name: "plain flour", section: "For the sauce")
    ])
    func untouchedLineSavesBack(original: Ingredient) throws {
        for viaBox in [false, true] {
            let saved = saveUnchanged(recipe([original]), throughTextBox: viaBox)
            let first = try #require(saved.first)
            #expect(saved.count == 1)
            #expect(same(first, original), "\(first.baseQuantity) \(first.unit) \(first.writtenName) (box: \(viaBox))")
        }
    }

    @Test("The editor shows a fraction when it reads back, else a decimal", arguments: [
        (2.5, "2½"), (1.0 / 6.0, "⅙"), (250.5, "250.5"), (0.004, "0.004"), (1250.3, "1250.3")
    ])
    func editorAmountText(value: Double, expected: String) {
        #expect(IngredientLineText.editorAmount(value) == expected)
    }

    @Test("An edited row keeps its amount, in the row or in the text box (bug 2026-12-15)", arguments: [
        250.5, 1250.75, 0.004, 1.0 / 3.0, 2.5, 1250.3, 1.0 / 6.0, 5.0 / 6.0, 1e-7
    ])
    func editedRowKeepsAmount(value: Double) throws {
        let original = Ingredient(baseQuantity: value, unit: "g", name: "plain flour")
        let inRow = saveUnchanged(recipe([original]), edit: { $0[0].name = "bread flour" })
        let inBox = saveUnchanged(recipe([original]), editText: {
            $0.replacingOccurrences(of: "plain flour", with: "bread flour")
        })
        for saved in [inRow, inBox] {
            let first = try #require(saved.first)
            #expect(abs(first.baseQuantity - value) < 1e-9, "\(value) saved as \(first.baseQuantity)")
            #expect(first.unit == "g")
            #expect(first.writtenName == "bread flour")
        }
    }

    // Bug 2026-12-15: a typed "1,250 g" saved 1.25 g.
    @Test("A typed thousands comma saves the whole amount, in the row or in the text box", arguments: [
        ("1,250", "g", 1250.0), ("12,500", "ml", 12500.0), ("1,250.5", "g", 1250.5),
        ("1,5", "dl", 1.5), ("0,250", "l", 0.25), ("1,500", "kg", 1.5)
    ])
    func typedThousandsComma(amount: String, unit: String, expected: Double) throws {
        let row = RecipeWizardView.IngredientItem(quantity: amount, unit: unit, name: "flour")
        let typed = IngredientTextBlock.items(from: "\(amount) \(unit) flour")
        for items in [[row], typed] {
            let saved = try #require(RecipeWizardBuilder.makeIngredients(from: items).first)
            #expect(abs(saved.baseQuantity - expected) < 1e-9, "\(amount) \(unit) saved as \(saved.baseQuantity)")
            #expect(saved.writtenName == "flour")
        }
    }

    @Test("Every bundled recipe saves back unchanged when the editor is opened and saved")
    func everyBundledIngredientSavesBack() {
        let recipes = BundledRecipeCatalog.load()
        #expect(recipes.count > 300)
        var drifted: [String] = []
        for recipe in recipes {
            for viaBox in [false, true] {
                let saved = saveUnchanged(recipe, throughTextBox: viaBox)
                let matches = saved.count == recipe.ingredients.count && zip(saved, recipe.ingredients).allSatisfy(same)
                if !matches { drifted.append("\(recipe.name) (box: \(viaBox))") }
            }
        }
        #expect(drifted.isEmpty, "\(drifted.count) drifted: \(drifted.prefix(10))")
    }

    @Test("An edited line is read afresh while the others keep their stored ingredient")
    func editedLineIsReadAfresh() throws {
        let egg = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let flour = Ingredient(baseQuantity: 200, unit: "g", name: "plain flour")
        let saved = saveUnchanged(recipe([egg, flour]), edit: { items in items[1].quantity = "250" })
        #expect(saved.count == 2)
        #expect(same(saved[0], egg))
        #expect(saved[1].baseQuantity == 250)
        #expect(saved[1].writtenName == "plain flour")
    }

    @Test("Two identical lines each keep their own stored ingredient")
    func identicalLinesKeepTheirOwn() {
        let first = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let second = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let saved = saveUnchanged(recipe([first, second]))
        #expect(saved.map(\.id) == [first.id, second.id])
    }

    @Test("A line moved into a group keeps its ingredient and takes the group")
    func movedLineTakesTheGroup() throws {
        let egg = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let saved = try #require(saveUnchanged(recipe([egg]), edit: { items in items[0].section = "For the glaze" }).first)
        #expect(saved.id == egg.id)
        #expect(saved.writtenName == "egg (large)")
        #expect(saved.section == "For the glaze")
    }

    @Test("The editor shows a stored ingredient as written")
    func editorShowsStoredText() throws {
        let tins = Ingredient(baseQuantity: 2, unit: "tins", name: "chopped tomatoes (400 g)")
        let row = try #require(RecipeWizardView.PrefilledRecipeData(recipe: recipe([tins])).ingredientItems.first)
        #expect(IngredientTextBlock.line(for: row) == "2 tins chopped tomatoes (400 g)")
    }

    @Test("Changing a row's amount keeps the rest of the line as written")
    func amountChangeKeepsTheLine() throws {
        let egg = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let saved = try #require(saveUnchanged(recipe([egg]), edit: { items in items[0].quantity = "2" }).first)
        #expect(saved.baseQuantity == 2)
        #expect(saved.writtenName == "egg (large)")
    }

    @Test("Deleting one of two lines that read the same keeps the other group's ingredient")
    func sameRowPrefersSameGroup() throws {
        let batter = Ingredient(baseQuantity: 1, unit: "", name: "egg", section: "Batter")
        let glaze = Ingredient(baseQuantity: 1, unit: "", name: "egg", section: "Glaze")
        let saved = saveUnchanged(recipe([batter, glaze]), edit: { items in items.removeFirst() })
        #expect(saved.map(\.id) == [glaze.id])
    }

    @Test("Saving through the editor's assemble keeps untouched ingredients")
    func assembleKeepsStoredIngredients() throws {
        let egg = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let prefill = RecipeWizardView.PrefilledRecipeData(recipe: recipe([egg]))
        let saved = RecipeWizardBuilder.assemble(
            recipeId: UUID(), name: "Soup", category: "Main", difficulty: "Basic", prepTime: 5, cookTime: 20,
            servings: 2, ingredientItems: prefill.ingredientItems, prePrepSteps: [], mainInstructions: [],
            notes: "", imageReference: nil, isFavorite: false, storedIngredients: prefill.storedIngredients)
        let first = try #require(saved.ingredients.first)
        #expect(same(first, egg))
    }

    @Test("Opening the ingredients box leaves every row as it was, so Cancel has nothing to discard")
    func seedingTheBoxKeepsRows() {
        let rows = RecipeWizardView.PrefilledRecipeData(recipe: recipe([
            Ingredient(baseQuantity: 1, unit: "", name: "egg (large)"),
            Ingredient(baseQuantity: 2, unit: "tins", name: "chopped tomatoes"),
            Ingredient(baseQuantity: 8, unit: "", name: "cloves", section: "Spices")
        ])).ingredientItems
        let seeded = IngredientTextBlock.items(from: IngredientTextBlock.text(from: rows), reusing: rows)
        #expect(seeded.map(\.id) == rows.map(\.id))
        #expect(seeded.map { IngredientTextBlock.line(for: $0) } == rows.map { IngredientTextBlock.line(for: $0) })
        #expect(seeded.map(\.section) == rows.map(\.section))
    }

    @Test("Deleting a bracket in the box saves the line as typed")
    func boxEditToTheParsedFormIsSaved() throws {
        let egg = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let saved = try #require(saveUnchanged(recipe([egg]), editText: {
            $0.replacingOccurrences(of: "1 egg (large)", with: "1 egg")
        }).first)
        #expect(saved.writtenName == "egg")
        #expect(saved.id != egg.id)
    }

    @Test("Deleting the first of two lines that read alike keeps the line left in the box")
    func deletingTheFirstOfTwoAlikeKeepsTheOther() {
        let large = Ingredient(baseQuantity: 1, unit: "", name: "egg (large)")
        let plain = Ingredient(baseQuantity: 1, unit: "", name: "egg")
        let saved = saveUnchanged(recipe([large, plain]), editText: {
            $0.replacingOccurrences(of: "1 egg (large)\n", with: "")
        })
        #expect(saved.map(\.id) == [plain.id])
        #expect(saved.map(\.writtenName) == ["egg"])
    }

    // Builder 2026-11-29: a typed "8 cloves" was parsed as 8 × clove with no name and dropped on save.
    @Test("A typed spice named like a unit is saved")
    func typedUnitWordNameIsSaved() throws {
        let items = IngredientTextBlock.items(from: "8 cloves\n2 bay leaves")
        let saved = RecipeWizardBuilder.makeIngredients(from: items)
        #expect(saved.count == 2)
        let cloves = try #require(saved.first)
        #expect(cloves.baseQuantity == 8)
        #expect(cloves.unit == "")
        #expect(cloves.writtenName == "cloves")
    }
}
