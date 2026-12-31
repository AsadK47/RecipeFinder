import Testing
@testable import RecipeFinder

@Suite("IngredientNormalizer")
struct IngredientNormalizerTests {

    // MARK: - Known normalization map

    /// Each case is an ingredient string and the canonical name it should
    /// normalize to. Adding a row here adds a test case — no new function needed.
    @Test("Maps known variants to their canonical name", arguments: [
        (input: "minced beef",                    expected: "Ground Beef"),
        (input: "beef mince",                     expected: "Ground Beef"),
        (input: "ground beef meat",               expected: "Ground Beef"),
        (input: "sliced chicken breast",          expected: "Chicken Breast"),
        (input: "salmon fillet",                  expected: "Salmon"),
        (input: "salmon filet",                   expected: "Salmon"),
        (input: "peeled and deveined shrimp",     expected: "Shrimp"),
        (input: "cherry tomatoes halved",         expected: "Cherry Tomatoes"),
        (input: "red pepper flakes",              expected: "Red Pepper Flakes"),
        (input: "crushed red pepper",             expected: "Red Pepper Flakes"),
        (input: "canned diced tomatoes",          expected: "Diced Tomatoes"),
    ])
    func mapsKnownVariants(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    // MARK: - Whitespace and case

    @Test("Trims surrounding whitespace")
    func trimsWhitespace() {
        let result = IngredientNormalizer.normalize("  chicken breast  ")
        #expect(!result.hasPrefix(" "))
        #expect(!result.hasSuffix(" "))
    }

    @Test("Capitalizes uppercase input")
    func capitalizesUppercase() {
        #expect(IngredientNormalizer.normalize("SALMON") == "Salmon")
    }

    // MARK: - Measurement word stripping

    @Test("Strips measurement words and quantities")
    func stripsMeasurementWords() {
        let result = IngredientNormalizer.normalize("2 cups chicken breast")
        #expect(!result.lowercased().contains("cup"))
        #expect(!result.contains("2"))
    }

    /// Every spelling `UnitConversion.unitSynonyms` knows is a unit here too ("tins", "litres", "Tbs", "fluid ounces").
    @Test("Strips every unit spelling the app knows", arguments: [
        (input: "2 tins chickpeas",     expected: "Chickpeas"),
        (input: "1 bunch coriander",    expected: "Coriander"),
        (input: "8 fluid ounces milk",  expected: "Milk"),
        (input: "1 inch ginger",        expected: "Ginger"),
        (input: "2 litres stock",       expected: "Stock"),
        (input: "3 sprigs thyme",       expected: "Thyme"),
        (input: "2 Tbs sugar",          expected: "Sugar"),
        (input: "500 gramos arroz",     expected: "Arroz"),
        (input: "2 cups butter",        expected: "Butter"),
        (input: "1 bag spinach",        expected: "Spinach"),
    ])
    func stripsEveryUnitSpelling(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    /// "stick", "tin", "bunch" and "fetta" are units after an amount but words inside a food name: cinnamon sticks
    /// aren't ground cinnamon, and the shopping line keeps the cook's words.
    @Test("Keeps unit words that are part of a food name", arguments: [
        (input: "cinnamon stick (inch piece)",  expected: "Cinnamon Stick"),
        (input: "small tin evaporated milk",    expected: "Small Tin Evaporated Milk"),
        (input: "small bunch of fresh coriander", expected: "Small Bunch Of Fresh Coriander"),
        (input: "Greek fetta cheese",           expected: "Greek Fetta Cheese"),
        (input: "2 sticks butter",              expected: "Butter"),
    ])
    func keepsUnitWordsInsideFoodNames(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    @Test("Strips leading numbers and units")
    func stripsLeadingNumbers() {
        let result = IngredientNormalizer.normalize("1/2 tsp salt")
        #expect(!result.contains("1/2"))
        #expect(!result.lowercased().contains("tsp"))
    }

    @Test("Strips parenthetical notes")
    func stripsParentheticals() {
        #expect(!IngredientNormalizer.normalize("chicken breast (boneless)").contains("(boneless)"))
    }

    // MARK: - Determinism

    @Test("Returns the same result when called twice")
    func deterministic() {
        let first = IngredientNormalizer.normalize("minced beef")
        let second = IngredientNormalizer.normalize("minced beef")
        #expect(first == second)
    }

    // MARK: - Batch normalize

    @Test("Batch normalize preserves count")
    func batchPreservesCount() {
        let results = IngredientNormalizer.normalize(["minced beef", "salmon fillet", "red pepper flakes"])
        #expect(results.count == 3)
    }

    @Test("Batch normalize applies the same rules as the scalar form")
    func batchMatchesScalar() {
        let inputs = ["minced beef", "salmon fillet"]
        let batch = IngredientNormalizer.normalize(inputs)
        #expect(batch[0] == IngredientNormalizer.normalize("minced beef"))
        #expect(batch[1] == IngredientNormalizer.normalize("salmon fillet"))
    }

    @Test("Batch normalize of empty array is empty")
    func batchEmpty() {
        #expect(IngredientNormalizer.normalize([]).isEmpty)
    }

    // MARK: - Unknown ingredient

    @Test("Unknown ingredient is returned capitalized")
    func unknownIngredient() {
        #expect(IngredientNormalizer.normalize("xyzzy spice") == "Xyzzy Spice")
    }

    // MARK: - Fallback matching (whole-word + deterministic)

    @Test("A map key hidden inside a longer word does not match")
    func fallbackRequiresWholeWord() {
        // "hot saucepan" contains the substring "hot sauce" but is not hot sauce.
        #expect(IngredientNormalizer.normalize("hot saucepan") == "Hot Saucepan")
    }

    @Test("The multi-word fallback still matches a descriptor-prefixed variant")
    func fallbackMatchesMultiWordPhrase() {
        // Not an exact key ("fresh" isn't stripped), so this exercises the fallback.
        #expect(IngredientNormalizer.normalize("fresh minced garlic") == "Garlic")
    }

    @Test("An input matching two independent keys resolves deterministically")
    func fallbackIsDeterministic() {
        // Both "fish sauce" and "hot sauce" are keys; the winner must be stable
        // (longest-first, then alphabetical) rather than Dictionary-order-dependent.
        #expect(IngredientNormalizer.normalize("hot sauce and fish sauce") == "Fish Sauce")
    }

    @Test("Food keeps its name beside the oil, sauce or salt it comes in", arguments: [
        (input: "white anchovy fillets in vegetable oil",       expected: "White Anchovy Fillets In Vegetable Oil"),
        (input: "feta in extra virgin olive oil",               expected: "Feta In Extra Virgin Olive Oil"),
        (input: "artichokes in extra-virgin olive oil",         expected: "Artichokes In Extra-Virgin Olive Oil"),
        (input: "mackerel in hot sauce",                        expected: "Mackerel In Hot Sauce"),
        (input: "tofu in light and dark soy sauce",             expected: "Tofu In Light And Dark Soy Sauce"),
        (input: "prawns in full fat coconut milk",              expected: "Prawns In Full Fat Coconut Milk"),
        (input: "peanuts roasted in sea salt",                  expected: "Peanuts Roasted In Sea Salt"),
        (input: "salmon fillet in coconut oil",                 expected: "Salmon"),
        (input: "white anchovies in olive oil and sea salt",    expected: "White Anchovies In Olive Oil And Sea Salt"),
        (input: "minced garlic in vegetable oil",               expected: "Garlic"),
        (input: "bone in chicken thigh fillets in vegetable oil", expected: "Chicken Thigh"),
    ])
    func foodInOilKeepsItsName(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    @Test("An \"in\" that packs nothing leaves the match alone", arguments: [
        (input: "in vegetable oil",                     expected: "Vegetable Oil"),
        (input: "vegetable oil in a spray",             expected: "Vegetable Oil"),
        (input: "best in show hot sauce",               expected: "Hot Sauce"),
        (input: "bone in chicken thigh fillets",        expected: "Chicken Thigh"),
        (input: "canned in water garbanzo beans",       expected: "Chickpeas"),
    ])
    func otherInKeepsTheMatch(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    /// Dark soy colours and light soy salts, so a recipe that wants both needs both. Plain soy sauce is the light one.
    @Test("Dark soy sauce keeps its name; light and low-sodium are soy sauce", arguments: [
        (input: "dark soy sauce",           expected: "Dark Soy Sauce"),
        (input: "2 tbsp dark soy sauce",    expected: "Dark Soy Sauce"),
        (input: "premium dark soy sauce",   expected: "Dark Soy Sauce"),
        (input: "dark soy sauce for colour", expected: "Dark Soy Sauce"),
        (input: "light and dark soy sauce", expected: "Light And Dark Soy Sauce"),
        (input: "dark and light soy sauce", expected: "Light And Dark Soy Sauce"),
        (input: "light or dark soy sauce",  expected: "Soy Sauce"),
        (input: "dark or light soy sauce",  expected: "Soy Sauce"),
        (input: "light soy sauce",          expected: "Soy Sauce"),
        (input: "low sodium soy sauce",     expected: "Soy Sauce"),
    ])
    func darkSoyKeepsItsName(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    @Test("A line naming light and dark soy sauce in other words keeps both, and either will do for 'or'", arguments: [
        (input: "light & dark soy sauce",              expected: "Light And Dark Soy Sauce"),
        (input: "light/dark soy sauce",                expected: "Light And Dark Soy Sauce"),
        (input: "dark & light soy sauce",              expected: "Light And Dark Soy Sauce"),
        (input: "light soy sauce and dark soy sauce",  expected: "Light And Dark Soy Sauce"),
        (input: "dark soy sauce and soy sauce",        expected: "Light And Dark Soy Sauce"),
        (input: "dark soy sauce and light soy sauce",  expected: "Light And Dark Soy Sauce"),
        (input: "soy sauce or dark soy sauce",         expected: "Soy Sauce"),
        (input: "light soy sauce or dark soy sauce",   expected: "Soy Sauce"),
        (input: "dark soy sauce or soy sauce",         expected: "Soy Sauce"),
        (input: "dark soy sauce or light soy sauce",   expected: "Soy Sauce"),
    ])
    func bothSoySaucesInOneLine(_ testCase: (input: String, expected: String)) {
        #expect(IngredientNormalizer.normalize(testCase.input) == testCase.expected)
    }

    // MARK: - Same food across UK/US names and plurals

    @Test("One key for the same food, whatever the UK/US name", arguments: [
        ("courgettes", "Zucchini"), ("Courgette", "zucchini"), ("aubergines", "Eggplant"),
        ("spring onions", "Green Onion"), ("mangetout", "Snow Peas"), ("double cream", "Heavy Cream"),
        ("garbanzo beans", "Chickpeas"), ("  ROCKET ", "Arugula"), ("aubergine", "Eggplants"),
        ("spring onions", "Green Onions"), ("Chickpea", "Chickpeas"), ("garbanzo", "chickpea"),
        ("snow pea", "Snow Peas"), ("2 bay leaves", "Bay Leaf"), ("pandan leaf", "Pandan Leaves"),
        ("egg", "Eggs"), ("2 large eggs", "Large Egg"), ("chicken breasts", "Chicken Breast"), ("carrots", "Medium Carrot"),
        ("ground ginger", "Ginger Powder"), ("powdered ginger", "Ground Ginger"),
    ])
    func sameFoodKeyFoldsNames(recipe: String, kitchen: String) {
        #expect(IngredientNormalizer.sameFoodKey(recipe) == IngredientNormalizer.sameFoodKey(kitchen))
    }

    @Test("Different foods keep different keys", arguments: [
        ("courgette", "cucumber"), ("lamb mince", "Ground Beef"), ("rocket", "lettuce"), ("peas", "pea shoots"),
        ("Peppers", "Pepper"), ("mince", "beef mince"), ("Cloves", "Clove"),
        ("Sea salt and vinegar crisps", "Salt"), ("Hot sauce and fish sauce", "Fish Sauce"),
        ("Smoked salmon fillet", "Salmon"), ("Dark soy sauce", "Light soy sauce"), ("Dark soy sauce", "Soy sauce"),
        ("Basil leaves", "Basil"), ("Garlic cloves", "Garlic"), ("Bay leaves", "Curry leaves"),
        ("Ginger", "Ginger Powder"), ("Ginger", "Ground Ginger"), ("Dried Ginger", "Ginger Powder"), ("Ground cinnamon", "Ground ginger"),
    ])
    func sameFoodKeyKeepsDifferentFoodsApart(lhs: String, rhs: String) {
        #expect(IngredientNormalizer.sameFoodKey(lhs) != IngredientNormalizer.sameFoodKey(rhs))
    }

    /// The plan already holds `normalize`d names, so a whole name in the map still folds; only a food containing one doesn't.
    @Test("Same-food key still folds a whole mapped name", arguments: [
        ("Sea salt", "Salt"), ("salmon fillet", "Salmon"), ("Minced garlic", "Garlic"), ("2 cups sea salt", "Salt"),
        ("Salmon fillets", "Salmon"), ("4 salmon fillets", "salmon fillet"),
    ])
    func sameFoodKeyFoldsWholeMappedNames(lhs: String, rhs: String) {
        #expect(IngredientNormalizer.sameFoodKey(lhs) == IngredientNormalizer.sameFoodKey(rhs))
    }

    /// The add guard and the shopping list's merge: one food under its UK/US name, singular or catalogue plural.
    @Test("Strict key folds UK/US names", arguments: [
        ("courgette", "Zucchini"), ("Courgettes", "zucchini"), ("aubergine", "Eggplants"), ("  ROCKET ", "Arugula"),
        ("spring onions", "Green Onion"), (" Eggs", "eggs"), ("Fish  pie", "fish pie"),
        // A plural catalogue name ("Chickpeas", "Snow Peas") takes its singular too.
        ("Chickpea", "Chickpeas"), ("garbanzo", "chickpea"), ("snow pea", "Snow Peas"), ("mangetout", "Snow pea"),
        // One leaf or several is one food.
        ("Bay Leaf", "Bay Leaves"), ("curry leaf", "Curry leaves"), ("Makrut lime leaves", "makrut lime leaf"),
        // Any size does.
        ("Small bay leaves", "Bay Leaf"), ("medium bay leaf", "Bay leaves"), ("Large Bay Leaf", "bay leaf"),
        ("small dried bay leaves", "Dried bay leaf"),
        ("Onions", "onion"), ("Large white onion", "White onions"), ("medium brown onions", "Brown onion"), ("medium onions", "Large onion"), ("Small to medium yellow onion", "Yellow onions"),
        ("Medium red onions", "Red Onion"), ("Large tomatoes", "Tomatoes"), ("Medium tomato", "Tomato"),
        ("Carrots", "carrot"), ("Large carrots", "Carrot"),
        // Sold by the piece: one or several is one food, whatever comes before the name.
        ("Egg", "Eggs"), ("Large egg", "Large eggs"), ("Egg yolks", "egg yolk"), ("egg white", "Egg whites"),
        ("Lemon", "Lemons"), ("limes", "Lime"), ("Orange", "Oranges"), ("Apple", "apples"), ("Ripe bananas", "Ripe banana"),
        ("Avocados", "Avocado"), ("kiwi", "Kiwis"), ("Potato", "Potatoes"), ("Sweet potatoes", "Sweet potato"),
        ("Leeks", "Leek"), ("Shallot", "Shallots"), ("Scallions", "Scallion"), ("Cucumbers", "Cucumber"),
        ("Green chillies", "Green chilli"), ("Baby carrots", "Baby carrot"),
        ("Red bell peppers", "Red bell pepper"), ("Serrano peppers", "Serrano pepper"),
        ("Celery stalks", "Celery stalk"), ("Celery stick", "Celery sticks"), ("Green cardamom pods", "Green cardamom pod"),
        ("Cinnamon sticks", "Cinnamon stick"), ("Chicken breasts", "Chicken breast"), ("Chicken thigh", "Chicken thighs"),
        ("Ground Ginger", "Ginger Powder"), ("Powdered ginger", "Ground Ginger"),
    ])
    func strictFoodKeyFoldsNames(lhs: String, rhs: String) {
        #expect(IngredientNormalizer.strictFoodKey(lhs) == IngredientNormalizer.strictFoodKey(rhs))
    }

    /// No `normalize`: its word fallback folds these, and a ✓ on a different food would block adding it.
    @Test("Strict key keeps different foods apart", arguments: [
        ("Dark soy sauce", "Light soy sauce"), ("Sea salt and vinegar crisps", "Salt"),
        ("Smoked salmon fillet", "Salmon"), ("00 flour", "Flour"), ("Baby carrots", "Carrots"), ("Pineapple", "Apple"),
        ("Eggs", "Egg noodles"), ("Eggs", "Egg yolks"), ("Lime leaves", "Lime"), ("Potatoes", "Sweet potatoes"),
        ("Green chillies", "Red chillies"), ("Chillies", "Chilli"), ("Green chilies", "Green chili"),
        ("Jalapeños", "Jalapeño"), ("Red chillies", "Red chilli"), ("Small carrots", "Carrots"), ("Eggs", "Large eggs"),
        ("Peppers", "Pepper"), ("Mince", "Beef mince"), ("courgette", "cucumber"),
        ("Caster sugar", "White sugar"), ("Streaky bacon", "Bacon"), ("Ground sirloin", "Ground chuck"),
        // "Basil" may be the dried jar, and "leaves" alone names no food.
        ("Basil Leaves", "Basil"), ("Bay Leaves", "Curry Leaf"), ("Leaves", "Leaf"),
        ("Dried mint leaves", "Mint leaves"), ("Fresh bay leaves", "Bay Leaf"), ("Dried bay leaves", "Bay Leaf"), ("Rice and bay leaves", "Bay Leaf"),
        ("Ground bay leaf", "Bay Leaf"),
        ("Red onion", "Onion"), ("Small spring onion", "Small onion"), ("Small red onions", "Red onions"), ("Large potatoes", "Potatoes"), ("Cherry tomatoes", "Tomatoes"), ("Tomatoes", "Tomato"), ("Onion powder", "Onion"),
        ("Large eggs", "Medium eggs"), ("Large", "Small"),
        ("Ginger", "Ginger Powder"), ("Ginger", "Ground Ginger"), ("Dried Ginger", "Ginger Powder"),
    ])
    func strictFoodKeyKeepsDifferentFoodsApart(lhs: String, rhs: String) {
        #expect(IngredientNormalizer.strictFoodKey(lhs) != IngredientNormalizer.strictFoodKey(rhs))
    }

    @Test("Showing a name never changes: normalize keeps the cook's word")
    func normalizeKeepsTheUKName() {
        #expect(IngredientNormalizer.normalize("courgette") == "Courgette")
    }

    @Test("Frozen food folds as the fresh food does, and stays apart from it")
    func frozenFoodFoldsApartFromFresh() {
        for key in [IngredientNormalizer.sameFoodKey, IngredientNormalizer.strictFoodKey] {
            #expect(key("Frozen Sweetcorn") == key("Frozen Corn"))
            #expect(key("Frozen Chicken Breast") == key("frozen chicken breasts"))
            #expect(key("Frozen Peas") != key("Peas"))
            #expect(key("Frozen Sweetcorn") != key("Corn"))
        }
    }

    @Test("Pickled food folds as the fresh food does, and stays apart from it")
    func pickledFoodFoldsApartFromFresh() {
        for key in [IngredientNormalizer.strictFoodKey, IngredientNormalizer.sameFoodKey] {
            #expect(key("Pickled Onion") == key("Pickled Onions"))
            #expect(key("Pickled Medium Onions") == key("pickled onions"))
            #expect(key("Pickled Onions") != key("Onions"))
            #expect(key("Pickled Garlic") != key("Garlic"))
        }
    }
}
