import Testing
import Foundation
@testable import RecipeFinder

/// Groceries' list rules, through the manager: adding a food, clearing what's ticked, and which store an item is bought at.
@MainActor
@Suite struct ShoppingListEditsTests {
    private func makeList(_ items: [ShoppingListModel], stores: [String] = []) throws -> ShoppingListManager {
        let storage = try TestFixtures.storage()
        return ShoppingListManager(
            storage: storage, shoppingListStore: InMemoryShoppingListStore(items, stores: stores),
            badgeManager: BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore())
        )
    }

    @Test func addingAFoodListedInTheSameUnitTopsUpThatLineAndKeepsItsNameAndAisle() throws {
        let list = try makeList([
            ShoppingListModel(name: "Zucchini", quantity: 2, unit: "lb", category: "Vegetables"),
            ShoppingListModel(name: "Rice", category: "Other"),
        ])
        list.addItem(name: " Courgette ", quantity: 3, unit: "lbs", category: "Snacks")
        #expect(list.items.map(\.name) == ["Zucchini", "Rice"])
        #expect(list.items.map(\.quantity) == [5, 1])
        #expect(list.items.first?.category == CategoryClassifier.normalizedCategory("Vegetables", for: "Zucchini"))
    }

    @Test func addingAFoodListedInAnotherUnitStartsItsOwnLineAtTheEnd() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", quantity: 200, unit: "g"), ShoppingListModel(name: "Rice")])
        list.addItem(name: "Flour", quantity: 2, unit: " cups ")
        #expect(list.items.map(\.name) == ["Flour", "Rice", "Flour"])
        #expect(list.items.map(\.quantity) == [200, 1, 2])
        #expect(list.items.last?.unit == "cups")
    }

    @Test("Kilos and grams of one food are one line, as are litres and millilitres, pounds and ounces", arguments: [
        ((2, "kg"), (500, "g"), 2500, "g"), ((500, "g"), (2, "kg"), 2500, "g"), ((2, "Kilos"), (500, "grams"), 2500, "grams"),
        ((1, "l"), (250, "ml"), 1250, "ml"), ((2, "lb"), (8, "oz"), 40, "oz"), ((8, "oz"), (1, "lbs"), 24, "oz"),
        ((2, "kg"), (1, "kg"), 3, "kg"),
    ] as [((Int, String), (Int, String), Int, String)])
    func kilosAndGramsOfOneFoodAddUp(listed: (Int, String), added: (Int, String), quantity: Int, unit: String) throws {
        let list = try makeList([ShoppingListModel(name: "Beef", quantity: listed.0, unit: listed.1, stores: ["Lidl"])])
        #expect(list.addItem(name: "Beef", quantity: added.0, unit: added.1))
        let beef = try #require(list.items.first)
        #expect(list.items.count == 1)
        #expect(beef.quantity == quantity)
        #expect(beef.unit == unit)
        #expect(beef.stores == ["Lidl"])
    }

    /// iCloud merges field by field: the same row could end up with this phone's "g" beside another's "3" (kilos).
    @Test("A line that changes unit is a new row in its place, still the same top-up", arguments: [UUID(), ShoppingListModel.topUpID(2)])
    func aLineThatChangesUnitIsANewRowInItsPlace(id: UUID) throws {
        let kilos = ShoppingListModel(id: id, name: "Flour", quantity: 2, unit: "kg")
        let list = try makeList([kilos, ShoppingListModel(name: "Rice")])
        list.addItem(name: "Flour", quantity: 500, unit: "g")
        #expect(list.items.map(\.name) == ["Flour", "Rice"])
        let flour = try #require(list.items.first)
        #expect(flour.id != kilos.id)
        #expect(flour.topUpNumber == kilos.topUpNumber)
    }

    @Test func aStapleKeepsItsAmountWhenARecipeAddsGrams() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", quantity: 2, unit: "kg", isRecurring: true)])
        list.addItem(name: "Flour", quantity: 500, unit: "g")
        #expect(list.items.map(\.quantity) == [2, 500])
        #expect(list.items.map(\.isRecurring) == [true, false])
    }

    @Test func boughtKilosStayBought() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", isChecked: true, quantity: 2, unit: "kg")])
        list.addItem(name: "Flour", quantity: 500, unit: "g")
        #expect(list.items.map(\.quantity) == [2, 500])
        #expect(list.items.map(\.isChecked) == [true, false])
    }

    /// Two lines in grams would share a sync key, and iCloud would fold them into the larger one.
    @Test func gramsAlreadyBoughtKeepTheKilosApart() throws {
        let list = try makeList([
            ShoppingListModel(name: "Flour", isChecked: true, quantity: 300, unit: "g"),
            ShoppingListModel(name: "Flour", quantity: 2, unit: "kg"),
        ])
        list.topUp(name: "Flour", quantity: 500, unit: "g", at: nil)
        #expect(list.items.map(\.quantity) == [300, 2, 500])
        #expect(Set(list.items.map(\.syncFoldKey)).count == 3)
    }

    @Test func aLineTooBigForGramsStaysInKilos() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", quantity: 100, unit: "kg")])
        list.addItem(name: "Flour", quantity: 500, unit: "g")
        #expect(list.items.map(\.quantity) == [100, 500])
        #expect(list.items.map(\.unit) == ["kg", "g"])
    }

    @Test func kilosHiddenByTheStoreShownKeepTheirAmount() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", quantity: 2, unit: "kg", stores: ["Tesco"])], stores: ["Tesco", "Lidl"])
        list.topUp(name: "Flour", quantity: 500, unit: "g", at: "Lidl")
        #expect(list.items.map(\.quantity) == [2, 500])
    }

    @Test("A tin from a recipe lists in the tins aisle, beside the same food bought fresh in its own")
    func aTinListsInTheTinsAisle() throws {
        let list = try makeList([])
        list.addItem(name: "Tomatoes", quantity: 2, unit: "can")
        list.addItem(name: "Tomatoes", quantity: 3)
        #expect(list.items.map(\.category) == ["Canned & Jarred", "Produce"])
    }

    @Test("A saved tin under an aisle name the app doesn't know reloads in the tins aisle")
    func aSavedTinWithAnUnknownAisleReloadsInTheTinsAisle() throws {
        let list = try makeList([ShoppingListModel(name: "Tomatoes", quantity: 2, unit: "can", category: "Aisle 9")])
        #expect(list.items.map(\.category) == ["Canned & Jarred"])
    }

    @Test func addingATickedFoodStartsAFreshAmountToBuy() throws {
        let list = try makeList([ShoppingListModel(name: "Onion", isChecked: true, quantity: 4, stores: ["Lidl"], isRecurring: true)])
        list.addItem(name: "Onion", quantity: 2)
        let onion = try #require(list.items.first)
        #expect(list.items.count == 1)
        #expect(onion.quantity == 2)
        #expect(!onion.isChecked)
        #expect(!onion.isCompleted)
        #expect(onion.stores == ["Lidl"])
        #expect(onion.isRecurring)
    }

    @Test("Grams and millilitres add up past 999, whatever the spelling, so the cook buys the full amount",
          arguments: ["g", "grams", "g.", "ml", "Millilitres"])
    func weightsAndVolumesAddUpPast999(unit: String) throws {
        let list = try makeList([ShoppingListModel(name: "Chicken", quantity: 600, unit: unit)])
        list.addItem(name: "Chicken", quantity: 600, unit: unit)
        #expect(list.items.map(\.quantity) == [1200])
    }

    @Test("A single amount over 999 g joins the list, from a recipe in g or in kg", arguments: [(1500.0, "g"), (1.5, "kg")])
    func aBigRecipeAmountJoinsTheList(quantity: Double, unit: String) throws {
        let list = try makeList([])
        let potatoes = Ingredient(baseQuantity: quantity, unit: unit, name: "Potatoes")
        let line = try #require(RecipeShoppingList.item(from: potatoes))
        list.addItem(name: line.name, quantity: line.quantity, unit: line.unit)
        #expect(list.items.map(\.quantity) == [1500])
        #expect(list.items.map(\.unit) == ["g"])
    }

    @Test("The amount sheet can change a line past 999 g, and stops at 99,999")
    func changingAWeightPast999() throws {
        let list = try makeList([ShoppingListModel(name: "Chicken", quantity: 999, unit: "g")])
        list.updateQuantity(at: 0, quantity: 1000)
        #expect(list.items.first?.quantity == 1000)
        list.updateQuantity(at: 0, quantity: 99_999)
        list.updateQuantity(at: 0, quantity: 100_000)
        #expect(list.items.first?.quantity == 99_999)
        list.addItem(name: "Chicken", quantity: 5, unit: "g")
        #expect(list.items.first?.quantity == 99_999)
    }

    @Test("Counts and big units still stop at 999", arguments: ["", "tins", "kg", "cups"])
    func countsStillStopAt999(unit: String) throws {
        let list = try makeList([ShoppingListModel(name: "Tomatoes", quantity: 998, unit: unit)])
        list.addItem(name: "Tomatoes", quantity: 5, unit: unit)
        #expect(list.items.map(\.quantity) == [999])
        list.updateQuantity(at: 0, quantity: 1000)
        #expect(list.items.map(\.quantity) == [999])
    }

    @Test("Adding a food by name, as Groceries' field and Quick add do, says whether the list changed",
          arguments: [(998, false, true, 999), (999, false, false, 999), (999, true, true, 1)])
    func addingByNameSaysWhetherTheListChanged(listed: Int, isTicked: Bool, changes: Bool, after: Int) throws {
        let list = try makeList([ShoppingListModel(name: "Onion", isChecked: isTicked, quantity: listed)])
        let shopping: any ShoppingListManaging = list
        #expect(shopping.addItem(name: "onion") == changes)
        #expect(list.items.map(\.quantity) == [after])
        #expect(shopping.addItem(name: "Rice"))
    }

    /// The card's plan is read before the tap, so the list can fill up (iCloud) between the two.
    @Test("Adding the plan says whether anything joined the list",
          arguments: [(["Onion"], false), (["Onion", "Rice"], true), (["Rice", "Onion"], true), ([], false)])
    func addingThePlanSaysWhetherAnythingJoined(needs: [String], changes: Bool) throws {
        let summary = WeekShoppingSummary(
            items: needs.map { .init(name: $0, quantity: 1, unit: "") }, mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [])
        let list = try makeList([ShoppingListModel(name: "Onion", quantity: 999)])
        #expect(plan.add(to: list, at: nil) == changes)
        #expect(Set(list.items.map(\.name)) == Set(needs + ["Onion"]))
    }

    /// Adds these foods, as counts, the way the recipe page's shop sheet does.
    private func addFromRecipe(_ foods: [(name: String, quantity: Double)], to list: ShoppingListManager) -> RecipeShoppingList.AddResult {
        RecipeShoppingList.add(
            foods.map { Ingredient(baseQuantity: $0.quantity, unit: "", name: $0.name) }, scaleFactor: 1, to: list
        )
    }

    @Test("A line already holding the most it can isn't counted as added")
    func aFullLineIsNotCountedAsAdded() throws {
        let list = try makeList([ShoppingListModel(name: "Onion", quantity: 999)])
        let result = addFromRecipe([("Onion", 2), ("Rice", 1)], to: list)
        #expect(result == RecipeShoppingList.AddResult(added: 1, atLimit: 1))
        #expect(list.items.map(\.name) == ["Onion", "Rice"])
        #expect(list.items.map(\.quantity) == [999, 1])
    }

    @Test("A line topped up only part of the way to its limit still counts as added")
    func aLineToppedUpToItsLimitCountsAsAdded() throws {
        let list = try makeList([ShoppingListModel(name: "Onion", quantity: 998)])
        #expect(addFromRecipe([("Onion", 5)], to: list) == RecipeShoppingList.AddResult(added: 1, atLimit: 0))
        #expect(list.items.map(\.quantity) == [999])
    }

    @Test("A ticked line is bought, so adding the same full amount again counts: it's back to buy")
    func aTickedFullLineCountsAsAdded() throws {
        let list = try makeList([ShoppingListModel(name: "Onion", isChecked: true, quantity: 999)])
        #expect(addFromRecipe([("Onion", 999)], to: list) == RecipeShoppingList.AddResult(added: 1, atLimit: 0))
        #expect(list.items.map(\.isChecked) == [false])
    }

    @Test("Grams are added scaled to the servings, up to their own limit")
    func scaledGramsAreAddedUpToTheirOwnLimit() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", quantity: 1000, unit: "g")])
        let flour = [Ingredient(baseQuantity: 300, unit: "g", name: "Flour")]
        #expect(RecipeShoppingList.add(flour, scaleFactor: 2, to: list) == RecipeShoppingList.AddResult(added: 1, atLimit: 0))
        #expect(list.items.map(\.quantity) == [1600])
        #expect(list.items.map(\.unit) == ["g"])
        list.updateQuantity(at: 0, quantity: 99_999)
        #expect(RecipeShoppingList.add(flour, scaleFactor: 2, to: list) == RecipeShoppingList.AddResult(added: 0, atLimit: 1))
    }

    @Test("An ingredient with no name is neither added nor at its limit")
    func anUnnamedIngredientIsSkipped() throws {
        let list = try makeList([])
        #expect(addFromRecipe([("", 1)], to: list) == RecipeShoppingList.AddResult(added: 0, atLimit: 0))
        #expect(list.items.isEmpty)
    }

    /// Adds a collection whose recipes hold these foods, one of each.
    private func addCollection(_ recipes: [[String]], to list: ShoppingListManager) -> [RecipeShoppingList.AddResult] {
        list.addIngredients(from: recipes.map { foods in
            TestFixtures.recipe(ingredients: foods.map { Ingredient(baseQuantity: 1, unit: "", name: $0) })
        })
    }

    @Test("Adding a collection counts, per recipe, only the ingredients that changed the list")
    func aCollectionCountsOnlyWhatChangedTheList() throws {
        let list = try makeList([ShoppingListModel(name: "Onion", quantity: 998)])
        let results = addCollection([["Onion", "Rice"], ["Onion"], []], to: list)
        #expect(results == [.init(added: 2, atLimit: 0), .init(added: 0, atLimit: 1), .init(added: 0, atLimit: 0)])
        #expect(list.items.map(\.name) == ["Onion", "Rice"])
        #expect(list.items.map(\.quantity) == [999, 1])
    }

    @Test("A collection's ingredient with no name is neither added nor at its limit")
    func aCollectionSkipsUnnamedIngredients() throws {
        let list = try makeList([])
        #expect(addCollection([["", " \n", "Rice"]], to: list) == [.init(added: 1, atLimit: 0)])
        #expect(list.items.map(\.name) == ["Rice"])
    }

    @Test("A collection adds amounts as the recipe page does: cupboard measures as one, part kilos in grams",
          arguments: [
              ("Salt", 1, "tsp", 1, ""), ("Olive Oil", 3, "tbsp", 1, ""), ("Potatoes", 0.5, "kg", 500, "g"),
              ("Milk", 1.5, "l", 1500, "ml"), ("Flour", 200, "g", 200, "g"), ("Rice", 1.5, "cups", 2, "cups"),
          ] as [(String, Double, String, Int, String)])
    func aCollectionAddsAmountsAsTheRecipePageDoes(
        name: String, amount: Double, unit: String, quantity: Int, listedUnit: String
    ) throws {
        let ingredient = Ingredient(baseQuantity: amount, unit: unit, name: name)
        let list = try makeList([])
        list.addIngredients(from: [TestFixtures.recipe(ingredients: [ingredient])])
        let pageLine = try #require(RecipeShoppingList.item(from: ingredient))
        #expect(list.items.map(\.name) == [name])
        #expect(list.items.map(\.quantity) == [quantity])
        #expect(list.items.map(\.unit) == [listedUnit])
        #expect(pageLine.quantity == quantity)
        #expect(pageLine.unit == listedUnit)
    }

    /// The recipe page's shorter buy names can drop a food ("Salt, Garlic Powder" → "Salt").
    @Test("A collection lists every food a line names, as written", arguments: ["Salt And Garlic Powder", "Light Soy Sauce"])
    func aCollectionKeepsNamesAsWritten(name: String) throws {
        let list = try makeList([])
        list.addIngredients(from: [TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 1, unit: "tsp", name: name)])])
        #expect(list.items.map(\.name) == [name])
    }

    @Test("A collection lists salt and pepper as the recipe page does, one of each", arguments: [
        "Salt And Ground Black Pepper", "Salt, black pepper", "Salt, to taste and black pepper", "Salt, to taste & black pepper",
        "Salt and pepper, to taste",
    ])
    func aCollectionListsSaltAndPepperApart(name: String) throws {
        let list = try makeList([])
        let recipe = TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 0, unit: "", name: name)])
        #expect(list.addIngredients(from: recipe) == .init(added: 2))
        #expect(Set(list.items.map(\.name)) == ["Salt", "Black Pepper"])
    }

    @Test("A collection lists each seasoning of one line, as the recipe page does", arguments: [
        ("Olive oil, salt and pepper", ["Olive Oil", "Salt", "Black Pepper"]), ("Salt, paprika", ["Salt", "Paprika"]),
        ("Butter, plus extra virgin olive oil", ["Butter", "Olive Oil"]), ("Mint, basil, chopped", ["Mint", "Basil"]),
        ("Juice of 2 lemons", ["Lemons"]),
    ])
    func aCollectionListsSeasoningsApart(name: String, foods: [String]) throws {
        let list = try makeList([])
        let recipe = TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 0, unit: "", name: name)])
        #expect(list.addIngredients(from: recipe) == .init(added: foods.count))
        #expect(Set(list.items.map(\.name)) == Set(foods))
    }

    /// The page lists the vegetable alone; as written, the oil stays in sight.
    @Test("A collection keeps a counted pepper and the seasoning after it as written")
    func aCollectionKeepsACountedPepperAsWritten() throws {
        let list = try makeList([])
        list.addIngredients(from: [TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 2, unit: "", name: "Pepper, Olive Oil")])])
        #expect(list.items.map(\.name) == ["Pepper, Olive Oil"])
    }

    @Test("The recipe page adds salt and pepper as two")
    func thePageAddsSaltAndPepperAsTwo() throws {
        let list = try makeList([])
        #expect(addFromRecipe([("Salt and freshly ground black pepper", 1)], to: list) == .init(added: 2))
        #expect(Set(list.items.map(\.name)) == ["Salt", "Black Pepper"])
    }

    @Test("A collection reads the amount a saved line still opens with, and adds it up with a counted one")
    func aCollectionReadsASavedApproximateAmount() throws {
        let list = try makeList([])
        list.addIngredients(from: [
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 0, unit: "", name: "about 2 onions")]),
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 3, unit: "", name: "onions")]),
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 200, unit: "g", name: "about flour")]),
        ])
        #expect(list.items.map(\.name) == ["Onions", "Flour"])
        #expect(list.items.map(\.quantity) == [5, 200])
    }

    @Test("A collection counts a food in its packs, and one bag and two bags are three")
    func aCollectionCountsPacks() throws {
        let list = try makeList([])
        list.addIngredients(from: [
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "bag of frozen peas")]),
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 2, unit: "", name: "bags frozen peas")]),
        ])
        #expect(list.items.map(\.name) == ["Frozen Peas"])
        #expect(list.items.map(\.quantity) == [3])
        #expect(list.items.map(\.unit) == ["bag"])
    }

    /// The names a collection of one-ingredient recipes lists.
    private func collectionNames(_ foods: [String]) throws -> [String] {
        let list = try makeList([])
        _ = addCollection(foods.map { [$0] }, to: list)
        return list.items.map(\.name)
    }

    @Test("A collection lists a food once, whatever each recipe says to do with it", arguments: [
        ["Salt", "Salt, to taste", "Salt, for the marinade", "salt, or to taste", "Salt, if using unsalted butter"],
        ["Onion", "Onion, chopped", "Onion, peeled and cut into chunks", "Onion, finely sliced, to serve, optional",
         "Onion, cut up", "Onion, at room temperature", "Onion, if needed", "Onion, to cook the vegetables"],
        ["Garlic", "Garlic, minced", "Garlic, minced, for the sauce", "Garlic, as needed", "Garlic, for finishing the white sauce",
         "Garlic, crushed", "Garlic, minced, for the chicken", "Garlic, as required", "Garlic, if desired",
         "Garlic, for  the marinade", "Garlic, to garnish and serve"],
        ["Chickpeas", "Chickpeas, patted dry", "Chickpeas, drained/rinsed"],
        ["Chicken wings", "Chicken wings, cut into 1/2-inch pieces", "Chicken wings, cut into strips and thinly sliced",
         "Chicken wings, for coating and frying"],
        ["Plain flour", "Plain flour, plus extra for dusting", "Plain flour, plus more if needed", "Plain flour, plus extra",
         "Plain flour, divided", "Plain flour,"],
    ])
    func aCollectionListsAFoodOnceWhateverItsNote(foods: [String]) throws {
        #expect(try collectionNames(foods) == [foods[0].capitalized])
    }

    @Test("Counts of one food with different notes add up from a collection")
    func aCollectionAddsUpCountsAcrossNotes() throws {
        let list = try makeList([])
        _ = addCollection([["Onion, diced"], ["Onion, thinly sliced"], ["Onion"]], to: list)
        #expect(list.items.map(\.quantity) == [3])
    }

    @Test("Onions of any size add up from a collection, and a cup of them is one more")
    func aCollectionAddsUpOnionsOfAnySize() throws {
        let list = try makeList([])
        let recipes = [Ingredient(baseQuantity: 1, unit: "", name: "Small onion, sliced"),
                       Ingredient(baseQuantity: 2, unit: "", name: "medium onions"),
                       Ingredient(baseQuantity: 1, unit: "cup", name: "onion, diced")]
        list.addIngredients(from: recipes.map { TestFixtures.recipe(ingredients: [$0]) })
        #expect(list.items.map(\.name) == ["Onion"])
        #expect(list.items.map(\.quantity) == [4])
        #expect(list.items.map(\.unit) == [""])
    }

    /// A clause can name another food or which kind to buy; losing it would send the cook home with the wrong thing.
    @Test("A collection keeps a clause that says what to buy", arguments: [
        "Butter, or ghee", "Soy sauce, not dark", "Soy sauce, dark", "Tomatoes, canned",
        "Rosemary, dried and crushed", "Butter, unsalted", "Chicken thighs, bone-in and skin-on", "Tuna, in water",
        "Peaches, without added sugar", "Chicken, with skin", "Flour, plus cornflour", "Dates, pitted",
        "Skinless, boneless chicken thighs", "Kombu (2 pieces, rinsed)", "Garlic, minced (about 3 cloves)",
        "Frozen, chopped", "Soy sauce, low-sodium", "Peas, fresh-frozen", "Basil, fresh",
        "Peas, frozen", "Prawns, cooked", "Chicken thighs, boneless", "Chicken thighs, skinless", "Chicken thighs, bone-in",
        "Chicken thighs, skin-on", "Cocoa powder, unsweetened", "Beef, minced", "Coconut, shredded",
        "Flour, plus more cornflour", "Milk, if vegan use oat milk",
        "Juice, from 2 lemons",
        "Milk, if dairy-free substitute oat milk", "Soy sauce, if coeliac tamari",
        "Butter, for vegan version choose coconut oil", "Flour, for gluten-free use cornflour", "Milk, to thin use oat milk",
        "Dark chocolate, at least 70% cocoa", "Beef mince, under 5% fat", "White wine, dry", "Salmon, as fillets",
        "Butter, for greasing or oil", "Butter, for greasing and flour", "Butter, plus extra for frying or oil",
        "Butter, at room temperature or margarine", "Milk, if using or oat milk", "Potatoes, cut into wedges or frozen chips",
        "Rice, to serve/naan", "Rice, to serve & naan", "Flour, for dusting + cornflour", "Oil, for frying or baking spray",
        "Lettuce, to serve and dressing", "Soy sauce, for gluten-free tamari", "Milk, for vegan swap oat milk",
        "Yeast, if using instant", "Yeast, if using fresh", "Chicken, cut into boneless thighs", "Tomatoes, crushed",
        "Pineapple, crushed", "Chillies, crushed", "Red pepper, crushed", "Coconut, grated", "Rabbit, minced",
        "Quorn, minced", "Soya, minced", "Burger buns, seeded", "Soy sauce, for gluten free tamari",
        "Milk, for plant-based oat milk", "Milk, for non-dairy oat milk", "Butter, for greasing plus flour",
        "Butter, for greasing; oil", "Salt, to season with pepper", "Rice, to serve - naan", "Yeast, if using instant yeast",
        "Yeast, if using fresh yeast",
        "Oats [jumbo, optional]", "Milk, to thin the sauce slightly oat",
    ])
    func aCollectionKeepsWhatAClauseSaysToBuy(name: String) throws {
        #expect(try collectionNames([name]) == [name.capitalized])
    }

    // MARK: - Cupboard measures: spoons and pinches ask for one jar or bottle, whatever else needs the food

    private static let oliveOil = Ingredient(baseQuantity: 1, unit: "tbsp", name: "Olive Oil")
    private static let spoonOfGarlic = Ingredient(baseQuantity: 1, unit: "tbsp", name: "Garlic")

    @Test("Recipes that each need a spoonful of one food list it once, from the recipe page")
    func spoonfulsFromTheRecipePageListOne() throws {
        let list = try makeList([])
        for _ in 0..<5 { _ = RecipeShoppingList.add([Self.oliveOil], scaleFactor: 1, to: list) }
        #expect(list.items.map(\.quantity) == [1])
    }

    @Test("Recipes that each need a spoonful of one food list it once, from a collection")
    func spoonfulsFromACollectionListOne() throws {
        let list = try makeList([])
        list.addIngredients(from: (0..<5).map { _ in TestFixtures.recipe(ingredients: [Self.oliveOil]) })
        #expect(list.items.map(\.quantity) == [1])
    }

    @Test("A spoonful of a food already listed as a count leaves the count alone")
    func aSpoonfulLeavesACountAlone() throws {
        let page = try makeList([ShoppingListModel(name: "Garlic", quantity: 3)])
        _ = RecipeShoppingList.add([Self.spoonOfGarlic], scaleFactor: 1, to: page)
        #expect(page.items.map(\.quantity) == [3])

        let collection = try makeList([ShoppingListModel(name: "Garlic", quantity: 3)])
        collection.addIngredients(from: [TestFixtures.recipe(ingredients: [Self.spoonOfGarlic])])
        #expect(collection.items.map(\.quantity) == [3])
    }

    @Test("A spoonful of a food already to buy counts as listed, not as added or at its limit", arguments: [1, 999])
    func aSpoonfulAlreadyToBuyCountsAsListed(listed: Int) throws {
        let list = try makeList([ShoppingListModel(name: "Olive Oil", quantity: listed)])
        #expect(RecipeShoppingList.add([Self.oliveOil], scaleFactor: 1, to: list) == .init(alreadyListed: 1))
        #expect(list.addIngredients(from: TestFixtures.recipe(ingredients: [Self.oliveOil])) == .init(alreadyListed: 1))
        #expect(list.items.map(\.quantity) == [listed])
    }

    /// Ingredients as (amount, unit, name), and the lines they leave as "Olive Oil 500 ml".
    typealias SpoonfulCase = (ingredients: [(Double, String, String)], lines: [String])

    nonisolated static let spoonfulsBesideAmounts: [SpoonfulCase] = [
        ([(500, "ml", "Olive Oil"), (1, "tbsp", "Olive Oil")], ["Olive Oil 500 ml"]),
        ([(1, "tbsp", "Olive Oil"), (500, "ml", "Olive Oil")], ["Olive Oil 500 ml"]),
        ([(0, "", "Olive Oil"), (0.5, "cup", "Olive Oil")], ["Olive Oil 1 cup"]),
        ([(1, "tbsp", "Plain Flour"), (300, "g", "All-Purpose Flour")], ["All-Purpose Flour 300 g"]),
        ([(1, "tbsp", "Butter"), (2, "stick", "Butter")], ["Butter 1 ", "Butter 2 stick"]),
        // Garlic by the clove or head is what a spoonful of it is chopped from.
        ([(1, "tbsp", "Garlic"), (3, "clove", "Garlic")], ["Garlic 3 clove"]),
        ([(3, "cloves", "Garlic"), (1, "tsp", "Garlic")], ["Garlic 3 cloves"]),
        ([(1, "tsp", "Garlic"), (1, "head", "Garlic")], ["Garlic 1 head"]),
        ([(1, "tsp", "Garlic Powder"), (3, "clove", "Garlic")], ["Garlic Powder 1 ", "Garlic 3 clove"]),
        ([(1, "tsp", "Garlic"), (3, "clove", "Black Garlic")], ["Garlic 1 ", "Black Garlic 3 clove"]),
        // Only the leaf is sold by the bunch.
        ([(1, "handful", "Coriander Powder"), (1, "bunch", "Coriander")], ["Coriander Powder 1 handful", "Coriander 1 bunch"]),
        // One word, two products: herbs, spices and pieces list apart.
        ([(1, "tsp", "Coriander"), (1, "bunch", "Coriander")], ["Coriander 1 ", "Coriander 1 bunch"]),
        ([(1, "tsp", "Coriander"), (30, "g", "Coriander")], ["Coriander 1 ", "Coriander 30 g"]),
        ([(1, "tsp", "Yeast"), (20, "g", "Yeast")], ["Yeast 1 ", "Yeast 20 g"]),
        // Another food, or amounts in two units, still list apart.
        ([(1, "tbsp", "Olive Oil"), (500, "ml", "Sunflower Oil")], ["Olive Oil 1 ", "Sunflower Oil 500 ml"]),
        ([(1, "tsp", "Dark Soy Sauce"), (100, "ml", "Soy Sauce")], ["Dark Soy Sauce 1 ", "Soy Sauce 100 ml"]),
        ([(200, "g", "Flour"), (2, "cups", "Flour")], ["Flour 200 g", "Flour 2 cups"]),
    ]

    private func lines(_ list: ShoppingListManager) -> [String] {
        list.items.map { "\($0.name) \($0.quantity) \($0.unit)" }
    }

    @Test("A spoonful is covered by the same food's weight or volume, from the recipe page and a collection",
          arguments: spoonfulsBesideAmounts)
    func aSpoonfulIsCoveredByAnAmount(_ spoonful: SpoonfulCase) throws {
        let ingredients = spoonful.ingredients.map { Ingredient(baseQuantity: $0.0, unit: $0.1, name: $0.2) }
        let skipped = ingredients.count - spoonful.lines.count
        let page = try makeList([])
        let result = RecipeShoppingList.add(ingredients, scaleFactor: 1, to: page)
        #expect(lines(page) == spoonful.lines)
        #expect(result == .init(added: spoonful.lines.count, alreadyListed: skipped))

        let oneRecipe = try makeList([])
        oneRecipe.addIngredients(from: [TestFixtures.recipe(ingredients: ingredients)])
        #expect(lines(oneRecipe) == spoonful.lines)

        let twoRecipes = try makeList([])
        twoRecipes.addIngredients(from: ingredients.map { TestFixtures.recipe(ingredients: [$0]) })
        #expect(lines(twoRecipes) == spoonful.lines)
    }

    @Test("A spoonful of a kind the buy name drops still gets its own line on the recipe page", arguments: [
        ("dried milk", "milk", "ml", "Milk"), ("milk", "dried milk", "g", "Milk"),
        ("sugar, brown", "sugar, caster", "g", "Sugar"), ("milk (powder)", "milk", "ml", "Milk"),
        ("avocado oil mayonnaise", "avocado oil", "ml", "Avocado Oil"),
        ("cheese, soft", "cheese", "g", "Cheese"),
        ("garlic, dried", "garlic", "clove", "Garlic"),
        ("garlic, minced", "garlic, smoked (or 3 plain cloves)", "clove", "Garlic"),
        ("garlic, minced", "garlic (or plain), smoked", "clove", "Garlic"),
        ("garlic, minced", "garlic (smoked or plain)", "clove", "Garlic"),
        ("garlic, minced", "garlic (or fresh, dried", "clove", "Garlic"),
        ("garlic, dried (or 3 cloves, crushed)", "garlic", "clove", "Garlic"),
        // A bunch is fresh, so it covers a spoonful only when the recipe means the leaf.
        ("coriander, for the marinade", "coriander, roughly torn", "bunch", "Coriander"),
        ("coriander, ground", "coriander", "bunch", "Coriander"),
        ("coriander, whole, to serve", "coriander", "bunch", "Coriander"), ("mint, chives, chopped", "mint", "bunch", "Mint"),
        ("coriander, crushed, to serve", "coriander", "bunch", "Coriander"),
        ("coriander, for the chopped salad", "coriander", "bunch", "Coriander"),
        ("coriander, for the fresh salsa", "coriander", "bunch", "Coriander"),
        ("parsley, thawed, chopped", "parsley", "bunch", "Parsley"),
    ])
    func aSpoonfulOfAnotherKindListsApart(spoonful: String, amount: String, unit: String, listed: String) throws {
        let list = try makeList([])
        let ingredients = [Ingredient(baseQuantity: 1, unit: "tbsp", name: spoonful),
                           Ingredient(baseQuantity: 50, unit: unit, name: amount)]
        #expect(RecipeShoppingList.add(ingredients, scaleFactor: 1, to: list) == .init(added: 2))
        #expect(lines(list) == ["\(listed) 1 ", "\(listed) 50 \(unit)"])
    }

    @Test("Fresh garlic by the spoon is listed beside pickled cloves, added together or later", arguments: [true, false])
    func pickledGarlicDoesNotCoverFresh(together: Bool) throws {
        let list = try makeList([])
        let pickled = Ingredient(baseQuantity: 9, unit: "clove", name: "garlic, pickled")
        let fresh = Ingredient(baseQuantity: 1, unit: "tbsp", name: "garlic, minced")
        for batch in together ? [[pickled, fresh]] : [[pickled], [fresh]] {
            #expect(RecipeShoppingList.add(batch, scaleFactor: 1, to: list) == .init(added: batch.count))
        }
        #expect(Set(lines(list)) == ["Pickled Garlic 9 clove", "Garlic 1 "])
    }

    @Test func pickledOnionsAreOneLineBesideFreshOnes() throws {
        let list = try makeList([])
        let ingredients = [("onion, pickled", 1.0), ("onions, pickled", 4), ("onion", 1)].map { name, count in
            Ingredient(baseQuantity: count, unit: "", name: name)
        }
        #expect(RecipeShoppingList.add(ingredients, scaleFactor: 1, to: list) == .init(added: 3))
        #expect(list.items.map(\.quantity) == [5, 1])
    }

    @Test("Ginger powder and ground ginger list once, beside the fresh root", arguments: [
        (["1 tsp ginger powder", "2 tsp ground ginger"], "Ginger Powder"), (["1 tsp ground ginger", "1 tsp ginger powder"], "Ground Ginger"),
        (["1 tsp dried ginger", "1 tsp ginger powder"], "Ground Ginger"),
    ] as [([String], String)])
    func gingerPowderAndGroundGingerListOnce(written: [String], listed: String) throws {
        let list = try makeList([])
        let ingredients = (written + ["20g fresh ginger"]).map(IngredientLineParser.parse).map {
            Ingredient(baseQuantity: $0.quantity, unit: $0.unit, name: $0.name)
        }
        #expect(RecipeShoppingList.add(ingredients, scaleFactor: 1, to: list) == .init(added: 2, alreadyListed: 1))
        #expect(lines(list) == ["\(listed) 1 ", "Ginger 20 g"])
    }

    @Test("A spoonful of a dried or frozen herb lists by its own name beside the fresh one", arguments: [
        ("dried mint", "mint", "g", "Dried Mint", "Mint"), ("dried mint, to garnish", "mint", "bunch", "Dried Mint", "Mint"),
        ("dried parsley", "fresh parsley", "cup", "Dried Parsley", "Parsley"),
        ("fresh parsley, chopped", "dried parsley", "bunch", "Parsley", "Dried Parsley"),
        // Neither has a unit once listed: one line of "Mint" would leave the cook without the other.
        ("dried mint", "mint, to garnish", "", "Dried Mint", "Mint"),
        ("dill weed, dried", "fresh dill", "bunch", "Dried Dill", "Dill"),
        ("dried ginger", "fresh ginger", "g", "Ground Ginger", "Ginger"), ("ginger, ground", "ginger, grated", "g", "Ground Ginger", "Ginger"),
        ("parsley, frozen, chopped", "parsley", "bunch", "Frozen Parsley", "Parsley"),
    ])
    func aDriedHerbListsBesideTheFreshOne(
        spoonful: String, amount: String, unit: String, listed: String, other: String
    ) throws {
        let list = try makeList([])
        let ingredients = [Ingredient(baseQuantity: 1, unit: "tbsp", name: spoonful),
                           Ingredient(baseQuantity: 50, unit: unit, name: amount)]
        #expect(RecipeShoppingList.add(ingredients, scaleFactor: 1, to: list) == .init(added: 2))
        #expect(lines(list) == ["\(listed) 1 ", "\(other) 50 \(unit)"])
    }

    @Test("How a food is prepared or used doesn't make it another kind", arguments: [
        ("butter, melted, for brushing", "butter, softened", "g", "Butter"),
        ("extra virgin olive oil", "olive oil", "ml", "Olive Oil"),
        ("milk, for the glaze", "milk, lukewarm", "ml", "Milk"),
        ("garlic, minced, heaped, for the tarka", "garlic, large, peeled and minced", "clove", "Garlic"),
        ("garlic, minced (about 3 cloves)", "fresh garlic, for the marinade", "clove", "Garlic"),
        ("minced garlic", "garlic, crushed (8–12)", "clove", "Garlic"),
        ("garlic, minced", "garlic, minced, per bowl", "clove", "Garlic"),
        ("garlic, minced", "garlic (or 1 tsp garlic powder)", "clove", "Garlic"),
        ("garlic (or 1 tsp garlic powder)", "garlic, crushed (or 1 tsp dried garlic), for the sauce", "clove", "Garlic"),
        ("coriander, finely chopped", "coriander, large, roughly torn, stems removed", "bunch", "Coriander"),
        ("fresh coriander, to serve", "fresh coriander, small (36g)", "bunch", "Coriander"),
        ("coriander, to garnish", "coriander", "bunch", "Coriander"), ("fresh mint", "mint", "bunch", "Mint"),
    ])
    func aSpoonfulPreparedAnotherWayIsCovered(spoonful: String, amount: String, unit: String, listed: String) throws {
        let list = try makeList([])
        let ingredients = [Ingredient(baseQuantity: 1, unit: "tbsp", name: spoonful),
                           Ingredient(baseQuantity: 50, unit: unit, name: amount)]
        #expect(RecipeShoppingList.add(ingredients, scaleFactor: 1, to: list) == .init(added: 1, alreadyListed: 1))
        #expect(lines(list) == ["\(listed) 50 \(unit)"])
    }

    @Test("Handfuls of a fresh herb add up with a bunch of it, whichever comes first", arguments: [
        [(1.0, "bunch"), (2.0, "handfuls")], [(1.0, "handful"), (1.0, "bunch")],
    ])
    func handfulsAddUpWithABunch(amounts: [(Double, String)]) throws {
        let ingredients = amounts.map { Ingredient(baseQuantity: $0.0, unit: $0.1, name: "Coriander") }
        let page = try makeList([])
        #expect(RecipeShoppingList.add(ingredients, scaleFactor: 1, to: page) == .init(added: 2))
        #expect(lines(page) == ["Coriander 2 bunch"])
        let collection = try makeList([])
        collection.addIngredients(from: ingredients.map { TestFixtures.recipe(ingredients: [$0]) })
        #expect(lines(collection) == ["Coriander 2 bunch"])
    }

    @Test("Herb leaves by the handful add up with the herb, from the recipe page and a collection", arguments: [
        "coriander leaves, to serve", "coriander leaves and stems, chopped", "fresh coriander leaves",
    ])
    func herbLeavesAddUpWithTheHerb(leaves: String) throws {
        let ingredients = [Ingredient(baseQuantity: 1, unit: "bunch", name: "Coriander"),
                           Ingredient(baseQuantity: 1, unit: "handful", name: leaves),
                           Ingredient(baseQuantity: 1, unit: "tbsp", name: "coriander, finely chopped")]
        let page = try makeList([])
        _ = RecipeShoppingList.add(ingredients, scaleFactor: 1, to: page)
        #expect(lines(page) == ["Coriander 2 bunch"])
        let collection = try makeList([])
        collection.addIngredients(from: ingredients.map { TestFixtures.recipe(ingredients: [$0]) })
        #expect(lines(collection) == ["Coriander 2 bunch"])
    }

    @Test("Weighed and counted bell peppers are one line, from the recipe page and a collection")
    func weighedBellPeppersAddUpWithCountedOnes() throws {
        let ingredients = [Ingredient(baseQuantity: 227, unit: "g", name: "red bell pepper"),
                           Ingredient(baseQuantity: 1, unit: "", name: "red bell pepper")]
        let page = try makeList([])
        _ = RecipeShoppingList.add(ingredients, scaleFactor: 1, to: page)
        #expect(lines(page) == ["Red Bell Pepper 3 "])
        let collection = try makeList([])
        collection.addIngredients(from: ingredients.map { TestFixtures.recipe(ingredients: [$0]) })
        #expect(lines(collection) == ["Red Bell Pepper 3 "])
    }

    @Test("Garlic by weight, by the inch, by the clove and by the spoon is one line, from the recipe page and a collection")
    func weighedGarlicAddsUpWithCloves() throws {
        let ingredients = [(14.2, "g"), (2, "inch"), (3, "clove"), (1, "tbsp")].map { amount, unit in
            Ingredient(baseQuantity: amount, unit: unit, name: "garlic")
        }
        let page = try makeList([])
        _ = RecipeShoppingList.add(ingredients, scaleFactor: 1, to: page)
        #expect(lines(page) == ["Garlic 8 clove"])
        let collection = try makeList([])
        collection.addIngredients(from: ingredients.map { TestFixtures.recipe(ingredients: [$0]) })
        #expect(lines(collection) == ["Garlic 8 clove"])
    }

    @Test("A handful of a fresh herb covers a spoonful of its leaf, from the recipe page and a collection")
    func aHandfulCoversASpoonfulOfTheLeaf() throws {
        let ingredients = [Ingredient(baseQuantity: 1, unit: "tbsp", name: "coriander, finely chopped"),
                           Ingredient(baseQuantity: 1, unit: "handful", name: "coriander")]
        let page = try makeList([])
        _ = RecipeShoppingList.add(ingredients, scaleFactor: 1, to: page)
        #expect(lines(page) == ["Coriander 1 bunch"])
        let collection = try makeList([])
        collection.addIngredients(from: [TestFixtures.recipe(ingredients: ingredients)])
        #expect(lines(collection) == ["Coriander 1 bunch"])
    }

    @Test("A bunch already to buy covers a spoonful of the leaf, not one that may be the seed", arguments: [
        ("coriander, to serve", ["Coriander 1 bunch"]), ("coriander", ["Coriander 1 bunch", "Coriander 1 "]),
    ])
    func aListedBunchCoversTheLeaf(spoonful: String, expected: [String]) throws {
        let list = try makeList([ShoppingListModel(name: "Coriander", quantity: 1, unit: "bunch")])
        _ = RecipeShoppingList.add([Ingredient(baseQuantity: 1, unit: "tsp", name: spoonful)], scaleFactor: 1, to: list)
        #expect(lines(list).sorted() == expected.sorted())
    }

    @Test("A spoonful leaves the same food listed in another unit alone")
    func aSpoonfulLeavesAnotherUnitAlone() throws {
        let bottle = ShoppingListModel(name: "Olive Oil", quantity: 500, unit: "ml")
        let list = try makeList([bottle])
        #expect(RecipeShoppingList.add([Self.oliveOil], scaleFactor: 1, to: list) == .init(alreadyListed: 1))
        #expect(list.addIngredients(from: TestFixtures.recipe(ingredients: [Self.oliveOil])) == .init(alreadyListed: 1))
        #expect(list.items == [bottle])
    }

    @Test("A spoonful of a food whose amount is ticked, so bought, lists one to buy")
    func aSpoonfulBesideABoughtAmountListsOne() throws {
        let bottle = ShoppingListModel(name: "Olive Oil", isChecked: true, quantity: 500, unit: "ml")
        let list = try makeList([bottle])
        #expect(RecipeShoppingList.add([Self.oliveOil], scaleFactor: 1, to: list) == .init(added: 1))
        #expect(list.items.first == bottle)
        #expect(lines(list) == ["Olive Oil 500 ml", "Olive Oil 1 "])
    }

    @Test("An ingredient with no amount (\"salt, to taste\") lists one, however many recipes need it", arguments: ["", " "])
    func ingredientsWithNoAmountListOne(unit: String) throws {
        let salt = Ingredient(baseQuantity: 0, unit: unit, name: "salt, to taste")
        let page = try makeList([])
        for _ in 0..<3 { _ = RecipeShoppingList.add([salt], scaleFactor: 1, to: page) }
        #expect(page.items.map(\.quantity) == [1])

        let collection = try makeList([])
        collection.addIngredients(from: (0..<3).map { _ in TestFixtures.recipe(ingredients: [salt]) })
        #expect(collection.items.map(\.quantity) == [1])
    }

    @Test("Light and dark soy sauce are two bottles, so the recipe page lists both")
    func lightAndDarkSoyListApart() throws {
        let list = try makeList([])
        let soys = [
            Ingredient(baseQuantity: 1, unit: "tbsp", name: "light soy sauce"),
            Ingredient(baseQuantity: 1, unit: "tsp", name: "dark soy sauce"),
        ]
        #expect(RecipeShoppingList.add(soys, scaleFactor: 1, to: list) == .init(added: 2))
        #expect(list.items.map(\.name) == ["Soy Sauce", "Dark Soy Sauce"])
        #expect(list.items.map(\.quantity) == [1, 1])
    }

    @Test("A spoonful of a food that's ticked, so bought, puts one back to buy")
    func aSpoonfulOfATickedFoodIsBackToBuy() throws {
        let list = try makeList([ShoppingListModel(name: "Olive Oil", isChecked: true, quantity: 2)])
        #expect(RecipeShoppingList.add([Self.oliveOil], scaleFactor: 1, to: list).added == 1)
        #expect(list.items.map(\.quantity) == [1])
        #expect(list.items.map(\.isChecked) == [false])
    }

    // One food on two lines, under its UK and US names: 2 already bought and 1 still to buy.
    private static let boughtZucchini = ShoppingListModel(name: "Zucchini", isChecked: true, quantity: 2)
    private static let courgetteToBuy = ShoppingListModel(name: "Courgette", quantity: 1)

    @Test("A spoonful of a food that's both bought and still to buy leaves both lines alone",
          arguments: [true, false])
    func aSpoonfulLeavesTheBoughtLineTicked(boughtFirst: Bool) throws {
        let lines = boughtFirst ? [Self.boughtZucchini, Self.courgetteToBuy] : [Self.courgetteToBuy, Self.boughtZucchini]
        let list = try makeList(lines)
        let spoonful = Ingredient(baseQuantity: 1, unit: "tbsp", name: "Courgette")
        #expect(RecipeShoppingList.add([spoonful], scaleFactor: 1, to: list) == .init(alreadyListed: 1))
        #expect(list.addIngredients(from: TestFixtures.recipe(ingredients: [spoonful])) == .init(alreadyListed: 1))
        #expect(list.items == lines)
    }

    @Test("More of a food that's both bought and still to buy joins the line to buy, under either name",
          arguments: ["Courgette", "Zucchini"])
    func moreOfAFoodJoinsTheLineToBuy(name: String) throws {
        let list = try makeList([Self.boughtZucchini, Self.courgetteToBuy])
        #expect(list.addItem(name: name, quantity: 3))
        #expect(list.items.map(\.name) == ["Zucchini", "Courgette"])
        #expect(list.items.map(\.quantity) == [2, 4])
        #expect(list.items.map(\.isChecked) == [true, false])
    }

    @Test("The plan's top-up of a food that's both bought and still to buy adds up to what the week needs")
    func thePlanTopsUpTheLineToBuy() throws {
        let list = try makeList([Self.boughtZucchini, Self.courgetteToBuy])
        let summary = WeekShoppingSummary(
            items: [.init(name: "Courgette", quantity: 5, unit: "")], mealsCovered: 1, missingRecipeNames: [])
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: list.items).add(to: list, at: nil))
        #expect(list.items.map(\.quantity) == [2, 3])
        #expect(list.items.map(\.isChecked) == [true, false])
    }

    @Test("With every line of a food bought, more of it puts the first one back to buy")
    func withEveryLineBoughtTheFirstIsBackToBuy() throws {
        let list = try makeList([Self.boughtZucchini, ShoppingListModel(name: "Courgette", isChecked: true, quantity: 1)])
        #expect(list.addItem(name: "Courgette", quantity: 3))
        #expect(list.items.map(\.quantity) == [3, 1])
        #expect(list.items.map(\.isChecked) == [false, true])
    }

    /// One food on two lines, one bought ("Zucchini", 2) and one to buy ("Courgette", 4), each set to a store or to none.
    struct StoreCase: CustomTestStringConvertible {
        let bought: [String], toBuy: [String], showing: String?
        let quantities: [Int], ticked: [Bool]
        var testDescription: String { "bought at \(bought), to buy at \(toBuy), showing \(showing ?? "all")" }
    }

    @Test("Adding a food while the list shows one store changes a line on screen before a hidden one", arguments: [
        // The line to buy is hidden, so the bought one on screen goes back to buy.
        StoreCase(bought: ["Lidl"], toBuy: ["Tesco"], showing: "Lidl", quantities: [1, 4], ticked: [false, false]),
        StoreCase(bought: [], toBuy: ["Tesco"], showing: "Lidl", quantities: [1, 4], ticked: [false, false]),
        // The line to buy is on screen, so what's bought stays ticked.
        StoreCase(bought: ["Lidl"], toBuy: ["Tesco"], showing: "Tesco", quantities: [2, 5], ticked: [true, false]),
        StoreCase(bought: ["Lidl"], toBuy: [], showing: "Lidl", quantities: [2, 5], ticked: [true, false]),
        StoreCase(bought: ["Lidl"], toBuy: ["Tesco"], showing: nil, quantities: [2, 5], ticked: [true, false]),
        // Neither is on screen, so both stay as they are and the food gets a line of its own.
        StoreCase(bought: ["Lidl"], toBuy: ["Tesco"], showing: "Aldi", quantities: [2, 4, 1], ticked: [true, false, false])
    ])
    func addingAtAStoreChangesALineOnScreen(_ store: StoreCase) throws {
        let list = try makeList([
            ShoppingListModel(name: "Zucchini", isChecked: true, quantity: 2, stores: store.bought),
            ShoppingListModel(name: "Courgette", quantity: 4, stores: store.toBuy)
        ], stores: ["Lidl", "Tesco", "Aldi"])
        #expect(list.addItem(name: "Courgette", at: store.showing))
        #expect(list.items.map(\.quantity) == store.quantities)
        #expect(list.items.map(\.isChecked) == store.ticked)
        #expect(list.items.prefix(2).map(\.stores) == [store.bought, store.toBuy])
    }

    @Test("With a food to buy at two stores, adding more while the list shows one goes on that store's line")
    func addingAtAStoreTopsUpItsOwnLine() throws {
        let list = try makeList([
            ShoppingListModel(name: "Courgette", quantity: 4, stores: ["Tesco"]),
            ShoppingListModel(name: "Zucchini", quantity: 2, stores: ["Lidl"])
        ], stores: ["Lidl", "Tesco"])
        #expect(list.addItem(name: "Courgette", at: "Lidl"))
        #expect(list.items.map(\.quantity) == [4, 3])
    }

    @Test("Adding a food whose one line is at another store lists it on screen too and leaves that line as it was",
          arguments: [(1, false), (2, true), (999, false)])
    func addingAFoodListedAtAnotherStoreShowsItHere(listed: Int, isTicked: Bool) throws {
        let milk = ShoppingListModel(
            name: "Milk", isChecked: isTicked, quantity: listed, category: "Frozen", stores: ["Tesco"], isRecurring: true)
        let list = try makeList([milk], stores: ["Lidl", "Tesco"])
        #expect(list.addItem(name: "milk", at: "Lidl"))
        #expect(list.items.first == milk)
        let atLidl = list.items.filter { $0.isAvailable(at: "Lidl") }
        #expect(atLidl.map(\.name) == ["Milk"])
        #expect(atLidl.map(\.quantity) == [1])
        #expect(atLidl.map(\.isChecked) == [false])
        #expect(atLidl.map(\.category) == ["Frozen"])
        #expect(atLidl.map(\.stores) == [[]])
        #expect(atLidl.map(\.isRecurring) == [false])
    }

    @Test("Adding it again while the same store shows adds to the line on screen")
    func addingAFoodListedAtAnotherStoreAgainAddsToTheLineHere() throws {
        let list = try makeList([ShoppingListModel(name: "Milk", stores: ["Tesco"])], stores: ["Lidl", "Tesco"])
        list.addItem(name: "Milk", at: "Lidl")
        list.addItem(name: "Milk", at: "Lidl")
        #expect(list.items.map(\.quantity) == [1, 2])
    }

    @Test func clearingNamedItemsRemovesTickedOneOffsUnticksStaplesAndLeavesTheRest() throws {
        let onion = ShoppingListModel(name: "Onion", isChecked: true)
        let milk = ShoppingListModel(name: "Milk", isChecked: true, isRecurring: true)
        let rice = ShoppingListModel(name: "Rice")
        let bread = ShoppingListModel(name: "Bread", isChecked: true)
        let list = try makeList([onion, milk, rice, bread])
        list.clearChecked(ids: [onion.id, milk.id, rice.id])
        #expect(list.items.map(\.name) == ["Milk", "Rice", "Bread"])
        #expect(list.items.map(\.isChecked) == [false, false, true])
    }

    @Test func clearingAllKeepsStaplesUntickedInOrder() throws {
        let list = try makeList([
            ShoppingListModel(name: "Milk", isChecked: true, isRecurring: true),
            ShoppingListModel(name: "Onion"),
            ShoppingListModel(name: "Eggs", quantity: 6, isRecurring: true),
        ])
        list.clearAllItems()
        #expect(list.items.map(\.name) == ["Milk", "Eggs"])
        #expect(list.items.map(\.isChecked) == [false, false])
        #expect(list.items.map(\.quantity) == [1, 6])
    }

    @Test func settingAStoreAgainMovesItLastWithoutDoublingIt() throws {
        let tea = ShoppingListModel(name: "Tea", stores: ["Lidl", "Tesco"])
        let list = try makeList([tea], stores: ["Lidl", "Tesco"])
        list.setStore("Lidl", assigned: true, forItemIDs: [tea.id])
        #expect(list.items.map(\.stores) == [["Tesco", "Lidl"]])
    }

    @Test func renamingAStoreKeepsEachItemsOtherStoresInPlace() throws {
        let list = try makeList(
            [ShoppingListModel(name: "Tea", stores: ["Lidl", "Tesco"]), ShoppingListModel(name: "Feta", stores: ["Tesco"])],
            stores: ["Lidl", "Tesco"]
        )
        list.renameStore("Lidl", to: "Lidl Plus")
        #expect(list.items.map(\.stores) == [["Lidl Plus", "Tesco"], ["Tesco"]])
    }

    @Test func deletingAStoreKeepsEachItemsOtherStores() throws {
        let list = try makeList(
            [ShoppingListModel(name: "Tea", stores: ["Lidl", "Tesco"]), ShoppingListModel(name: "Feta", stores: ["Tesco"])],
            stores: ["Lidl", "Tesco"]
        )
        list.deleteStore("Lidl")
        #expect(list.items.map(\.stores) == [["Tesco"], ["Tesco"]])
    }

    @Test func restoredItemsAddTheirStoresAfterTheOnesAlreadyThere() throws {
        let list = try makeList([ShoppingListModel(name: "Tea", stores: ["Tesco"])], stores: ["Aldi", "Tesco"])
        list.merge([ShoppingListModel(name: "Feta", stores: ["Lidl", "Tesco"]), ShoppingListModel(name: "Soap", stores: ["Boots", "Lidl"])])
        #expect(list.stores == ["Aldi", "Tesco", "Lidl", "Boots"])
    }

    @Test("A damaged amount in a backup or from iCloud loads as one the list can hold, and adding more is safe",
          arguments: [(Int.max, "g", 99_999, 99_999), (Int.max, "", 999, 999), (Int.min, "", 1, 2), (0, "tins", 1, 2)])
    func aDamagedAmountLoadsWithinTheLinesRange(stored: Int, unit: String, loaded: Int, afterAddingOne: Int) throws {
        let json = """
        {"id":"\(UUID().uuidString)","name":"Flour","quantity":\(stored),"unit":"\(unit)","isChecked":false,\
        "category":"Baking","dateAdded":0}
        """
        let restored = try JSONDecoder().decode(ShoppingListModel.self, from: Data(json.utf8))
        #expect(ShoppingListModel(name: "Flour", quantity: stored, unit: unit).quantity == loaded)
        let list = try makeList([])
        list.merge([restored])
        #expect(list.items.map(\.quantity) == [loaded])
        list.addItem(name: "Flour", quantity: 1, unit: unit)
        #expect(list.items.map(\.quantity) == [afterAddingOne])
    }

    @Test("Two damaged lines of one food still add up for the plan's card")
    func damagedLinesAddUpForThePlan() {
        let lines = (0..<2).map { _ in ShoppingListModel(name: "Flour", quantity: .max, unit: "g") }
        let summary = WeekShoppingSummary(
            items: [.init(name: "Flour", quantity: 500, unit: "g")], mealsCovered: 1, missingRecipeNames: [])
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: lines).candidates.isEmpty)
    }

    @Test("A recipe amount past what a line holds joins the list at the most it holds",
          arguments: [(1000, "", 999), (1e20, "g", 99_999), (1000.5, "kg", 99_999), (.infinity, "", 999)]
              as [(Double, String, Int)])
    func aRecipeAmountPastTheLimitStillJoinsTheList(quantity: Double, unit: String, listed: Int) throws {
        let eggs = Ingredient(baseQuantity: quantity, unit: unit, name: "Eggs")
        let list = try makeList([])
        let line = try #require(RecipeShoppingList.item(from: eggs))
        list.addItem(name: line.name, quantity: line.quantity, unit: line.unit)
        #expect(list.items.map(\.quantity) == [listed])
    }

    @Test("Adding a collection keeps a recipe amount past what a line holds, or that isn't a number",
          arguments: [(1000, 999), (1e20, 999), (.nan, 1)] as [(Double, Int)])
    func aCollectionAmountPastTheLimitStillJoinsTheList(quantity: Double, listed: Int) throws {
        let list = try makeList([])
        list.addIngredients(from: [TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: quantity, unit: "", name: "Eggs")])])
        #expect(list.items.map(\.quantity) == [listed])
    }
}
