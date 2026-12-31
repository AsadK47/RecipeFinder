import Testing
import Foundation
@testable import RecipeFinder

/// Integration: `ShoppingListManager.addIngredients(from:)` — a `RecipeModel`'s `Ingredient` values into the shopping list store, each test on isolated `UserDefaults`.
@MainActor
@Suite struct ShoppingListFromRecipeTests {

    private func makeManager() -> ShoppingListManager {
        ShoppingListManager(storage: LocalStore(
            userDefaults: UserDefaults(suiteName: UUID().uuidString)!
        ), shoppingListStore: InMemoryShoppingListStore())
    }

    private func ing(_ name: String, qty: Double = 1.0, unit: String = "") -> Ingredient {
        Ingredient(baseQuantity: qty, unit: unit, name: name)
    }

    private func recipe(name: String = "Test Recipe", ingredients: [Ingredient]) -> RecipeModel {
        TestFixtures.recipe(
            name: name, prepTime: "5 minutes", cookingTime: "30 minutes", ingredients: ingredients,
            instructions: ["Cook"]
        )
    }

    // MARK: - Same food, other name

    /// The merge uses the add check's key, so a "Courgette" added while "Zucchini" is listed tops up that line (the
    /// ✓ already called it added) rather than adding a second one.
    @Test func addItem_UKNameOfAListedFood_mergesIntoIt() {
        let manager = makeManager()
        manager.addItem(name: "Zucchini", quantity: 1, unit: "", category: nil)
        manager.addItem(name: "Courgette", quantity: 2, unit: "", category: nil)
        #expect(manager.items.map { $0.name } == ["Zucchini"])
        #expect(manager.items.first?.quantity == 3)
    }

    @Test func addItem_oneOfAFoodListedAsSeveral_mergesIntoIt() {
        let manager = makeManager()
        manager.addItem(name: "Eggs", quantity: 2, unit: "", category: nil)
        manager.addItem(name: "Egg", quantity: 1, unit: "", category: nil)
        #expect(manager.items.map { $0.name } == ["Eggs"])
        #expect(manager.items.first?.quantity == 3)
    }

    @Test func addItem_differentFoodSharingAWord_staysItsOwnLine() {
        let manager = makeManager()
        manager.addItem(name: "Dark soy sauce", quantity: 1, unit: "", category: nil)
        manager.addItem(name: "Light soy sauce", quantity: 1, unit: "", category: nil)
        manager.addItem(name: "Peppers", quantity: 1, unit: "", category: nil)
        manager.addItem(name: "pepper", quantity: 1, unit: "", category: nil)
        #expect(manager.items.count == 4)
    }

    // MARK: - Core flow

    @Test func addIngredients_allNamesAppearInList() {
        let manager = makeManager()
        let r = recipe(ingredients: [ing("Flour"), ing("Sugar"), ing("Eggs")])

        manager.addIngredients(from: r)

        let names = Set(manager.items.map(\.name))
        #expect(names.contains("Flour"))
        #expect(names.contains("Sugar"))
        #expect(names.contains("Eggs"))
    }

    @Test func addIngredients_itemCount_matchesIngredientCount() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Butter"), ing("Milk"), ing("Vanilla")]))
        #expect(manager.items.count == 3)
    }

    @Test func addIngredients_emptyRecipe_addsNothing() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: []))
        #expect(manager.items.isEmpty)
    }

    @Test("Jam or stock the cook makes says so, and the shop's keeps its name", arguments: [
        ("strawberry jam (homemade)", "Homemade Strawberry Jam"), ("mango chutney (see recipe)", "Homemade Mango Chutney"),
        ("fresh mango chutney", "Fresh Mango Chutney"), ("strawberry jam", "Strawberry Jam"),
        ("chicken stock, preferably homemade", "Chicken Stock"), ("stock, preferably homemade", "Stock"), ("stock (homemade)", "Homemade Stock"),
    ] as [(String, String)])
    func addIngredients_madePreserve(written: String, listed: String) {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing(written, qty: 200, unit: "g")]))
        #expect(manager.items.map(\.name) == [listed])
    }

    @Test("Fresh pasta from a collection is the recipe page's line, however it's written")
    func addIngredients_freshPasta() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("gnocchi (fresh)", qty: 100, unit: "g"), ing("gnocchi (fresh, not dried or frozen)", qty: 100, unit: "g"), ing("fresh gnocchi", qty: 300, unit: "g"), ing("gnocchi", qty: 100, unit: "g")]))
        #expect(manager.items.map(\.name).sorted() == ["Fresh Gnocchi", "Gnocchi"])
        #expect(manager.items.first { $0.name == "Fresh Gnocchi" }?.quantity == 500)
    }

    @Test("Dried food from a collection is the recipe page's line, however it's written", arguments: [
        ("dried ginger", "tsp", "Ground Ginger"), ("dry ginger", "tsp", "Ground Ginger"), ("ginger, dry", "tsp", "Ground Ginger"),
        ("ginger, ground", "tsp", "Ground Ginger"), ("dried ginger", "g", "Dried Ginger"), ("fresh ginger", "g", "Fresh Ginger"),
        ("dry ginger", "ml", "Dry Ginger"), ("rosemary, dried and crushed", "tsp", "Dried Rosemary"),
        ("dried basil leaves", "tsp", "Dried Basil"), ("apricots, dried", "g", "Dried Apricots"),
        ("pickled ginger", "tbsp", "Pickled Ginger"), ("fresh or dried figs", "", "Fresh Or Dried Figs"),
        ("dried ginger (or 1 tbsp fresh)", "tsp", "Ground Ginger"), ("dried porcini, soaked and finely chopped", "g", "Dried Porcini"),
        // The page's name would drop the other food.
        ("dried apricots (or raisins)", "g", "Dried Apricots (Or Raisins)"),
        ("dried red chillies, 4", "", "Dried Red Chillies, 4"),
        // Or its kind.
        ("dried red chilli, crushed", "tsp", "Dried Red Chilli, Crushed"), ("dried chillies, flakes", "tsp", "Dried Chillies, Flakes"),
        ("dried ginger, ground", "g", "Ground Ginger"), ("dried mushrooms such as porcini", "g", "Dried Mushrooms Such As Porcini"),
        ("frozen figs, dried", "g", "Frozen Figs, Dried"),
        ("parsley, dried, to garnish", "tsp", "Dried Parsley"), ("dried-porcini", "g", "Dried-Porcini"),
        ("dried shiitake mushrooms, soaked, soaking water reserved", "g", "Dried Shiitake Mushrooms"),
    ] as [(String, String, String)])
    func addIngredients_driedFood(written: String, unit: String, listed: String) {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing(written, qty: 2, unit: unit)]))
        #expect(manager.items.map(\.name) == [listed])
    }

    @Test("A second food beside a dried one is its own line in a collection, as on the page", arguments: [
        ("dried ginger, garlic powder", "", ["Dried Ginger", "Garlic Powder"]), ("thyme, dried, salt", "tsp", ["Dried Thyme", "Salt"]),
        ("dried ginger, cloves", "g", ["Dried Ginger", "Cloves"]), ("dried mint, and 2 tbsp fresh", "tsp", ["Dried Mint", "Mint"]),
        ("ground ginger, 1 tbsp fresh", "tsp", ["Ground Ginger", "Ginger"]),
        ("dried mint plus 2 tbsp fresh", "tsp", ["Dried Mint", "Mint"]),
    ] as [(String, String, [String])])
    func addIngredients_foodBesideDried(written: String, unit: String, listed: [String]) {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing(written, qty: 2, unit: unit)]))
        #expect(manager.items.map(\.name).sorted() == listed.sorted())
    }

    @Test("A dried herb written two ways in a collection is one line")
    func addIngredients_driedHerbWrittenTwoWays() {
        let manager = makeManager()
        manager.addIngredients(from: [recipe(ingredients: [ing("dried thyme", unit: "tsp")]), recipe(ingredients: [ing("thyme, dried", unit: "tsp")])])
        #expect(manager.items.map(\.name) == ["Dried Thyme"])
    }

    // MARK: - Quantity conversion

    @Test func addIngredients_wholeQuantity_preserved() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Butter", qty: 3.0)]))
        let item = try #require(manager.items.first)
        #expect(item.quantity == 3)
    }

    @Test func addIngredients_fractionalQuantity_roundedToNearestInt() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Milk", qty: 1.5)]))
        let item = try #require(manager.items.first)
        #expect(item.quantity == 2)   // round(1.5) == 2
    }

    @Test func addIngredients_subHalfQuantity_floorCappedAtOne() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Vanilla", qty: 0.25)]))
        let item = try #require(manager.items.first)
        #expect(item.quantity == 1)   // max(1, round(0.25)) == 1
    }

    @Test func addIngredients_zeroQuantity_defaultsToOne() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Pinch of salt", qty: 0)]))
        let item = try #require(manager.items.first)
        #expect(item.quantity == 1)
    }

    // MARK: - Duplicate handling (ShoppingListManager merges by name)

    @Test func addIngredients_fromSameRecipeTwice_mergesQuantity() throws {
        let manager = makeManager()
        let r = recipe(ingredients: [ing("Flour", qty: 1.0)])
        manager.addIngredients(from: r)
        manager.addIngredients(from: r)

        #expect(manager.items.count == 1)
        let item = try #require(manager.items.first)
        #expect(item.quantity == 2)
    }

    @Test func addIngredients_sameIngredientTwoRecipes_merges() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(name: "Soup", ingredients: [ing("Carrot", qty: 2.0)]))
        manager.addIngredients(from: recipe(name: "Stew", ingredients: [ing("Carrot", qty: 3.0)]))

        #expect(manager.items.count == 1)
        let item = try #require(manager.items.first)
        #expect(item.quantity == 5)
    }

    // MARK: - Unit preservation (regression: merge dropped the unit → "flour 6" unitless)

    @Test func addIngredients_preservesUnit() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Flour", qty: 200, unit: "g")]))
        let item = try #require(manager.items.first)
        #expect(item.name == "Flour")
        #expect(item.unit == "g")
    }

    @Test func addIngredients_sameNameSameUnit_mergesAndKeepsUnit() throws {
        let manager = makeManager()
        manager.addIngredients(from: recipe(name: "Bread", ingredients: [ing("Flour", qty: 200, unit: "g")]))
        manager.addIngredients(from: recipe(name: "Cake",  ingredients: [ing("Flour", qty: 300, unit: "g")]))

        #expect(manager.items.count == 1)
        let item = try #require(manager.items.first)
        #expect(item.quantity == 500)
        #expect(item.unit == "g")
    }

    @Test func addIngredients_sameNameDifferentUnit_staysSeparate() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(name: "Bake",  ingredients: [ing("Flour", qty: 200, unit: "g")]))
        manager.addIngredients(from: recipe(name: "Sauce", ingredients: [ing("Flour", qty: 2,   unit: "cups")]))

        #expect(manager.items.count == 2)
        let units = Set(manager.items.map(\.unit))
        #expect(units == ["g", "cups"])
    }

    // MARK: - Check / uncheck

    @Test func newItems_areUnchecked() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Onion"), ing("Garlic")]))
        #expect(manager.items.allSatisfy { !$0.isChecked })
    }

    @Test func toggleItem_checksAndUnchecks() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Pepper")]))
        manager.toggleItem(at: 0)
        #expect(manager.items[0].isChecked)
        manager.toggleItem(at: 0)
        #expect(!manager.items[0].isChecked)
    }

    // MARK: - Delete

    @Test func deleteItem_removesFromList() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Salt"), ing("Pepper")]))
        manager.deleteItem(at: 0)
        #expect(manager.items.count == 1)
    }

    @Test func clearChecked_removesOnlyCheckedItems() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(ingredients: [ing("Salt"), ing("Pepper"), ing("Cumin")]))
        manager.toggleItem(at: 0)
        manager.clearChecked(ids: Set(manager.items.map(\.id)))
        #expect(manager.items.count == 2)
        #expect(manager.items.allSatisfy { !$0.isChecked })
    }

    // MARK: - Multiple recipes

    @Test func addIngredients_fromTwoRecipes_allPresent() {
        let manager = makeManager()
        manager.addIngredients(from: recipe(name: "Soup",  ingredients: [ing("Carrot"), ing("Celery")]))
        manager.addIngredients(from: recipe(name: "Salad", ingredients: [ing("Lettuce"), ing("Tomato")]))
        let names = Set(manager.items.map(\.name))
        #expect(names.isSuperset(of: ["Carrot", "Celery", "Lettuce", "Tomato"]))
    }

    // MARK: - Collection batch (addIngredients(from: [RecipeModel]))

    @Test("Batch add: all ingredients from every recipe appear in the list")
    func batchAdd_allIngredientsPresent() {
        let manager = makeManager()
        let r1 = recipe(name: "Soup",  ingredients: [ing("Carrot"), ing("Onion")])
        let r2 = recipe(name: "Salad", ingredients: [ing("Lettuce"), ing("Tomato")])

        manager.addIngredients(from: [r1, r2])

        let names = Set(manager.items.map(\.name))
        #expect(names == ["Carrot", "Onion", "Lettuce", "Tomato"])
    }

    @Test("Batch add: shared ingredient across recipes accumulates quantity")
    func batchAdd_sharedIngredient_accumulatesQuantity() throws {
        let manager = makeManager()
        let r1 = recipe(name: "Soup",  ingredients: [ing("Garlic", qty: 2)])
        let r2 = recipe(name: "Stew",  ingredients: [ing("Garlic", qty: 3)])

        manager.addIngredients(from: [r1, r2])

        #expect(manager.items.count == 1)
        let item = try #require(manager.items.first)
        #expect(item.quantity == 5)
    }

    /// Damaged amounts (ggg): the page scaled by its servings, a collection didn't.
    @Test("A collection buys for the servings saved with the recipe, as the recipe page does", arguments: [
        (current: 8, grams: 400), (current: 4, grams: 200), (current: 2, grams: 100),
    ])
    func batchAdd_scalesToSavedServings(current: Int, grams: Int) {
        let bread = TestFixtures.recipe(
            baseServings: 4, currentServings: current, ingredients: [ing("Flour", qty: 200, unit: "g")])
        let collection = makeManager()
        let page = makeManager()

        collection.addIngredients(from: [bread])
        _ = RecipeShoppingList.add(bread.ingredients, scaleFactor: bread.scaleFactor, to: page)

        #expect(collection.items.map { $0.quantity } == [grams])
        #expect(page.items.map { $0.quantity } == [grams])
        #expect(collection.items.map { $0.unit } == ["g"])
    }

    @Test("Batch add: each recipe scales by its own servings before shared foods add up")
    func batchAdd_scalesEachRecipeByItsOwnServings() {
        let manager = makeManager()
        let doubled = TestFixtures.recipe(
            baseServings: 4, currentServings: 8, ingredients: [ing("Flour", qty: 200, unit: "g")])
        let asWritten = TestFixtures.recipe(
            baseServings: 2, currentServings: 2, ingredients: [ing("Flour", qty: 100, unit: "g")])

        manager.addIngredients(from: [doubled, asWritten])

        #expect(manager.items.map { $0.quantity } == [500])
    }

    @Test("Batch add: empty recipe list is a no-op")
    func batchAdd_emptyList_noOp() {
        let manager = makeManager()
        manager.addIngredients(from: [])
        #expect(manager.items.isEmpty)
    }

    @Test("Batch add: single recipe behaves identically to the per-recipe overload")
    func batchAdd_singleRecipe_matchesPerRecipeOverload() {
        let managerA = makeManager()
        let managerB = makeManager()
        let r = recipe(ingredients: [ing("Flour", qty: 2), ing("Sugar", qty: 1)])

        managerA.addIngredients(from: r)
        managerB.addIngredients(from: [r])

        #expect(managerA.items.map(\.name).sorted() == managerB.items.map(\.name).sorted())
        #expect(managerA.items.map(\.quantity).sorted() == managerB.items.map(\.quantity).sorted())
    }

    // MARK: - Persistence

    @Test func addIngredients_persistsAcrossManagerRestart() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let storage = LocalStore(userDefaults: defaults)
        let shoppingListStore = InMemoryShoppingListStore()
        let first = ShoppingListManager(storage: storage, shoppingListStore: shoppingListStore)
        first.addIngredients(from: recipe(ingredients: [ing("Oats", qty: 2.0)]))

        let second = ShoppingListManager(storage: storage, shoppingListStore: shoppingListStore)
        #expect(second.items.count == 1)
        #expect(second.items.first?.name == "Oats")
        #expect(second.items.first?.quantity == 2)
    }
}
