import Testing
import XCTest
@testable import RecipeFinder

final class CategoryClassifierTests: XCTestCase {

    // MARK: - One category vocabulary

    func testEveryCatalogBrowseGroup_hasASpecificIcon() {
        for category in FoodsList.categories {
            XCTAssertNotEqual(CategoryClassifier.categoryIcon(for: category), "shippingbox.fill", category)
        }
    }

    func testNormalizedCategory_mapsCatalogAndLegacyNames() {
        XCTAssertEqual(CategoryClassifier.normalizedCategory("Grains & Bread", for: "bread"), "Grains & Pasta")
        XCTAssertEqual(CategoryClassifier.normalizedCategory("Condiments & Sauces", for: "ketchup"), "Sauces & Condiments")
        XCTAssertEqual(CategoryClassifier.normalizedCategory("Meat & Poultry", for: "chicken thighs"), "Poultry")
        XCTAssertEqual(CategoryClassifier.normalizedCategory("Meat & Poultry", for: "zzz"), "Meat")
        XCTAssertEqual(CategoryClassifier.normalizedCategory("Seafood", for: "salmon"), "Seafood")
        XCTAssertEqual(CategoryClassifier.normalizedCategory(nil, for: "beef"), "Meat")
    }

    func testEveryCatalogFood_filesUnderAKnownCategory() {
        for food in FoodsList.getAllFoods() {
            let category = CategoryClassifier.normalizedCategory(FoodsList.getCategoryForFood(food), for: food)
            XCTAssertTrue(CategoryClassifier.knownCategories.contains(category) || category == "Other", "\(food) → \(category)")
        }
    }

    // MARK: - Meat

    func testCategorize_beef_returnsMeat() {
        XCTAssertEqual(CategoryClassifier.categorize("beef"), "Meat")
    }

    func testCategorize_groundBeef_returnsMeat() {
        XCTAssertEqual(CategoryClassifier.categorize("ground beef"), "Meat")
    }

    func testCategorize_bacon_returnsMeat() {
        XCTAssertEqual(CategoryClassifier.categorize("bacon"), "Meat")
    }

    // MARK: - Poultry

    func testCategorize_chickenBreast_returnsPoultry() {
        XCTAssertEqual(CategoryClassifier.categorize("chicken breast"), "Poultry")
    }

    func testCategorize_turkey_returnsPoultry() {
        XCTAssertEqual(CategoryClassifier.categorize("turkey"), "Poultry")
    }

    // MARK: - Seafood

    func testCategorize_salmon_returnsSeafood() {
        XCTAssertEqual(CategoryClassifier.categorize("salmon"), "Seafood")
    }

    func testCategorize_shrimp_returnsSeafood() {
        XCTAssertEqual(CategoryClassifier.categorize("shrimp"), "Seafood")
    }

    // MARK: - Produce (Vegetables & Fruits)

    func testCategorize_tomato_returnsProduce() {
        XCTAssertEqual(CategoryClassifier.categorize("tomato"), "Produce")
    }

    func testCategorize_apple_returnsProduce() {
        XCTAssertEqual(CategoryClassifier.categorize("apple"), "Produce")
    }

    // MARK: - Dairy & Eggs

    func testCategorize_milk_returnsDairyEggs() {
        XCTAssertEqual(CategoryClassifier.categorize("milk"), "Dairy & Eggs")
    }

    func testCategorize_eggs_returnsDairyEggs() {
        XCTAssertEqual(CategoryClassifier.categorize("eggs"), "Dairy & Eggs")
    }

    // MARK: - Grains & Pasta

    func testCategorize_rice_returnsGrainsPasta() {
        XCTAssertEqual(CategoryClassifier.categorize("rice"), "Grains & Pasta")
    }

    func testCategorize_pasta_returnsGrainsPasta() {
        XCTAssertEqual(CategoryClassifier.categorize("pasta"), "Grains & Pasta")
    }

    // MARK: - Oils & Fats

    func testCategorize_oliveOil_returnsOilsFats() {
        XCTAssertEqual(CategoryClassifier.categorize("olive oil"), "Oils & Fats")
    }

    func testCategorize_butter_returnsOilsFats() {
        XCTAssertEqual(CategoryClassifier.categorize("butter"), "Oils & Fats")
    }

    // MARK: - Sauces & Condiments

    func testCategorize_soySauce_returnsSaucesCondiments() {
        XCTAssertEqual(CategoryClassifier.categorize("soy sauce"), "Sauces & Condiments")
    }

    func testCategorize_vinegar_returnsSaucesCondiments() {
        XCTAssertEqual(CategoryClassifier.categorize("balsamic vinegar"), "Sauces & Condiments")
    }

    // MARK: - Herbs & Spices

    func testCategorize_basil_returnsHerbsFreshSpices() {
        XCTAssertEqual(CategoryClassifier.categorize("basil"), "Herbs & Fresh Spices")
    }

    func testCategorize_blackPepper_returnsDriedSpices() {
        XCTAssertEqual(CategoryClassifier.categorize("black pepper"), "Dried Spices & Seasonings")
    }

    // MARK: - Sweeteners

    func testCategorize_honey_returnsSweeteners() {
        XCTAssertEqual(CategoryClassifier.categorize("honey"), "Sweeteners")
    }

    func testCategorize_sugar_returnsSweeteners() {
        XCTAssertEqual(CategoryClassifier.categorize("sugar"), "Sweeteners")
    }

    // MARK: - Bakery

    func testCategorize_bread_returnsBakery() {
        XCTAssertEqual(CategoryClassifier.categorize("bread"), "Bakery")
    }

    func testCategorize_croissant_returnsBakery() {
        XCTAssertEqual(CategoryClassifier.categorize("croissant"), "Bakery")
    }

    // MARK: - Frozen

    func testCategorize_frozenPeas_returnsFrozen() {
        XCTAssertEqual(CategoryClassifier.categorize("frozen peas"), "Frozen")
    }

    func testCategorize_iceCream_returnsFrozen() {
        XCTAssertEqual(CategoryClassifier.categorize("ice cream"), "Frozen")
    }

    // MARK: - Beverages

    func testCategorize_coffee_returnsBeverages() {
        XCTAssertEqual(CategoryClassifier.categorize("coffee"), "Beverages")
    }

    func testCategorize_juice_returnsBeverages() {
        XCTAssertEqual(CategoryClassifier.categorize("orange juice"), "Beverages")
    }

    // MARK: - Baking Supplies

    func testCategorize_bakingPowder_returnsBakingSupplies() {
        XCTAssertEqual(CategoryClassifier.categorize("baking powder"), "Baking Supplies")
    }

    func testCategorize_yeast_returnsBakingSupplies() {
        XCTAssertEqual(CategoryClassifier.categorize("yeast"), "Baking Supplies")
    }

    // MARK: - Canned & Jarred

    func testCategorize_cannedTomatoes_returnsCannedJarred() {
        XCTAssertEqual(CategoryClassifier.categorize("canned tomatoes"), "Canned & Jarred")
    }

    // MARK: - Fallback

    func testCategorize_unknownIngredient_returnsOther() {
        XCTAssertEqual(CategoryClassifier.categorize("xyzzy powder"), "Other")
    }

    // MARK: - Case insensitivity

    func testCategorize_uppercaseInput_returnsCorrectCategory() {
        XCTAssertEqual(CategoryClassifier.categorize("CHICKEN"), "Poultry")
    }

    func testCategorize_mixedCaseInput_returnsCorrectCategory() {
        XCTAssertEqual(CategoryClassifier.categorize("Olive Oil"), "Oils & Fats")
    }

    // MARK: - Caching (idempotency)

    func testCategorize_calledTwice_returnsSameResult() {
        let first = CategoryClassifier.categorize("salmon")
        let second = CategoryClassifier.categorize("salmon")
        XCTAssertEqual(first, second)
    }

}

@Suite("CategoryClassifier citrus juice")
struct CategoryClassifierCitrusTests {
    @Test("Cooking citrus juice is Produce; orange juice stays a Beverage")
    func citrusJuice() {
        #expect(CategoryClassifier.categorize("Lemon Juice") == "Produce")
        #expect(CategoryClassifier.categorize("lime juice") == "Produce")
        #expect(CategoryClassifier.categorize("orange juice") == "Beverages")
    }
}

/// The most specific (longest) matching keyword decides, so a short keyword in an earlier rule ("soda", "coconut",
/// "chicken") can't claim a compound that names its own aisle ("baking soda", "coconut milk", "chicken stock").
@Suite("CategoryClassifier most specific keyword")
struct CategoryClassifierSpecificityTests {
    @Test("A compound keyword beats a shorter one from an earlier rule", arguments: [
        ("Baking Soda", "Baking Supplies"),
        ("baking soda, optional", "Baking Supplies"),
        ("chicken stock", "Sauces & Condiments"),
        ("oyster sauce", "Sauces & Condiments"),
        ("fish sauce", "Sauces & Condiments"),
        ("red wine vinegar", "Sauces & Condiments"),
        ("tomato paste", "Sauces & Condiments"),
        ("sesame oil", "Oils & Fats"),
        ("coconut oil", "Oils & Fats"),
        ("red bell pepper, diced", "Produce"),
        ("green beans", "Produce"),
        ("oyster mushrooms", "Produce"),
        ("egg noodles", "Grains & Pasta"),
    ])
    func compoundWins(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("How it's sold (frozen, canned) still decides the aisle", arguments: [
        ("Frozen Chicken Breasts", "Frozen"),
        ("frozen green beans", "Frozen"),
        ("Canned Coconut Milk", "Canned & Jarred"),
        ("Canned Tuna", "Canned & Jarred"),
        ("canned chickpeas, drained", "Canned & Jarred"),
    ])
    func storageFormWins(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Ties and single words keep their aisle", arguments: [
        ("White Bread", "Bakery"),
        ("Whole Wheat Bread", "Bakery"),
        ("bread", "Bakery"),
        ("Lemon Juice", "Produce"),
        ("orange juice", "Beverages"),
        ("soda water", "Beverages"),
        ("coconut", "Produce"),
        ("milk", "Dairy & Eggs"),
    ])
    func tiesKeepAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }
    @Test("A note after the food doesn't decide its aisle", arguments: [
        ("salt, if using unsalted butter", "Dried Spices & Seasonings"),
        ("salt (0.75 tsp if using unsalted butter)", "Dried Spices & Seasonings"),
        ("lukewarm water, for dipping the rice paper", "Beverages"),
        ("flour for dusting the butter", "Grains & Pasta"),
    ])
    func noteIgnored(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("The last word names the food: a paste, a sauce or a bake", arguments: [
        ("hot red pepper paste", "Sauces & Condiments"),
        ("peanut butter cookies", "Bakery"),
        ("almond butter cookies", "Bakery"),
        ("cream cheese bagel buns", "Bakery"),
    ])
    func lastWordNamesFood(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Tins and coconut milk are in the tins aisle", arguments: [
        ("tinned tomatoes", "Canned & Jarred"),
        ("tin of chickpeas", "Canned & Jarred"),
        ("Coconut Milk", "Canned & Jarred"),
        ("full-fat coconut milk", "Canned & Jarred"),
        ("Coconut Cream", "Canned & Jarred"),
        ("condensed milk, or condensed coconut milk", "Dairy & Eggs"),
    ])
    func tinsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Review 2026-11-28: rolls, tin equipment, baking pastes and UK spellings", arguments: [
        ("spring rolls", "Other"),
        ("rice paper rolls", "Grains & Pasta"),
        ("cake tin, greased", "Other"),
        ("tin foil", "Other"),
        ("vanilla bean paste", "Baking Supplies"),
        ("almond paste", "Baking Supplies"),
        ("vanilla extract, for the cake", "Baking Supplies"),
        ("chilli powder, for raita", "Dried Spices & Seasonings"),
        ("full-fat yoghurt", "Dairy & Eggs"),
        ("oil, for the rice", "Oils & Fats"),
        ("agar agar powder", "Baking Supplies"),
        ("tin chopped tomatoes", "Canned & Jarred"),
    ])
    func reviewCases(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Review 2026-11-28: a tin with no food is equipment; a tin of food is canned", arguments: [
        ("20cm springform tin", "Other"),
        ("square tin, lined", "Other"),
        ("pie tin", "Other"),
        ("2 x 20cm sandwich tins", "Other"),
        ("swiss roll tin", "Other"),
        ("900g bread tin", "Other"),
        ("1 tin", "Other"),
        ("sardines in a tin", "Canned & Jarred"),
        ("chopped tomatoes, 2 tins", "Canned & Jarred"),
        ("chickpeas (1 x 400g tin)", "Canned & Jarred"),
        ("1 x 400g tin coconut milk", "Canned & Jarred"),
        ("chopped tomatoes 400g tin", "Canned & Jarred"),
        ("(400g) tin chopped tomatoes", "Canned & Jarred"),
    ])
    func tinWithoutFoodIsEquipment(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Review 2026-11-28: a prep note doesn't make food frozen or canned", arguments: [
        ("butter, frozen and grated", "Oils & Fats"),
        ("raspberries, plus frozen ones to serve", "Produce"),
        ("prawns, frozen, peeled", "Frozen"),
        ("peas (frozen)", "Frozen"),
        ("sweetcorn, canned", "Canned & Jarred"),
        ("sweetcorn, tinned and drained", "Canned & Jarred"),
        ("chickpeas (one 400g tin)", "Canned & Jarred"),
        ("chickpeas (1 large tin)", "Canned & Jarred"),
        ("tuna, tinned in olive oil", "Canned & Jarred"),
        ("prawns, peeled and frozen", "Frozen"),
        ("spinach, frozen and defrosted", "Frozen"),
    ])
    func prepNoteIsNotHowItsSold(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A pickled food is a jar, not the fresh food it's made from", arguments: [
        ("Pickled Onions", "Canned & Jarred"), ("Arabic Pickled Onions", "Canned & Jarred"),
        ("Pickled Garlic", "Canned & Jarred"), ("Pickled Red Bell Peppers", "Canned & Jarred"),
        ("Small Red Pickled Onions", "Canned & Jarred"), ("Pickled Jalapeños", "Canned & Jarred"), ("Pickled Beetroot", "Canned & Jarred"),
        ("Pickled Cucumbers", "Canned & Jarred"), ("Pickled Gherkin", "Canned & Jarred"), ("Pickled Cornichons", "Canned & Jarred"),
        ("pickled gherkins, finely chopped", "Canned & Jarred"),
        ("Pickled Ginger", "Sauces & Condiments"), ("Pickled Chilli Sauce", "Sauces & Condiments"),
        ("Chicken with Pickled Onions", "Poultry"), ("Ham and Pickled Onions", "Meat"),
        ("onions, for the pickled salad", "Produce"),
        // A jar keeps a year: food that spoils in days never borrows that because something in it is pickled.
        ("Chicken & Pickled Onion", "Poultry"), ("Chicken Plus Pickled Onions", "Poultry"),
        ("Pickled Pepper Cream Cheese", "Dairy & Eggs"), ("Pickled Anchovies", "Seafood"), ("Pickled Fish", "Seafood"),
        ("Pickled Herring", "Seafood"), ("Herring", "Seafood"),
        // No keyword knows these, so they stay without an aisle and without a date.
        ("Pickled Rollmops", "Other"), ("Pickled Cockles", "Other"), ("Pickled Tongue", "Other"), ("Pickled Sandwich", "Other"),
        ("Homemade Pickled Onions", "Produce"), ("Fridge Pickled Onions", "Produce"), ("Leftover Pickled Onions", "Produce"),
        ("Falafel Wrap Pickled Onions", "Produce"),
        ("Pickled Onion Sandwich", "Produce"), ("Quick Pickled Cucumber", "Produce"), ("Salad & Pickled Onions", "Produce"),
        ("Salad Plus Pickled Onions", "Produce"), ("Salad with Pickled Onions", "Produce"),
        ("Pickled Samphire", "Canned & Jarred"), ("Pickled Vegetables", "Canned & Jarred"),
        ("Pickled Mixed Vegetables", "Canned & Jarred"), ("Mixed Pickled Vegetables", "Canned & Jarred"),
        ("Sweet Pickled Onions", "Canned & Jarred"), ("Drained Pickled Gherkins", "Canned & Jarred"),
        ("Japanese Pickled Cucumber", "Canned & Jarred"), ("Korean Pickled Radish", "Canned & Jarred"),
        ("Japanese Pickled Ginger", "Sauces & Condiments"),
        ("Pickled Cocktail Gherkins", "Canned & Jarred"), ("Pickled Onions and Gherkins", "Canned & Jarred"),
        ("Pickled Pork and Vegetables", "Meat"), ("Pickled Herring and Gherkins", "Seafood"),
        ("Korean Pickled Beef with Vegetables", "Meat"), ("Pickled Cockles and Samphire", "Seafood"),
        ("Samphire", "Other"), ("Homemade Pickled Vegetables", "Produce"), ("Quick Pickled Vegetables", "Produce"),
        ("Pickled Dill Gherkins", "Canned & Jarred"), ("Pickled Sandwich Gherkins", "Canned & Jarred"),
        ("Pickled Onions or Gherkins", "Canned & Jarred"), ("Pickled Silverskin Onions and Gherkins", "Canned & Jarred"),
        ("Pickled Red and Green Peppers", "Canned & Jarred"), ("Pickled Jalapeños and Onions", "Canned & Jarred"),
        ("Pickled Gherkins and Onions", "Canned & Jarred"), ("Pickled Green Beans and Gherkins", "Canned & Jarred"),
        ("Pickled Olives and Onions", "Canned & Jarred"), ("Pickled Hot and Sour Cucumbers", "Canned & Jarred"),
        ("Pickled Silverskins and Gherkins", "Canned & Jarred"), ("Pickled Capers and Gherkins", "Canned & Jarred"),
        ("Pickled Dill and Gherkins", "Canned & Jarred"), ("Pickled Cumin and Gherkins", "Canned & Jarred"),
        ("Pickled Vegetables (not homemade)", "Canned & Jarred"),
        ("Pickled Onions, homemade", "Produce"), ("Korean Pickled Radish (home-made)", "Produce"),
        ("Pickled Vegetables (homemade)", "Produce"),
    ])
    func pickledFoodIsAJar(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A note after a pickled food that says it isn't the shop's jar, or names more food, ends the jar's year", arguments: [
        ("pickled onions, leftover", "Produce"), ("Pickled Onions (leftover)", "Produce"), ("pickled onions, leftovers from Sunday", "Produce"),
        ("pickled onions, left over", "Produce"), ("pickled onions, drained, leftover", "Produce"), ("pickled onions, leftover, drained", "Produce"),
        ("pickled onions, cockles", "Produce"), ("pickled onions, and cockles", "Produce"), ("pickled onions & cockles", "Produce"),
        ("pickled onions, plus cockles", "Produce"), ("pickled onions, with herring", "Produce"), ("pickled onions (chopped eel)", "Produce"),
        ("pickled onions, or cockles", "Produce"), ("pickled onions, or fresh", "Produce"), ("pickled onions, freshly made", "Produce"),
        ("pickled onions, make your own", "Produce"), ("pickled onions (see recipe below)", "Produce"), ("pickled onions, opened", "Produce"),
        ("pickled onions, overnight", "Produce"), ("pickled onions, for 30 minutes", "Produce"), ("pickled onions, sliced for 1 hour", "Produce"),
        ("pickled onions, to eat in 2 days", "Produce"), ("pickled onions, such as cockles", "Produce"), ("pickled vegetables, leftover", "Produce"),
        ("pickled gherkins, cockles", "Seafood"), ("pickled samphire, opened", "Produce"), ("pickled peppers, leftover", "Produce"),
        ("pickled peppers, cockles", "Seafood"), ("pickled onions for 30 minutes", "Produce"), ("pickled onions if leftover", "Produce"),
        ("pickled onions, drained if left over", "Produce"), ("pickled onions, for 30min", "Produce"), ("pickled onions, 24h", "Produce"),
        ("pickled onions, for 2 hrs", "Produce"), ("pickled onions, 2days", "Produce"), ("pickled onions, not shop-bought", "Produce"),
        ("pickled onions, not from a jar", "Produce"), ("pickled onions, if you make your own", "Produce"),
        ("pickled onions, to make ahead", "Produce"), ("pickled onions, to be made the evening before", "Produce"),
        ("pickled onions, to keep chilled", "Produce"), ("pickled onions, to serve; cockles", "Produce"), ("pickled onions, such as eggs", "Produce"),
        ("pickled onions, such as prepared yesterday", "Produce"), ("pickled onions, to serve fresh", "Produce"),
        ("pickled onions, to refrigerate", "Produce"), ("pickled onions, to serve once opened", "Produce"), ("pickled onions, reserved", "Produce"),
        ("pickled vegetables, chopped chicken", "Poultry"), ("pickled vegetables, raw prawns", "Seafood"),
        ("onions, pickled, to serve leftover", "Produce"), ("onions, pickled, to keep in the fridge", "Produce"),
        ("pickled onions, drained if leftover", "Produce"), ("pickled onions, to keep in the fridge", "Produce"),
    ])
    func aNoteEndsTheJarsYear(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A note on how to prepare, serve or buy the jar keeps it a jar", arguments: [
        "Arabic pickled onions, to serve", "pickled gherkins, finely chopped, optional", "pickled onions (200g), drained", "pickled onions (1 jar)",
        "pickled onions, sliced, for the burgers", "pickled onions, sliced for the burgers", "pickled onions, to serve with chicken",
        "pickled beetroot, cut into wedges", "pickled beetroot, halved or quartered", "pickled jalapeños, well drained", "pickled onions, drained if you like",
        "pickled jalapeños, plus extra to serve", "pickled jalapeños, plus 2 tbsp brine", "pickled gherkins, with their vinegar",
        "pickled onions, shop-bought", "pickled onions, from a jar", "pickled vegetables (not homemade)", "pickled onions, red",
        "pickled gherkins, or cornichons", "pickled gherkins (cornichons)", "pickled gherkins, sliced lengthways", "pickled onions, rinsed & drained",
        "pickled vegetables, such as carrots and radishes",
        "pickled onions, patted dry", "pickled onions, undrained", "pickled jalapeños, divided",
        "pickled gherkins, sliced into rounds", "pickled gherkins, thickly sliced", "pickled gherkins, very finely chopped", "pickled gherkins, cut in half",
        "pickled carrots, julienned", "pickled garlic, minced", "pickled onions, sliced thin", "pickled peppers, deseeded and sliced",
        "pickled onions, as needed", "pickled onions, as garnish", "pickled jalapeños, brine reserved", "pickled gherkins, or capers",
        "pickled onions, unopened", "pickled gherkins, about 6", "pickled beetroot, cut into strips", "pickled cabbage, shredded",
    ])
    func aNoteOnTheJarKeepsIt(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Canned & Jarred")
    }

    @Test("Food typed with \"pickled\" after it is the jar too", arguments: [
        "vegetables, pickled", "Vegetables (pickled)", "samphire, pickled, drained", "gherkins, pickled", "mixed vegetables, pickled",
        "Onions, Pickled", "onions (pickled)", "200g onions, pickled", "jalapeños, pickled and sliced", "chillies, pickled",
        "onions, pickled, to serve with chicken", "Chinese Pickled Vegetables", "Indian Pickled Limes", "Polish Pickled Cucumbers",
        "Turkish Pickled Peppers", "Pickled Peppers", "peppers, pickled", "onions, pickled (1 jar)",
        "red onions, pickled", "red cabbage, pickled, optional", "1 jar of onions, pickled", "onions, pickled, for the burgers",
        "onions, pickled, drained and sliced", "onions, pickled (200 g)", "baby sweet onions, pickled",
    ])
    func pickledAfterTheFoodIsAJar(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Canned & Jarred")
    }

    @Test("Food the cook pickles, or meat and fish with it, isn't a jar", arguments: [
        ("onions, pickled or fresh", "Produce"), ("onions, pickled, or fresh", "Produce"), ("onions, pickled (homemade)", "Produce"),
        ("onions, pickled (see recipe below)", "Produce"), ("onions, sliced and pickled", "Produce"),
        ("cucumber, pickled in vinegar", "Produce"), ("fresh onions, pickled", "Produce"), ("fridge onions, pickled", "Produce"),
        ("leftover onions, pickled", "Produce"), ("quick onions, pickled", "Produce"), ("homemade vegetables, pickled", "Produce"),
        ("onion sandwich, pickled", "Produce"), ("onions, not pickled", "Produce"), ("onions, pickled, with herring", "Produce"),
        ("onions, pickled, herring", "Produce"), ("Pickled Pepper Steak", "Meat"), ("pepper, pickled, with cockles", "Seafood"),
        ("onions, pickled, leftover", "Produce"), ("onions, pickled, freshly made", "Produce"), ("onions, pickled, make your own", "Produce"),
        ("onions, pickled, overnight", "Produce"), ("onions, pickled, cockles", "Produce"), ("onions, pickled, served with cockles", "Produce"),
        ("onions, pickled, and cockles", "Produce"), ("onions, pickled, plus cockles", "Produce"), ("onions, pickled (chopped eel)", "Produce"),
        ("onions, pickled, for 30 minutes", "Produce"), ("onions, pickled (for 1 hour)", "Produce"), ("onions, pickled for a week", "Produce"),
        ("onions, pickled, to eat in 2 days", "Produce"),
        ("raw onions, pickled", "Produce"), ("cooked onions, pickled", "Produce"), ("my own onions, pickled", "Produce"),
        ("freshly sliced onions, pickled", "Produce"), ("stuffed vegetables, pickled", "Other"), ("eel vegetables, pickled", "Other"),
        ("cockle onions, pickled", "Produce"), ("Chinese Pickled Eel Vegetables", "Other"), ("Polish Pickled Cockles Cucumber", "Produce"),
        ("herring, pickled", "Seafood"), ("chicken and vegetables, pickled", "Poultry"), ("cockles, pickled", "Other"),
        ("Chinese Pickled Pork", "Meat"), ("eggs, pickled", "Dairy & Eggs"),
    ])
    func pickledByTheCookIsNoJar(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Pickled vegetables the cook made or opened sit with the vegetables, whichever way they're typed", arguments: [
        "homemade pickled peppers", "Home-Made Pickled Peppers", "home made pickled gherkins", "pickled peppers, homemade",
        "pickled gherkins (homemade)", "pickled vegetables, homemade", "homemade pickled vegetables", "homemade pickled onions",
        "homemade sweet pickled peppers", "200g homemade pickled peppers", "1 jar homemade pickled gherkins",
        "leftover pickled peppers", "opened pickled gherkins", "quick pickled peppers", "fridge pickled vegetables", "my own pickled peppers",
        "peppers, pickled, opened", "peppers, pickled, leftover", "gherkins, pickled, homemade", "vegetables, pickled (homemade)",
        "homemade peppers, pickled", "homemade vegetables, pickled", "peppers, pickled or fresh", "peppers, pickled in vinegar",
        "red peppers, pickled for 30 minutes", "gherkins, pickled, opened yesterday",
        "homemade pickled peppers, to serve with chicken", "pickled gherkins, opened, for the beef burgers",
    ])
    func pickledAtHomeOrOpenedIsAVegetable(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("Homemade or opened pickled peppers and gherkins are vegetables, whatever they're named with", arguments: [
        ("homemade pickled peppers and onions", "Produce"), ("homemade pickled peppers & carrots", "Produce"),
        ("pickled peppers and onions, opened", "Produce"), ("leftover pickled gherkins and peppers", "Produce"),
        ("pickled peppers opened", "Produce"), ("pickled peppers homemade", "Produce"), ("pickled peppers left over", "Produce"),
        ("pickled gherkins opened yesterday", "Produce"), ("pickled vegetables made at home", "Produce"),
        ("spicy homemade pickled peppers", "Produce"), ("homemade spicy pickled gherkins", "Produce"),
        ("mum's pickled peppers", "Produce"), ("our pickled peppers", "Produce"), ("2 tbsp homemade pickled peppers", "Produce"),
        ("homemade pickled peppers and cockles", "Seafood"), ("homemade pickled gherkins and cockles", "Seafood"),
        ("homemade pickled peppers and prawns", "Seafood"), ("homemade pickled gherkins and chicken", "Poultry"),
        ("homemade pickled eggs and peppers", "Produce"), ("pickled eggs and peppers", "Produce"),
        ("homemade pickled peppers and eggs", "Produce"),
        ("homemade pickled red pepper and halloumi", "Produce"),
        ("spicy pickled peppers, opened", "Produce"), ("2 cups homemade pickled peppers", "Produce"),
        ("homemade pickled peppers and onions and cockles", "Seafood"), ("spicy pickled peppers", "Dried Spices & Seasonings"),
        // Food that isn't a jar, and the spice, keep their own aisle.
        ("pickled red peppers and roasted potatoes", "Produce"), ("pickled chilli peppers and avocado", "Produce"),
        ("homemade pickled gherkins and eggs", "Dairy & Eggs"),
        ("pickled onions with cucumber", "Produce"), ("pickled carrots and cabbage", "Produce"),
        ("pickled peppers and onions", "Canned & Jarred"), ("pickled peppers not opened", "Dried Spices & Seasonings"),
        ("pepper, homemade pickled onions", "Dried Spices & Seasonings"),
        ("black pepper, for the homemade pickled onions", "Dried Spices & Seasonings"),
        ("chicken and homemade pickled peppers", "Poultry"), ("homemade pickled pepper and beef stew", "Meat"),
    ])
    func homemadePickledPairKeepsForDays(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Pickles a line calls homemade or opened are vegetables, whatever other words are on it", arguments: [
        ("mom's pickled peppers", "Produce"), ("nan's pickled peppers", "Produce"), ("mums pickled gherkins", "Produce"),
        ("a few homemade pickled peppers", "Produce"), ("1 heaped tbsp homemade pickled peppers", "Produce"),
        ("homemade pickled peppers drained", "Produce"), ("homemade pickled peppers in the fridge", "Produce"),
        ("pickled peppers already opened", "Produce"), ("pickled gherkins opened last week", "Produce"),
        ("homemade pickled peppers and olives", "Produce"), ("homemade pickled peppers and rice", "Produce"),
        ("homemade pickled peppers and ginger", "Produce"), ("crunchy homemade pickled vegetables", "Produce"),
        ("a few peppers, pickled, homemade", "Produce"), ("garlicky, homemade pickled peppers", "Produce"),
        ("homemade pickled ginger", "Produce"), ("homemade pickled pepper in olive oil", "Produce"),
        ("pickled samphire already opened", "Produce"), ("mum's pickled ginger drained", "Produce"),
        ("homemade pickled peppers and rice and cockles", "Seafood"), ("crunchy homemade pickled peppers and prawns", "Seafood"),
        ("homemade pickled ginger & salmon", "Seafood"), ("homemade pickled ginger + prawns", "Seafood"),
        ("homemade pickled pepper slices", "Produce"), ("homemade pickled ginger 100g", "Produce"), ("homemade pickled ginger for sushi", "Produce"),
        ("homemade hot and spicy pickled peppers", "Produce"), ("tomatoes and homemade pickled peppers", "Produce"),
        ("grandad's pickled peppers", "Produce"), ("a few home-pickled peppers", "Produce"), ("our favourite pickled peppers", "Produce"),
        ("crunchy pickled peppers, for 2 days", "Produce"),
        ("pickled ginger, for homemade sushi", "Sauces & Condiments"), ("pickled ginger, to serve with fresh tuna", "Sauces & Condiments"),
        ("Newman's Own pickled peppers", "Dried Spices & Seasonings"), ("pickled peppers haven't been opened", "Dried Spices & Seasonings"),
        ("pickled ginger, made by Yutaka", "Sauces & Condiments"), ("pickled ginger, refrigerate after opening", "Sauces & Condiments"),
        ("pickled ginger, keep refrigerated", "Sauces & Condiments"), ("unopened pickled peppers, left in the cupboard", "Dried Spices & Seasonings"),
        ("salt and homemade pickled peppers", "Dried Spices & Seasonings"), ("olive oil peppers, pickled, opened", "Oils & Fats"),
        ("pepper, pickled onion crisps, homemade", "Dried Spices & Seasonings"),
        // A shop's jar, another food first, and a snack named for a pickle keep their own aisle.
        ("own brand pickled peppers", "Dried Spices & Seasonings"), ("pickled peppers made in Italy", "Dried Spices & Seasonings"),
        ("crunchy pickled peppers, never opened", "Dried Spices & Seasonings"), ("crunchy pickled peppers", "Dried Spices & Seasonings"),
        ("rice with homemade pickled peppers", "Dried Spices & Seasonings"), ("salt for homemade pickled peppers", "Dried Spices & Seasonings"),
        ("pickled ginger", "Sauces & Condiments"), ("crunchy homemade pickled peppers, frozen", "Frozen"),
        ("pickled pepper crisps, opened", "Dried Spices & Seasonings"),
    ])
    func homemadeOrOpenedPicklesAreVegetablesByDefault(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Meat, fish, a dish and the spice keep their own aisle beside homemade pickles", arguments: [
        ("homemade pickled peppers, chopped chicken", "Poultry"), ("homemade pickled herring", "Seafood"), ("homemade pickled pork", "Meat"),
        ("homemade pickled eggs", "Dairy & Eggs"), ("homemade pickled pepper steak", "Meat"), ("homemade pickled cockles", "Other"),
        ("homemade pickled gherkins, ready to eat, prawns", "Seafood"), ("homemade pickled peppers, left to drain, tuna", "Seafood"),
        ("homemade pickled gherkins, to stuff with prawns", "Seafood"), ("pickled peppers, opened, for 2, diced chicken", "Poultry"),
        ("homemade pickled vegetables, sea bass", "Seafood"), ("peppers, pickled, sea bass", "Seafood"),
        ("homemade pickled vegetables, cockles", "Seafood"), ("gherkins, pickled, opened, tongue", "Meat"),
        ("homemade pickled gherkins (for chicken)", "Produce"), ("homemade pickled cheese & vegetables", "Dairy & Eggs"),
        ("stuffed pickled gherkins", "Other"), ("peppers, not pickled", "Dried Spices & Seasonings"),
        ("pepper, pickled onions", "Dried Spices & Seasonings"), ("vegetables, pickled eggs", "Dairy & Eggs"),
        ("chicken, pickled peppers, homemade", "Poultry"), ("pepper, ground", "Dried Spices & Seasonings"),
        ("pickled peppers, not homemade", "Canned & Jarred"),
        ("peppers, pickled, drained", "Canned & Jarred"), ("gherkins, pickled, sliced", "Canned & Jarred"),
    ])
    func foodBesideHomemadePicklesKeepsItsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Dried, ground and crushed chillies sit with the dried spices", arguments: [
        "Crushed Red Chilli Flakes", "Chilli Flakes", "red chili flakes, optional", "Garlic and Chilli Flakes",
        "Crushed Chillies", "Crushed Red Chillies", "Ground Chilli", "Dried Red Chillies", "Whole Dried Red Chillies",
        "Dry Red Chillies", "Dry Chillies", "Kashmiri Chillies", "Kashmiri Red Chillies", "Ground Red Chilli",
        "Chilli Threads", "Gochugaru", "Pul Biber",
    ])
    func driedChilliesAreSpices(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dried Spices & Seasonings")
    }

    @Test("A fresh chilli called a pepper sits with the vegetables", arguments: [
        "Serrano Pepper", "serrano peppers, finely chopped", "Jalapeño Pepper", "Jalapeno Peppers", "Large Jalapenos",
        "Green Chili Pepper", "Green Chilli Pepper", "fresh chilli peppers, cut into chunks", "Red Chile Peppers",
        "Habanero Pepper", "Poblano Peppers", "Scotch Bonnet", "Scotch Bonnets", "Scotch Bonnet Peppers",
        "Jalapeño or Serrano Pepper", "serrano pepper or green chilli, minced", "red chillies, washed and dried",
        "Chilli and Dried Mushrooms",
    ])
    func freshChilliPeppersAreProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("A fresh pepper known by its kind sits with the vegetables", arguments: [
        "Padron Peppers", "Padrón Peppers", "padron peppers, rinsed and dried", "Anaheim Peppers", "Banana Pepper", "Ghost Pepper",
        "Shishito Peppers", "Romano Peppers", "Sweet Pointed Peppers", "Sweet Pepper", "Sweet Peppers", "Orange Pepper",
        "Mini Peppers", "Mixed Peppers", "Cherry Peppers", "Cubanelle Pepper", "Fresno Pepper", "Hungarian Wax Pepper",
        "Thai Peppers", "Bird's Eye Peppers", "Friggitelli Peppers", "Carolina Reaper Pepper", "Naga Peppers", "Rainbow Peppers",
        "Baby Peppers", "Hatch Peppers", "Ramiro Peppers", "Friggitello Pepper", "Snack Peppers", "Snacking Peppers",
        "Sweet Palermo Peppers", "Assorted Peppers", "Tricolour Peppers", "mixed coloured peppers", "Purple Pepper",
        "Scorpion Pepper", "red chilli, freshly crushed",
    ])
    func freshPepperKindsAreProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("A pepper kind sold dried, and a pepper that is the spice, sit with the dried spices", arguments: [
        "Ghost Pepper Powder", "Ghost Pepper Flakes", "Dried Ghost Peppers", "Anaheim Peppers, dried", "Ground Fresno Pepper",
        "Smoked Sweet Pepper", "Orange Pepper Seasoning", "Lemon Pepper", "Long Pepper", "Sichuan Pepper", "Cracked Pepper",
        "Mixed Peppercorns", "Cayenne Pepper", "Hot Pepper", "Mixed Pepper Grinder", "Rainbow Pepper Mill",
        "mixed pepper, freshly ground", "mixed pepper (freshly cracked)", "freshly milled mixed pepper", "Cracked Mixed Pepper",
        "Orange Pepper Rub", "Orange Pepper Blend", "Ghost Pepper Spice Mix",
    ])
    func driedPepperKindsAreSpices(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dried Spices & Seasonings")
    }

    @Test("A fresh pepper named for its shape or where it's from sits with the vegetables", arguments: [
        "Long Peppers", "long peppers, sliced", "Turkish Peppers", "Italian Peppers", "Italian Pepper", "Pimento Peppers", "Pimento Pepper",
        "Bullhorn Peppers", "Bull's Horn Peppers", "Bull’s Horn Pepper", "mixed sliced peppers", "Sweet Chopped Peppers",
        "Mixed Diced Pepper", "long sliced peppers", "Pimiento Peppers",
    ])
    func freshPepperShapesAreProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("A long or Turkish pepper sold dried sits with the dried spices", arguments: [
        "Long Pepper", "long pepper, ground", "Ground Long Peppers", "Dried Long Peppers", "Turkish Pepper", "Turkish Pepper Flakes",
        "Dried Turkish Peppers", "Italian Pepper Seasoning", "Italian Peppers, dried", "Italian pepper, coarsely ground", "mixed sliced peppers, dried", "Sliced Black Pepper",
    ])
    func driedPepperShapesAreSpices(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dried Spices & Seasonings")
    }

    @Test("Piquillo and Peppadew peppers are sold in a jar", arguments: [
        "Piquillo Peppers", "Piquillo Pepper", "Peppadew Peppers", "Peppadew Pepper", "mild Peppadew peppers", "piquillo peppers, drained",
        "sliced Peppadew peppers", "Pickled Peppadew Peppers", "Roasted Piquillo Peppers", "jar of piquillo peppers", "Peppadew peppers (jar)",
        "400g Peppadew Sweet Peppers", "piquillo peppers, to serve", "Peppadew Piquanté Peppers", "Peppadew Mild Piquante Peppers", "Pickled Long Peppers and Onions",
    ])
    func jarredPepperKindsAreJars(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Canned & Jarred")
    }

    @Test("A jarred kind of pepper that's fresh, opened, filled or beside another food isn't the jar", arguments: [
        ("Fresh Piquillo Peppers", "Produce"), ("Peppadew peppers, opened", "Produce"), ("leftover piquillo peppers", "Produce"),
        ("Homemade Piquillo Peppers", "Produce"), ("piquillo peppers, grilled", "Produce"), ("Stuffed Peppadew Peppers", "Produce"), ("Peppadew Peppers and Feta", "Dairy & Eggs"),
        ("Peppadew peppers stuffed with cheese", "Dairy & Eggs"), ("Chicken with Peppadew Peppers", "Poultry"),
        ("Piquillo Pepper Sauce", "Sauces & Condiments"), ("Dried Piquillo Peppers", "Dried Spices & Seasonings"),
        ("Frozen Piquillo Peppers", "Frozen"), ("romano peppers or piquillo peppers", "Produce"), ("Sweet Peppers and Peppadew Peppers", "Produce"),
        ("padron peppers & piquillo", "Produce"), ("jalapeño or peppadew", "Produce"), ("scotch bonnet with peppadew", "Produce"),
        ("romano/piquillo peppers", "Produce"), ("Sweet Peppers & Peppadew", "Produce"), ("Peppadew Sweet Pepper Salad", "Produce"), ("raw piquillo peppers", "Produce"),
        ("piquillo peppers, fried", "Produce"), ("piquillo peppers, or romano peppers", "Produce"),
    ])
    func jarredPepperKindsOutOfTheJar(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A corno di toro, cowhorn or frying pepper, and one that's stuffed, sits with the vegetables", arguments: [
        "Corno di Toro", "Corno di Toro Peppers", "Corno di Toro Pepper", "red corno di toro peppers, sliced", "Cowhorn Peppers", "Cowhorn Pepper",
        "Long Thin Peppers", "1 long thin pepper, sliced", "long and thin peppers", "long thin green peppers", "long red peppers", "Italian Frying Peppers", "Frying Peppers", "Stuffed Peppers", "Peppadew Stuffed Peppers",
        "Pimiento", "Pimientos", "pimiento verde",
    ])
    func moreFreshPepperShapesAreProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("Peppadew and piquillo named without the word pepper, and pimientos said to come in a jar, are the jar", arguments: [
        "Peppadew", "Peppadews", "Piquillo", "Piquillos", "sliced Peppadew", "mild Peppadew", "Peppadew, drained", "jar of Peppadew", "jar of Peppadews",
        "jar of pimientos", "pimientos (jar)", "4 oz jar diced pimientos, drained", "jar of pimento peppers", "2 jars pimientos",
        "Pickled Peppadew", "pickled sliced Peppadew and onions", "pickled corno di toro",
    ])
    func jarredPeppersByNameAloneAreJars(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Canned & Jarred")
    }

    @Test("A pepper named without the word pepper gives way to the food it's in, and to how it's sold", arguments: [
        ("Peppadew, opened", "Produce"), ("Stuffed Peppadew", "Produce"), ("fresh piquillo", "Produce"), ("leftover Peppadews", "Produce"),
        ("Dried Piquillo", "Dried Spices & Seasonings"), ("Dried Corno di Toro", "Dried Spices & Seasonings"), ("long thin pepper, dried", "Dried Spices & Seasonings"),
        ("Peppadew Hummus", "Sauces & Condiments"), ("Peppadew Sauce", "Sauces & Condiments"), ("Peppadew Cheese", "Dairy & Eggs"),
        ("Pimiento Cheese", "Dairy & Eggs"), ("Peppadew and Feta", "Dairy & Eggs"), ("Chicken with Peppadew", "Poultry"),
        ("chicken and corno di toro", "Poultry"), ("Frozen Corno di Toro Peppers", "Frozen"), ("jarred pimientos", "Canned & Jarred"),
        ("Stuffed Pepper Seasoning", "Dried Spices & Seasonings"),
        ("jar of pimientos, opened", "Produce"), ("jar of corno di toro and pimientos", "Produce"),
        ("6 pimiento peppers, to fill 2 jars", "Produce"), ("1kg pimientos for jars", "Produce"),
        ("Piquillos, stuffed with cod", "Seafood"), ("Peppadews (stuffed with tuna)", "Seafood"), ("corno di toro, stuffed with chicken", "Poultry"),
        ("Peppadew Burger", "Meat"), ("cockles and Peppadew", "Seafood"), ("rice with pimientos", "Grains & Pasta"),
        ("pickled Peppadew and spinach", "Produce"), ("pickled stuffed Peppadew", "Produce"), ("pickled pimientos and mango", "Produce"), ("roasted corno di toro with honey", "Produce"),
    ])
    func peppersByNameAloneGiveWay(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A vegetable stuffed or filled with meat or fish, said in a note, files with the meat or fish", arguments: [
        ("piquillo peppers, stuffed with cod", "Seafood"), ("romano peppers, stuffed with chicken", "Poultry"),
        ("Romano Peppers (stuffed with lamb)", "Meat"), ("red peppers, halved and stuffed with beef", "Meat"),
        ("jalapeños, filled with prawns", "Seafood"), ("stuffed peppers, chicken and rice", "Poultry"),
        ("mushrooms, stems removed, stuffed with crab", "Seafood"), ("courgettes, stuffed with sausage", "Meat"),
        ("romano peppers, stuffed with ham & prawns", "Seafood"), ("romano peppers - stuffed with chicken", "Poultry"),
        ("peppers, stuffed with chicken", "Poultry"), ("4 peppers (stuffed with cod)", "Seafood"), ("romano peppers, chicken-stuffed", "Poultry"),
        ("romano peppers, stuffed with chicken and vegetables", "Poultry"), ("romano peppers, stuffed with chicken and prawns", "Seafood"),
        ("romano peppers, stuffed with meat", "Meat"), ("romano peppers, stuffed with tuna in oil", "Seafood"),
    ])
    func vegetableStuffedWithMeatInItsNoteIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A vegetable to be stuffed later, stuffed without meat, or served with meat is still a vegetable", arguments: [
        "romano peppers, to be stuffed with chicken", "romano peppers, to stuff with cod", "romano peppers, halved, for stuffing with lamb",
        "romano peppers, ready to be filled with chicken", "romano peppers, stuffed with spinach", "stuffed peppers, to serve with chicken",
        "stuffed peppers, for the chicken", "romano peppers, sliced", "romano peppers, stuffed",
        "romano peppers, stuffed with goat's cheese", "romano peppers, stuffed with oyster mushrooms", "romano peppers, stuffed with vegan mince",
        "romano peppers, stuffed with rice, served with chicken", "romano peppers, stuffed with rice, serve with chicken",
        "romano peppers, stuffed with rice - to serve with chicken", "romano peppers, not stuffed, chicken", "romano peppers, will be stuffed with chicken",
        "romano peppers, stuffed with rice, no chicken", "romano peppers, stuffed with soya mince", "romano peppers, stuffed with vegetable mince",
    ])
    func vegetableNotYetStuffedWithMeatIsProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("A food named after an animal files with the food, not the animal's meat", arguments: [
        ("goat's cheese", "Dairy & Eggs"), ("soft goat’s cheese", "Dairy & Eggs"), ("Goat's Cheese Log", "Dairy & Eggs"),
        ("goat's cheese, crumbled", "Dairy & Eggs"), ("goat's milk cheese", "Dairy & Eggs"), ("goat milk cheese", "Dairy & Eggs"),
        ("150 g crumbled goats' cheese", "Dairy & Eggs"), ("goat's curd", "Dairy & Eggs"), ("goat curd", "Dairy & Eggs"), ("goat's butter", "Oils & Fats"),
        ("duck eggs", "Dairy & Eggs"), ("duck egg, beaten", "Dairy & Eggs"), ("duck eggs - 6", "Dairy & Eggs"), ("2 duck eggs, at room temperature", "Dairy & Eggs"), ("quail's eggs", "Dairy & Eggs"), ("quails’ eggs", "Dairy & Eggs"),
        ("hard boiled quail eggs, optional", "Dairy & Eggs"), ("goose egg yolks", "Dairy & Eggs"), ("salted goat butter", "Oils & Fats"),
        ("lamb's lettuce", "Produce"), ("Lamb’s Lettuce, washed", "Produce"), ("1 bag lamb's lettuce leaves", "Produce"), ("lambs lettuce 80g", "Produce"), ("lamb lettuce", "Produce"),
        ("beef tomatoes", "Produce"), ("1 large beef tomato, sliced", "Produce"), ("crab apples", "Produce"), ("crab apple (halved)", "Produce"),
    ] as [(String, String)])
    func foodNamedAfterAnAnimalIsTheFood(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A seasoning, cheese, butter, pepper, mushroom or berry named after an animal files with its own kind", arguments: [
        ("chicken seasoning", "Dried Spices & Seasonings"), ("1 tbsp jerk chicken seasoning", "Dried Spices & Seasonings"),
        ("Cajun Chicken Seasoning Mix", "Dried Spices & Seasonings"), ("beef seasoning", "Dried Spices & Seasonings"), ("1½ tsp lamb seasoning", "Dried Spices & Seasonings"),
        ("pork seasoning", "Dried Spices & Seasonings"), ("seafood seasonings", "Dried Spices & Seasonings"), ("2 sachets of turkey seasoning", "Dried Spices & Seasonings"), ("steak seasoning", "Dried Spices & Seasonings"),
        ("fish seasoning", "Dried Spices & Seasonings"), ("chicken seasoning, to taste", "Dried Spices & Seasonings"), ("chicken salt", "Dried Spices & Seasonings"),
        ("goat's gouda", "Dairy & Eggs"), ("goat's brie, sliced", "Dairy & Eggs"), ("goat’s milk cheddar", "Dairy & Eggs"), ("goat's milk feta cheese", "Dairy & Eggs"), ("mature goat's cheddar, grated", "Dairy & Eggs"),
        ("goat's camembert", "Dairy & Eggs"), ("goat's halloumi", "Dairy & Eggs"), ("goat's mozzarella", "Dairy & Eggs"),
        ("goat's cream", "Dairy & Eggs"), ("250g goat's butter", "Oils & Fats"), ("goat's butter, softened", "Oils & Fats"), ("50g unsalted goat's butter, melted", "Oils & Fats"),
        ("goat´s cheese", "Dairy & Eggs"), ("goat`s cheese", "Dairy & Eggs"), ("lamb´s lettuce", "Produce"),
        ("goat horn peppers", "Produce"), ("2 red goat horn peppers, sliced", "Produce"), ("goat's horn peppers", "Produce"), ("turkey tail mushrooms", "Produce"),
        ("pickled goat horn peppers", "Canned & Jarred"), ("dried goat horn peppers", "Dried Spices & Seasonings"), ("fresh goose berries", "Other"),
        ("chicken of the woods", "Produce"), ("chicken-of-the-woods mushrooms, sliced", "Produce"), ("goose berries", "Other"),
        ("1 pack of chicken seasoning", "Dried Spices & Seasonings"), ("1 teaspoon chicken seasoning", "Dried Spices & Seasonings"), ("bbq chicken seasoning", "Dried Spices & Seasonings"),
        ("chicken seasoning powder", "Dried Spices & Seasonings"), ("goat milk cheddar", "Dairy & Eggs"), ("smoked goat's gouda", "Dairy & Eggs"), ("organic goat's butter", "Oils & Fats"),
        ("organic turkey tail mushrooms", "Produce"), ("sweet goat horn peppers", "Produce"), ("red goose berries", "Other"), ("goose berry", "Other"),
    ] as [(String, String)])
    func moreFoodNamedAfterAnAnimalIsTheFood(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Meat with a seasoning, cheese, butter, peppers, mushrooms or berries stays with the meat", arguments: [
        ("chicken, seasoning", "Poultry"), ("chicken and seasoning", "Poultry"), ("chicken thighs, chicken seasoning", "Poultry"), ("chicken thighs seasoning", "Poultry"),
        ("500g chicken seasoning to taste", "Poultry"), ("chicken seasoning to taste", "Poultry"), ("chicken seasoning, diced", "Poultry"), ("2 steak seasoning", "Meat"),
        ("4 large chicken seasoning", "Poultry"), ("1 kg roast chicken seasoning", "Poultry"), ("500g pork seasoning", "Meat"), ("roast beef seasoning", "Meat"),
        ("500g fried fish seasoning", "Seafood"), ("1 organic chicken seasoning", "Poultry"), ("200g chicken salt", "Poultry"),
        ("skinless chicken seasoning", "Poultry"), ("chicken and salt", "Poultry"), ("chicken salt and pepper", "Poultry"), ("roast chicken salt", "Poultry"),
        ("steak seasoning and lamb", "Meat"), ("diced goat feta", "Meat"), ("goat feta curry", "Meat"), ("goat, feta", "Meat"), ("goat gouda", "Meat"),
        ("250g goat butter", "Meat"), ("goat's butter and lamb", "Meat"), ("goat and peppers", "Meat"), ("goat peppers", "Meat"), ("turkey tail", "Poultry"),
        ("turkey tails and mushrooms", "Poultry"), ("turkey mushrooms", "Poultry"), ("goose, berries", "Poultry"), ("goose and berries", "Poultry"), ("chicken eggs", "Poultry"),
        ("diced goats feta", "Meat"), ("chicken salt to taste", "Poultry"), ("diced goat's cheese", "Meat"),
    ] as [(String, String)])
    func meatBesideMoreFoodNamedAfterAnAnimalIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("The animal's meat, a dish of it, and meat beside a food named after an animal stay with the meat", arguments: [
        ("goat", "Meat"), ("goat's meat", "Meat"), ("goat, yoghurt-marinated", "Meat"), ("goat curry with goat's cheese", "Meat"),
        ("goat butter masala", "Meat"), ("goat's cheese and lamb", "Meat"), ("goat's cheese with bacon", "Meat"), ("goat's cheese and chicken", "Poultry"),
        ("chicken breasts, stuffed with goat's cheese", "Poultry"), ("duck eggs and chicken", "Poultry"), ("duck, eggs reserved", "Poultry"),
        ("chicken egg rolls", "Poultry"), ("roast duck eggs", "Poultry"), ("scotch quail eggs", "Poultry"),
        ("lamb's liver", "Meat"), ("lamb lettuce wraps", "Meat"), ("lamb in lettuce cups", "Meat"), ("diced lamb lettuce", "Meat"), ("lamb, lettuce", "Meat"),
        ("beef tomato stew", "Meat"), ("beef tomato and onion", "Meat"), ("minced beef tomatoes", "Meat"), ("beef, tomatoes", "Meat"),
        ("beef tomatoes, stuffed with beef mince", "Meat"), ("goat's cheese and pheasant", "Meat"), ("goat's cheese, spinach lasagna", "Meat"),
        ("homemade goat's butter", "Meat"), ("salt beef tomatoes", "Meat"), ("beef - tomatoes", "Meat"), ("goat - butter", "Meat"),
        ("duck - eggs", "Poultry"), ("skinless duck egg", "Poultry"), ("duck eggs, haggis", "Poultry"), ("whole chicken eggs", "Poultry"),
        ("soft shell crab apple", "Seafood"), ("salt crab apples", "Seafood"), ("canned quail eggs", "Canned & Jarred"), ("goat's cheese 200gprosciutto", "Meat"),
        ("crab apples 2prawns", "Seafood"), ("goat curd, hard", "Meat"), ("crab apple salad", "Seafood"), ("crab, apple", "Seafood"),
    ] as [(String, String)])
    func meatBesideAFoodNamedAfterAnAnimalIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Peppers stuffed, or to be stuffed, are the vegetable, not the spice", arguments: [
        "peppers, stuffed with rice", "4 peppers (stuffed with spinach)", "peppers, halved and stuffed", "peppers, filled with couscous",
        "peppers, to be stuffed with chicken", "peppers, for stuffing", "peppers, to stuff", "peppers stuffed with rice",
        "peppers, for the filling", "peppers, to fill",
    ])
    func peppersStuffedInTheirNoteAreProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("A spice beside stuffing, and dried peppers, stay with the spices", arguments: [
        "black pepper, for the stuffing", "pepper, for stuffing", "dried peppers, for stuffing", "ground peppers, for stuffing",
        "Sichuan peppers, for stuffing", "salt and peppers, for stuffing", "jar of peppers, stuffed", "peppers, to serve with stuffed chicken", "peppers",
    ])
    func spiceForStuffingStaysASpice(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dried Spices & Seasonings")
    }

    @Test("A kind of fresh pepper with syrup, oil or salt sits with the vegetables, however the line joins them", arguments: [
        "long thin peppers with treacle", "romano peppers + agave nectar", "long thin peppers with golden syrup and salt",
        "piquillo peppers w/ honey", "romano peppers with honey and olive oil", "padron peppers with olive oil and sea salt",
        "padron peppers & sea salt flakes", "chillies with olive oil", "romano peppers with golden syrup, sliced", "jalapeños with treacle",
    ])
    func freshPepperWithCupboardFlavoursIsProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("A pepper beside more food, in a jar, or dried keeps the aisle that food, jar or spice has", arguments: [
        ("ground Thai peppers and salt", "Dried Spices & Seasonings"), ("jar of piquillo peppers with olive oil", "Oils & Fats"),
        ("dried Thai peppers with olive oil and salt", "Oils & Fats"), ("black pepper and olive oil", "Dried Spices & Seasonings"),
        ("sweet peppers and olive oil dressing", "Oils & Fats"), ("sweet pepper and salt", "Dried Spices & Seasonings"),
        ("homemade pickled peppers with olive oil, with cod", "Seafood"), ("pickled chillies with sugar", "Canned & Jarred"),
    ])
    func pepperBesideMoreKeepsThatAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fruit and vegetables with oil, syrup, salt, vinegar or soy sauce sit with the produce, however the line joins them", arguments: [
        "carrots with honey and olive oil", "tomatoes with olive oil", "carrots + agave nectar", "carrots and olive oil", "spinach with olive oil",
        "tomatoes w/ sea salt flakes", "tomatoes with basil and olive oil", "bell peppers with garlic and olive oil", "potatoes with salt",
        "carrots with olive oil and balsamic vinegar", "romano peppers with soy sauce", "romano peppers brushed with oil", "apples with black pepper",
        "tomatoes, halved, with olive oil", "carrots and parsnips with honey and olive oil",
        "oyster mushrooms with olive oil", "potatoes with duck fat", "roast potatoes with duck fat and sea salt",
    ])
    func produceWithCupboardFlavoursIsProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("Raw meat or fish after the oil on a vegetable's line sits with the meat or fish", arguments: [
        ("carrots with olive oil and chicken", "Poultry"), ("tomatoes with olive oil with cod", "Seafood"), ("carrots + olive oil + chicken", "Poultry"),
        ("potatoes with duck fat and bacon", "Meat"), ("mushrooms with soy sauce and beef", "Meat"), ("garlic with olive oil and prawns", "Seafood"),
        ("garlic and olive oil chicken", "Poultry"), ("carrots, sliced, with olive oil and chicken", "Poultry"), ("carrots with olive oil or chicken", "Poultry"),
        ("asparagus spears with olive oil and salmon", "Seafood"), ("peppers with olive oil and chicken", "Poultry"), ("carrots with honey and chicken", "Poultry"),
        ("carrots with olive oil and eel", "Seafood"), ("onions with olive oil and lamb shoulder", "Meat"),
        ("carrots with olive oil or cod fillets", "Seafood"), ("garlic & olive oil cod fillets", "Seafood"), ("carrots with olive oil to taste and chicken", "Poultry"),
        ("carrots with olive oil and ready to cook prawns", "Seafood"), ("carrots, peeled and sliced, with olive oil and chicken", "Poultry"),
        ("ginger with soy sauce and salmon", "Seafood"), ("basil with olive oil and chicken", "Poultry"),
    ])
    func meatAfterTheOilIsTheMeat(name: String, expected: String) throws {
        #expect(CategoryClassifier.categorize(name) == expected)
        // The list files it by its buy name, which drops what's after a comma.
        guard !name.contains(",") else { return }
        let item = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 500, unit: "g", name: name)))
        #expect(CategoryClassifier.categorize(item.name) == expected, "\(item.name)")
    }

    @Test("Raw meat or fish sits with the meat or fish after the oil or soy sauce on any food, or on none", arguments: [
        ("sweetcorn with olive oil and chicken", "Poultry"), ("mixed veg with olive oil and chicken", "Poultry"), ("olives with olive oil and chicken", "Poultry"),
        ("salad with olive oil and salmon", "Seafood"), ("rice with olive oil and chicken", "Poultry"), ("chickpeas with olive oil and chorizo", "Meat"),
        ("noodles with soy sauce and beef", "Meat"), ("bread with olive oil and ham", "Meat"),
        ("olive oil and chicken", "Poultry"), ("olive oil & prawns", "Seafood"), ("soy sauce and salmon", "Seafood"), ("balsamic vinegar and lamb", "Meat"),
        ("olive oil with prawns", "Seafood"), ("soy sauce with salmon", "Seafood"), ("olive oil chicken", "Poultry"),
        ("sea salt or salmon", "Seafood"), ("sweetcorn, drained, with olive oil and chicken", "Poultry"), ("mushroom mix with olive oil and prawns", "Seafood"),
        ("salad mix with olive oil and chicken", "Poultry"), ("with soy sauce and chicken", "Poultry"), ("noodles with soy sauce and beef mince 5% fat", "Meat"),
        ("broccoli with soy sauce and beef noodles", "Meat"), ("carrots with olive oil and chicken on noodles", "Poultry"),
    ])
    func meatAfterTheOilOnAnyFoodIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Raw meat or fish joined to a flavour by or, on or nothing sits with the meat or fish", arguments: [
        ("tomatoes & balsamic vinegar chicken sausages", "Poultry"), ("ginger with soy sauce on cod fillets", "Seafood"),
        ("chilli with sea salt flakes or salmon", "Seafood"), ("carrots with duck fat or crab", "Seafood"), ("carrots with soy sauce prawns", "Seafood"),
        ("carrots with honey or chicken", "Poultry"), ("carrots with honey roast ham", "Meat"),
        ("carrots with honey or soy sauce chicken", "Poultry"), ("carrots with soy sauce and chicken paprika thighs", "Poultry"),
        ("chicken paprika thighs", "Poultry"), ("chicken pepper thighs", "Poultry"), ("beef chilli mince", "Meat"),
    ])
    func meatJoinedToAFlavourIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Raw meat or fish after any sauce or paste sits with the meat or fish", arguments: [
        ("noodles with fish sauce and prawns", "Seafood"), ("broccoli with oyster sauce and beef", "Meat"), ("rice with curry paste and chicken", "Poultry"),
        ("noodles with fish sauce prawns", "Seafood"), ("rice with oyster sauce or prawns", "Seafood"), ("rice with oyster sauce on salmon", "Seafood"),
        ("rice with sweet chilli sauce and prawns", "Seafood"), ("rice with black bean sauce and beef", "Meat"), ("rice with hot sauce and chicken", "Poultry"),
        ("pasta with tomato sauce and beef mince", "Meat"), ("pasta with tomato paste and beef mince", "Meat"),
        ("oyster sauce and beef", "Meat"), ("fish sauce and prawns", "Seafood"), ("curry paste with chicken", "Poultry"), ("hoisin sauce and duck", "Poultry"),
        ("oyster sauce beef", "Meat"), ("curry paste or chicken", "Poultry"), ("noodles with soy sauce and chicken in oyster sauce", "Poultry"),
        ("rice with olive oil and chicken in black bean sauce", "Poultry"),
        ("carrots with oyster sauce and chicken", "Poultry"), ("sweet chilli sauce with chicken breasts", "Poultry"), ("sweet chilli sauce with raw king prawns", "Seafood"),
        ("noodles with fish sauces and raw prawns", "Seafood"), ("rice with curry pastes and chicken", "Poultry"), ("fish curry paste prawns", "Seafood"),
        ("noodles in oyster sauce & king prawns", "Seafood"), ("vegetables in black bean sauce with chicken", "Poultry"),
    ] as [(String, String)])
    func meatAfterAnySauceIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Raw meat or fish in a list with oil, honey, salt or a sauce sits with the meat or fish", arguments: [
        ("olive oil, garlic and prawns", "Seafood"), ("rice, olive oil and chicken", "Poultry"), ("noodles, soy sauce and beef", "Meat"),
        ("olive oil, garlic, and prawns", "Seafood"), ("olive oil, garlic, prawns", "Seafood"), ("olive oil, garlic & prawns", "Seafood"),
        ("rice, soy sauce, ginger and salmon", "Seafood"), ("olive oil, lemon or cod fillets", "Seafood"), ("rice, oyster sauce and beef mince", "Meat"),
        ("olive oil, extra virgin, garlic and prawns", "Seafood"), ("olive oil (extra virgin), garlic and prawns", "Seafood"),
        ("rice, olive oil and chicken (diced)", "Poultry"), ("rice, olive oil and chicken, for the curry", "Poultry"), ("rice; olive oil; chicken", "Poultry"),
        ("tomatoes with basil, olive oil and prawns", "Seafood"), ("carrots, onions with olive oil and chicken", "Poultry"),
        ("olive oil, prawns and garlic", "Seafood"), ("2 tbsp olive oil, 1 onion, 500g chicken thighs", "Poultry"), ("honey, mustard and ham", "Meat"),
        ("carrots, olive oil and chicken", "Poultry"), ("rice, sliced peppers, soy sauce and chicken", "Poultry"),
        ("olive oil, mixed veg and chicken", "Poultry"), ("olive oil, garlic, mixed veg and prawns", "Seafood"), ("olive oil, salad, prawns", "Seafood"),
        ("rice, olive oil (light, garlic and prawns", "Seafood"),
    ] as [(String, String)])
    func meatInAListWithAFlavourIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A list with no raw meat, a note, a jar or a packet naming some is no meat", arguments: [
        "olive oil, garlic and chicken stock", "rice, olive oil and oyster mushrooms", "olive oil, garlic and prawn crackers", "rice, soy sauce and fish sauce",
        "olive oil, great with garlic and prawns", "balsamic vinegar, good with beef and lamb", "olive oil, garlic and lemon, for the chicken",
        "noodles, soy sauce and peppers, to serve with chicken", "rice, olive oil and peppers, served with chicken", "tomato sauce, basil and beef",
        "instant noodles, soy sauce and beef", "crisps, sea salt and bacon", "noodles, soy sauce and chicken flavour", "noodles, chicken and soy sauce flavour",
        "jar of olives, olive oil and anchovies", "olive oil, garlic and vegan chicken", "olive oil (good for garlic, chicken and fish)", "salt, beef", "rice, olive oil and frozen prawns",
        "mint sauce, perfect with lamb, beef and pork", "olive oil, mild, ideal with fish, chicken and salads", "rice, olive oil and peppers, to serve with chicken, salmon or beef",
        "olive oil, onion, chicken or vegetable stock", "rice, soy sauce, chicken or vegetable stock cube",
        "200g rice, 2 cloves garlic, 1 tbsp fish, soy or oyster sauce", "200g rice, 2 tbsp soy sauce, 500ml chicken, beef or vegetable stock",
        "soy sauce (stir fries, rice, prawns)", "noodles, soy sauce, in chicken broth", "rice, soy sauce, on chicken and prawns", "rice, soy sauce, served on prawns and lemon",
        "noodles, chicken and soy sauce flavoured", "noodles, chicken and soy sauce flavor", "noodles, chicken and soy sauce flavored",
        "olive oil, garlic, goat's cheese", "worcestershire sauce, contains anchovies and barley",
    ])
    func listNamingNoRawMeatIsNoMeat(name: String) {
        #expect(!["Meat", "Poultry", "Seafood"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("Raw meat or fish in a list of three foods or more sits with the meat or fish, with no oil or sauce needed", arguments: [
        ("pasta, mustard and bacon", "Meat"), ("ketchup, onions and beef burgers", "Meat"), ("rice, prawns and peas", "Seafood"),
        ("white wine, garlic, mussels", "Seafood"), ("rice, peas, chicken", "Poultry"), ("lentils, carrots & bacon", "Meat"), ("pasta; peas; salmon", "Seafood"),
        ("rice, 200g prawns, 1 onion", "Seafood"), ("rice, 1 onion, diced, 500g chicken thighs", "Poultry"), ("coconut milk, rice and chicken", "Poultry"),
        ("beer, onions and beef", "Meat"), ("pesto, pasta and salmon", "Seafood"), ("flour, eggs or chicken", "Poultry"), ("bread, lettuce and ham", "Meat"),
        ("mustard, olive oil and chicken", "Poultry"), ("ketchup, soy sauce and beef", "Meat"), ("passata, onions, beef mince", "Meat"),
        ("rice, peas, chicken and prawns", "Seafood"), ("rice, prawns and peas, for the curry", "Seafood"),
        ("ground beef, or pork/chicken", "Meat"), ("rice, noodles, chicken", "Poultry"), ("pasta, tomatoes, beef", "Meat"), ("garlic, 500ml stock, bacon", "Meat"),
        ("stock, onions, chicken", "Poultry"), ("noodles, onions, stock, prawns", "Seafood"), ("rice, stock, chicken, peas", "Poultry"),
        ("olive oil, garlic, 500ml stock, chicken", "Poultry"), ("pizza, garlic, olive oil, chicken", "Poultry"), ("ramen, soy sauce, prawns", "Seafood"),
        ("olive oil, garlic, poultry, such as chicken", "Poultry"),
    ] as [(String, String)])
    func meatInAListOfFoodsIsTheMeat(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fewer than three foods, a packet, or a list with no raw meat is no meat", arguments: [
        "rice, prawns", "rice, cooked, prawns", "pasta, bacon", "rice, peas and chicken stock", "rice, peas and oyster mushrooms", "rice, peas, vegan chicken",
        "pasta, peas and frozen prawns", "rice, chicken flavour, peas", "bread, perfect with ham, cheese and tomato", "rice, good with peas, chicken and prawns",
        "pot noodle, chicken, mushroom", "ramen, chicken, egg", "ravioli, beef, tomato", "pasta bake, chicken, tomato", "pie, peas, ham", "lasagna, beef, tomato",
        "rice, peas, chicken soup", "rice, peas, beef gravy",
        "pasta sauce, tomato, beef", "pie, chicken and mushroom", "jar of pesto, basil and chicken", "instant rice, chicken, peas",
        "garlic, 1 onion, beans, kidney, 400g", "2 cloves garlic, 1 onion, cheese, goat's, 100g", "garlic, 1 onion, 200g mushrooms, such as oyster",
        "garlic, 500ml stock, chicken or vegetable, 500ml", "rice, 1 stock cube, chicken, 10g", "garlic, 1 onion, 200g ravioli, beef",
        "rice, peas, to serve with chicken", "wine, dry, goes with fish, chicken and pork",
    ])
    func listOfFoodsNamingNoRawMeatIsNoMeat(name: String) {
        #expect(!["Meat", "Poultry", "Seafood"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("A sauce alone, a jar, or a food that only names the meat after its sauce, is no meat", arguments: [
        "tomato sauce and beef", "tomato sauce with beef", "noodles with fish sauce", "fish sauce and oyster sauce", "rice with shrimp paste", "rice with crab paste",
        "rice with chicken tikka paste", "noodles with oyster sauce and chicken stock", "noodles with oyster sauce and oyster mushrooms",
        "noodles with fish sauce and prawn crackers", "rice with curry paste to serve with chicken", "rice with curry paste for the chicken",
        "instant noodles with oyster sauce and beef", "jar of curry paste and chicken", "curry paste for chicken",
        "curry sauce with olive oil and beef", "beans in tomato sauce and sausages", "oyster sauce with oyster extract", "noodles with oyster sauce and chicken flavour",
        "rice with curry paste and pork floss",
    ])
    func sauceOrFoodNamingMeatIsNoMeat(name: String) {
        #expect(!["Meat", "Poultry", "Seafood"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("A jar, or a food that only names the meat after its flavour, is no meat", arguments: [
        "tomato sauce with olive oil and beef", "pasta sauce with olive oil and beef", "olive tapenade with olive oil and anchovies",
        "dressing with olive oil and anchovies", "crackers with olive oil and prawns", "chilli oil with crispy prawns", "instant noodles with soy sauce and beef",
        "salsa with olive oil and beef", "vinaigrette with olive oil and anchovies", "pretzels with sea salt flakes and bacon",
        "crisps with sea salt flakes and bacon", "bean dip with olive oil and beef", "marinade with soy sauce and beef", "gravy granules with olive oil and beef", "soy sauce and beef jerky",
        "olive oil and pork scratchings", "carrots with soy sauce for chicken", "carrots with olive oil for the chicken", "rice with olive oil to serve with chicken",
        "carrots with soy sauce or chicken stock", "carrots with duck fat potatoes", "olive oil and chicken stock", "olive oil and goose fat",
        "soy sauce and oyster sauce", "olive oil and oyster mushrooms", "olive oil and vegan chicken", "olive oil on chicken", "olive oil and tofu steaks", "olive oil to fry chicken", "vegetable oil for chicken", "jar of olives with olive oil and anchovies",
    ])
    func jarOrFoodNamingMeatIsNoMeat(name: String) {
        #expect(!["Meat", "Poultry", "Seafood"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("A food named after meat or fish, or what they're served with, is no meat after the oil", arguments: [
        "carrots with olive oil and chicken stock", "carrots with olive oil and chicken seasoning", "carrots with olive oil and oyster mushrooms",
        "tomatoes with olive oil and beef tomatoes", "tomatoes with olive oil and oyster sauce", "carrots with olive oil and vegan chicken",
        "potatoes with duck fat", "carrots with olive oil to serve with chicken", "tomatoes with olive oil and tinned tuna",
        "jar of artichokes with olive oil and anchovies", "tomatoes with olive oil and frozen prawns", "tomatoes with olive oil and goat's cheese",
        "potatoes with olive oil and goose fat", "potatoes with olive oil and beef dripping", "carrots with olive oil and chicken rub",
        "carrots with olive oil and beef gravy granules", "potatoes with olive oil and bacon jam", "broccoli with sesame oil and prawn crackers",
    ])
    func namedAfterMeatAfterTheOilIsNoMeat(name: String) {
        #expect(!["Meat", "Poultry", "Seafood"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("Fruit and vegetables beside more food, in a jar, or naming a seasoning keep the aisle that has", arguments: [
        ("tomatoes with olive oil, with cod", "Seafood"), ("jar of artichokes with olive oil", "Oils & Fats"), ("garlic and salt", "Dried Spices & Seasonings"),
        ("dried thyme with olive oil", "Oils & Fats"), ("carrots and olive oil dressing", "Oils & Fats"), ("olive oil with lemon", "Oils & Fats"),
        ("lemon and olive oil", "Oils & Fats"), ("sun-dried tomatoes with olive oil", "Oils & Fats"),
        ("sundried tomatoes with olive oil", "Oils & Fats"), ("artichokes with olive oil, in a jar", "Oils & Fats"), ("tomatoes with olive oil (jar)", "Oils & Fats"),
    ])
    func produceBesideMoreKeepsThatAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A kind of fresh pepper with honey, syrup or sugar sits with the vegetables", arguments: [
        "long thin peppers with honey", "romano peppers with maple syrup", "padron peppers and honey", "banana peppers & honey",
        "sweet peppers - honey", "honey roasted romano peppers", "long peppers with honey", "Turkish peppers with brown sugar",
        "stuffed peppers with honey", "roasted mini peppers drizzled with honey",
    ])
    func freshPepperWithHoneyIsProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("Honey named for a pepper, and a dried or ground pepper with honey, stay in the cupboard", arguments: [
        ("ghost pepper honey", "Sweeteners"), ("honey with ghost peppers", "Sweeteners"), ("honey for the romano peppers", "Sweeteners"),
        ("black pepper with honey", "Dried Spices & Seasonings"), ("dried banana peppers with honey", "Dried Spices & Seasonings"),
        ("long pepper with honey", "Dried Spices & Seasonings"), ("sweet pepper and honey sauce", "Sauces & Condiments"),
    ])
    func cupboardPepperWithHoneyStaysThere(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A food made with a kind of pepper keeps its aisle", arguments: [
        ("Chicken with Banana Peppers", "Poultry"), ("Ghost Pepper Sauce", "Sauces & Condiments"),
        ("Ghost Pepper Cheddar", "Dairy & Eggs"), ("Sweet Pepper Hummus", "Sauces & Condiments"),
        ("Frozen Mixed Peppers", "Frozen"), ("Pickled Banana Peppers", "Canned & Jarred"), ("Banana", "Produce"),
        ("Orange and Pepper", "Dried Spices & Seasonings"),
    ])
    func foodsWithPepperKindsKeepTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A chilli or pepper sold dried sits with the dried spices", arguments: [
        "Crushed Red Chilli Pepper", "Chinese Dried Chilli Peppers", "Ground Jalapeño Pepper", "Chilli Pepper Flakes",
        "Serrano Pepper Powder", "Dried Scotch Bonnet Peppers", "Kashmiri Chilli Peppers", "dried whole red chillies",
        "Dried Bird's Eye Chillies", "Dried Red Chile", "Dried Jalapeños", "Cayenne Pepper", "Aleppo Pepper",
        "Black Pepper", "Pepper", "Salt and Pepper", "Green Chilli and Black Pepper", "Chilli Pepper Seasoning",
        "Chilli Pepper, dried", "Chilli Peppers (dried)", "red chillies, dried", "red chillies, dried and crushed",
        "chili pepper, ground", "Smoked Chilli Pepper", "Pasilla Chile Pepper", "Aleppo Chilli Pepper",
        "Powdered Chilli Pepper", "Flaked Chilli Pepper", "Dehydrated Chilli Peppers", "Crushed Chile Pepper",
        "Chilli Pepper Threads", "Dried Thai Chilli", "Dry Jalapeño", "Chilli and Pepper",
    ])
    func driedPeppersAreSpices(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dried Spices & Seasonings")
    }

    @Test("A food made with a chilli pepper keeps its aisle", arguments: [
        ("Chicken with Jalapeño Peppers", "Poultry"), ("Scotch Bonnet Chicken", "Poultry"), ("Serrano Ham", "Meat"),
        ("Scotch Bonnet Sauce", "Sauces & Condiments"), ("Chilli Pepper Paste", "Sauces & Condiments"),
        ("Frozen Chilli Peppers", "Frozen"), ("Pickled Jalapeno Peppers", "Canned & Jarred"),
        ("Pickled Jalapenos", "Canned & Jarred"), ("Pickled Scotch Bonnets", "Canned & Jarred"),
        ("Jalapeno Cheddar", "Dairy & Eggs"), ("Jalapeño Cheddar", "Dairy & Eggs"), ("Jalapeno Mayo", "Sauces & Condiments"),
        ("Scotch Bonnet Ketchup", "Sauces & Condiments"), ("Scotch Bonnet Oil", "Oils & Fats"),
        ("Jalapeno Tortillas", "Grains & Pasta"),
    ])
    func foodsWithChilliPeppersKeepTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fresh chillies and foods made with chilli keep their aisle", arguments: [
        ("Red Chilli", "Produce"),
        ("red chilli, crushed", "Produce"),
        ("Thai Green Chillies", "Produce"),
        ("red chilli, or chilli flakes", "Produce"),
        ("Crushed Garlic and Chilli", "Produce"),
        ("Crushed Chilli Paste", "Sauces & Condiments"),
        ("Kashmiri Chilli Paste", "Sauces & Condiments"),
        ("Sweet Chilli Sauce", "Sauces & Condiments"),
        ("Chilli Oil", "Oils & Fats"),
        ("Crushed Chilli Oil", "Oils & Fats"),
        ("Dried Red Chilli Oil", "Oils & Fats"),
        ("Olive Oil with Chilli Flakes", "Oils & Fats"),
        ("Kashmiri Chilli Chicken", "Poultry"),
        ("Ground Chilli Beef", "Meat"),
        ("Prawns with Chilli Flakes", "Seafood"),
        ("Peanuts with Chilli Flakes", "Legumes & Pulses"),
        ("Frozen Crushed Chillies", "Frozen"),
        ("Oat Flakes", "Grains & Pasta"),
        ("Coconut Flakes", "Produce"),
    ])
    func otherChilliesKeepTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Foods with a dried herb in them, and fresh herbs, keep their aisle", arguments: [
        ("Chicken with Dried Thyme", "Poultry"), ("Dried Basil Sauce", "Sauces & Condiments"),
        ("Dried Mint Chicken", "Poultry"), ("Basil", "Herbs & Fresh Spices"), ("Fresh Mint", "Herbs & Fresh Spices"),
        ("Olive Oil with Dried Rosemary", "Oils & Fats"),
        ("Dried Oregano", "Dried Spices & Seasonings"), ("Dried Sage", "Dried Spices & Seasonings"),
        ("Dried Dill", "Dried Spices & Seasonings"), ("Dried Tarragon", "Dried Spices & Seasonings"),
    ])
    func foodsWithDriedHerbsKeepTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A plural of any shape finds its singular keyword", arguments: [
        ("Blueberries", "Produce"),
        ("Cherries", "Produce"),
        ("strawberries, hulled", "Produce"),
        ("Anchovies", "Seafood"),
        ("bay leaves", "Herbs & Fresh Spices"),
        ("fresh curry leaves", "Herbs & Fresh Spices"),
    ])
    func irregularPluralsFindTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A word that only looks plural keeps its aisle", arguments: [
        ("hummus", "Sauces & Condiments"),
        ("asparagus", "Produce"),
        ("couscous", "Grains & Pasta"),
        ("molasses", "Sweeteners"),
        ("swiss chard", "Produce"),
        ("green chillies", "Produce"),
        ("olives", "Sauces & Condiments"),
    ])
    func lookalikePluralsKeepTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fish named by what it's packed in is a tin", arguments: [
        "Tuna In Spring Water", "tuna in spring water, drained", "Tuna Chunks In Brine", "Tuna In Olive Oil",
        "Anchovies In Olive Oil", "anchovy fillets in oil", "Sardines In Tomato Sauce", "Mackerel Fillets In Sunflower Oil",
        "(400g) tuna in water", "Skinless Boneless Sardines In Extra Virgin Olive Oil", "Pilchards In Tomato Sauce",
        "Tuna In Water Or Oil", "Skinless & Boneless Sardines In Olive Oil", "Yellowfin Tuna In Olive Oil",
        "Solid Light Albacore Tuna In Water", "Chunk Light Tuna In Water", "Tuna Flakes In Brine", "Tuna Pieces In Oil",
        "tuna chunks in brine (135g cans), drained", "tuna in water (5 oz tin), flaked", "anchovies in oil, rinsed and finely chopped",
        "Anchovies Packed In Oil", "sardines in their own juice", "Tuna In Its Own Juices",
        "Skipjack Tuna In Brine",
    ])
    func fishInItsPackingIsATin(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Canned & Jarred")
    }

    @Test("Fish packed in oil or water is a tin however the line says it", arguments: [
        "anchovies, packed in oil", "anchovy fillets, packed in olive oil, drained", "anchovy fillets (in oil)",
        "tuna (in spring water)", "tuna, in brine, drained", "tuna (about 200g), packed in water",
        "oil-packed tuna", "oil packed anchovy fillets, chopped", "olive oil-packed tuna", "145g oil-packed tuna",
        "145g tuna in brine", "145 g tuna in spring water", "12 oz tuna, in water",
        "5 ounce tuna in oil", "145 grams tuna in oil", "5.3 oz tuna in water", "water-packed tuna", "brine-packed sardines",
        "Tuna In Rapeseed Oil", "sardines in canola oil", "Sprats In Oil", "Kippers In Oil", "kipper fillets in brine",
    ])
    func fishPackedInOilOrWaterIsATin(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Canned & Jarred")
    }

    @Test("Fish cooked, marinated or sold fresh isn't a tin, wherever the line names its oil", arguments: [
        "tuna, packed in ice", "tuna (packed in oil), seared", "fresh tuna, packed in oil", "tuna steaks (in oil)",
        "smoked mackerel, in oil", "tuna, marinated in oil", "sardines, fried in oil", "oil-packed tuna steaks",
        "water-packed salmon", "oil-packed tuna, chilled", "tuna, packed", "145g tuna", "sprats", "kippers",
        "3 day old tuna in water", "tuna, in water chestnuts", "sardines, in oil for frying", "tuna, in olive oil for searing",
        "tuna (packed in water) for searing, fresh", "sardines, in oil if fresh", "sardines in oil for frying",
        "2cm tuna chunks, in olive oil", "1inch tuna pieces, in olive oil", "2 kg mackerel, skin on, in oil",
        "tuna, grilled, in oil", "tuna, marinated, packed in oil",
    ])
    func fishBesideItsOilIsNotATin(name: String) {
        #expect(CategoryClassifier.categorize(name) != "Canned & Jarred")
    }

    /// A tin keeps a year, so fish that may be fresh, or cooked in the sauce, never counts as one.
    @Test("Fish that may be fresh keeps its aisle", arguments: [
        ("Tuna", "Seafood"), ("Tuna Steaks In Olive Oil", "Seafood"), ("Fresh Sardines In Olive Oil", "Seafood"),
        ("Marinated Anchovies In Oil", "Seafood"), ("Smoked Mackerel In Oil", "Seafood"),
        ("Salmon In Olive Oil", "Seafood"), ("White Anchovies In Vegetable Oil", "Seafood"),
        ("Tuna In Olive Oil (Chilled)", "Seafood"), ("Bone In Cod In Olive Oil", "Seafood"), ("Olive Oil", "Oils & Fats"),
        ("Feta In Olive Oil", "Oils & Fats"), ("Fish Sauce In Olive Oil", "Oils & Fats"), ("Prawns In Brine", "Seafood"), ("Mackerel In Soy Sauce", "Seafood"),
        ("Tuna In Sauce", "Seafood"), ("Mackerel In Ginger And Water", "Seafood"),
        ("Chicken In Tomato Sauce", "Poultry"), ("Chicken And Tuna In Olive Oil", "Poultry"),
        ("Tuna & Sweetcorn In Brine", "Seafood"), ("Frozen Tuna In Water", "Frozen"), ("Tuna Pasta In Tomato Sauce", "Seafood"),
        ("Mackerel In Extra Light", "Seafood"), ("Whole Mackerel In Oil", "Seafood"),
        ("sardines in water, fresh", "Seafood"), ("(fresh) sardines in water", "Seafood"), ("(smoked) mackerel in water", "Seafood"),
        ("mackerel fillets in water, poached", "Seafood"), ("mackerel fillets in oil, skin on", "Seafood"),
        ("tuna in brine, chilled", "Seafood"), ("White Anchovies In Oil And Brine", "Seafood"), ("Herring In Brine", "Seafood"),
        ("Mackerel In Tomato", "Seafood"), ("Tuna Loin In Oil", "Seafood"),
    ])
    func freshFishKeepsItsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fresh fish or meat in a sauce, salt or stock files as the food, not what it's in", arguments: [
        ("Cod In Hot Sauce", "Seafood"), ("Prawns In Tomato Sauce", "Seafood"), ("Salmon In Sea Salt", "Seafood"),
        ("Cod Fillets In Butter Sauce", "Seafood"), ("Mussels In White Wine Sauce", "Seafood"),
        ("Chicken In Black Bean Sauce", "Poultry"), ("Chicken In Coconut Milk", "Poultry"),
        ("Chicken In Thai Red Curry Paste", "Poultry"), ("Bone In Chicken In Hot Sauce", "Poultry"),
        ("Chicken And Mushrooms In White Sauce", "Poultry"), ("Salmon In Cream Cheese", "Seafood"),
        ("Beef In Black Pepper", "Meat"), ("Beef In Chicken Stock", "Meat"), ("Pork In Brown Sugar", "Meat"),
        ("Lamb In Red Wine Vinegar", "Meat"), ("Ham In Honey", "Meat"), ("Salmon In Olive Oil (Jar)", "Seafood"),
    ])
    func freshFoodInASauceKeepsItsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fresh fish or meat with something files as the food, not what's with it", arguments: [
        ("Chicken With Hot Sauce", "Poultry"), ("Chicken & Hot Sauce", "Poultry"), ("Chicken And Hot Sauce", "Poultry"),
        ("Chicken + Hot Sauce", "Poultry"), ("Beef With Black Pepper", "Meat"), ("Salmon With Brown Rice", "Seafood"),
        ("Salt And Pepper Chicken With Hot Sauce", "Poultry"), ("Chicken And Green Beans In White Sauce", "Poultry"),
        ("Meatballs", "Meat"), ("Meatballs In Tomato Sauce", "Meat"), ("Lamb's Liver", "Meat"), ("Chicken Livers", "Poultry"),
        ("Fishcakes", "Seafood"), ("Fish Cakes", "Seafood"),
    ])
    func freshFoodWithSomethingKeepsItsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Fish and meat the aisles didn't know file with the fish and meat, whatever they come with", arguments: [
        ("Plaice", "Seafood"), ("Plaice With Parsley Sauce", "Seafood"), ("Hake In Hot Sauce", "Seafood"), ("Kippers", "Seafood"),
        ("Kippers In Butter", "Seafood"), ("Gravadlax With Mustard Sauce", "Seafood"), ("Gravlax & Dill Sauce", "Seafood"),
        ("Basa Fillets", "Seafood"), ("Sea Bream In Hot Sauce", "Seafood"), ("Swordfish Steaks With Pesto", "Seafood"),
        ("Scampi With Tartare Sauce", "Seafood"), ("Burgers", "Meat"), ("Beefburgers With Hot Sauce", "Meat"),
        ("Burgers With Cheese", "Meat"), ("Kebabs In Hot Sauce", "Meat"), ("BBQ Ribs In BBQ Sauce", "Meat"), ("Spare Ribs", "Meat"),
        ("Kidneys In Tomato Sauce", "Meat"), ("Haggis With Whisky Sauce", "Meat"), ("Meat Balls In Tomato Sauce", "Meat"),
        ("Ribs And Chicken In Hot Sauce", "Poultry"), ("Burgers (Beef)", "Meat"),
        ("Coley", "Seafood"), ("Langoustines", "Seafood"), ("Skate Wings", "Seafood"), ("Sprats", "Seafood"), ("Turbot", "Seafood"),
        ("Whitebait", "Seafood"), ("Whiting", "Seafood"), ("Hamburgers", "Meat"), ("Burgers And Hot Sauce", "Meat"),
        ("Haggis And Whisky Sauce", "Meat"),
    ])
    func fishAndMeatOnceUnknownHaveAnAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A food that only borrows a meat's word keeps its aisle", arguments: [
        ("Celery Ribs", "Produce"), ("Celery Ribs With Hummus", "Produce"), ("Kidney Beans", "Legumes & Pulses"),
        ("Kidney Beans In Tomato Sauce", "Sauces & Condiments"), ("Burger Buns", "Bakery"), ("Burger Sauce", "Sauces & Condiments"),
        ("Burger Relish", "Sauces & Condiments"), ("Burger Cheese", "Dairy & Eggs"), ("Kebab Skewers", "Other"),
        ("Chicken Burgers", "Poultry"), ("Mushroom Burgers", "Produce"), ("Steak And Kidney Pie", "Bakery"),
        ("Veggie Burgers", "Other"), ("Vegan Kebabs", "Other"), ("Vegetarian Haggis", "Other"), ("Meat-Free Burgers", "Other"),
        ("Plant-Based Burgers", "Other"), ("Tinned Kippers", "Canned & Jarred"), ("Kippers In Tomato Sauce", "Canned & Jarred"),
        ("Kippers With Tomato Sauce", "Sauces & Condiments"), ("Haggis In A Can", "Other"),
        ("Red Kidney", "Other"), ("Burgers, Vegan", "Other"), ("Meatless Burgers", "Other"),
        ("Quorn Burgers", "Other"), ("Vegetable Burgers", "Other"), ("Falafel Burgers", "Other"), ("Fruit Kebabs", "Other"),
        ("Burgers (Bean)", "Legumes & Pulses"), ("Ribs, Celery", "Produce"), ("Kidney And Black Beans", "Legumes & Pulses"),
        ("Burger And Sandwich Sauce", "Sauces & Condiments"), ("Burger & Sandwich Cheese", "Dairy & Eggs"),
    ])
    func borrowedMeatWordsKeepTheirAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Eggs, soft cheese and tofu file as the food, whatever they come in or with", arguments: [
        ("Eggs In Hot Sauce", "Dairy & Eggs"), ("Eggs With Hot Sauce", "Dairy & Eggs"), ("Eggs & Soy Sauce", "Dairy & Eggs"),
        ("Mozzarella In Pesto", "Dairy & Eggs"), ("Mozzarella In Water", "Dairy & Eggs"), ("Burrata With Olive Oil", "Dairy & Eggs"),
        ("Halloumi With Sweet Chilli Sauce", "Dairy & Eggs"), ("Cream Cheese With Sweet Chilli Sauce", "Dairy & Eggs"),
        ("Paneer In Curry Paste", "Dairy & Eggs"),
        ("Tofu In Black Bean Sauce", "Legumes & Pulses"), ("Tofu With Hot Sauce", "Legumes & Pulses"),
        ("Tofu + Soy Sauce", "Legumes & Pulses"),
    ])
    func eggsCheeseAndTofuFileAsTheFood(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Food that only starts with eggs, cheese or tofu, or comes with fresh food, keeps its aisle", arguments: [
        ("Egg Noodles With Soy Sauce", "Sauces & Condiments"), ("Egg Fried Rice With Soy Sauce", "Sauces & Condiments"),
        ("Egg And Mustard Dressing", "Dairy & Eggs"), ("Egg & Tomato Sauce", "Sauces & Condiments"),
        ("Pickled Eggs In Vinegar", "Dairy & Eggs"), ("Fermented Tofu In Chilli Oil", "Oils & Fats"),
        ("Mozzarella & Tomato Pasta Sauce", "Sauces & Condiments"), ("Paneer & Tomato Curry Sauce", "Sauces & Condiments"),
        ("Tofu & Vegetable Stir Fry Sauce", "Sauces & Condiments"), ("Egg Tagliatelle With Tomato Sauce", "Sauces & Condiments"),
        ("Tofu Dressing With Soy Sauce", "Sauces & Condiments"), ("Noodles With Tofu In Soy Sauce", "Sauces & Condiments"),
        ("Eggs And Bacon", "Meat"), ("Eggs With Chicken In Hot Sauce", "Poultry"), ("Mozzarella And Tomatoes", "Produce"),
        ("Butter With Sea Salt", "Dried Spices & Seasonings"),
        ("Long Life Milk", "Dairy & Eggs"), ("Frozen Tofu In Hot Sauce", "Frozen"), ("Tinned Tofu In Soy Sauce", "Canned & Jarred"),
    ])
    func foodNamedAfterEggsCheeseOrTofuKeepsItsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("A tin, a bake or a food that isn't fresh keeps its aisle beside a sauce", arguments: [
        ("Sardines In Tomato Sauce", "Canned & Jarred"), ("Canned Salmon In Tomato Sauce", "Canned & Jarred"),
        ("Frozen Prawns In Tomato Sauce", "Frozen"), ("Beef In Ale Pie", "Bakery"), ("Sausage In A Bun", "Bakery"),
        ("Baked Beans And Sausages In Tomato Sauce", "Sauces & Condiments"), ("Bone In Chicken", "Poultry"),
        ("Beans And Sausages In Tomato Sauce", "Sauces & Condiments"), ("Pork And Beans In Tomato Sauce", "Sauces & Condiments"),
        ("Sardines In Hot Tomato Sauce", "Canned & Jarred"), ("Sardines In Tomato Sauce And Basil", "Canned & Jarred"),
        ("Mackerel Fillets In Spicy Tomato Sauce", "Canned & Jarred"), ("Sardines In A Tomato Sauce", "Canned & Jarred"),
        ("Herring In Mustard Sauce (Jar)", "Sauces & Condiments"), ("Cod In Hot Sauce, Long Life", "Sauces & Condiments"),
        ("Baked Beans In Tomato Sauce", "Sauces & Condiments"), ("Peanuts In Sea Salt", "Dried Spices & Seasonings"),
        ("Chicken Stock In Sea Salt", "Dried Spices & Seasonings"), ("Hot Sauce", "Sauces & Condiments"),
        ("Chicken And Mushroom Pie", "Bakery"), ("Tomato Sauce With Beef", "Sauces & Condiments"),
        ("Sausages And Beans In Tomato Sauce", "Sauces & Condiments"), ("Sardines With Tomato Sauce", "Sauces & Condiments"),
        ("Chicken Stock With Sea Salt", "Dried Spices & Seasonings"), ("Chicken With Hot Sauce (Jar)", "Sauces & Condiments"),
        ("Salt And Pepper", "Dried Spices & Seasonings"), ("Frozen Chicken With Hot Sauce", "Frozen"),
    ])
    func otherFoodInASauceKeepsItsAisle(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Jam, marmalade, chutney, lemon curd and apple butter are with the sauces", arguments: [
        "strawberry jam", "raspberry jam, warmed", "good-quality apricot jam", "seedless raspberry jam", "jam", "marmalade",
        "thick-cut orange marmalade", "Seville orange marmalade", "mango chutney", "green tomato chutney", "red onion chutney",
        "caramelised onion chutney", "red onion marmalade", "chilli jam", "tomato and chilli jam", "apple & ginger chutney",
        "strawberry or raspberry jam", "apricot jam or marmalade", "lemon curd", "lemon and lime curd", "passion fruit curd",
        "apple butter", "apricot preserves", "blackcurrant jam", "strawberry jam (optional)", "jam, plus extra to serve",
        "strawberry jam for the filling", "blood orange marmalade", "shop-bought lemon curd", "strawberry conserves",
        "raspberry jam (about 4 tbsp)", "sweet and spicy mango chutney", "strawberry jam.",
    ])
    func fruitPreservesAreCondiments(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Sauces & Condiments")
    }

    @Test("Food that only names a preserve, or is made fresh, keeps its aisle", arguments: [
        ("strawberries and raspberry jam", "Produce"), ("lemon and marmalade", "Produce"), ("mango or chutney", "Produce"),
        ("homemade strawberry jam", "Produce"), ("fresh mango chutney", "Produce"), ("mango chutney (fresh)", "Produce"),
        ("strawberry jam, fresh strawberries", "Produce"), ("coconut chutney", "Produce"), ("mint chutney", "Herbs & Fresh Spices"),
        ("chicken and mango chutney", "Poultry"), ("bacon jam", "Meat"), ("jam doughnuts", "Other"), ("jam tart", "Bakery"),
        ("cheese curds", "Dairy & Eggs"), ("firm bean curd", "Legumes & Pulses"), ("curd", "Other"), ("butter", "Oils & Fats"),
        ("lemon butter", "Produce"), ("garlic butter", "Produce"), ("peanut butter", "Legumes & Pulses"),
        ("almond butter", "Nuts & Seeds"), ("frozen strawberry jam", "Frozen"),
        ("strawberry", "Produce"), ("strawberries", "Produce"),
        ("strawberries - raspberry jam", "Produce"), ("strawberries: jam", "Produce"), ("apple - butter", "Produce"),
        ("pears butter", "Produce"), ("mango or mango chutney", "Produce"), ("tomatoes onion chutney", "Produce"),
        ("green mango chutney", "Produce"), ("onion tomato chutney", "Produce"), ("tomato chutney", "Produce"),
        ("tomato tamarind chutney", "Produce"), ("onion lemon chutney", "Produce"), ("red onion and tomato chutney", "Produce"),
        ("chilli and lime chutney", "Produce"),
        ("mango chutney, see recipe", "Produce"), ("strawberry jam (recipe below)", "Produce"), ("strawberry jam, leftovers", "Produce"),
        ("strawberry jam (no-cook)", "Produce"), ("strawberry jam for scones, homemade", "Produce"),
        ("strawberry jam if homemade", "Produce"), ("mango chutney, mixed with yoghurt", "Produce"),
        ("strawberry jam, custard", "Produce"), ("lime curd (dahi)", "Produce"), ("jam and butter", "Oils & Fats"),
        ("mango chutney and curd", "Produce"),
    ] as [(String, String)])
    func notAJarredPreserve(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }

    @Test("Pesto and passata named with their flavour are with the sauces", arguments: [
        "basil pesto", "jar basil pesto", "tomato and basil pesto", "tomato & basil pesto", "red pepper pesto", "sun-dried tomato pesto",
        "sundried tomato pesto", "green pesto", "red pesto", "genovese basil pesto", "chilli pesto", "good-quality basil pesto", "basil pesto, to serve", "pesto with basil",
        "basil passata", "passata with basil", "tomato and basil passata", "tomato passata with basil", "passata with garlic and herbs",
        "passata with basil, warmed", "smooth passata", "pesto", "tomato passata",
        "red or green pesto", "chili pesto", "basil pestos",
    ])
    func flavouredPestoAndPassataAreCondiments(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Sauces & Condiments")
    }

    @Test("Herbs and vegetables beside pesto or passata, or in one the cook makes, keep their aisle", arguments: [
        ("basil and pesto", "Herbs & Fresh Spices"), ("basil or pesto", "Herbs & Fresh Spices"), ("basil & pesto", "Herbs & Fresh Spices"),
        ("basil, pesto", "Herbs & Fresh Spices"), ("basil and tomato passata", "Herbs & Fresh Spices"),
        ("basil leaves and pesto", "Herbs & Fresh Spices"), ("homemade basil pesto", "Herbs & Fresh Spices"),
        ("fresh basil pesto", "Herbs & Fresh Spices"), ("basil pesto (see recipe)", "Herbs & Fresh Spices"),
        ("basil for pesto", "Herbs & Fresh Spices"), ("tomatoes and basil passata", "Herbs & Fresh Spices"), ("chicken pesto", "Poultry"),
        ("frozen basil pesto", "Frozen"), ("tomatoes with basil pesto", "Herbs & Fresh Spices"),
    ] as [(String, String)])
    func notABoughtPestoOrPassata(name: String, expected: String) {
        #expect(CategoryClassifier.categorize(name) == expected)
    }
}

/// A recipe line keeps "can" in its unit, so the name alone ("Bamboo Shoot Strips") can't say it's a tin.
@Suite("CategoryClassifier food counted in tins")
struct CategoryClassifierTinUnitTests {
    @Test("Food counted in tins is in the tins aisle", arguments: [
        ("Bamboo Shoot Strips", "can"),
        ("Chopped Tomatoes", "tins"),
        ("Chickpeas", "Cans"),
        ("tuna in spring water, drained", "can."),
        ("Pineapple Chunks in Juice", "can"),
        ("Diced Tomatoes with Juice", "can"),
        ("Chipotle Peppers in Adobo Sauce", "can"),
        ("Jackfruit", "can"),
        ("Tomato Sauce", "lata"),
        ("No-Salt-Added Diced Tomatoes", "can"),
        ("Cherry Pie Filling", "can"),
        ("Corned Beef", "tin"),
        ("Chicken Stock or Beer", "can"),
        ("(400g) chopped tomatoes", "tin"),
        ("Brown Sugar Baked Beans", "can"),
        ("No-Sugar-Added Peaches", "can"),
        ("Stewed Steak and Ale", "can"),
        ("Steak and Guinness", "can"),
        ("Cheddar Cheese Soup", "can"),
        ("Guinness Stew", "can"),
        ("Guinness Gravy", "can"),
        ("Guinness Chocolate Cake", "can"),
        ("Chicken and Ale", "can"),
        ("Crab & Ale", "can"),
        ("Cheddar Chowder", "can"),
        ("Cheddar Bisque", "can"),
        ("Tomatoes & Their Juice", "can"),
        ("Pineapple and Its Juice", "can"),
        ("Juice-Packed Peaches", "can"),
        ("Olive Oil Packed Tuna", "can"),
        ("Pepsi Baked Beans", "can"),
        ("Cream of Celery Soup", "can"),
        ("Macaroni and Cheese", "can"),
        ("Macaroni Cheese", "tin"),
        ("Mac & Cheese", "can"),
        ("Tomatoes and Their Juice", "can"),
        ("Pineapple & its juice", "can"),
        ("Water-Packed Artichokes", "can"),
        ("(400g) tuna in olive oil", "can"),
        ("(400g) (drained) tuna in olive oil", "can"),
    ])
    func foodInTins(name: String, unit: String) {
        #expect(CategoryClassifier.normalizedCategory(nil, for: name, unit: unit) == "Canned & Jarred")
    }

    @Test("What a tin doesn't move to the tins aisle", arguments: [
        ("Orange Juice", "can", "Beverages"),
        ("Ginger Beer", "can", "Beverages"),
        ("Cider", "can", "Beverages"),
        ("Lager, chilled in advance", "can", "Beverages"),
        ("Diet Pepsi", "can", "Beverages"),
        ("Coke Zero", "can", "Beverages"),
        ("Cherry Coke Zero", "can", "Beverages"),
        ("Goose Island Ale", "can", "Beverages"),
        ("Big Mac Cola", "can", "Beverages"),
        ("Mac's Ciders", "can", "Beverages"),
        ("Oyster Stout", "can", "Beverages"),
        ("Sprite", "can", "Beverages"),
        ("Pepsi Max", "can", "Beverages"),
        ("Guinness Draught", "can", "Beverages"),
        ("Cherry Cola", "can", "Beverages"),
        ("Tonic", "can", "Beverages"),
        ("Tonic Water", "can", "Beverages"),
        ("Gin and Tonic", "can", "Beverages"),
        ("Red Bull", "can", "Beverages"),
        ("Lemon and Lime Cider", "can", "Beverages"),
        ("(330ml) coke zero", "can", "Beverages"),
        ("Red Wine in a Can", "can", "Beverages"),
        ("condensed milk, stored in fridge", "can", "Dairy & Eggs"),
        ("Baking Powder", "tin", "Baking Supplies"),
        ("Whipped Cream", "can", "Dairy & Eggs"),
        ("Condensed Milk", "tin", "Dairy & Eggs"),
        ("Cooking Spray", "can", "Oils & Fats"),
        ("(397g) condensed milk", "tin", "Dairy & Eggs"),
        ("Frozen Peas", "can", "Frozen"),
        ("Raspberries in Syrup, Frozen", "can", "Frozen"),
        ("cake tin, greased", "", "Other"),
    ])
    func notTinnedFood(name: String, unit: String, expected: String) {
        #expect(CategoryClassifier.normalizedCategory(nil, for: name, unit: unit) == expected)
    }

    @Test("Any other unit leaves the aisle to the name", arguments: ["", "g", "jar", "cup"])
    func otherUnits(unit: String) {
        #expect(CategoryClassifier.normalizedCategory(nil, for: "Bamboo Shoot Strips", unit: unit) == "Produce")
    }

    @Test("An aisle the cook chose stays")
    func chosenAisleStays() {
        #expect(CategoryClassifier.normalizedCategory("Produce", for: "Bamboo Shoot Strips", unit: "can") == "Produce")
    }

    @Test("Crème fraîche and gruyère typed without their accents sit with the dairy", arguments: ["creme fraiche", "Creme Fraiche", "crème fraiche", "half-fat creme fraiche", "crème fraîche", "creme-fraiche", "créme fraiche", "gruyere", "grated gruyere"])
    func dairyWithoutAccentsIsDairy(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
    }
}
