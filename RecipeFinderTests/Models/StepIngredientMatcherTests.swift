import Testing
@testable import RecipeFinder

@Suite("StepIngredientMatcher")
struct StepIngredientMatcherTests {

    private func ingredients(_ names: [String]) -> [Ingredient] {
        names.map { Ingredient(baseQuantity: 1, unit: "", name: $0) }
    }

    private func uses(_ step: String, _ names: [String]) -> [StepIngredientMatcher.Use] {
        StepIngredientMatcher.uses(in: step, from: ingredients(names))
    }

    private func used(_ step: String, _ names: [String]) -> [Int] {
        uses(step, names).map(\.index)
    }

    // MARK: - Names

    @Test("A step lists the ingredients it names, in recipe order")
    func namesInRecipeOrder() {
        let names = ["plain flour", "butter", "caster sugar", "eggs"]
        #expect(used("Beat the butter and sugar, then fold in the flour.", names) == [0, 1, 2])
    }

    @Test("A step that names no ingredient lists none")
    func noIngredients() {
        #expect(used("Preheat the oven to 180°C.", ["plain flour", "butter"]).isEmpty)
    }

    @Test("Amounts, prep notes and brackets in the ingredient line don't stop a match")
    func matchesOnMainName() {
        let names = ["2 cloves garlic, minced", "1 red onion (finely chopped)", "fresh basil"]
        #expect(used("Fry the onion and garlic, then tear over the basil.", names) == [0, 1, 2])
    }

    @Test("Singular and plural forms match each other", arguments: [
        ("Crack the egg into the bowl.", "eggs"),
        ("Add the eggs one at a time.", "egg"),
        ("Halve the tomato.", "tomatoes"),
        ("Roast the tomatoes.", "tomato"),
        ("Scatter the berries on top.", "berry"),
        ("Top with a berry.", "berries"),
        ("Add the chilli.", "green chillies"),
        ("Add the chillies.", "chilli"),
        ("Slice the peach.", "peaches"),
        ("Add the radishes.", "radish"),
    ])
    func plurals(step: String, name: String) {
        #expect(used(step, [name]) == [0])
    }

    @Test("A word inside a longer word isn't a match")
    func wordBoundaries() {
        // "oil" in "boil", "rice" in "price", "egg" in "eggplant".
        #expect(used("Bring to the boil, check the price.", ["olive oil", "rice"]).isEmpty)
        #expect(used("Slice the eggplant.", ["eggs"]).isEmpty)
    }

    @Test("A step may use the head word of a longer name ('the onion' for 'red onion')")
    func headWord() {
        #expect(used("Soften the onion.", ["red onion"]) == [0])
        #expect(used("Heat the oil in a pan.", ["olive oil"]) == [0])
    }

    @Test("A step may use the last two words of a longer name ('soy sauce' for 'light soy sauce')")
    func lastTwoWords() {
        #expect(used("Add the soy sauce.", ["light soy sauce"]) == [0])
    }

    @Test("A cut is named by its meat ('the chicken' for 'chicken breast', 'the cinnamon' for a stick)")
    func cutWords() {
        #expect(used("Add the chicken and cinnamon.", ["chicken breast, cut into strips", "cinnamon stick"]) == [0, 1])
    }

    // MARK: - Longer names win

    @Test("A longer name claims its words from a shorter one", arguments: [
        ("Drizzle with sesame oil.", ["olive oil", "sesame oil"], [1]),
        ("Add the spring onions.", ["onion", "spring onions"], [1]),
        ("Stir in the garlic powder.", ["garlic", "garlic powder"], [1]),
        ("Mix the soy sauce and red pepper flakes.", ["red bell pepper", "light soy sauce"], [1]),
        ("Fry the spring onions, then scatter over more spring onions.", ["onion", "spring onions"], [1]),
        ("Drizzle with sesame oil and toss; finish with sesame oil.", ["olive oil", "sesame oil"], [1]),
    ])
    func longerNameWins(step: String, names: [String], expected: [Int]) {
        #expect(used(step, names) == expected)
    }

    @Test("A word that starts another ingredient isn't that word's ingredient", arguments: [
        ("Stir in the tomato paste.", ["ripe tomatoes"]),
        ("Add the chilli flakes.", ["red chilli"]),
        ("Pour in the coconut milk.", ["shredded coconut"]),
        ("Add the chicken stock.", ["chicken thighs"]),
    ])
    func compoundIsAnotherIngredient(step: String, names: [String]) {
        #expect(used(step, names).isEmpty)
    }

    @Test("'Garlic cloves' is garlic, not the spice cloves")
    func garlicCloves() {
        #expect(used("Add 2 chopped garlic cloves.", ["garlic", "cloves"]) == [0])
        #expect(used("Toast the cloves.", ["garlic", "cloves"]) == [1])
    }

    @Test("Generic head words alone don't match ('sauce', 'powder')")
    func genericHeadWordsSkipped() {
        #expect(used("Stir in the sauce.", ["soy sauce", "fish sauce"]).isEmpty)
        #expect(used("Add the powder.", ["chilli powder"]).isEmpty)
        #expect(used("Add the soy sauce.", ["soy sauce", "fish sauce"]) == [0])
    }

    @Test("Either side of an 'or' names the ingredient; a bare adjective borrows the head ('white or rice vinegar')")
    func alternatives() {
        #expect(used("Add the water.", ["vegetable stock or water"]) == [0])
        #expect(used("Add the white vinegar.", ["white or rice vinegar"]) == [0])
        #expect(used("Whisk the egg whites.", ["white or rice vinegar"]).isEmpty)
    }

    @Test("'Without oil' doesn't list the oil")
    func negation() {
        #expect(used("Put the chicken in a pot without oil.", ["chicken", "oil"]) == [0])
    }

    // MARK: - Rows sharing a name ("double cream, for the ganache" + "double cream")

    @Test("Of two rows with one name, a step uses the one whose purpose it names, else the one with no purpose")
    func sameNameRowsByPurpose() {
        let names = ["unsalted butter", "double cream, for the ganache", "double cream"]
        #expect(used("To make the ganache, melt the butter, then stir in 100g double cream.", names) == [0, 1])
        #expect(uses("Whip the 150ml double cream until it just holds soft peaks.", names)
            == [.init(index: 2, stepGivesAmount: true)])
        #expect(used("Spread the whipped cream over the sponge.", names) == [2])
    }

    @Test("A plain row wins with no other evidence wherever it sits in the list")
    func plainRowFirst() {
        #expect(used("Whip the cream.", ["double cream", "double cream, for the ganache"]) == [0])
    }

    @Test("A purpose named in brackets ('not the meringue sugar') isn't evidence for that row")
    func bracketedPurpose() {
        #expect(used("Beat the yolks with the fine sugar (not the meringue sugar).", ["fine sugar", "fine sugar, for the meringue"]) == [0])
    }

    @Test("A purpose matches its word's other forms ('Marinate' for 'for the marinade')", arguments: [
        ("Marinate the chicken with the salt.", [1]),
        ("Toss the marinated chicken in the salt.", [1]),
        ("Whisk the salt into the batter.", [0]),
    ])
    func purposeWordForms(step: String, expected: [Int]) {
        #expect(used(step, ["salt, for the batter", "salt, for the marinade"]) == expected)
    }

    @Test("Without evidence for one row, every same-name row stays", arguments: [
        // No purpose named, and neither row is plain.
        ("Season the chicken with the salt.", ["salt, for the marinade", "salt, for the batter"]),
        // Both purposes named, and the sugar named bare.
        ("The cake and the drizzle both take the sugar.", ["caster sugar, for the cake", "caster sugar, for the drizzle"]),
        // Prep notes only, and not named.
        ("Add the garlic.", ["garlic, minced", "garlic, roughly chopped"]),
    ])
    func noEvidenceKeepsAll(step: String, names: [String]) {
        #expect(used(step, names) == [0, 1])
    }

    @Test("A purpose word beside the name picks that row, even when the step names other purposes", arguments: [
        // Before the name ("the drizzle sugar"), after it ("the sugar for the cake").
        ("As the cake cools in the tin, stir the lemon juice and the drizzle sugar together.", [1]),
        ("Cream the butter with the cake sugar until light, ready for the drizzle later.", [0]),
        ("Stir the caster sugar for the drizzle into the juice while the cake bakes.", [1]),
        // Each mention names its own row: both stay.
        ("Add the cake sugar now and the drizzle sugar later.", [0, 1]),
        // One mention with nothing beside it: the whole step is the evidence, which names both.
        ("Stir the drizzle sugar into the juice, then sprinkle the cake with sugar.", [0, 1]),
    ])
    func purposeBesideTheName(step: String, expected: [Int]) {
        #expect(used(step, ["caster sugar, for the cake", "caster sugar, for the drizzle"]) == expected)
    }

    @Test("Two purposes beside one mention keep both rows ('the salt for the marinade and batter')", arguments: [
        "Toss the chicken with the salt for the marinade and batter.",
        "Toss the chicken with the marinade and batter salt.",
    ])
    func twoPurposesBesideOneMention(step: String) {
        #expect(used(step, ["salt, for the marinade", "salt, for the batter"]) == [0, 1])
    }

    @Test("A sentence's opening verb isn't a purpose ('Drizzle olive oil…' with oil to drizzle and oil for frying)")
    func openingVerbIsNotAPurpose() {
        let names = ["olive oil, for frying", "olive oil, to drizzle"]
        #expect(used("Drizzle olive oil into a hot pan and fry the onion.", names) == [0, 1])
    }

    @Test("A mention in brackets isn't read beside its purpose ('(not the cake sugar)')")
    func bracketedMentionIsNotAMention() {
        let names = ["caster sugar, for the cake", "caster sugar, for the meringue"]
        #expect(used("Whisk in the meringue sugar (not the cake sugar).", names) == [1])
    }

    @Test("A hyphenated purpose beside the name picks its row ('the red-sauce salt')")
    func hyphenatedPurposeBesideTheName() {
        let names = ["salt, for the white sauce", "salt, for the red sauce", "ketchup"]
        #expect(used("Make the white sauce later; now stir the red-sauce salt into the ketchup.", names) == [1, 2])
    }

    @Test("A name inside a purpose phrase ('for the egg wash') isn't a mention of that ingredient")
    func nameInsidePurposeIsNotAMention() {
        // The step names both purposes, so only the words beside "the egg" can pick the egg-wash row.
        let names = ["egg, for the dough", "egg, for the egg wash"]
        #expect(used("Beat the egg for the egg wash while the dough rests.", names) == [1])
    }

    @Test("A name inside another row's longer name ('dark soy sauce') isn't a mention of the shorter rows")
    func mentionInsideLongerName() {
        let names = ["soy sauce, for the marinade", "soy sauce, for the sauce", "dark soy sauce"]
        #expect(used("Marinate the beef, then stir the sauce soy sauce with the dark soy sauce.", names) == [1, 2])
    }

    @Test("A purpose word inside another ingredient's name ('oyster sauce') doesn't pick the 'for the sauce' row")
    func purposeInsideAnotherName() {
        let names = ["soy sauce, for the marinade", "soy sauce, for the sauce", "oyster sauce"]
        #expect(used("Marinate the beef with the soy sauce and oyster sauce.", names) == [0, 2])
        #expect(used("Mix the sauce: soy sauce, oyster sauce and sugar.", names) == [1, 2])
    }

    @Test("A garnish row ('to serve') is chosen when the step serves, and otherwise stays beside the plain row")
    func servingRow() {
        let names = ["chilli flakes", "chilli flakes, to serve"]
        #expect(used("Scatter over the chilli flakes and serve.", names) == [1])
        #expect(used("Fry the chilli flakes in the oil.", names) == [0, 1])
    }

    @Test("A garnish row sharing a word with a cooking row gives way ('the cream' is the whipping cream)", arguments: [
        ("Stir the gelatin into a quarter of the cream.", [0]),
        ("Pour the remaining cream into the cold bowl.", [0]),
        ("Finish with whipped cream and serve.", [1]),
    ])
    func garnishGivesWayOnSharedWord(step: String, expected: [Int]) {
        #expect(used(step, ["heavy whipping cream", "whipped cream, to serve"]) == expected)
    }

    @Test("Two cooking rows sharing a word both stay ('the cream' with single and double cream)")
    func sharedWordWithoutGarnishKeepsBoth() {
        #expect(used("Whisk in the cream.", ["single cream", "double cream"]) == [0, 1])
        #expect(used("Top with the cream.", ["whipped cream, to serve", "clotted cream, to serve"]) == [0, 1])
        // A garnish the step names in full stays beside a cooking row of that name.
        #expect(used("Stir through the butter and cream.", ["ghee or butter", "butter, roughly chopped, to finish"]) == [0, 1])
        #expect(used("Squeeze over the lemon.", ["lemons", "lemon, juiced, to serve"]) == [0, 1])
        // Same-name rows named by a shortened form are left to the same-name rule, which keeps both here.
        #expect(used("Finish with a drizzle of condensed milk.", ["sweetened condensed milk", "sweetened condensed milk, to serve"]) == [0, 1])
        // Seasoning "to taste" and frying oil are cooked in, so they aren't garnishes.
        #expect(used("Season with the pepper.", ["red bell pepper", "black pepper, to taste"]) == [0, 1])
        #expect(used("Heat the oil in a wok.", ["vegetable oil, to fry", "toasted sesame oil"]) == [0, 1])
    }

    @Test("Chocolate chips are 'the chocolate', unless another row is named that or it's something else")
    func formWordChips() {
        #expect(used("Melt the chocolate.", ["semi-sweet chocolate chips"]) == [0])
        #expect(used("Melt the chocolate.", ["chocolate chips", "dark chocolate"]) == [1])
        #expect(used("Add the chocolate.", ["chocolate chips", "shaved chocolate, to serve"]) == [0])
        #expect(used("Preheat the oven.", ["oven chips"]).isEmpty)
        #expect(used("Finish with chocolate shavings.", ["chocolate chips"]).isEmpty)
        #expect(used("Beat it into the chocolate mix.", ["chocolate chips"]).isEmpty)
        #expect(used("Spread the chocolate frosting over the cake.", ["chocolate chips", "icing sugar"]) == [])
        #expect(used("Season well and serve.", ["fish and chips", "salt"]).isEmpty)
        // Another row named with the food may be the one meant, so the chips stand aside ("chocolate bar" is melted).
        #expect(used("Melt the chocolate.", ["chocolate chips", "chocolate bar, chopped"]).isEmpty)
        #expect(used("Melt the chocolate.", ["milk chocolate chips", "dark chocolate chips"]) == [0, 1])
        #expect(used("Melt the white chocolate.", ["white chocolate chips", "dark chocolate chips"]) == [0])
        #expect(used("Warm the milk.", ["milk or dark chocolate chips", "flour"]).isEmpty)
    }

    @Test("A garnish stays on a step that names its purpose ('Dust with sugar')", arguments: [
        ("Dust with sugar and serve.", ["icing sugar, to dust", "caster sugar"]),
        ("Scatter over the almonds and serve.", ["flaked almonds, to serve", "ground almonds"]),
        ("Garnish with the onions.", ["spring onions, sliced, to garnish", "brown onion"]),
    ])
    func garnishStaysWhenStepNamesPurpose(step: String, names: [String]) {
        #expect(used(step, names) == [0, 1])
    }

    @Test("A purpose word inside a shorter form of another name ('soy sauce' for 'light soy sauce') isn't evidence")
    func purposeInsidePartialName() {
        let names = ["light soy sauce", "oyster sauce, for the marinade", "oyster sauce, for the sauce"]
        #expect(used("Marinate the beef with the soy sauce and oyster sauce.", names) == [0, 1])
    }

    @Test("Prep notes aren't evidence: 'garlic' and 'garlic, minced' both stay on 'the minced garlic'")
    func prepNotesAreNotEvidence() {
        #expect(used("Add the minced garlic.", ["garlic", "garlic, minced"]) == [0, 1])
        #expect(used("Melt the chocolate.", ["chocolate, for the ganache", "chocolate, melted, for the buttercream"]) == [0, 1])
    }

    @Test("Hyphenated and bracketed purposes are read word by word ('for pan-frying (about 2 tbsp)')")
    func hyphenatedPurpose() {
        let names = ["oil, for deep-frying", "oil, for pan-frying (about 2 tbsp)"]
        #expect(used("Heat the oil in a pan.", names) == [1])
        #expect(used("Heat the oil until deep enough to cover.", names) == [0])
    }

    // MARK: - Packed foods ("tuna in spring water")

    @Test("A packed food is named by what's packed, not what it's packed in", arguments: [
        ("Scatter over the carrots, tuna and sweetcorn.", ["carrots, sliced", "tuna in spring water, drained", "sweetcorn"], [0, 1, 2]),
        ("Put the tuna in a bowl.", ["tuna chunks in brine (135g cans), drained"], [0]),
        ("Pour in the spring water.", ["tuna in spring water, drained"], []),
        ("Cut the potatoes into chunks.", ["tuna chunks in brine, drained"], []),
    ])
    func packedFood(step: String, names: [String], expected: [Int]) {
        #expect(used(step, names) == expected)
    }

    // MARK: - Amounts

    @Test("A step that sets its own amount says so", arguments: [
        "Heat 1 tbsp oil in a wok.",
        "Add the remaining oil.",
        "Add half the oil.",
        "Add ½ the oil.",
        "Add ⅕ the oil.",
        "Add ⅙ the oil.",
        "Add a quarter of the oil.",
        "Add a third of the oil.",
        "Add a second third of the oil.",
        "Pour the last of the oil into the gap.",
        "Tip away most of the oil.",
        "Pour over three-quarters of the oil.",
        "Add two-thirds of the oil.",
        "Fry in the last quarter of the oil.",
    ])
    func stepGivesAmount(step: String) {
        #expect(uses(step, ["oil"]) == [.init(index: 0, stepGivesAmount: true)])
    }

    @Test("'Quarter', 'third', 'last' and 'most' set an amount only as 'a third of', not as a verb or an order",
          arguments: [
        "Quarter the oil.",
        "In a third bowl beat the oil.",
        "Brush on the last oil.",
        "Brush most oil away.",
        "Add the oil last.",
    ])
    func orderWordsAreNotAmounts(step: String) {
        #expect(uses(step, ["oil"]) == [.init(index: 0, stepGivesAmount: false)])
    }

    @Test("A step with no amount of its own uses the recipe's amount")
    func recipeAmount() {
        #expect(uses("Heat the oil.", ["oil"]) == [.init(index: 0, stepGivesAmount: false)])
        // A number in an earlier clause isn't this ingredient's amount.
        #expect(uses("Bake for 20 minutes, then add the oil.", ["oil"]) == [.init(index: 0, stepGivesAmount: false)])
    }

    @Test("Another ingredient's amount isn't this one's ('2 eggs and the butter')")
    func neighbourAmount() {
        #expect(uses("Add 2 eggs and the butter.", ["eggs", "butter"])
            == [.init(index: 0, stepGivesAmount: true), .init(index: 1, stepGivesAmount: false)])
        #expect(uses("Add half the butter and sugar.", ["butter", "sugar"])
            == [.init(index: 0, stepGivesAmount: true), .init(index: 1, stepGivesAmount: false)])
    }

    // MARK: - Edges

    @Test("Matching ignores case")
    func caseInsensitive() {
        #expect(used("ADD THE BUTTER.", ["Butter"]) == [0])
    }

    @Test("Blank ingredient names and blank steps are skipped")
    func blanks() {
        #expect(used("Add the butter.", ["", "  ", "butter"]) == [2])
        #expect(used("   ", ["butter"]).isEmpty)
    }

    @Test("Each ingredient is listed once however often the step names it")
    func listedOnce() {
        #expect(used("Add half the butter, then the rest of the butter.", ["butter"]) == [0])
    }

    // MARK: - Units

    @Test("A unit measuring another food isn't an ingredient named after that unit", arguments: [
        "Spread over about 1 cup frosting.",
        "Pour in 2 cups of the milk.",
        "Stir in a cup flour.",
        "Spread over about ⅕ cup frosting.",
    ])
    func unitBeforeAnotherFood(step: String) {
        #expect(!used(step, ["peanut butter cups, chopped", "milk", "flour"]).contains(0))
    }

    @Test("A unit word that is the ingredient itself still matches", arguments: [
        "Add 2 sticks to the pan.",
        "Drop in the sticks and simmer.",
        "Add 2 sticks.",
        "Add 2 sticks then simmer.",
        "Tuck 2 sticks under the chicken.",
    ])
    func unitWordAsIngredient(step: String) {
        #expect(used(step, ["cinnamon sticks"]) == [0])
    }

    @Test("A unit before its own row's food still names that row", arguments: [
        ("Lay 4 slices bacon in the pan.", "bacon slices"),
        ("Toast 2 slices of bread.", "bread slices"),
    ])
    func unitBeforeOwnFood(step: String, name: String) {
        #expect(used(step, [name]) == [0])
    }

    // MARK: - Real bundled recipe steps (Chicken Chow Mein, Tofu Stir Fry)

    @Test("A bundled stir-fry step lists what it uses and nothing it doesn't")
    func bundledChowMeinStep() {
        let names = ["dried medium egg noodles", "chicken breast, cut into 1 cm strips", "oil", "onion, sliced",
                     "jalapeño chilli, finely chopped", "fresh ginger, peeled and grated", "garlic, finely chopped",
                     "chilli powder", "chilli and garlic sauce", "spring onions, finely chopped"]
        let step = "Add the chicken, chilli, ginger and garlic and cook for about 25 minutes, until the chicken is "
            + "cooked through and only a little moisture is left."
        #expect(used(step, names) == [1, 4, 5, 6])
        #expect(used("Add the chilli and garlic sauce and sriracha and stir-fry for another 2-3 minutes.", names) == [8])
    }

    @Test("A bundled sauce step doesn't read 'pepper flakes' as the bell pepper")
    func bundledTofuSauceStep() {
        let names = ["vegetable stock or water", "soy sauce", "brown sugar", "cornstarch", "red pepper flakes, optional",
                     "oil, divided", "firm tofu, drained and cubed", "red bell pepper, julienned"]
        let step = "Mix all the sauce ingredients (stock, soy sauce, sugar, cornstarch and pepper flakes) until combined."
        #expect(used(step, names) == [1, 2, 3, 4])
    }

    @Test("The matcher runs over every bundled recipe step and names ingredients on most of them")
    func everyBundledStep() {
        let recipes = BundledRecipeCatalog.load()
        #expect(recipes.count > 300)
        var matched = 0, steps = 0
        for recipe in recipes {
            let plan = CookingPlan(prePrep: recipe.prePrepInstructions, steps: recipe.instructions)
            for (item, uses) in zip(plan.items, plan.ingredientUses(from: recipe.ingredients)) {
                guard !item.isIngredientList else { continue }
                steps += 1
                if !uses.isEmpty { matched += 1 }
            }
        }
        // The matcher names ingredients on most real steps; a regression that silences it would drop this sharply.
        #expect(matched * 2 > steps, "\(matched) of \(steps) steps list an ingredient")
    }

    @Test("Bundled Yule Log: the ganache step uses the ganache's cream, whipping and filling use the other")
    func bundledYuleLogCream() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Yule Log" })
        let ganacheCream = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "double cream, for the ganache" })
        let fillingCream = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "double cream" })
        func creams(_ phrase: String) throws -> [Int] {
            let step = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains(phrase) })
            return used(step, recipe.ingredients.map(\.name)).filter { [ganacheCream, fillingCream].contains($0) }
        }
        #expect(try creams("make the ganache") == [ganacheCream])
        #expect(try creams("whip the 150ml") == [fillingCream])
        #expect(try creams("spread the whipped cream") == [fillingCream])
    }

    @Test("Bundled Chocolate Mousse: 'a quarter of the cream' is the whipping cream, not the cream to serve")
    func bundledMousseCream() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Chocolate Mousse" })
        let whipping = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "heavy whipping cream" })
        let serving = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "whipped cream, to serve" })
        for phrase in ["a quarter of the cream", "the remaining cream"] {
            let step = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains(phrase) })
            let creams = uses(step, recipe.ingredients.map(\.name)).filter { [whipping, serving].contains($0.index) }
            #expect(creams == [StepIngredientMatcher.Use(index: whipping, stepGivesAmount: true)], "\(phrase): \(creams)")
        }
    }

    @Test("Bundled Chocolate Mousse: melting uses the chocolate chips and folding the whipping cream, not the garnishes")
    func bundledMousseChocolateAndFold() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Chocolate Mousse" })
        let names = recipe.ingredients.map(\.name)
        let chips = try #require(names.firstIndex { $0.lowercased() == "semi-sweet chocolate chips" })
        let whipping = try #require(names.firstIndex { $0.lowercased() == "heavy whipping cream" })
        let garnishes = names.indices.filter { names[$0].lowercased().hasSuffix(", to serve") }
        #expect(garnishes.count == 3)
        for phrase in ["add the chocolate", "the chocolate isn't silky", "into the melted chocolate", "fold half"] {
            let step = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains(phrase) })
            let found = used(step, names)
            #expect(found.contains(chips), "\(phrase): \(found)")
            #expect(found.allSatisfy { !garnishes.contains($0) }, "\(phrase): \(found)")
        }
        let fold = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains("fold half") })
        #expect(used(fold, names) == [whipping, chips])
    }

    @Test("Bundled Peanut Butter Chocolate Layer Cake: '1 cup frosting' doesn't list the peanut butter cups")
    func bundledPeanutButterCupFrosting() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Peanut Butter Chocolate Layer Cake" })
        let names = recipe.ingredients.map(\.name)
        let cups = names.indices.filter { names[$0].lowercased().hasPrefix("reese's peanut butter cups") }
        #expect(cups.count == 3)
        let steps = recipe.instructions.filter { $0.localizedCaseInsensitiveContains("1 cup frosting") }
        #expect(steps.count == 2)
        for step in steps {
            let found = used(step, names)
            #expect(found.allSatisfy { !cups.contains($0) }, "\(step): \(found)")
        }
    }

    // MARK: - CookingPlan

    @Test("The plan maps each item to its ingredients; the ingredient list itself has none")
    func planPerItem() {
        let plan = CookingPlan(prePrep: ["Chop the onion."], steps: ["Preheat the oven.", "Fry the onion in butter."])
        let perItem = plan.ingredientUses(from: ingredients(["butter", "onion"])).map { $0.map(\.index) }
        #expect(perItem == [[], [1], [], [0, 1]])
    }

    // MARK: - Lines shown under a step

    @MainActor
    @Test("Lines show the recipe amount, scaled, or just the name when the step sets its own")
    func lines() {
        let list = [Ingredient(baseQuantity: 100, unit: "g", name: "butter"),
                    Ingredient(baseQuantity: 2, unit: "tbsp", name: "oil")]
        let shown = CookingStepIngredients.lines(
            for: [.init(index: 0, stepGivesAmount: false), .init(index: 1, stepGivesAmount: true),
                  .init(index: 5, stepGivesAmount: false)],
            in: list, scaleFactor: 2, system: .metric)
        #expect(shown == ["200 g \(list[0].displayName)", list[1].displayName])
    }

    @MainActor
    @Test("A saved about line drops its old amount once scaled, whether or not the step sets its own")
    func savedAboutLines() {
        let onions = [Ingredient(baseQuantity: 0, unit: "", name: "about 2 onions")]
        let shown = CookingStepIngredients.lines(
            for: [.init(index: 0, stepGivesAmount: false), .init(index: 0, stepGivesAmount: true)],
            in: onions, scaleFactor: 3, system: .metric)
        #expect(shown == ["6 Onions", "Onions"])
    }
}
