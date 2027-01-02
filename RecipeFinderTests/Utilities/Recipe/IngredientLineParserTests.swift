import Testing
import Foundation
@testable import RecipeFinder

/// The canonical ingredient-line parser shared by import and the manual wizard; cases include real scanned-cookbook OCR lines (spelled-out units, `1`→`I` slips, glued unicode fractions).
@Suite struct IngredientLineParserTests {

    @Test(
        "Parses quantity, canonical unit, and full name",
        arguments: [
            // (input, quantity, quantityText, unit, name)
            ("2 cups flour", 2.0, "2", "cup", "flour"),
            ("1 1/2 cups sugar", 1.5, "1 1/2", "cup", "sugar"),
            ("200g flour", 200.0, "200", "g", "flour"),
            ("3/4 - 1 cup milk", 1.0, "1", "cup", "milk"),          // range → upper bound
            ("¾ cup sugar", 0.75, "3/4", "cup", "sugar"),
            ("2 tablespoons olive oil", 2.0, "2", "tbsp", "olive oil"),   // spelled-out unit
            ("500 grams beef", 500.0, "500", "g", "beef"),
            ("1 lb ground beef", 1.0, "1", "lbs", "ground beef"),
            ("1 clove garlic, minced", 1.0, "1", "clove", "garlic, minced"), // prep note retained
            ("salt to taste", 0.0, "", "", "salt to taste"),               // no fabricated 1
            ("1 (14 oz) can diced tomatoes", 1.0, "1", "can", "diced tomatoes"),
            ("1,5 dl milk", 1.5, "1.5", "dl", "milk"),                     // euro decimal
            ("salt, 1.3kg onions", 0.0, "", "", "salt, 1.3kg onions"),     // the onions' weight, not the salt's
            ("salt, 1 tsp paprika", 0.0, "", "", "salt, 1 tsp paprika"),       // the paprika's spoonful, not the salt's
            ("salt and 1 tsp paprika", 0.0, "", "", "salt and 1 tsp paprika"),
            ("salt and 1-2 tsp paprika", 0.0, "", "", "salt and 1-2 tsp paprika"),   // both ends kept, as in "salt, 1-2 tsp paprika"
            ("onions 200g, salt", 200.0, "200", "g", "onions , salt"),
            ("pinch of salt", 0.0, "", "pinch", "salt"),                   // leading "of" dropped
            // Real OCR lines from PhotoRecipe.jpeg:
            ("2 tablespoons cornflour", 2.0, "2", "tbsp", "cornflour"),
            ("I tablespoon rice vinegar", 1.0, "1", "tbsp", "rice vinegar"), // OCR "1"→"I"
            ("1½ red pepper, cut into chunks", 1.5, "1 1/2", "", "red pepper, cut into chunks"),
            ("½ green pepper, cut into chunks", 0.5, "1/2", "", "green pepper, cut into chunks"),
            ("300g raw peeled king prawns", 300.0, "300", "g", "raw peeled king prawns"),
            ("I onion, thinly sliced", 1.0, "1", "", "onion, thinly sliced"),
            // Import regressions (Add flow 3/3):
            ("1-1/2 teaspoons lemon zest", 1.5, "1 1/2", "tsp", "lemon zest"),     // US hyphenated mixed number
            ("1 tbsp. olive oil", 1.0, "1", "tbsp", "olive oil"),                  // dotted abbreviation
            ("225g/8oz cherry tomatoes", 225.0, "225", "g", "cherry tomatoes"),    // second measure dropped
            ("2 tbsp / 30 ml olive oil", 2.0, "2", "tbsp", "olive oil"),
            ("0.8421052632 2 cups plain yogurt", 2.0, "2", "cup", "plain yogurt"), // decimal scale artifact
            ("1.5 1 teaspoon ginger paste", 1.0, "1", "tsp", "ginger paste"),
            ("1.75 tbsp ghee", 1.75, "1.75", "tbsp", "ghee"),                      // a real decimal stays
            ("2 x 400g tins chopped tomatoes", 800.0, "800", "g", "tins chopped tomatoes"), // multipack total
            ("3 x 0.1 l shots espresso", 0.3, "0.3", "l", "shots espresso"),       // no float noise
            ("4 x 6 inch tortillas", 6.0, "6", "inch", "tortillas")                // a size isn't multiplied
        ] as [(String, Double, String, String, String)]
    )
    func parses(input: String, quantity: Double, quantityText: String, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.quantityText == quantityText)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test("\"About\" and a second measure are dropped from around the amount", arguments: [
        ("about 2 onions", 2.0, "", "onions"), ("About 1 tsp paprika", 1, "tsp", "paprika"), ("approx. 200g flour", 200, "g", "flour"),
        ("approximately 1 1/2 cups milk", 1.5, "cup", "milk"), ("roughly ½ cup sugar", 0.5, "cup", "sugar"), ("around 2-3 carrots", 3, "", "carrots"),
        ("~200 g flour", 200, "g", "flour"), ("▢ about 2 x 400g tins tomatoes", 800, "g", "tins tomatoes"),
        ("ca. 200 g Mehl", 200, "g", "Mehl"), ("environ 200 g de farine", 200, "g", "farine"),
        ("flour, about 200g", 200, "g", "flour"), ("butter, about 60g melted", 60, "g", "butter, melted"),
        ("paprika 1 tsp/5 ml", 1, "tsp", "paprika"), ("olive oil 2 tbsp/30 ml, warmed", 2, "tbsp", "olive oil , warmed"),
        ("1 tsp/2½ ml salt", 1, "tsp", "salt"), ("1-2 tsp/5-10 ml salt", 2, "tsp", "salt"),
        ("About 2 onions", 2, "", "onions"), ("onions 500g/1lb 2oz", 500, "g", "onions"), ("500g/1lb 2oz onions", 500, "g", "onions"),
        ("paprika 1 tsp/5ml/5g", 1, "tsp", "paprika"), ("1 tsp/2,5 ml paprika", 1, "tsp", "paprika"), ("1 cup/about 200g sugar", 1, "cup", "sugar"),
        // Not an amount after it, or another word.
        ("about a handful of basil", 0, "", "about a handful of basil"), ("about 70% dark chocolate", 0, "", "about 70% dark chocolate"),
        ("about 70 percent dark chocolate", 0, "", "about 70 percent dark chocolate"), ("about 1½% milk", 0, "", "about 1 1/2 % milk"),
        ("about 5 to 10% fat mince", 0, "", "about 5 to 10% fat mince"), ("about 5cm piece ginger", 0, "", "about 5cm piece ginger"),
        ("milk 200ml/200g yoghurt", 200, "ml", "milk /200g yoghurt"),  // two foods, not one amount twice
        ("roughly chopped parsley", 0, "", "roughly chopped parsley"),
        ("2 salmon fillets, about 150g each", 2, "", "salmon fillets, about 150g each"),
    ] as [(String, Double, String, String)])
    func approximateAndDoubledAmounts(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test("A range is its largest amount, and none of it is left in the name", arguments: [
        ("1 or 2 onions", 2.0, "", "onions"), ("1 or 2 tbsp sugar", 2, "tbsp", "sugar"), ("2 OR 3 cloves garlic", 3, "clove", "garlic"),
        ("0.5 or 1 kg flour", 1, "kg", "flour"), (".5 to 1g saffron", 1, "g", "saffron"), ("½ or 1 tsp chilli", 1, "tsp", "chilli"),
        ("1-2kg potatoes", 2, "kg", "potatoes"), ("100-150g flour", 150, "g", "flour"), ("100 - 150g flour", 150, "g", "flour"),
        ("1 to 2kg potatoes", 2, "kg", "potatoes"), ("1–2tbsp oil", 2, "tbsp", "oil"),
        ("1-1½ cups milk", 1.5, "cup", "milk"), ("1 to 1 1/2 cups milk", 1.5, "cup", "milk"), ("1½-2 cups milk", 2, "cup", "milk"),
        ("1 1/2 - 2 cups milk", 2, "cup", "milk"), ("1 and 1/2 to 2 cups milk", 2, "cup", "milk"), ("1 to 1 and 1/2 cups milk", 1.5, "cup", "milk"),
        ("100g-150g flour", 150, "g", "flour"), ("100 g to 150 grams flour", 150, "g", "flour"), ("1 cup or 2 cups milk", 2, "cup", "milk"),
        ("1,5-2 kg Kartoffeln", 2, "kg", "Kartoffeln"), ("1,000-1,500 g beef", 1500, "g", "beef"),
        ("1 or 2 x 400g tins tomatoes", 800, "g", "tins tomatoes"), ("1-2 x 400g tins tomatoes", 800, "g", "tins tomatoes"),
        ("1 or 2 400g tins tomatoes", 800, "g", "tins tomatoes"), ("about 1 or 2 onions", 2, "", "onions"),
        ("2 oder 3 Zwiebeln", 3, "", "Zwiebeln"), ("2 bis 3 EL Öl", 3, "tbsp", "Öl"), ("2 à 3 oignons", 3, "", "oignons"),
        ("2 ou 3 oignons", 3, "", "oignons"), ("2 o 3 cebollas", 3, "", "cebollas"), ("100 a 150 g de harina", 150, "g", "harina"),
        // After the food.
        ("flour, 1-2 cups", 2, "cup", "flour"), ("flour, about 1-2 cups", 2, "cup", "flour"), ("flour 100-150g", 150, "g", "flour"),
        ("flour 100g-150g", 150, "g", "flour"), ("sugar 1 to 2 tbsp", 2, "tbsp", "sugar"), ("sugar 1 or 2 tbsp", 2, "tbsp", "sugar"),
        ("butter 1/2-1 cup", 1, "cup", "butter"), ("milk 1-1½ cups", 1.5, "cup", "milk"), ("salt, 1-2 tsp paprika", 0, "", "salt, 1-2 tsp paprika"),
        // Two measures of one amount, a size, a percentage, a pack or a number in the food's name: not a range.
        ("1 cup or 125g flour", 1, "cup", "or 125g flour"), ("1 or 2% milk", 1, "", "or 2% milk"), ("2-3cm piece ginger", 0, "", "2-3cm piece ginger"),
        ("4 or 6 inch tortillas", 4, "", "or 6 inch tortillas"), ("2 - 400g tins tomatoes", 2, "", "- 400g tins tomatoes"),
        ("4 - 6oz salmon fillets", 4, "", "- 6oz salmon fillets"), ("Flour type 55 - 200g", 200, "g", "Flour type 55"), ("Flour 00-500g", 500, "g", "Flour 00"),
        ("1-1/2 cups milk", 1.5, "cup", "milk"), ("2 large or 3 small onions", 2, "", "large or 3 small onions"),
        ("2 chicken breasts, 100-150g each", 2, "", "chicken breasts, 100-150g each"),
        ("2 - 8-ounce packages cream cheese", 2, "", "- 8-ounce packages cream cheese"), ("4 to 6-oz salmon fillets", 4, "", "to 6-oz salmon fillets"),
        ("2 - 7g sachets yeast", 2, "", "- 7g sachets yeast"), ("4 - 10g sachets yeast", 4, "", "- 10g sachets yeast"),
        ("3 - 25g chocolate bars", 3, "", "- 25g chocolate bars"), ("1 or 2 x 5cm pieces ginger", 1, "", "or 2 x 5cm pieces ginger"),
        ("1 or 2, chopped onions", 1, "", "or 2, chopped onions"), ("Mehl Type 405-500g", 500, "g", "Mehl Type 405"), ("Flour T55-200g", 200, "g", "Flour T55"),
        ("2 or 3 centimetre piece ginger", 2, "", "or 3 centimetre piece ginger"), ("1 or 2in piece ginger", 1, "", "or 2in piece ginger"),
        ("1 or 2\" piece ginger", 1, "", "or 2\" piece ginger"), ("1 or 2 per cent milk", 1, "", "or 2 per cent milk"),
        ("2 tbsp or 3 tsp vinegar", 2, "tbsp", "or 3 tsp vinegar"), ("butter 60g, 1-2 tbsp extra", 60, "g", "butter , 1-2 tbsp extra"),
        ("3 - 7g yeast sachets", 3, "", "- 7g yeast sachets"), ("6 - 15g chocolate bars", 6, "", "- 15g chocolate bars"),
        ("2 or 3 8 ounce packages cream cheese", 2, "", "or 3 8 ounce packages cream cheese"), ("1 or 2 9x13 pans", 1, "", "or 2 9x13 pans"),
        ("1 or 2; chopped onions", 1, "", "or 2; chopped onions"),
        // Ranges all the same.
        ("1 - 1½ lb ground beef", 1.5, "lbs", "ground beef"), ("1 1/2 - 2 lb ground beef", 2, "lbs", "ground beef"), ("1 lb - 2 lb beef", 2, "lbs", "beef"),
        ("1 to 1-1/2 cups milk", 1.5, "cup", "milk"), ("1-1/2 to 2 cups flour", 2, "cup", "flour"), ("900-1,500 g beef", 1500, "g", "beef"),
        ("0,5 bis 1 kg Mehl", 1, "kg", "Mehl"),
    ] as [(String, Double, String, String)])
    func aRangeIsItsLargestAmount(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test("A range written in two units is its largest amount, in that amount's unit", arguments: [
        ("500g to 1kg potatoes", 1, "kg", "potatoes"), ("500g-1kg potatoes", 1, "kg", "potatoes"), ("500 g – 1 kg potatoes", 1, "kg", "potatoes"),
        ("500 grams or 1 kilo potatoes", 1, "kg", "potatoes"), ("1,500 g to 2 kg beef", 2, "kg", "beef"), ("750ml-1.5l stock", 1.5, "l", "stock"),
        ("50 cl à 1 l de lait", 1, "l", "lait"), ("100g to 1kg potatoes", 1, "kg", "potatoes"), ("8 oz to 1 lb ground beef", 1, "lbs", "ground beef"), ("12oz-1½lb ground beef", 1.5, "lbs", "ground beef"),
        ("1 tsp to 1 tbsp chilli flakes", 1, "tbsp", "chilli flakes"), ("2 tbsp - 1/4 cup sugar", 0.25, "cup", "sugar"),
        ("about 500g to 1kg potatoes", 1, "kg", "potatoes"), ("potatoes 500g-1kg", 1, "kg", "potatoes"), ("potatoes, 500g to 1kg", 1, "kg", "potatoes"),
        ("2 dl to 1 l milk", 1, "l", "milk"), ("4 fl oz to 1 cup milk", 1, "cup", "milk"), ("1 cup to 1 pint stock", 1, "pt", "stock"),
        ("1 cup to 1 quart stock", 1, "qt", "stock"), ("1 pint to 1 gallon water", 1, "gal", "water"),
        // One amount in two measures, a larger amount first, or over 10 times: not a range.
        ("450g or 1 lb beef", 450, "g", "or 1 lb beef"), ("225 ml or 1 cup milk", 225, "ml", "or 1 cup milk"), ("1 oz or 30g butter", 1, "oz", "or 30g butter"),
        ("1 tbsp or 15ml oil", 1, "tbsp", "or 15ml oil"), ("1kg or 500g potatoes", 1, "kg", "or 500g potatoes"),
        ("50g to 1kg potatoes", 50, "g", "to 1kg potatoes"), ("100g or 1 cup flour", 100, "g", "or 1 cup flour"),
        ("8 oz or 1 1/4 cups milk", 8, "oz", "or 1 1/4 cups milk"),
    ] as [(String, Double, String, String)])
    func aRangeInTwoUnitsIsItsLargestAmount(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test("An amount written with no digit before its point is less than one", arguments: [
        (".5 kg flour", 0.5, "0.5", "kg", "flour"), (".5kg flour", 0.5, "0.5", "kg", "flour"), (".25 tsp salt", 0.25, "0.25", "tsp", "salt"),
        ("about .5 kg flour", 0.5, "0.5", "kg", "flour"), ("▢ .75 cup sugar", 0.75, "0.75", "cup", "sugar"), (".5 onion", 0.5, "0.5", "", "onion"),
        ("flour .5 kg", 0.5, "0.5", "kg", "flour"), ("Flour, about .5kg", 0.5, "0.5", "kg", "Flour"), ("butter: .5 cup", 0.5, "0.5", "cup", "butter"),
        (".5-.75 cup milk", 0.75, "0.75", "cup", "milk"), ("2 x .5 l bottles cola", 1, "1", "l", "bottles cola"), (".5 kg/1 lb flour", 0.5, "0.5", "kg", "flour"),
        ("٫٥ kg flour", 0.5, "0.5", "kg", "flour"), ("salt, .5 tsp paprika", 0, "", "", "salt, 0.5 tsp paprika"),
        ("flour,.5kg", 0.5, "0.5", "kg", "flour"), ("butter,.25 cup", 0.25, "0.25", "cup", "butter"),
        // Not a missing zero.
        ("1.5 kg flour", 1.5, "1.5", "kg", "flour"), ("flour 1.5 kg", 1.5, "1.5", "kg", "flour"), ("1 tbsp.5 spice", 1, "1", "", "tbsp.5 spice"),
        ("spaghetti no.5 500g", 500, "500", "g", "spaghetti no.5"), ("1 .5 kg flour", 1, "1", "", ".5 kg flour"),
        ("1  .5 kg flour", 1, "1", "", ".5 kg flour"),
        // Dots that lead to the amount, or strayed beside it.
        ("Flour . . . .500g", 500, "500", "g", "Flour . . . ."), ("Flour ….5 kg", 5, "5", "kg", "Flour …."), (".200 g flour", 200, "200", "g", ". flour"),
        ("milk .500ml", 500, "500", "ml", "milk ."), (". .5 kg flour", 5, "5", "kg", ". . flour"), (".125 kg flour", 0.125, "0.125", "kg", "flour"),
        (".500 gr flour", 500, "500", "g", ". flour"), ("milk .500 millilitres", 500, "500", "ml", "milk ."), (".1000 g flour", 1000, "1000", "g", ". flour"),
        (".250 gramos harina", 250, "250", "g", ". harina"), (".25 g saffron", 0.25, "0.25", "g", "saffron"), (".125 l milk", 0.125, "0.125", "l", "milk"),
        (".1/2 cup sugar", 0.5, "1/2", "cup", ". sugar"), (".1½ cups flour", 1.5, "1 1/2", "cup", ". flour"), (".2 x 400g tins tomatoes", 400, "400", "g", ".2 x tins tomatoes"),
        // A full stop that ends a word isn't a dot leader.
        ("approx. .5 cup sugar", 0.5, "0.5", "cup", "sugar"), ("ca. .25 l Milch", 0.25, "0.25", "l", "Milch"),
        // A size or a percentage says which food, not how much.
        (".5cm piece ginger", 0, "", "", ".5cm piece ginger"), (".5 per cent fat milk 200 ml", 200, "200", "ml", ".5 per cent fat milk"),
        (".5 % fat milk 200 ml", 200, "200", "ml", ".5 % fat milk"), (".5 inch piece ginger", 0.5, "0.5", "inch", "piece ginger")
    ] as [(String, Double, String, String, String)])
    func aPointWithNoDigitBeforeIt(input: String, quantity: Double, quantityText: String, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.quantityText == quantityText)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    // Builder 2026-11-29: "8 cloves" (the spice) read as 8 × clove with no name, so the ingredients box dropped it.
    @Test("A unit word with nothing after it is the name", arguments: [
        ("8 cloves", 8.0, "8", "cloves"),
        ("1 Clove", 1.0, "1", "Clove"),
        ("4 cloves (whole)", 4.0, "4", "cloves"),
        ("pinch", 0.0, "", "pinch")
    ])
    func unitWordAloneIsTheName(input: String, quantity: Double, quantityText: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.quantityText == quantityText)
        #expect(p.unit == "")
        #expect(p.name == name)
    }

    @Test("A unit still reads as a unit when a name follows it", arguments: [
        ("8 cloves garlic", "clove", "garlic"),
        ("2 cups flour", "cup", "flour")
    ])
    func unitBeforeNameStaysAUnit(input: String, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test("The dash-joining glyph set is the parsers' glyph list")
    func dashJoinGlyphsMatchParserGlyphs() {
        #expect(NumberText.fractionGlyphs == Set(RecipeParser.unicodeFractionCharacters))
    }

    // Smell (13): one fraction-glyph table. Each glyph's value is Unicode's own numeric value, so a typo can't hide.
    @Test("Each fraction glyph is worth its Unicode value")
    func fractionValuesMatchUnicode() throws {
        #expect(NumberText.fractionValues.count == 15)
        for (glyph, value) in NumberText.fractionValues {
            let scalar = try #require(glyph.unicodeScalars.first)
            let unicodeValue = try #require(scalar.properties.numericValue)
            #expect(abs(value - unicodeValue) < 1e-9, "\(glyph): \(value) vs \(unicodeValue)")
        }
    }

    @Test("Every table glyph reads to its value as an ingredient amount")
    func everyGlyphParsesToItsValue() {
        for (glyph, value) in NumberText.fractionValues {
            let parsed = IngredientLineParser.parse("\(glyph) cup milk")
            #expect(abs(parsed.quantity - value) < 1e-9, "\(glyph) cup milk → \(parsed.quantity)")
            #expect(parsed.name == "milk")
        }
    }

    @Test("The parsers' glyph string is the table's glyphs, each once")
    func parserGlyphStringIsTheTable() {
        let glyphs = RecipeParser.unicodeFractionCharacters
        #expect(Set(glyphs) == Set(NumberText.fractionValues.keys))
        #expect(glyphs.count == NumberText.fractionValues.count)
    }

    // Challenger 2026-11-27: web/JSON-LD text writes "1⁄2" with U+2044 and "1‑1/2" with U+2011 — same normaliser as timers.
    @Test("Fraction slashes and non-ASCII hyphens read as plain amounts", arguments: [
        ("1\u{2044}2 cup milk", 0.5, "cup", "milk"),
        ("1 1\u{2044}2 cups flour", 1.5, "cup", "flour"),
        ("11\u{2044}2 cups flour", 1.5, "cup", "flour"),
        ("1\u{2011}1/2 teaspoons lemon zest", 1.5, "tsp", "lemon zest"),
        ("3\u{2044}4 cup sugar", 0.75, "cup", "sugar"),
        // Reviewer 2026-11-27: a dash before a fraction glyph is a mixed number, as timers read it — never a range.
        ("1-½ cups flour", 1.5, "cup", "flour"),
        ("1\u{2011}½ cups flour", 1.5, "cup", "flour"),
        ("1–½ cups flour", 1.5, "cup", "flour"),
        ("2-¾ tsp salt", 2.75, "tsp", "salt"),
        ("10-⅓ oz cheese", 10.0 + 1.0 / 3.0, "oz", "cheese"),
        ("1—½ cups flour", 1.5, "cup", "flour"),
        ("½-1 cup milk", 1.0, "cup", "milk"),                  // a glyph first is still a range → upper bound
        // 2 reviewers 2026-12-06: a spaced dash is punctuation in a line ("3 – ½ cup" from a numbered OCR list).
        ("3 – ½ cup milk", 0.5, "cup", "milk"),
    ] as [(String, Double, String, String)])
    func unicodeSlashesAndHyphens(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test(
        "Parses amounts written in other languages and scripts (tester feedback: foreign recipes)",
        arguments: [
            // (input, quantity, unit, name)
            ("200 g de farine", 200.0, "g", "farine"),
            ("2 cuillères à soupe d'huile d'olive", 2.0, "tbsp", "huile d'olive"),
            ("1 c. à c. de sel", 1.0, "tsp", "sel"),
            ("0,5 l de lait", 0.5, "l", "lait"),
            ("2 cucharadas de aceite de oliva", 2.0, "tbsp", "aceite de oliva"),
            ("1 cucharadita de comino", 1.0, "tsp", "comino"),
            ("1 diente de ajo, picado", 1.0, "clove", "ajo, picado"),
            ("200 gr de tomates", 200.0, "g", "tomates"),
            ("2 cucchiai di olio d'oliva", 2.0, "tbsp", "olio d'oliva"),
            ("1 spicchio d'aglio", 1.0, "clove", "aglio"),
            ("2 EL Olivenöl", 2.0, "tbsp", "Olivenöl"),
            ("1 TL Salz", 1.0, "tsp", "Salz"),
            ("1 EL. Öl", 1.0, "tbsp", "Öl"),
            ("1,5 kg Kartoffeln", 1.5, "kg", "Kartoffeln"),
            ("2 colheres de sopa de azeite", 2.0, "tbsp", "azeite"),
            ("1 xícara de arroz", 1.0, "cup", "arroz"),
            ("醤油 大さじ2", 2.0, "tbsp", "醤油"),
            ("砂糖 小さじ1と1/2", 1.5, "tsp", "砂糖"),
            ("卵 2個", 2.0, "piece", "卵"),
            ("鶏もも肉 1枚", 1.0, "piece", "鶏もも肉"),
            ("醤油 大さじ1〜2", 2.0, "tbsp", "醤油"),                      // range → upper bound
            ("豚肉 ２００ｇ", 200.0, "g", "豚肉"),                       // full-width digits and unit
            ("٢ ملعقة كبيرة زيت زيتون", 2.0, "tbsp", "زيت زيتون"),       // Arabic-Indic digits
            ("١٫٥ كوب أرز", 1.5, "cup", "أرز"),                           // Arabic decimal separator
            ("۵۰۰ گرم برنج", 500.0, "", "گرم برنج")                       // Persian digits; unknown unit stays in the name
        ] as [(String, Double, String, String)]
    )
    func parsesForeignLines(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity, "\(input) → \(p)")
        #expect(p.unit == unit, "\(input) → \(p)")
        #expect(p.name == name, "\(input) → \(p)")
    }

    @Test("English names that start like a foreign unit or article keep their words",
          arguments: [("2 elotes", "elotes"), ("1 dill sprig", "dill sprig"), ("3 dentex fillets", "dentex fillets"),
                      ("500 g De Cecco spaghetti", "De Cecco spaghetti"), ("2 d'Anjou pears", "d'Anjou pears"),
                      ("1 El Paso taco kit", "El Paso taco kit"), ("2 ملح", "ملح")])
    func englishNamesUntouched(input: String, name: String) {
        #expect(IngredientLineParser.parse(input).name == name)
    }

    @Test(
        "Strips leading list/checkbox markers so the amount parses (regression: WPRM ▢ lines)",
        arguments: [
            // (input, quantity, unit, name) — real lines from the seed corpus that previously parsed as qty 0.
            ("▢100 g all-purpose flour", 100.0, "g", "all-purpose flour"),
            ("▢3 tablespoons oil of choice", 3.0, "tbsp", "oil of choice"),
            ("▢2½ teaspoons kosher salt", 2.5, "tsp", "kosher salt"),
            ("▢1 bay leaf", 1.0, "", "bay leaf"),
            ("- 2 eggs", 2.0, "", "eggs"),
            ("• 500 g beef", 500.0, "g", "beef"),
            ("☐ 1 cup rice", 1.0, "cup", "rice")
        ]
    )
    func stripsLeadingMarkers(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity)
        #expect(p.unit == unit)
        #expect(p.name == name)
    }

    @Test(
        "Drops a prepended scrape/scale artifact and keeps the real second amount (regression)",
        arguments: [
            // (input, quantity, unit, name) — real seed lines where the scraper prepended a scaled/garbage number.
            ("750 500 grams (1 pound) ground beef or lamb", 500.0, "g", "ground beef or lamb"),
            ("5 1 teaspoon ginger paste", 1.0, "tsp", "ginger paste"),
            ("3 2 teaspoons garlic paste", 2.0, "tsp", "garlic paste"),
            ("5 900g boneless lamb leg", 900.0, "g", "boneless lamb leg"),
            ("8421052632 2 cups (475 ml) plain whole milk yogurt", 2.0, "cup", "plain whole milk yogurt"),
            ("4210526316 1/2 teaspoon ground cumin", 0.5, "tsp", "ground cumin")
        ]
    )
    func dropsLeadingScrapeArtifact(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(abs(p.quantity - quantity) < 0.0001, "quantity for \(input)")
        #expect(p.unit == unit, "unit for \(input)")
        #expect(p.name == name, "name for \(input)")
    }

    // Bug 2026-12-15: "1,250 g" read as the decimal comma 1.25 g (corpus: "1,000 grams udon", "1,050 g chicken").
    @Test("A 3-digit comma group is thousands; a short tail, a leading 0 or kg/l/lb after it is a decimal", arguments: [
        ("1,250 g plain flour", 1250.0, "1250", "g", "plain flour"),
        ("1,000 grams udon noodles", 1000.0, "1000", "g", "udon noodles"),
        ("12,500 ml water", 12500.0, "12500", "ml", "water"),
        ("1,250g plain flour", 1250.0, "1250", "g", "plain flour"),
        ("1,250.5 g plain flour", 1250.5, "1250.5", "g", "plain flour"),
        ("1,5 dl milk", 1.5, "1.5", "dl", "milk"),
        ("1,25 l stock", 1.25, "1.25", "l", "stock"),
        ("0,250 l milk", 0.25, "0.250", "l", "milk"),
        ("1,500 kg Kartoffeln", 1.5, "1.500", "kg", "Kartoffeln"),
        ("1,500 l milk", 1.5, "1.500", "l", "milk"),
        ("1,500 litros agua", 1.5, "1.500", "l", "agua"),
        ("1,500kg potatoes", 1.5, "1.500", "kg", "potatoes"),
        ("1,250,000 g flour", 1_250_000.0, "1250000", "g", "flour"),
        ("1,2345 g saffron", 1.2345, "1.2345", "g", "saffron")
    ] as [(String, Double, String, String, String)])
    func thousandsComma(input: String, quantity: Double, quantityText: String, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(abs(p.quantity - quantity) < 1e-9, "quantity for \(input)")
        #expect(p.quantityText == quantityText, "text for \(input)")
        #expect(p.unit == unit, "unit for \(input)")
        #expect(p.name == name, "name for \(input)")
    }

    // Bug 2026-12-15: a count before a pack size ("2 400g tins") was dropped as a scrape artifact, saving 400 g.
    @Test("A whole count before a pack size multiplies it, like \"2 x 400g\"", arguments: [
        ("2 400g tins chopped tomatoes", 800.0, "g", "tins chopped tomatoes"),
        ("1 400 g tin chickpeas, drained", 400.0, "g", "tin chickpeas, drained"),
        ("1 400ml can coconut milk", 400.0, "ml", "can coconut milk"),
        ("3 250g packs spinach", 750.0, "g", "packs spinach"),
        ("2 8 oz packages cream cheese", 16.0, "oz", "packages cream cheese"),
        ("2 400 grams jars passata", 800.0, "g", "jars passata"),
        // Still scrape artifacts: a scaled total before the pack, and no pack word after the second amount.
        ("800.0 400g can chopped tomatoes", 400.0, "g", "can chopped tomatoes"),
        ("5 900g boneless lamb leg", 900.0, "g", "boneless lamb leg")
    ])
    func countBeforePackSize(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(abs(p.quantity - quantity) < 1e-9, "quantity for \(input)")
        #expect(p.unit == unit, "unit for \(input)")
        #expect(p.name == name, "name for \(input)")
    }

    @Test(
        "Unit synonyms collapse to a canonical token",
        arguments: [
            ("1 teaspoon vanilla", "tsp"),
            ("2 Tbsp butter", "tbsp"),
            ("3 ounces chocolate", "oz"),
            ("2 pounds potatoes", "lbs"),
            ("500 millilitres stock", "ml"),
            ("1 litre water", "l"),
            ("2 tins beans", "can")
        ]
    )
    func canonicalisesUnits(input: String, expectedUnit: String) {
        #expect(IngredientLineParser.parse(input).unit == expectedUnit)
    }

    /// Broad real-world corpus (many recipes/formats/cuisines) so coverage is
    /// proven against more than one example and regressions can't creep back.
    @Test(
        "Real-world ingredient-line corpus",
        arguments: [
            // (input, quantity, unit, name)
            ("3 large eggs", 3.0, "", "large eggs"),
            ("1/2 teaspoon baking soda", 0.5, "tsp", "baking soda"),
            ("2 1/2 cups all-purpose flour", 2.5, "cup", "all-purpose flour"),
            ("1 (400g) can chopped tomatoes", 1.0, "can", "chopped tomatoes"),
            ("400 g spaghetti", 400.0, "g", "spaghetti"),
            ("2 tbsp extra-virgin olive oil", 2.0, "tbsp", "extra-virgin olive oil"),
            ("Salt and freshly ground black pepper", 0.0, "", "Salt and freshly ground black pepper"),
            ("1 kg beef, cubed", 1.0, "kg", "beef, cubed"),
            ("¼ cup (60 ml) milk", 0.25, "cup", "milk"),
            ("2 cloves of garlic, crushed", 2.0, "clove", "garlic, crushed"),
            ("1 handful fresh basil", 1.0, "handful", "fresh basil"),
            ("3-4 tablespoons water", 4.0, "tbsp", "water"),
            ("8 fl oz heavy cream", 8.0, "fl oz", "heavy cream"),
            ("500ml chicken stock", 500.0, "ml", "chicken stock"),
            ("2 sticks butter", 2.0, "stick", "butter"),
            ("1½ lb potatoes", 1.5, "lbs", "potatoes"),
            ("2 medium onions, diced", 2.0, "", "medium onions, diced"),
            ("1/3 cup sugar", 1.0 / 3.0, "cup", "sugar"),
            ("100 grams dark chocolate", 100.0, "g", "dark chocolate"),
            ("1 x 400g tin coconut milk", 400.0, "g", "tin coconut milk"),      // UK multipack
            ("2 x 400g tins chopped tomatoes", 800.0, "g", "tins chopped tomatoes"), // multipack keeps its count
            ("2 × 1.5 kg bags potatoes", 3.0, "kg", "bags potatoes"),
            ("3x 250g bags spinach", 750.0, "g", "bags spinach"),
            ("3 x 0.1 l shots espresso", 0.3, "l", "shots espresso"),
            ("2 x 1/2 cup stock", 1.0, "cup", "stock"),
            ("2 x 1,5 kg Kartoffeln", 3.0, "kg", "Kartoffeln"),
            ("2 x 20cm round sandwich tins", 20.0, "", "cm round sandwich tins"), // a dimension isn't multiplied
            ("2 to 3 cups broth", 3.0, "cup", "broth")                          // "to" range
        ] as [(String, Double, String, String)]
    )
    func corpus(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(abs(p.quantity - quantity) < 0.0001, "quantity for \(input)")
        #expect(p.unit == unit, "unit for \(input)")
        #expect(p.name == name, "name for \(input)")
    }

    @Test("A bracket that says how the food is sold stays in the name, and any other is dropped", arguments: [
        ("1 cup peas (frozen)", 1.0, "cup", "peas (frozen)"),
        ("200g frozen peas (or fresh)", 200.0, "g", "frozen peas (or fresh)"),
        ("peas (frozen) - 200g", 200.0, "g", "peas (frozen)"),
        ("1 cup (about 150g) (Frozen) peas", 1.0, "cup", "Frozen peas"),
        ("500g beef (minced) (20% fat)", 500.0, "g", "beef (minced)"),
        ("1 (dried) tbsp basil", 1.0, "tbsp", "basil"),
        ("200g chicken (frozen) breasts", 200.0, "g", "chicken breasts"),
        ("3 cloves (minced)", 3.0, "", "cloves"),
        ("1 onion (chopped)", 1.0, "", "onion"),
        ("200g peas (not frozen)", 200.0, "g", "peas"),
        ("200g peas (thawed if frozen)", 200.0, "g", "peas"),
        ("200g peas (fresh or frozen)", 200.0, "g", "peas"),
        ("1 cup onion (or canned)", 1.0, "cup", "onion"),
        ("200g bell pepper (minced)", 200.0, "g", "bell pepper"),
        ("½ cup (dried) cranberries", 0.5, "cup", "dried cranberries"),
        ("10 oz. (frozen) spinach", 10.0, "oz", "frozen spinach"),
        ("(frozen) peas", 0.0, "", "frozen peas"),
        ("1 cup of (frozen) peas", 1.0, "cup", "frozen peas"),
        ("1 cup (frozen) of peas", 1.0, "cup", "peas"),
        ("1 cup cherries (frozen & thawed)", 1.0, "cup", "cherries (frozen & thawed)"),
        ("1 cup frozen peas (fresh/frozen)", 1.0, "cup", "frozen peas (fresh/frozen)"),
        ("400g corn (canned, drained and rinsed); warmed", 400.0, "g", "corn (canned, drained and rinsed); warmed"),
        ("1 cup spinach (chopped, frozen, defrosted)", 1.0, "cup", "spinach (chopped, frozen, defrosted)"),
        ("500g beef (finely minced)", 500.0, "g", "beef (finely minced)"),
        ("(frozen)", 0.0, "", ""),
    ] as [(String, Double, String, String)])
    func bracketThatSaysHowItsSold(input: String, quantity: Double, unit: String, name: String) {
        let p = IngredientLineParser.parse(input)
        #expect(p.quantity == quantity, "\(input) → \(p)")
        #expect(p.unit == unit, "\(input) → \(p)")
        #expect(p.name == name, "\(input) → \(p)")
    }

    @Test("A mixed number joined by and is one amount", arguments: ["1 and 1/2 cups flour", "1 & 1/2 cups flour", "1 And ½ cups flour", "1 and 1/2cups flour"])
    func mixedNumberWithAnd(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(parsed.quantity == 1.5)
        #expect(parsed.unit == "cup")
        #expect(parsed.name == "flour")
    }

    /// It read "1 heaped tsp cumin" as 1 of "heaped tsp cumin", so the recipe had no teaspoon to scale. The word goes after the food.
    @Test("A heaped, rounded, level or scant spoonful keeps its unit", arguments: [
        ("1 heaped tsp cumin", 1.0, "tsp", "cumin, heaped"), ("2 heaped tbsp plain flour, plus extra", 2, "tbsp", "plain flour, plus extra, heaped"),
        ("½ heaping teaspoon salt", 0.5, "tsp", "salt, heaping"), ("1-2 rounded tsp chilli powder", 2, "tsp", "chilli powder, rounded"),
        ("1 level tbsp. cornflour", 1, "tbsp", "cornflour, level"), ("1 scant cup of milk", 1, "cup", "milk, scant"), ("1 very heaped tsp paprika", 1, "tsp", "paprika, heaped"),
        ("1 heaped tbsp/20g sugar", 1, "tbsp", "sugar, heaped"), ("2 heaped handfuls spinach", 2, "handful", "spinach, heaped"),
        ("1 heaped tbsp chopped, toasted hazelnuts", 1, "tbsp", "chopped, toasted hazelnuts, heaped"), ("1 heaped tbsp 2,5% yogurt", 1, "tbsp", "2,5% yogurt, heaped"),
        ("1 heaped tsp ginger (ground)", 1, "tsp", "ginger (ground), heaped"), ("2 tsp ginger (ground), heaped", 2, "tsp", "ginger (ground), heaped"),
        ("heaped tsp cumin", 0, "tsp", "cumin, heaped"), ("Heaped tablespoon of honey", 0, "tbsp", "honey, heaped"),
        ("1 heaped tbsp", 1, "", "heaped tbsp"), ("2 heaped plates of chips", 2, "", "heaped plates of chips"), ("1 rounded cupcake", 1, "", "rounded cupcake"),
    ] as [(String, Double, String, String)])
    func heapedSpoonfulKeepsItsUnit(line: String, quantity: Double, unit: String, name: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(parsed.quantity == quantity)
        #expect(parsed.unit == unit)
        #expect(parsed.name == name)
    }

    /// "1 scant 1/2 cup sugar" was 1 of "scant 1/2 cup sugar", twice the sugar and no cup to scale.
    @Test("A scant half cup is half a cup", arguments: [
        ("1 scant 1/2 cup sugar", 0.5, "1/2", "cup", "sugar, scant"), ("scant 1/2 cup sugar", 0.5, "1/2", "cup", "sugar, scant"),
        ("a scant ½ cup of sugar", 0.5, "1/2", "cup", "sugar, scant"), ("Scant 1½ cups flour, sifted", 1.5, "1 1/2", "cup", "flour, sifted, scant"),
        ("about 1 heaped 1/4 tsp. paprika", 0.25, "1/4", "tsp", "paprika, heaped"), ("very scant 2 tbsp honey", 2, "2", "tbsp", "honey, scant"),
        ("scant 1-2 tsp cumin", 2, "2", "tsp", "cumin, scant"), ("scant 2 plates of chips", 0, "", "", "scant 2 plates of chips"),
        ("salt, scant 1/2 cup sugar", 0, "", "", "salt, scant 1/2 cup sugar"), ("scant half cup sugar", 0, "", "", "scant half cup sugar"),
        ("2 scant 1/2 cups sugar", 2, "2", "", "scant 1/2 cups sugar"), ("scant 1 to 2 tsp cumin", 2, "2", "tsp", "cumin, scant"),
        ("sugar, 1 scant 1/2 cup", 0.5, "1/2", "cup", "sugar, scant"), ("milk, level 200ml", 200, "200", "ml", "milk, level"),
        ("scant 2 cups to 2 1/2 cups flour", 2.5, "2 1/2", "cup", "flour, scant"), ("rounded 1 tsp or 2 tsp cumin", 2, "2", "tsp", "cumin, rounded"),
        ("scant 1 and 1/2 cups flour", 1.5, "1 1/2", "cup", "flour, scant"),
    ] as [(String, Double, String, String, String)])
    func scantHalfCupIsHalfACup(line: String, quantity: Double, quantityText: String, unit: String, name: String) {
        #expect(IngredientLineParser.parse(line) == .init(quantity: quantity, quantityText: quantityText, unit: unit, name: name))
    }

    /// Each space between two numbers once matched two ways, so 20 of them took 8 s and every one more doubled it.
    @Test("A row of numbers after a heap word reads at once", arguments: ["½", "1  "])
    func rowOfNumbersReadsAtOnce(number: String) {
        let line = "scant " + String(repeating: number, count: 20) + " plates"
        #expect(ContinuousClock().measure { _ = IngredientLineParser.parse(line) } < .seconds(2))
    }

    @Test("A bare name with no quantity or unit is preserved")
    func bareName() {
        let p = IngredientLineParser.parse("freshly ground pepper")
        #expect(p.quantity == 0)
        #expect(p.unit == "")
        #expect(p.name == "freshly ground pepper")
    }
}
