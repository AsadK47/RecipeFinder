import Testing
import Foundation
@testable import RecipeFinder

// App vision reset (D): the use-by guess comes from USDA FoodKeeper (bundled, trimmed by tools/shelf-life.py) with UK
// changes — the cautious end of each range, a typical figure for the category when nothing matches, else no date.
@Suite("ShelfLife")
struct ShelfLifeTests {

    private let shelfLife = ShelfLife.shared

    // MARK: Bundled table

    @Test("Everyday foods get FoodKeeper's cautious figure", arguments: [
        ("Chicken thighs", "Poultry", 1),          // FoodKeeper: 1–2 days
        ("Fresh coriander", "Herbs & Fresh Spices", 14), // UK name for cilantro, 2–3 weeks
        ("Coriander", "Herbs & Fresh Spices", 14),
        ("Cheddar", "Dairy & Eggs", 30),           // shredded cheddar's month is the shorter of the two cheddars
        ("Milk", "Dairy & Eggs", 7),               // FoodKeeper says "pack date": the short end of dairy
        ("Onions", "Vegetables", 30),              // kept in the cupboard in UK kitchens: 1 month
        ("Spring onions", "Vegetables", 7),
        ("Spinach", "Vegetables", 3),
        ("Beef mince", "Meat", 1),                 // UK "mince" is FoodKeeper's "ground"
        ("Aubergine", "Vegetables", 4),
        ("Spaghetti", "Grains & Pasta", 730),
        ("Bread", "Bakery", 3),
        ("Lemons", "Fruits", 10),
        ("Carrots", "Vegetables", 14),
        ("Tomatoes", "Vegetables", 5),
        ("Basil", "Herbs & Fresh Spices", 10),
    ])
    func everydayFoods(name: String, category: String, days: Int) {
        #expect(shelfLife.days(name: name, category: category) == days, "\(name)")
    }

    @Test("Eggs keep three weeks: UK best-before is at most 28 days from laying")
    func ukEggs() {
        #expect(shelfLife.days(name: "Eggs", category: "Dairy & Eggs") == 21)
        #expect(shelfLife.days(name: "Free range eggs", category: "Dairy & Eggs") == 21)
    }

    @Test("Rice lasts a long time in the cupboard")
    func riceKeepsLong() throws {
        let days = try #require(shelfLife.days(name: "Rice", category: "Grains & Pasta"))
        #expect(days >= 365)
    }

    @Test("Something nothing matches, in a category with no typical figure, gets no date")
    func unknownGetsNil() {
        #expect(shelfLife.days(name: "Zorblax", category: "Other") == nil)
    }

    @Test("Frozen food gets no use-by guess, by name or by aisle")
    func frozenGetsNil() {
        #expect(shelfLife.days(name: "Frozen peas", category: "Vegetables") == nil)
        #expect(shelfLife.days(name: "Peas", category: "Frozen") == nil)
        #expect(shelfLife.days(name: "Prawns", category: "Frozen") == nil)
    }

    @Test("A fresh food never borrows a shelf-stable figure", arguments: [
        ("Tuna", "Seafood", 1), ("Fresh pasta", "Grains & Pasta", 1), ("Mozzarella", "Dairy & Eggs", 7),
    ])
    func freshIsNotShelfStable(name: String, category: String, days: Int) {
        #expect(shelfLife.days(name: name, category: category) == days, "\(name)")
    }

    @Test("Form, colour and fat words don't hide the food", arguments: [
        ("Garlic cloves", "Vegetables", 30), ("Coriander leaves", "Herbs & Fresh Spices", 14),
        ("Red pepper", "Vegetables", 4), ("Salmon fillet", "Seafood", 1), ("Lasagne sheets", "Grains & Pasta", 730),
        ("Full fat milk", "Dairy & Eggs", 7), ("Low fat yoghurt", "Dairy & Eggs", 7),
    ])
    func formWordsIgnored(name: String, category: String, days: Int) {
        #expect(shelfLife.days(name: name, category: category) == days, "\(name)")
    }

    @Test("Butter and margarine keep their own days, whatever is said beside them, not the fats' year", arguments: [
        ("Butter", 30), ("250g butter", 30), ("2 x 250g Butter", 30), ("Soft Unsalted Butter", 30), ("Cold Butter", 30), ("Butter, melted", 30),
        ("Butter for greasing", 30), ("Kerrygold Butter", 30), ("Plant-Based Butter", 30), ("Unsalted Butter Or Ghee", 30), ("Olive oil and butter", 30),
        ("Cashews, butter", 30), ("Clarified butter and cold butter", 30), ("Butter or margarine", 30), ("Butter, cooking oil", 30),
        ("Margarine", 180), ("250g margarine", 180), ("Soft margarine", 180),
    ] as [(String, Int)])
    func butterKeepsItsOwnDays(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: "Oils & Fats") == days)
    }

    @Test("A fat that only shares butter's name keeps for months", arguments: [
        ("Clarified butter", 365), ("Clarified unsalted butter", 365), ("Ghee", 365), ("Cocoa butter", 360), ("Nut butter", 360), ("Sunflower seed butter", 360),
        ("Powdered butter", 360), ("Butter powder", 360), ("Butter flavour cooking spray", 360), ("Butter-flavoured oil", 360), ("Butter extract", 360), ("Butter flavouring", 360),
        ("Clarified salted butter", 365), ("Butter, clarified", 365), ("Butter (clarified)", 365), ("Clarified melted butter", 365),
        ("Butter spray", 360), ("Butter cooking spray", 360), ("Dried butter", 360), ("Butter granules", 360), ("Butter essence", 360),
    ] as [(String, Int)])
    func butterByNameAloneKeepsForMonths(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: "Oils & Fats") == days)
    }

    @Test("A nut, seed or plant butter kept with the fats isn't dated as butter", arguments: [
        "Almond", "Apple", "Biscoff", "Cacao", "Cashew", "Coconut", "Cookie", "Hazelnut", "Macadamia", "Peanut", "Pecan", "Pistachio", "Pumpkin",
        "Sesame", "Shea", "Soy", "Soya", "Soynut", "Sunflower", "Walnut",
    ])
    func plantButterIsNotDatedAsButter(plant: String) throws {
        #expect(try #require(shelfLife.days(name: "\(plant) butter", category: "Oils & Fats")) > 30)
    }

    @Test("Frozen butter gets no date")
    func frozenButterGetsNoDate() {
        #expect(shelfLife.days(name: "250g butter, frozen", category: "Oils & Fats") == nil)
    }

    @Test("No bundled entry has a zero-day figure")
    func noZeroDays() {
        #expect(shelfLife.days(name: "Radishes", category: "Vegetables") == 10)
        #expect((shelfLife.days(name: "Quiche", category: "Bakery") ?? 0) > 0)
    }

    @Test("A food nothing matches gets its category's typical figure", arguments: [
        ("Zorblax", "Produce", 3), ("Zorblax", "Meat", 3), ("Chickpeas", "Legumes & Pulses", 180),
    ])
    func categoryFallback(name: String, category: String, days: Int) {
        #expect(shelfLife.days(name: name, category: category) == days)
    }

    @Test("Ground coriander is the spice, not the leaf")
    func groundCorianderIsTheSpice() {
        #expect(shelfLife.days(name: "Ground coriander", category: "Dried Spices & Seasonings") == 360)
        #expect(shelfLife.days(name: "Coriander seeds", category: "Dried Spices & Seasonings") == 360)
    }

    @Test("A tinned food matches the canned entry, never the fresh one")
    func tinnedMatchesCanned() {
        #expect(shelfLife.days(name: "Tinned tomatoes", category: "Canned & Jarred") == 360)
    }

    @Test("Dried fruit and mushrooms keep for months, whichever kind they are", arguments: [
        ("Dried Apples", 180), ("Dried Blueberries", 180), ("Dried Pineapple", 180), ("Dried Mango", 180), ("Dried Mixed Fruit", 180),
        ("Dried Apple Rings", 180), ("Dried Cherries And Dried Cranberries", 180), ("Chopped Dried Figs", 180), ("Pears, Dried", 180),
        ("Dried Sour Cherries", 180), ("Dried Apples 100g", 180), ("Dried Apricots", 180), ("Dried Plums", 180),
        ("Raisins", 180), ("Golden Sultanas", 180), ("Prunes", 180), ("Mixed Dried Berries", 180), ("Dried Mushrooms And Raisins", 180),
        ("Dried Apricots, Chopped", 180), ("Apples (Dried)", 180), ("Pitted Prunes", 180), ("Large Dried Shiitake Mushrooms", 365),
        ("Raisins And Dried Apples", 180), ("500 g Raisins", 180), ("Soft Dried Apricots", 180),
        ("Dried Whole Apricots", 180), ("Dried Red Cranberries", 180), ("Dried Extra Large Mushrooms", 365), ("Natural Dried Apricots", 180),
        ("Apricots Dried", 180), ("Mushrooms Dried", 365), ("Dried Cranberries Or Raisins", 180), ("Dried Apricots And Plain Raisins", 180),
        ("Dried Porcini", 365), ("Dried Shiitake Mushrooms", 365), ("Dried Wild Mushrooms", 365), ("Dried Mushrooms", 365),
        ("Dried Mushrooms Such As Porcini", 365), ("Dried Mushrooms, Such As Cep", 365), ("Dried Mushrooms (Porcini)", 365), ("Dried Fruit (Apricots And Figs)", 180),
    ] as [(String, Int)])
    func driedFruitAndMushroomsKeepForMonths(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Each fruit the cook may buy dried keeps six months", arguments: [
        "Bananas", "Berries", "Coconut", "Currants", "Dates", "Mangoes", "Papaya", "Peaches", "Raspberries", "Strawberries",
        "Banana Chips", "Mango Slices", "Pineapple Chunks", "Apple Pieces", "Pear Halves",
    ])
    func eachDriedFruitKeepsSixMonths(fruit: String) {
        #expect(shelfLife.days(name: "Dried \(fruit)", category: "Produce") == 180)
    }

    @Test("Each mushroom the cook may buy dried keeps a year", arguments: ["Ceps", "Chanterelles", "Morels"])
    func eachDriedMushroomKeepsAYear(mushroom: String) {
        #expect(shelfLife.days(name: "Dried \(mushroom)", category: "Produce") == 365)
    }

    @Test("Fruit and mushrooms that may be fresh keep for days beside the word dried", arguments: [
        "Fresh Or Dried Figs", "Apples And Dried Pears", "Dried Apples And Fresh Pears", "Blueberries, Washed And Dried",
        "Mushrooms, Dried Well", "Spinach And Dried Cranberries", "Semi-Dried Figs", "Dried Mushrooms And Chicken", "Chicken With Dried Apples",
        "Raisins And Apples", "Apples And Pears, Dried", "Raisin Bread", "Dried Cranberries And Strawberries", "Dried Apricots, Strawberries",
        "Dried Porcini And Mushrooms", "Raisins & Apples", "Apples & Pears, Dried", "Apples/Pears, Dried", "Strawberries, Sliced, Dried",
        "Mushrooms, Sliced, Dried", "Mushrooms Washed & Dried", "Figs (Dried Or Fresh)",
        "Half-Dried Figs", "Mushrooms Sliced And Dried", "Mushrooms, Sliced & Dried", "Strawberries & Dried", "Apples, Dried Pears",
        "Fresh Apricots And Dried Cranberries", "Mushrooms And Dried Mushrooms", "Semi-Dried Mushrooms", "Dried Apples With Strawberries", "Strawberries (& Dried)",
        "Mushrooms Sliced Dried", "Mushrooms & Dried", "Dried Figs Or Strawberries", "Dried Mushrooms Such As Porcini, Or Fresh", "Mushrooms Such As Porcini",
    ])
    func maybeFreshBesideDriedKeepsForDays(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 7)
    }

    @Test("Fresh fruit and mushrooms keep their own date", arguments: [
        ("Apples", 28), ("Blueberries", 7), ("Pineapple", 5), ("Mushrooms", 3),
    ])
    func freshFruitAndMushroomsKeepTheirDate(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Fish named by what it's packed in keeps as long as a tin, not three days", arguments: [
        "Tuna In Olive Oil", "Anchovies In Olive Oil", "Mackerel Fillets In Oil", "Sardines In Tomato Sauce",
        "Tuna In Spring Water", "Tuna Chunks In Brine", "Anchovy Fillets In Oil, Drained",
    ])
    func tinnedFishKeepsAsATin(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 360)
    }

    @Test("Fish that may be fresh never gets a tin's year", arguments: [
        ("Tuna", 1), ("Mackerel Fillets", 1), ("Fresh Sardines In Olive Oil", 1), ("Tuna Steaks In Olive Oil", 1),
        ("Salmon In Olive Oil", 1), ("Tuna In Brine, Chilled", 1),
    ])
    func freshFishKeepsForDays(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Fish in oil the cook keeps with the seafood stays short")
    func fishInOilMovedToSeafoodStaysShort() {
        #expect(shelfLife.days(name: "Tuna In Olive Oil", category: "Seafood") == 1)
    }

    @Test("Fresh fish or meat in a sauce keeps as long as the food, never as long as the sauce", arguments: [
        ("Cod In Hot Sauce", "Cod"), ("Prawns In Tomato Sauce", "Prawns"), ("Salmon In Sea Salt", "Salmon"),
        ("Mussels In White Wine Sauce", "Mussels"), ("Smoked Mackerel In Black Bean Sauce", "Smoked Mackerel"),
        ("Chicken In Black Bean Sauce", "Chicken"), ("Chicken Thighs In Thai Red Curry Paste", "Chicken Thighs"),
        ("Bone In Chicken In Hot Sauce", "Bone In Chicken"), ("Beef Mince In Tomato Sauce", "Beef Mince"),
        ("Pork In Brown Sugar", "Pork"), ("Beef In Black Pepper", "Beef"), ("Salami In Oil (For Bread)", "Salami"),
        ("Mackerel Steaks In Hot Tomato Sauce", "Mackerel"),
    ])
    func freshFoodInASauceKeepsForDays(name: String, food: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days == shelfLife.days(name: food, category: CategoryClassifier.categorize(food)))
        #expect(days <= 14)
    }

    @Test("Fresh fish or meat with a sauce keeps as long as the food, never as long as the sauce", arguments: [
        ("Chicken With Hot Sauce", "Chicken"), ("Chicken & Hot Sauce", "Chicken"), ("Chicken And Hot Sauce", "Chicken"),
        ("Chicken + Hot Sauce", "Chicken"), ("Cod With Tomato Sauce", "Cod"), ("Chicken With Black Bean Sauce", "Chicken"),
        ("Salt And Pepper Chicken With Hot Sauce", "Chicken"), ("Bone In Chicken With Hot Sauce", "Bone In Chicken"),
        ("Chicken And Green Beans In White Sauce", "Chicken"), ("Meatballs In Tomato Sauce", "Meatballs"),
        ("Meatballs With Tomato Sauce", "Meatballs"), ("Liver In Hot Sauce", "Liver"), ("Fishcakes In Hot Sauce", "Fishcakes"),
        ("Fish Cakes With Hot Sauce", "Fish Cakes"),
    ])
    func freshFoodWithASauceKeepsForDays(name: String, food: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days == shelfLife.days(name: food, category: CategoryClassifier.categorize(food)))
        #expect(days <= 3)
    }

    @Test("Fish and meat the aisles didn't know never keep as long as their sauce", arguments: [
        "Plaice With Parsley Sauce", "Hake In Hot Sauce", "Kippers In Butter", "Gravadlax With Mustard Sauce", "Basa In Black Bean Sauce",
        "Scampi With Tartare Sauce", "Burgers With Hot Sauce", "Kebabs In Hot Sauce", "Ribs In BBQ Sauce", "Kidneys In Tomato Sauce",
        "Haggis With Whisky Sauce", "Meat Balls In Tomato Sauce",
    ])
    func onceUnknownFishAndMeatKeepForDays(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days <= 3)
    }

    @Test("Eggs, soft cheese and tofu never keep as long as their sauce, oil or water", arguments: [
        "Eggs In Hot Sauce", "Eggs With Hot Sauce", "Eggs & Soy Sauce", "Boiled Eggs In Soy Sauce", "Eggs In Tomato Sauce And Chorizo",
        "Mozzarella In Pesto", "Mozzarella Balls In Olive Oil", "Mozzarella In Water", "Mozzarella With Tomato Sauce",
        "Tofu In Black Bean Sauce", "Tofu With Hot Sauce", "Tofu And Soy Sauce", "Tofu With Satay Sauce", "Tofu Puffs In Curry Paste",
        "Smoked Tofu In Teriyaki Sauce", "Tofu Chunks In Soy Sauce", "Tofu And Mushrooms In Black Bean Sauce", "Burrata With Pesto", "Paneer In Curry Paste", "Egg Yolks In Soy Sauce", "Egg Whites With Hot Sauce",
        "Halloumi With Sweet Chilli Sauce",
    ])
    func eggsCheeseAndTofuKeepAsTheFood(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days <= 7)
    }

    @Test("Eggs, cheese and tofu with meat, fish or vegetables keep no longer than those", arguments: [
        ("Tofu With Garlic Sauce And Prawns", 1), ("Halloumi With Garlic Sauce With Chicken", 1), ("Paneer In Basil Sauce And Prawns", 1),
        ("Tofu In Black Bean Sauce And Minced Beef", 3), ("Mozzarella & Tomato Pasta Sauce 350g", 3), ("Mozzarella And Tomatoes", 3),
    ])
    func eggsCheeseAndTofuKeepTheShorterDate(name: String, days: Int) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= days)
    }

    @Test("Eggs, cheese and tofu sold to keep, and other dairy, keep their date beside a sauce", arguments: [
        ("Pickled Eggs In Hot Sauce", 365), ("Fermented Tofu In Hot Sauce", 365), ("Tofu In Soy Sauce (Jar)", 180), ("UHT Tofu In Water", 180),
        ("Shelf-Stable Tofu In Water", 180), ("Butter With Sea Salt", 360),
        ("Eggs", 21), ("Tofu", 7), ("Mozzarella", 7), ("Cream Cheese", 14), ("Butter", 30),
    ])
    func foodSoldToKeepKeepsItsDate(name: String, days: Int) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= days)
    }

    @Test("Eggs joined to a sauce, and soft cheese named as cheese, never keep as long as the sauce", arguments: [
        ("Eggs And Black Bean Sauce", 21), ("Eggs & Black Bean Sauce", 21), ("Eggs And Tomato Sauce With Basil", 21),
        ("Eggs And Thai Curry Paste", 21), ("Eggs Beaten With Water", 21), ("Eggs Whisked With Soy Sauce", 21),
        ("Egg Yolks And Black Bean Sauce", 21), ("Egg Whites And Black Bean Sauce", 21), ("Tortillas And Egg With Pesto", 7),
        ("Mozzarella Cheese In Tomato Sauce", 7), ("Halloumi Cheese With Honey", 7), ("Paneer Cheese In Curry Sauce", 7),
        ("Mozzarella Cheese Slices With Tomato Sauce", 7),
    ])
    func eggsAndSoftCheeseKeepTheirOwnDate(name: String, atMost: Int) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= atMost)
    }

    @Test("Vegetables named before eggs or soft cheese in a sauce keep for days", arguments: [
        "Spinach And Paneer In Curry Sauce", "Spinach & Paneer With Curry Sauce", "Peas And Paneer In Curry Sauce",
        "Potatoes And Paneer In Curry Sauce", "Spinach And Paneer Cheese In Curry Sauce", "Onions And Eggs In Soy Sauce",
        "Onions And Paneer With Olive Oil", "Spinach Leaves And Paneer In Curry Sauce",
    ])
    func vegetablesWithChilledFoodInASauceKeepForDays(name: String) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Produce")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("Herbs named before eggs in oil keep for days")
    func herbsWithEggsInOilKeepForDays() throws {
        #expect(CategoryClassifier.categorize("Basil And Egg With Olive Oil") == "Herbs & Fresh Spices")
        #expect(try #require(shelfLife.days(name: "Basil And Egg With Olive Oil", category: "Herbs & Fresh Spices")) <= 7)
    }

    @Test("A sauce that names eggs, cheese or vegetables, and food sold to keep, still keep for months", arguments: [
        "Pickled Eggs And Black Bean Sauce", "Egg & Tomato Sauce", "Mozzarella Cheese & Tomato Pasta Sauce", "Spinach And Paneer Curry Sauce",
        "Spinach And Paneer In Curry Sauce (Jar)", "Tinned Spinach And Paneer In Curry Sauce", "Egg Noodles And Black Bean Sauce",
        "Dried Mushrooms And Eggs In Soy Sauce", "Spinach And Pickled Eggs In Hot Sauce",
        "Tomato Ketchup And Eggs In Soy Sauce", "Mango Chutney And Paneer In Curry Sauce", "Garlic Granules And Eggs In Soy Sauce",
    ])
    func saucesNamedAfterChilledFoodKeepForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Ricotta, feta, brie, camembert and mascarpone keep as the cheese in or with a sauce", arguments: [
        "Ricotta In Tomato Sauce", "Ricotta Cheese With Honey", "Feta With Honey", "Feta Cubes With Olive Oil",
        "Feta In Water", "Baked Feta With Honey", "Brie With Honey", "Camembert With Cranberry Sauce",
        "Mascarpone With Honey", "Feta With Olive Oil", "Ricotta And Honey", "Ricotta And Spinach In Tomato Sauce",
        "Mascarpone And Mushrooms In Garlic Sauce", "Ricotta And Pasta With Tomato Sauce",
    ])
    func softCheeseKeepsItsOwnDate(name: String) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("Eggs and soft cheese keep their date however they're cooked or cut", arguments: [
        "Eggs Poached In Tomato Sauce", "Eggs Scrambled With Soy Sauce", "Eggs Mixed With Water",
        "Eggs Fried With Soy Sauce", "Eggs Baked In Tomato Sauce", "Eggs Boiled In Soy Sauce",
        "Eggs Simmered In Tomato Sauce", "Eggs Marinated In Soy Sauce", "Feta Crumbled With Honey",
        "Halloumi Grilled With Honey", "Mozzarella Torn With Olive Oil", "Brie Wedges With Honey",
    ])
    func cookedEggsAndCheeseKeepTheirOwnDate(name: String) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("Rice or pasta named before eggs or soft cheese in a sauce keeps no longer than those", arguments: [
        "Rice And Paneer In Curry Sauce", "Rice & Eggs In Soy Sauce", "Pasta And Ricotta In Tomato Sauce", "Basmati Rice And Paneer With Curry Sauce",
    ])
    func grainsWithChilledFoodInASauceKeepForDays(name: String) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("Bread named before soft cheese or eggs keeps for days, not as long as the honey or oil", arguments: [
        "Bread And Brie With Honey", "Bread And Brie With Olive Oil", "Bread And Eggs With Black Bean Sauce",
    ])
    func breadWithChilledFoodKeepsForDays(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Bakery")
        #expect(try #require(shelfLife.days(name: name, category: "Bakery")) <= 7)
    }

    @Test("Soft cheese and cooked eggs in oil keep three days, or a week when their name says more", arguments: [
        ("Ricotta In Olive Oil", 3), ("Feta Cubes In Olive Oil", 3), ("Eggs Fried In Olive Oil", 3), ("Eggs Boiled In Olive Oil", 7),
        ("Egg Whites Fried In Olive Oil", 7), ("Smoked Feta In Olive Oil", 7),
    ])
    func chilledFoodInOilKeepsForDays(name: String, atMost: Int) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= atMost)
    }

    @Test("Feta in olive oil keeps the oils' aisle and three days")
    func fetaInOilKeepsItsAisle() {
        #expect(CategoryClassifier.categorize("Feta In Olive Oil") == "Oils & Fats")
        #expect(shelfLife.days(name: "Feta In Olive Oil", category: "Oils & Fats") == 3)
    }

    @Test("A shop's name with an \"and\" doesn't hide the cheese or eggs", arguments: ["M&S", "M & S", "M and S", "Marks & Spencer"], [
        "Brie With Walnuts", "Brie & Walnuts", "Halloumi & Sesame Seeds", "Halloumi With Sweet Chilli Sauce", "Ricotta In Tomato Sauce",
        "Eggs With Walnuts", "Eggs And Black Bean Sauce",
    ])
    func shopNameWithAnAndKeepsTheFoodsDate(shop: String, food: String) throws {
        let name = "\(shop) \(food)"
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        let days = try #require(shelfLife.days(name: name, category: "Dairy & Eggs"))
        #expect(days == shelfLife.days(name: food, category: "Dairy & Eggs"))
        #expect(days <= 21)
    }

    @Test("Words before an \"and\" that name no food don't hide the eggs or cheese", arguments: [
        "Free Range & Organic Eggs With Walnuts", "Crackers And Brie With Walnuts",
    ])
    func wordsThatNameNoFoodKeepTheFoodsDate(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(shelfLife.days(name: name, category: "Dairy & Eggs") == 7)
    }

    @Test("A flavour or brand with an \"and\" doesn't hide the cheese or eggs", arguments: [
        "Salt & Pepper", "Salt and Pepper", "Chilli & Lime", "Honey & Mustard", "Honey & Co", "Garlic & Herb", "Lemon & Black Pepper",
        "M&S Salt & Pepper",
    ], [
        "Halloumi With Sweet Chilli Sauce", "Paneer In Curry Sauce", "Feta With Walnuts", "Eggs With Walnuts", "Mozzarella In Tomato Sauce",
    ])
    func flavourWithAnAndKeepsTheFoodsDate(flavour: String, food: String) throws {
        let name = "\(flavour) \(food)"
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 21)
    }

    @Test("A flavour or brand with an \"and\" doesn't hide cheese or eggs named last", arguments: [
        "Salt & Pepper", "Salt and Pepper", "Honey & Mustard", "Honey & Co", "Lemon & Black Pepper", "M&S Salt & Pepper",
    ], [
        "Halloumi", "Halloumi Slices", "Mozzarella Balls", "Feta Cheese", "Paneer", "Eggs", "Scotch Eggs", "Halloumi, Sliced",
    ])
    func flavourWithAnAndKeepsTheDateOfFoodNamedLast(flavour: String, food: String) throws {
        let name = "\(flavour) \(food)"
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 21)
    }

    @Test("One flavour with no \"and\" doesn't hide the cheese or eggs", arguments: [
        "Honey", "Black Pepper", "Sesame", "Peppercorn", "Salt 'n' Pepper",
    ], [
        "Halloumi", "Halloumi Slices", "Feta Cheese", "Paneer", "Eggs", "Mozzarella Balls", "Halloumi With Walnuts", "Paneer In Curry Sauce",
        "Eggs With Sweet Chilli Sauce",
    ])
    func oneFlavourKeepsTheFoodsDate(flavour: String, food: String) throws {
        let name = "\(flavour) \(food)"
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 21)
    }

    @Test("An \"or\" or \"without\" among the flavours doesn't hide the cheese or eggs", arguments: [
        "Olive Oil And 1 Or 2 Eggs", "Salt & Pepper 2 Or 3 Eggs", "Salt & Pepper Or Honey Halloumi", "M&S Made Without Wheat Scotch Eggs",
        "Honey Or Black Pepper Halloumi", "Honey And/Or Halloumi",
    ])
    func choiceOfFlavourKeepsTheFoodsDate(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 21)
    }

    @Test("Cheese and eggs cut or packed another way keep their own date", arguments: [
        "Salt & Pepper", "Honey",
    ], [
        "Halloumi Fries", "Halloumi Bites", "Halloumi Strips", "Halloumi Skewers", "Halloumi Burgers", "Halloumi 2 Pack", "Halloumi 2 x 200g",
        "Eggs Large", "Eggs Medium", "Eggs Small", "Feta Crumbles", "Brie Wheel", "Camembert Round", "Halloumi Fries With Chilli Sauce",
    ])
    func cutOrPackKeepsTheFoodsDate(flavour: String, food: String) throws {
        let name = "\(flavour) \(food)"
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 21)
    }

    @Test("A flavour doesn't hide a hard, blue or strained cheese", arguments: [
        "Honey", "Black Pepper", "Salt & Pepper", "Honey & Mustard",
    ], [
        "Cheddar", "Cheddar Cheese", "Cheddar Slices", "Cheddar 200g", "Stilton", "Gouda", "Gorgonzola", "Roquefort", "Havarti", "Fontina",
        "Provolone", "Pecorino", "Gruyère", "Labneh",
    ])
    func flavouredHardCheeseKeepsItsDate(flavour: String, food: String) throws {
        let name = "\(flavour) \(food)"
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 30)
    }

    @Test("Hard, blue and strained cheese with a cupboard food keeps its own date", arguments: [
        "Cheddar With Walnuts", "Cheddar And Walnuts", "Stilton With Honey", "Labneh With Honey", "Salt And Pepper Cheddar With Walnuts",
        "M&S Stilton With Walnuts", "Gouda With Sesame Seeds",
    ])
    func hardCheeseWithCupboardFoodKeepsItsDate(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 30)
    }

    @Test("Parmesan keeps no longer flavoured than plain", arguments: ["Black Pepper Parmesan", "Parmesan With Black Pepper"])
    func flavouredParmesanKeepsItsDate(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 180)
    }

    @Test("A cheese named before eggs or a softer cheese doesn't hide their shorter date", arguments: [
        "Honey Cheddar & Scrambled Eggs", "Black Pepper Cream Cheese And Poached Eggs", "Black Pepper Parmesan And Grated Mozzarella",
        "Cheddar Mozzarella",
    ])
    func cheeseBeforeEggsKeepsTheirDate(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(shelfLife.days(name: name, category: "Dairy & Eggs") == 7)
    }

    @Test("A word that is no flavour leaves a cheese the date of its whole name", arguments: [
        ("Grated Parmesan", 360), ("Vegan Cheddar", 120), ("Vegan Cheddar Cheese", 120), ("Cheddar", 30),
    ])
    func wordThatIsNoFlavourKeepsTheWholeNamesDate(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Cream, goat's and cottage cheese keep their own date after a flavour or with a sauce", arguments: [
        "Black Pepper Cream Cheese", "Cream Cheese With Sweet Chilli Sauce", "Salt & Pepper Cream Cheese With Sweet Chilli Sauce",
        "Black Pepper Goats Cheese", "Goats Cheese In Tomato Sauce", "Black Pepper Cottage Cheese",
    ])
    func creamCheeseKeepsItsDate(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 14)
    }

    @Test("Snacks and sauces flavoured with a hard cheese keep their months", arguments: [
        "Honey Cheddar Crackers", "Salt And Vinegar Cheddar Crisps", "Cheddar And Black Pepper Crisps", "Black Pepper Cheddar Biscuits",
        "Black Pepper Cheddar Twists", "Black Pepper Cheddar Straws", "Honey Cheddar Popcorn", "Black Pepper Parmesan Croutons",
        "Black Pepper Cheddar Oatcakes", "Black Pepper Parmesan Risotto", "Black Pepper Cheddar Powder", "Black Pepper Cheddar Sauce",
        "Black Pepper Cream Cheese Pretzels", "Black Pepper Cheddar Savouries", "Black Pepper Parmesan Shortbread", "Black Pepper Cheddar Curls",
        "Parmesan & Tomato Sauce", "Cream Cheese & Tomato Sauce", "Honey Cheddar & Tomato Sauce",
        "Stilton & Tomato Sauce", "Goats Cheese & Tomato Sauce", "Gorgonzola & Tomato Sauce", "Pecorino & Tomato Sauce", "Roquefort & Tomato Sauce",
        "Black Pepper Parmesan Breadcrumbs", "Honey Mustard Cheddar Nachos", "Black Pepper Cheddar Kettle Chips",
    ])
    func snackFlavouredWithHardCheeseKeepsItsMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Any word for the cut, size or pack after cheese or eggs keeps their own date", arguments: [
        "Honey Halloumi Kebabs", "Honey Halloumi Nuggets", "Honey Halloumi Dippers", "Honey Halloumi Portions", "Honey Halloumi Log",
        "Honey Halloumi Steaks", "Honey Halloumi Steak", "Honey Halloumi Mini", "Honey Halloumi Light", "Honey Halloumi Reduced Fat", "Honey Halloumi Multipack",
        "Honey Halloumi Family Size", "Honey Halloumi Pack Of 2", "Honey Halloumi 2 X 200 g", "Honey Halloumi Chips", "Honey Eggs Dozen",
        "Black Pepper Eggs Free Range", "Hot Honey Whipped Feta Dip", "Salt & Pepper Halloumi Kebabs", "Honey Halloumi Kebabs With Chilli Sauce",
        "Honey Feta Olive Halloumi Kebabs", "Eggs x 6 And Black Bean Sauce", "Honey Halloumi Nut Free", "Honey Halloumi Straws",
        "Black Pepper Mozzarella Twists", "Honey Halloumi Risotto", "Honey Halloumi May Contain Nuts",
    ])
    func anyCutOrPackKeepsTheFoodsDate(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 21)
    }

    @Test("Cheese flavoured after its name keeps its own date when a cut or a cooking word comes last", arguments: [
        "Honey Halloumi Pesto Marinated", "Honey Halloumi Mustard Glazed", "Honey Halloumi Popcorn Bites", "Black Pepper Paneer Masala Cubes",
        "Honey Halloumi Sriracha Fries", "Halloumi Pesto Marinated With Walnuts", "Paneer Masala Cubes With Chilli Sauce", "Honey Mozzarella Pesto Torn",
        "Honey Halloumi Olive Skewers", "Halloumi Olive Skewers With Chilli Sauce", "Walnut Feta Quinoa Burgers",
    ])
    func flavourBeforeTheCutKeepsTheFoodsDate(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: "Dairy & Eggs")) <= 7)
    }

    @Test("A cupboard food named after cheese or eggs keeps its months, whatever its pack", arguments: [
        "Black Pepper Egg Noodles Family Size", "Honey Egg Noodle Nests", "Black Pepper Egg Pasta Multipack", "Black Pepper Egg Replacer",
        "Black Pepper Halloumi Rub", "Black Pepper Halloumi Coating", "Black Pepper Feta Crackers Mini",
        "Honey Feta Dressing", "Black Pepper Paneer Seasoning Mix", "Sesame Egg Crisps Multipack",
        "Black Pepper Egg Mayonnaise", "Sesame Egg Biscuits", "Black Pepper Feta Popcorn", "Black Pepper Paneer Masala",
        "Black Pepper Egg Tagliatelle Nests", "Black Pepper Egg Lasagne Sheets", "Black Pepper Egg Vermicelli", "Black Pepper Egg Pappardelle",
        "Black Pepper Egg Fettucine", "Black Pepper Feta Wafers", "Black Pepper Feta Croutons", "Black Pepper Feta Oatcakes",
        "Black Pepper Egg Noodles Medium", "Black Pepper Egg Nests", "Black Pepper Egg Tagliolini", "Black Pepper Egg Spaetzle",
        "Black Pepper Egg Cannelloni", "Black Pepper Feta Breadsticks", "Black Pepper Feta Crispbread", "Black Pepper Feta Pretzels",
        "Black Pepper Feta Vinaigrette", "Black Pepper Mozzarella Passata", "Black Pepper Paneer Gravy", "Black Pepper Paneer Curry Kit",
        "Black Pepper Halloumi Marinade", "Black Pepper Halloumi Glaze", "Black Pepper Feta Soup",
    ])
    func cupboardFoodNamedAfterChilledFoodKeepsItsMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("A cupboard food made for eggs or cheese, without them or named after them keeps its months", arguments: [
        "Black Pepper For Eggs", "Salt And Pepper For Eggs", "Honey For Halloumi", "Rice Noodles Without Egg", "Soy Sauce Or Eggs",
        "Honey Egg Noodles", "Black Pepper Egg Noodles", "Honey Pickled Eggs", "Honey Halloumi (Jar)", "Black Pepper Halloumi Seasoning",
        "Sesame Egg Crackers",
    ])
    func cupboardFoodThatNamesChilledFoodKeepsItsMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Flavoured cheese and eggs keep a week when cooked, sold by weight or beside another food", arguments: [
        "Salt & Pepper Boiled Eggs", "Salt & Pepper Halloumi 225g", "Salt & Pepper Feta And Olives",
    ])
    func flavouredFoodCookedWeighedOrJoinedKeepsAWeek(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(shelfLife.days(name: name, category: "Dairy & Eggs") == 7)
    }

    @Test("Cupboard food with an \"and\" before eggs or cheese keeps its months when it's what is bought", arguments: [
        "Rice Vinegar And Eggs", "Olive Oil & Feta", "Salt & Pepper Egg Noodles", "Salt & Pepper Pickled Eggs",
        "Salt & Pepper Dried Egg", "Salt & Pepper Halloumi (Jar)", "Salt & Pepper Egg Fried Rice", "Salt & Pepper Halloumi Seasoning",
    ])
    func cupboardFoodBeforeChilledFoodNamedLastKeepsItsMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Herbs before a flavoured cheese keep their short date", arguments: [
        "Spinach & Basil Brie With Walnuts", "Tomato & Basil Brie With Walnuts",
    ])
    func herbsBeforeFlavouredCheeseKeepTheirDate(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 3)
    }

    @Test("Herbs before a flavoured cheese in a sauce or paste don't take its date", arguments: [
        "Tomato & Basil Brie In Hot Sauce", "Tomato & Basil Brie With Harissa Paste",
    ])
    func herbsBeforeFlavouredCheeseInSauceKeepForDays(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 7)
    }

    @Test("A sauce, oil or vinegar joined to eggs or cheese keeps its months", arguments: [
        "Tomato Ketchup And Eggs In Soy Sauce", "Rice Vinegar And Eggs In Soy Sauce", "Olive Oil & Feta With Honey",
        "Salt & Pepper Egg Noodles With Sesame Seeds", "Salt & Pepper Pickled Eggs With Walnuts", "Honey & Mustard Halloumi With Walnuts (Jar)",
        "Salt & Pepper Egg Fried Rice With Soy Sauce", "Salt & Pepper Cashews With Honey",
        "Salt & Pepper Crackers With Brie And Honey", "Walnuts & Almonds In Honey And Smoked Brie With Honey",
    ])
    func cupboardFoodWithAnAndKeepsItsMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("A shop's name with an \"and\" doesn't hide the vegetables before the cheese")
    func shopNameBeforeVegetablesAndCheeseKeepsForDays() throws {
        let name = "M&S Spinach & Paneer In Curry Sauce"
        #expect(CategoryClassifier.categorize(name) == "Produce")
        #expect(try #require(shelfLife.days(name: name, category: "Produce")) <= 7)
    }

    @Test("A shop's name doesn't shorten a sauce, a jar or cheese sold to keep", arguments: [
        "M&S Ricotta & Tomato Sauce", "M&S Egg & Tomato Sauce", "M&S Brie With Walnuts (Jar)", "M&S Pickled Eggs With Walnuts",
        "M&S Walnuts", "M&S Tomato & Mascarpone Sauce", "M&S Egg Noodles With Sesame Seeds",
    ])
    func shopNameWithAnAndKeepsTheCupboardDate(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Sauces named after soft cheese, and jars of it, keep for months", arguments: [
        "Ricotta & Tomato Sauce", "Mascarpone And Tomato Sauce", "Ricotta & Spinach Pasta Sauce", "Mascarpone & Tomato Pasta Sauce", "Ricotta In Tomato Sauce (Jar)",
        "Rice Noodles And Egg Noodles In Soy Sauce", "Rice Vinegar And Eggs In Soy Sauce",
    ])
    func saucesNamedAfterSoftCheeseKeepForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Eggs and soft cheese keep their own date with nuts, seeds, pulses, noodles or cocoa", arguments: [
        "Eggs With Walnuts", "Brie With Walnuts", "Brie And Walnuts", "Ricotta With Pistachios", "Camembert With Pecans",
        "Feta & Pine Nuts", "Paneer With Cashews", "Halloumi With Sesame Seeds", "Halloumi In Sesame Seeds", "Eggs With Tahini",
        "Mascarpone With Nutella", "Rice And Eggs With Cashews", "Eggs With Peanuts", "Paneer With Lentils", "Feta With Chickpeas",
        "Feta And Chickpeas", "Eggs With Black Beans", "Eggs With Cocoa Powder",
        "Halloumi And Sesame Seeds", "Brie & Smoked Almonds", "Eggs And Baked Beans", "Paneer And Cooked Lentils",
        "Feta And Cashew Nuts", "Brie & Pecan Nuts", "Brie & Walnut Halves", "Feta And Walnut Pieces", "Feta And Almond Flakes",
        "Eggs And Smooth Peanut Butter",
    ])
    func eggsAndSoftCheeseKeepTheirDateWithCupboardFood(name: String) throws {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle == "Dairy & Eggs")
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("Eggs with noodles keep as long as eggs, not noodles")
    func eggsWithNoodlesKeepAsEggs() throws {
        #expect(try #require(shelfLife.days(name: "Eggs With Noodles", category: "Dairy & Eggs")) <= 21)
    }

    @Test("Vegetables named before soft cheese with nuts keep for days")
    func vegetablesWithCheeseAndNutsKeepForDays() throws {
        #expect(CategoryClassifier.categorize("Spinach And Feta With Pine Nuts") == "Produce")
        #expect(try #require(shelfLife.days(name: "Spinach And Feta With Pine Nuts", category: "Produce")) <= 7)
    }

    @Test("Eggs sold to keep, jars, and food named after eggs or cheese still keep for months beside nuts or pulses", arguments: [
        "Pickled Eggs With Walnuts", "Dried Egg With Walnuts", "Brie With Walnuts (Jar)", "Egg Noodles With Sesame Seeds",
        "Mozzarella & Walnut Pesto", "Mozzarella & Lentil Soup",
    ])
    func foodSoldToKeepWithNutsKeepsForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Bean curd is tofu", arguments: [
        "Bean Curd", "Firm Bean Curd", "Bean Curd Puffs", "Bean Curd In Black Bean Sauce", "Bean Curd With Hot Sauce", "Bean Curd And Rice",
        "Beancurd", "Bean-Curd In Black Bean Sauce", "Bean Curds", "Soybean Curd",
    ])
    func beanCurdKeepsAWeek(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 7)
    }

    @Test("Bean curd sold dried or fermented, and its sauce, keep for months", arguments: [
        "Dried Bean Curd", "Fermented Bean Curd", "Red Bean Curd", "Bean Curd Sheets", "Bean Curd Sticks", "Bean Curd Skin", "Bean Curd Sauce",
        "Bean Curd Knots", "Bean Curd Rolls", "Stinky Bean Curd", "Red-Bean Curd", "Red  Bean Curd", "Bean Curd  Sheets",
    ])
    func beanCurdSoldToKeepKeepsForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Tofu keeps a week, whatever kind it is", arguments: [
        "Firm Tofu", "Extra-Firm Tofu", "Silken Tofu", "Smoked Tofu", "Marinated Tofu Pieces", "Tofu Puffs", "Tofu, Medium Firm",
        "Block Firm Or Extra-Firm Tofu", "Tofu 280g", "Tofu With Rice", "Tofu With Kidney Beans", "Lentils And Tofu",
        "Tofu With Dried Mushrooms", "Firm Tofu And A Can Of Chickpeas", "Smoked Tofu With UHT Coconut Milk",
        "Firm Tofu, Tinned Chickpeas", "Firm Tofu (Or Tinned Chickpeas)", "Tofu, Canned Tomatoes", "Tofu, Jarred Peppers",
        "Tofu In Cubes", "Firm Tofu Cut In Large Cubes", "Firm Tofu In Slices", "Firm Tofu, Drained And Sliced",
    ])
    func everyKindOfTofuKeepsAWeek(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 7)
    }

    @Test("Tofu with a food that keeps less long takes that food's date", arguments: [
        ("Tofu With Spinach", 3), ("Spinach & Tofu", 3), ("Tofu With Rice And Spinach", 3), ("Smoked Tofu And Edamame", 4), ("Firm Tofu With Prawns", 1),
    ])
    func tofuTakesTheShorterDate(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Tofu sold to keep, and mixes made for tofu, keep for months", arguments: [
        "UHT Silken Tofu", "Silken Tofu, Long Life", "Silken Tofu (Shelf Stable)", "Dried Tofu", "Freeze-Dried Tofu", "Fermented Tofu",
        "Preserved Tofu", "Tofu Powder", "Jar Of Tofu", "Smoked Tofu (Jar)", "Smoked Tofu In A Jar", "Smoked Tofu In A Jar 200g", "Tinned Tofu",
        "Silken Tofu In Water (Long Life)", "Tofu Seasoning", "Tofu Marinade 200g", "Tofu Scramble Mix",
    ])
    func tofuSoldToKeepKeepsForMonths(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days >= 180)
    }

    @Test("Tofu keeps a week when a flavour or a food beside it picks its aisle", arguments: [
        "Sesame Tofu", "Sesame Tofu Pieces", "Black Pepper Tofu", "Pepper Tofu Cubes, Drained", "Smoked Paprika Tofu", "Salt And Pepper Tofu",
        "Honey Tofu", "Soy Sauce Tofu", "Tofu With Sesame Seeds", "Sesame Seeds & Tofu", "Tofu Block In Sesame Seeds",
        "Firm Tofu And Fresh Coriander", "Firm Tofu With Tinned Chickpeas", "Tinned Chickpeas & Tofu", "Firm Tofu And Rice Noodles", "Tofu And Peanut Sauce",
    ])
    func tofuInAnyAisleKeepsAWeek(name: String) {
        let aisle = CategoryClassifier.categorize(name)
        #expect(aisle != "Legumes & Pulses")
        #expect(shelfLife.days(name: name, category: aisle) == 7)
    }

    @Test("Sauces and seasonings named after tofu, and flavoured tofu sold to keep, keep for months", arguments: [
        "Tofu Sauce", "Mapo Tofu Sauce", "Mapo Tofu Paste", "Stir Fry Sauce For Tofu", "Sesame Seeds For Tofu", "Tofu & Sesame Oil Dressing",
        "Tofu And Black Pepper Seasoning", "Salt And Pepper Tofu Seasoning", "Sesame Tofu (UHT)", "Dried Sesame Tofu", "Sesame Tofu (Jar)",
        "Tinned Sesame Tofu", "Tofu, Tinned", "Canned Tofu With Sesame Seeds", "Jarred Tofu",
    ])
    func cupboardFoodNamedAfterTofuKeepsForMonths(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days >= 180)
    }

    @Test("Tofu keeps a week whatever cut, finish or coating its name ends with", arguments: [
        "Sesame Tofu Strips", "Sesame Tofu Nuggets", "Honey Tofu Bites", "Black Pepper Tofu Steaks", "Sesame Tofu Marinated",
        "Sesame Tofu Extra Firm", "Tofu Sesame", "Firm Tofu Or Canned Chickpeas", "Tofu Marinated In Soy Sauce",
        "Tofu Topped With Sesame Seeds", "Tofu Five Spice", "Canned Chickpeas Or Tofu",
        "Firm Tofu With Canned Or Cooked Chickpeas", "Firm Tofu, Or With Rice",
        "Dried Or Fresh Tofu", "Sesame Tofu Or Soy Sauce", "Sesame Tofu, Extra Crisp", "Honey Tofu Crisp", "Firm Tofu, Tinned Or Cooked Chickpeas",
    ])
    func tofuWithAnyWordAfterItKeepsAWeek(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 7)
    }

    @Test("Cupboard food named after tofu keeps for months, whatever words follow", arguments: [
        "Sesame Tofu Crackers", "Tofu Sesame Dressing", "Tofu Stir Fry Sauce", "Honey Tofu Glaze", "Sesame Tofu Sauce Sachets",
        "Black Pepper Tofu Seasoning Packet", "Sesame Tofu Strips (Jar)", "Tinned Sesame Tofu Strips", "Dried Sesame Tofu Strips",
        "Canned Or Jarred Tofu", "Sesame Tofu, Canned Or Jarred",
        "Sesame Tofu Soup", "Sesame Tofu Broth", "Sesame Tofu Stock", "Sesame Tofu Chips", "Sesame Tofu Crisps", "Sesame Tofu Coating",
        "Sesame Tofu Rub",
    ])
    func cupboardFoodWithAnyWordAfterTofuKeepsForMonths(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days >= 180)
    }

    @Test("A percentage doesn't change how long the food keeps", arguments: [
        ("35% Cream", "Cream", "Dairy & Eggs"), ("70% Dark Chocolate", "Dark Chocolate", "Baking Supplies"), ("5 per cent fat olives", "fat olives", "Sauces & Condiments"),
    ] as [(String, String, String)])
    func percentageKeepsTheFoodsDate(name: String, food: String, category: String) {
        #expect(shelfLife.days(name: name, category: category) == shelfLife.days(name: food, category: category))
    }

    @Test("A recipe's piece or tin of a food gets a date of its own", arguments: [
        ("2cm piece of pumpkin", 3), ("2cm piece fresh ginger", 14), ("can condensed milk", 360), ("can black beans", 360),
    ] as [(String, Int)])
    func pieceAndTinKeepTheirDate(line: String, days: Int) throws {
        let item = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 400, unit: "g", name: line)))
        #expect(shelfLife.days(name: item.name, category: CategoryClassifier.categorize(item.name)) == days)
    }

    @Test("Powdered ginger typed At home is the spice, dated as ground ginger is", arguments: ["Powdered Ginger", "powdered ginger", "Powdered Ginger 50g"])
    func powderedGingerKeepsAsGroundGingerDoes(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dried Spices & Seasonings")
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == shelfLife.days(name: "Ground Ginger", category: "Dried Spices & Seasonings"))
    }

    @Test("Tofu bought by the can keeps the tin's year")
    func tofuByTheCanKeepsForMonths() {
        #expect(shelfLife.days(name: "Fried Tofu", category: "Canned & Jarred") == 360)
    }

    @Test("Frozen tofu of any kind gets no date", arguments: ["Frozen Firm Tofu", "Smoked Tofu, Frozen"])
    func frozenTofuGetsNoDate(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == nil)
    }

    @Test("Burgers, kebabs and meat balls named with poultry or fish take its shorter date", arguments: [
        ("Burgers (Chicken)", "Poultry"), ("Burgers, Turkey", "Poultry"), ("Kebabs (Prawn)", "Seafood"),
        ("Turkey Meat Balls", "Poultry"), ("Chicken Meat Balls In Tomato Sauce", "Poultry"),
    ])
    func burgersOfPoultryOrFishKeepTheirDate(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(shelfLife.days(name: name, category: aisle) == 1)
    }

    @Test("Tinned kippers keep their year", arguments: [
        "Tinned Kippers", "Kippers In Oil", "Kipper Fillets In Brine", "Kippers In Tomato Sauce", "Kippers With Tomato Sauce",
    ])
    func tinnedKippersKeepForMonths(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days >= 180)
    }

    @Test("Meat named before poultry or fish takes their shorter date and aisle", arguments: [
        ("Ham And Chicken", "Poultry"), ("Ham & Turkey", "Poultry"), ("Steak And Prawns", "Seafood"), ("Pork With Anchovies", "Seafood"),
        ("Bacon And Chicken With Hot Sauce", "Poultry"), ("Bacon And Chicken In Hot Sauce", "Poultry"),
    ])
    func meatWithPoultryOrFishKeepsTheirDate(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(shelfLife.days(name: name, category: aisle) == 1)
    }

    @Test("Beans or a long-life sauce beside fresh fish or meat don't make it a tin", arguments: [
        "Cod In Tomato Sauce With Baked Beans", "Chicken In Hot Sauce And Baked Beans", "Chicken With Sausage And Beans In Tomato Sauce",
        "Fresh Sausages With Beans In Tomato Sauce", "Sausage And Bean Salad In Hot Sauce", "Sausages With Beans In White Wine",
        "Chicken / Hot Sauce", "Chicken In UHT Coconut Milk Sauce", "Beef Mince With UHT Coconut Milk", "Prawns With Shelf Stable Hot Sauce",
    ])
    func fishOrMeatWithBeansKeepsForDays(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days <= 3)
    }

    @Test("Meat joined to another food never keeps longer than the two together", arguments: [
        "Ham And Pineapple Pizza", "Bacon And Beans", "Ham & Pease Pudding",
    ])
    func joinedFoodKeepsTheShorterDate(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 3)
    }

    @Test("A tin, jar or pouch of fish or meat in a sauce keeps for months", arguments: [
        "Sardines In Hot Tomato Sauce", "Sardines In Tomato Sauce And Basil", "Herring In Mustard Sauce (Jar)",
        "Jar Of Herring In Mustard Sauce", "Cod In Hot Sauce, Long Life", "Chicken Soup In A Can", "Chicken Soup In A Pouch",
        "Beans And Sausages In Tomato Sauce", "Pork And Beans In Tomato Sauce", "Sausages And Beans In Tomato Sauce",
        "Sausages With Beans In Tomato Sauce", "Beans With Sausages In Tomato Sauce", "Baked Beans And Bacon In Tomato Sauce",
        "Sardines With Tomato Sauce", "Chicken With Hot Sauce (Jar)",
    ])
    func packagedFoodInASauceKeepsForMonths(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days >= 180)
    }

    @Test("Frozen food in a sauce gets no use-by guess, though the cook files it as fresh", arguments: [
        ("Chicken In Hot Sauce (Frozen)", "Poultry"), ("Cod In Hot Sauce, Frozen", "Seafood"), ("Prawns In Frozen Sauce", "Seafood"),
    ])
    func frozenFoodInASauceGetsNoDate(name: String, category: String) {
        #expect(shelfLife.days(name: name, category: category) == nil)
    }

    @Test("Other food in the tins aisle keeps its own date", arguments: [
        ("Artichokes In Oil", 3), ("Coconut Milk", 7), ("Fresh Tuna In Olive Oil", 3), ("Salmon In Olive Oil", 3),
    ])
    func otherFoodWithTheTinsKeepsItsDate(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: "Canned & Jarred") == days)
    }

    @Test("A pickled food put away keeps as long as a jar, not three days", arguments: [
        "Pickled Onions", "Pickled Garlic", "Pickled Vegetables", "Pickled Samphire", "Sweet Pickled Onions",
        "Drained Pickled Onions", "Japanese Pickled Cucumber", "Korean Pickled Radish",
        "Vegetables, Pickled", "Onions (pickled)", "Chinese Pickled Vegetables",
    ])
    func pickledKeepsAsAJar(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 360)
    }

    @Test("Pickled vegetables the cook made or opened keep for days, never a spice's year", arguments: [
        "Homemade Pickled Peppers", "Pickled Peppers, Homemade", "Peppers, Pickled, Opened", "Homemade Pickled Gherkins",
        "Gherkins, Pickled, Opened", "Homemade Pickled Vegetables", "Vegetables, Pickled, Leftover", "Leftover Pickled Peppers",
        "Homemade Pickled Onions", "Pickled Peppers (Homemade, Drained)",
        "Homemade Pickled Peppers And Onions", "Homemade Pickled Peppers And Cockles", "Homemade Pickled Eggs And Peppers",
        "Pickled Peppers Opened", "Pickled Gherkins Homemade", "Mum's Pickled Peppers", "Spicy Homemade Pickled Peppers",
        "Mom's Pickled Peppers", "A Few Homemade Pickled Peppers", "Pickled Peppers Already Opened", "Pickled Gherkins Opened Last Week",
        "Homemade Pickled Peppers And Olives", "Homemade Pickled Peppers And Rice", "Homemade Pickled Peppers And Ginger", "Homemade Pickled Ginger",
    ])
    func pickledAtHomeKeepsForDays(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days <= 7)
    }

    @Test("Cooked rice beside homemade pickles keeps its day", arguments: [
        "Homemade Pickled Gherkins And Rice", "Homemade Pickled Vegetables And Rice", "Crunchy Homemade Pickled Jalapeños And Rice",
    ])
    func riceBesideHomemadePicklesKeepsItsDay(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 1)
    }

    @Test("Meat or fish beside pickled vegetables never borrows the jar's year", arguments: [
        "Pickled Pork And Vegetables", "Pickled Herring And Gherkins", "Chicken With Pickled Vegetables",
        "Pickled Cockles And Onions", "Sweet Pickled Eel And Cucumber", "Pickled Whelks With Onions",
        "Pickled Cockles In Onions", "Pickled Cockles Or Onions", "Pickled Cockles Plus Onions", "Pickled Herring On Samphire",
        "Pickled Herring Over Vegetables", "Pickled Pork Vegetables",
        "Pickled Onions, Cockles", "Pickled Onions, Leftover", "Pickled Onions (or Fresh)",
        "Pickled Gherkins, Leftover", "Pickled Vegetables, Opened", "Pickled Peppers, Cockles",
        "Pickled Banana Peppers And Feta", "Pickled Long Peppers And Feta", "Pickled Sweet Peppers And Cheese",
    ])
    func meatBesideThePickledKeepsItsDate(name: String) throws {
        let days = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days <= 3)
    }

    @Test("A fresh chilli called a pepper keeps for days, not a spice jar's year", arguments: [
        "Serrano Pepper", "Jalapeño Pepper", "Large Jalapenos", "Scotch Bonnet Peppers",
        "Padron Peppers", "Anaheim Peppers", "Banana Pepper", "Ghost Pepper", "Mixed Peppers",
        "Long Peppers", "Turkish Peppers", "Italian Peppers", "Pimento Peppers", "Bullhorn Peppers", "mixed sliced peppers",
        "Fresh Piquillo Peppers", "Peppadew Peppers, opened", "Stuffed Peppadew Peppers",
        "Corno di Toro", "Cowhorn Peppers", "Long Thin Peppers", "Italian Frying Peppers", "Stuffed Peppers", "Peppadew Stuffed Peppers", "Pimiento",
        "Peppadew, opened", "long thin peppers with honey", "romano peppers with maple syrup", "padron peppers and honey",
    ])
    func freshChilliPepperKeepsForDays(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 3)
    }

    @Test("A vegetable stuffed with meat or fish, said in a note, keeps a day, as the meat does", arguments: [
        "piquillo peppers, stuffed with cod", "romano peppers, stuffed with chicken", "peppers, stuffed with chicken",
        "romano peppers, stuffed with chicken and vegetables", "mushrooms, stuffed with crab",
        "romano peppers, pre-stuffed with chicken", "romano peppers, stuffed with beef mince", "courgettes, stuffed with pork mince and rice",
        "chicken breast stuffed with lamb",
    ])
    func vegetableStuffedWithMeatKeepsAsTheMeat(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 1)
    }

    @Test("Peppers stuffed without meat, or with syrup, oil or salt, keep the vegetable's days", arguments: [
        "peppers, stuffed with rice", "peppers, for stuffing", "long thin peppers with treacle", "romano peppers + agave nectar",
        "long thin peppers with golden syrup and salt", "piquillo peppers w/ honey", "romano peppers with honey and olive oil",
        "peppers stuffed with rice", "romano peppers, sliced, drizzled with olive oil", "red peppers with golden syrup and salt",
    ])
    func stuffedOrFlavouredPepperKeepsForDays(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 3)
    }

    @Test("Bell peppers and chillies with olive oil keep their own days, not the oil's", arguments: [
        ("red peppers with olive oil", 4), ("red peppers with honey and olive oil", 4), ("chillies with olive oil", 7),
    ])
    func pepperWithOilKeepsItsOwnDays(name: String, expected: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == expected)
        #expect(shelfLife.days(name: name, category: "Vegetables") == expected)
    }

    @Test("Fruit and vegetables with oil, syrup, salt, vinegar or soy sauce keep no longer than they do alone", arguments: [
        ("carrots with honey and olive oil", "carrots"), ("tomatoes with olive oil", "tomatoes"), ("carrots + agave nectar", "carrots"),
        ("tomatoes, drizzled with olive oil", "tomatoes"), ("spinach with olive oil", "spinach"), ("potatoes with salt", "potatoes"),
        ("tomatoes with basil and olive oil", "tomatoes"), ("carrots with olive oil and balsamic vinegar", "carrots"),
        ("romano peppers with soy sauce", "romano peppers"), ("apples with black pepper", "apples"), ("tomatoes, halved, with olive oil", "tomatoes"), ("aubergine, with olive oil", "aubergine"),
        ("tomatoes with olive oil, organic", "tomatoes"),
    ])
    func produceWithCupboardFlavoursKeepsNoLonger(name: String, food: String) throws {
        let alone = try #require(shelfLife.days(name: food, category: "Produce"))
        #expect(alone <= 30)
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= alone)
        #expect(try #require(shelfLife.days(name: name, category: "Vegetables")) <= alone)
    }

    @Test("Dried fruit with honey or oil keeps its months, other produce the days of what keeps least", arguments: [
        ("raisins with honey", 180), ("dates with olive oil", 180), ("potatoes with duck fat", 3), ("garlic with olive oil", 3),
        ("chilli with asparagus and olive oil", 3), ("oyster mushrooms with olive oil", 3),
    ])
    func flavouredProduceKeepsAsItsKindDoes(name: String, expected: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == expected)
    }

    @Test("Raw meat or fish after the oil on a vegetable's line keeps no longer than it does alone, wherever it's filed", arguments: [
        ("carrots with olive oil and chicken", "chicken"), ("tomatoes with olive oil with cod", "cod"), ("garlic with olive oil and prawns", "prawns"),
        ("romano peppers with olive oil and minced beef", "minced beef"), ("broccoli with sesame oil and beef mince", "beef mince"),
        ("carrots, sliced, with olive oil and chicken", "chicken"), ("peppers with olive oil and chicken", "chicken"),
        ("sweetcorn with olive oil and chicken", "chicken"), ("rice with olive oil and prawns", "prawns"), ("olive oil and chicken", "chicken"),
        ("soy sauce and salmon", "salmon"), ("noodles with soy sauce and beef mince", "beef mince"), ("ginger with soy sauce on cod fillets", "cod fillets"),
        ("carrots with duck fat or crab", "crab"), ("chilli with sea salt flakes or salmon", "salmon"),
        ("tomatoes & balsamic vinegar chicken sausages", "chicken sausages"), ("olive oil with prawns", "prawns"), ("olive oil and beef mince 5% fat", "beef mince 5% fat"), ("olive oil chicken", "chicken"),
        ("mushroom mix with olive oil and prawns", "prawns"), ("olive oil and mussels in white wine", "mussels in white wine"),
        ("garlic with olive oil and clams in white wine", "clams in white wine"), ("carrots with olive oil and chicken on noodles", "chicken"),
        ("noodles with fish sauce and prawns", "prawns"), ("broccoli with oyster sauce and beef mince", "beef mince"),
        ("rice with curry paste and chicken", "chicken"), ("oyster sauce and salmon", "salmon"), ("rice with black bean sauce and chicken", "chicken"),
        ("olive oil, garlic and prawns", "prawns"), ("rice, olive oil and chicken", "chicken"), ("noodles, soy sauce, and beef mince", "beef mince"),
        ("tomatoes with basil, olive oil and prawns", "prawns"), ("carrots, onions with olive oil and chicken", "chicken"),
        ("prawns, soy sauce or lamb chops", "prawns"), ("prawns with soy sauce and lamb chops", "prawns"),
        ("chicken, garlic, olive oil", "chicken"), ("prawns, garlic, olive oil", "prawns"),
        ("pasta, mustard and beef mince", "beef mince"), ("ketchup, onions and beef burgers", "beef burgers"), ("rice, prawns and peas", "prawns"),
        ("white wine, garlic, mussels", "mussels"), ("mustard, olive oil and chicken", "chicken"),
        ("olive oil, garlic, vegetable stock, prawns", "prawns"), ("lasagne, onions, olive oil, beef mince", "beef mince"), ("soup, chicken thighs, olive oil", "chicken thighs"),
    ])
    func meatAfterTheOilKeepsNoLonger(name: String, meat: String) throws {
        let alone = try #require(shelfLife.days(name: meat, category: CategoryClassifier.categorize(meat)))
        #expect(alone <= 3)
        // Put away with the oils before, or with the vegetables by the cook.
        for category in [CategoryClassifier.categorize(name), "Produce", "Vegetables", "Oils & Fats"] {
            #expect(try #require(shelfLife.days(name: name, category: category)) <= alone, "\(category)")
        }
    }

    @Test("A tin of a vegetable with oil and meat keeps the tins' months")
    func tinWithMeatAfterTheOilKeepsForMonths() {
        #expect(shelfLife.days(name: "carrots with olive oil and chicken, tinned", category: "Canned & Jarred") == 360)
    }

    @Test("A jar, and oil with a food only named after meat, keep their months beside the oil", arguments: [
        "tomato sauce with olive oil and beef", "crackers with olive oil and prawns", "chilli oil with crispy prawns", "olive oil and goose fat",
        "gravy with olive oil and beef", "soy sauce and beef jerky",
        "tomato sauce with beef", "instant noodles with oyster sauce and beef", "noodles with fish sauce and prawn crackers",
        "tomato sauce, basil and beef", "olive oil, garlic and chicken stock powder", "olive oil, great with garlic and prawns",
        "pot noodle, chicken, mushroom", "pasta sauce, tomato, beef", "rice, peas and prawn crackers",
    ])
    func jarWithMeatAfterTheOilKeepsForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("A line that names no food before its oil gets the cupboard's days", arguments: ["with olive oil", "and olive oil", "+ honey", "sliced, with olive oil"])
    func oilWithNoFoodBeforeIt(name: String) {
        #expect(shelfLife.days(name: name, category: "Produce") != nil)
        #expect(["Oils & Fats", "Sweeteners"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("Peppers stuffed with mince keep a day wherever the cook files them", arguments: ["Meat", "Produce", "Vegetables"])
    func stuffedPepperKeepsAsItsMinceInAnyAisle(category: String) {
        #expect(shelfLife.days(name: "peppers, stuffed with beef mince", category: category) == 1)
    }

    @Test("Case, spacing and plurals don't change the answer")
    func normalisesNames() {
        #expect(shelfLife.days(name: "  CHICKEN THIGH ", category: "Poultry") == 1)
        #expect(shelfLife.days(name: "chicken thigh", category: "Poultry") == shelfLife.days(name: "Chicken thighs", category: "Poultry"))
    }

    @Test("A UK one-word name keeps as long as the catalogue's name for it (FoodsList.synonyms)", arguments: [
        ("Courgettes", "Zucchini", "Vegetables", 7),
        ("Rocket", "Arugula", "Vegetables", 3),
        ("Beetroot", "Beet", "Vegetables", 7),
        ("Swedes", "Rutabaga", "Vegetables", 14),
        ("Aubergines", "Eggplant", "Vegetables", 4),
        ("Bicarb", "Baking Soda", "Baking Supplies", 730),
    ])
    func ukNamesFoldToCatalogue(uk: String, catalogue: String, category: String, days: Int) {
        #expect(shelfLife.days(name: uk, category: category) == days)
        #expect(shelfLife.days(name: uk, category: category) == shelfLife.days(name: catalogue, category: category))
    }

    @Test("Every one-word UK synonym but sweetcorn and mince agrees with its catalogue name")
    func everyOneWordSynonymAgrees() {
        for (uk, food) in FoodsList.synonyms where !uk.contains(" ") && !["sweetcorn", "mince"].contains(uk) {
            #expect(
                shelfLife.days(name: uk, category: "Vegetables") == shelfLife.days(name: food, category: "Vegetables"),
                "\(uk) → \(food)"
            )
        }
    }

    @Test("Tinned sweetcorn named plainly never borrows corn on the cob's single day")
    func sweetcornIsNotCornOnTheCob() {
        #expect(shelfLife.days(name: "Sweetcorn", category: "Canned & Jarred") == 360)
    }

    @Test("UK mince stays FoodKeeper's ground meat, whatever the animal")
    func lambMinceIsGround() {
        #expect(shelfLife.days(name: "Lamb mince", category: "Meat") == 1)
    }

    // MARK: Matching rules (own table)

    private func table(_ entries: [ShelfLife.Entry], fallback: [String: Int] = [:]) -> ShelfLife {
        ShelfLife(table: ShelfLife.Table(categoryFallback: fallback, entries: entries))
    }

    @Test("A shelf-stable entry answers a fresh aisle only when the name says canned")
    func shelfStableNeedsTheWord() {
        let life = table([
            ShelfLife.Entry(name: "Tuna", subtitle: "packet", group: "Shelf Stable Foods", days: 540),
            ShelfLife.Entry(name: "Fatty fish", keywords: ["tuna"], group: "Seafood / Fresh", days: 1),
        ])
        #expect(life.days(name: "Tuna", category: "Seafood") == 1)
        #expect(life.days(name: "Tuna pouch", category: "Seafood") == 540)
    }

    @Test("An exact name beats a keyword")
    func exactNameWins() {
        let life = table([
            ShelfLife.Entry(name: "Pear", days: 5),
            ShelfLife.Entry(name: "Stone fruit", keywords: ["pear"], days: 2),
        ])
        #expect(life.days(name: "Pears", category: "Fruits") == 5)
    }

    @Test("Equal matches give the cautious one")
    func tiesAreCautious() {
        let life = table([
            ShelfLife.Entry(name: "Cheese", subtitle: "hard", keywords: ["cheddar"], days: 180),
            ShelfLife.Entry(name: "Cheese", subtitle: "grated", keywords: ["cheddar"], days: 30),
        ])
        #expect(life.days(name: "Cheddar", category: "Dairy & Eggs") == 30)
    }

    @Test("The most shared words win")
    func longestOverlapWins() {
        let life = table([
            ShelfLife.Entry(name: "Chicken", subtitle: "whole", days: 2),
            ShelfLife.Entry(name: "Chicken parts", subtitle: "legs or thighs", days: 1),
            ShelfLife.Entry(name: "Turkey", subtitle: "thighs", days: 3),
        ])
        #expect(life.days(name: "Chicken thighs", category: "Poultry") == 1)
    }

    @Test("One shared word isn't enough when the name says more")
    func partialOverlapFallsBack() {
        let life = table([ShelfLife.Entry(name: "Beans and peas", subtitle: "green", days: 3)], fallback: ["Legumes & Pulses": 180])
        #expect(life.days(name: "Kidney beans", category: "Legumes & Pulses") == 180)
    }

    @Test("A processed entry needs the name to say so")
    func qualifiedEntriesNeedTheWord() {
        let life = table([
            ShelfLife.Entry(name: "Milk", days: 7),
            ShelfLife.Entry(name: "Milk", subtitle: "evaporated", days: 365),
        ])
        #expect(life.days(name: "Milk", category: "Dairy & Eggs") == 7)
        #expect(life.days(name: "Evaporated milk", category: "Dairy & Eggs") == 365)
    }

    @Test("An empty table gives no date")
    func emptyTable() {
        #expect(table([]).days(name: "Milk", category: "Dairy & Eggs") == nil)
    }

    @Test("A jar listed without the word \"jar\" still keeps for months", arguments: [
        "pasta sauce", "passata", "tomato passata", "pesto", "pickled onions", "honey", "peanut butter",
    ])
    func aJarListedByItsFoodKeepsForMonths(food: String) throws {
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 1, unit: "", name: "jar \(food)")))
        #expect(line.unit == "jar")
        let days = try #require(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)))
        #expect(days >= 90)
    }

    @Test("Jam, marmalade, chutney, lemon curd and apple butter keep for months", arguments: [
        ("Strawberry Jam", 180), ("Jam", 180), ("Orange Marmalade", 180), ("Lemon Curd", 180), ("Apple Butter", 180),
        ("Apricot Jam Or Marmalade", 180), ("Raspberry Jam, warmed", 180), ("Mango Chutney", 365), ("Chutney", 365),
        ("Apple & Ginger Chutney", 365),
    ] as [(String, Int)])
    func fruitPreservesKeepForMonths(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Jam put away before it had its own aisle keeps for months", arguments: ["Produce", "Fruits", "Vegetables", "Other"])
    func jamFiledWithTheFruitKeepsForMonths(category: String) {
        #expect(shelfLife.days(name: "Strawberry Jam", category: category) == 180)
    }

    @Test("Preserves the cook made, or keeps with the dairy, keep for days", arguments: [
        ("Homemade Strawberry Jam", "Produce"), ("Strawberry Jam (Homemade)", "Produce"), ("Lemon Curd", "Dairy & Eggs"),
        ("Fresh Mango Chutney", "Produce"), ("Mint Chutney", "Herbs & Fresh Spices"), ("Strawberries And Raspberry Jam", "Produce"),
        ("Strawberry Jam, fresh strawberries", "Produce"), ("Coconut Chutney", "Produce"),
        ("Green Chutney", "Produce"), ("Tomato Chutney", "Produce"), ("Mango Chutney, mixed with yoghurt", "Produce"),
        ("Apple - Butter", "Produce"),
    ] as [(String, String)])
    func freshPreservesKeepForDays(name: String, category: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: category)) <= 14)
    }

    @Test("A preserve the cook makes says so on the list, so it keeps for days once put away", arguments: [
        ("fresh mango chutney", "Fresh Mango Chutney"), ("mango chutney (fresh)", "Fresh Mango Chutney"),
        ("mango chutney, freshly made", "Fresh Mango Chutney"), ("strawberry jam (homemade)", "Homemade Strawberry Jam"),
        ("mango chutney (see recipe)", "Homemade Mango Chutney"), ("fresh lemon curd", "Fresh Lemon Curd"),
        ("homemade strawberry jam", "Homemade Strawberry Jam"),
    ] as [(String, String)])
    func aMadePreserveSaysSoOnTheList(written: String, listed: String) throws {
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 200, unit: "g", name: written)))
        #expect(line.name == listed)
        #expect(try #require(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name))) <= 7)
    }

    @Test("An import keeps the bracket that says a preserve is made", arguments: [
        "200g lemon curd (homemade)", "2 tbsp strawberry jam (see recipe)", "4 tbsp mango chutney (fresh)", "100g apple butter (home-made)",
        "1 jar strawberry jam (homemade)", "200g lemon curd (homemade), warmed", "200g (homemade) lemon curd", "lemon curd (homemade) 200g",
        "200g strawberry jam (homemade) (optional)", "200g lemon curd (homemade) for the filling",
    ])
    func anImportedMadePreserveKeepsForDays(written: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(try #require(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name))) <= 7)
    }

    @Test("An import still drops any other bracket after a preserve or butter", arguments: [
        ("2 tbsp strawberry jam (about 40g)", "strawberry jam"), ("50g butter (homemade)", "butter"),
        ("2 tbsp strawberry jam (homemade or shop-bought)", "strawberry jam"), ("200g curd (fresh)", "curd"),
        ("200g bean curd (fresh)", "bean curd"), ("200g cheese curd (fresh)", "cheese curd"),
        ("2 tbsp strawberry jam (not homemade)", "strawberry jam"),
    ] as [(String, String)])
    func anImportDropsOtherBrackets(written: String, name: String) {
        #expect(IngredientLineParser.parse(written).name == name)
    }

    @Test("A bought preserve lists by its plain name", arguments: [
        "strawberry jam", "strawberry jam, warmed", "strawberry jam, plus fresh strawberries", "strawberry jam (homemade or shop-bought)",
        "strawberry jam, for homemade scones", "strawberry jam (not homemade)", "strawberry jam (made in France)",
        "strawberry jam, warmed in a pan above boiling water", "strawberry jam, plus fresh sprigs to serve",
    ])
    func aBoughtPreserveKeepsItsPlainName(written: String) throws {
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 200, unit: "g", name: written)))
        #expect(line.name == "Strawberry Jam")
        #expect(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)) == 180)
    }

    @Test("Pesto and passata named with their flavour keep for months", arguments: [
        ("Pesto", 180), ("Basil Pesto", 180), ("Tomato And Basil Pesto", 180), ("Red Pepper Pesto", 180), ("Sun-Dried Tomato Pesto", 180),
        ("Passata", 365), ("Basil Passata", 365), ("Passata With Basil", 365), ("Tomato And Basil Passata", 365),
    ] as [(String, Int)])
    func pestoAndPassataKeepForMonths(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Pesto put away by its flavour before the list said \"homemade\" may be, so it keeps for days", arguments: [
        ("Basil Pesto", "Herbs & Fresh Spices"), ("Passata With Basil", "Herbs & Fresh Spices"), ("Red Pepper Pesto", "Produce"),
        ("Tomato Pesto", "Produce"), ("Passata With Garlic", "Produce"),
    ] as [(String, String)])
    func pestoFiledByItsFlavourKeepsForDays(name: String, category: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: category)) <= 7)
    }

    @Test("Fresh or homemade pesto and passata say so on the list, so they keep for days", arguments: [
        ("1 jar fresh pesto", "Fresh Pesto"), ("100g fresh basil pesto", "Fresh Basil Pesto"), ("100g pesto (homemade)", "Homemade Pesto"),
        ("100g homemade basil pesto", "Homemade Basil Pesto"), ("4 tbsp basil pesto (see recipe)", "Homemade Basil Pesto"),
        ("1 fresh tomato passata", "Fresh Tomato Passata"), ("400g passata (homemade)", "Homemade Passata"),
        ("400g fresh passata with basil", "Fresh Passata With Basil"),
        ("100g fresh basil pesto or red pesto", "Fresh Basil Pesto Or Red Pesto"), ("100g basil pesto (fresh, not from a jar)", "Fresh Basil Pesto"),
        ("100g basil pesto (homemade, not shop-bought)", "Homemade Basil Pesto"), ("100g basil pesto, fresh not jarred", "Fresh Basil Pesto"),
        ("100g basil pesto (fresh from the deli)", "Fresh Basil Pesto"), ("100g basil pesto, made with fresh basil", "Fresh Basil Pesto"),
        ("100g basil pesto, chilled", "Fresh Basil Pesto"), ("100g basil pesto (defrosted)", "Fresh Basil Pesto"),
        ("100g basil pesto (handmade)", "Homemade Basil Pesto"), ("100g basil pesto (fresh or homemade)", "Homemade Basil Pesto"),
        ("100g basil pesto (freshly prepared)", "Fresh Basil Pesto"), ("100g basil pesto (fresh if possible)", "Fresh Basil Pesto"),
        ("200g strawberry jam (freshly prepared)", "Fresh Strawberry Jam"), ("200g mango chutney, fresh if possible", "Fresh Mango Chutney"),
        ("200g lemon curd (fresh, chilled)", "Fresh Lemon Curd"), ("(homemade) - strawberry jam", "Homemade - Strawberry Jam"),
        ("100g basil pesto (not shop-bought, homemade)", "Homemade Basil Pesto"), ("100g basil pesto (hand-made)", "Homemade Basil Pesto"),
        ("100g basil pesto (made earlier)", "Homemade Basil Pesto"), ("100g basil pesto (from the deli counter)", "Fresh Basil Pesto"),
        ("100g basil pesto, from the chiller cabinet", "Fresh Basil Pesto"),
        ("200g mango chutney, see note on how to make", "Homemade Mango Chutney"), ("100g basil pesto (from step 1)", "Homemade Basil Pesto"),
        ("200g pesto, made in step 2 and used in step 3", "Homemade Pesto"), ("200g pesto, used from step 1", "Homemade Pesto"),
        ("200g pesto, see recipe notes for how to do it", "Homemade Pesto"), ("200g passata, cooked tomatoes, sieved", "Homemade Passata"),
        ("200g leftover homemade pesto or bought", "Leftover Homemade Pesto Or Bought"), ("200g homemade or store-bought pesto", "Homemade Or Store-Bought Pesto"),
        ("200g fresh pesto bought from the deli or market", "Pesto Bought From The Deli Or Market"),
    ] as [(String, String)])
    func aMadePestoOrPassataKeepsForDays(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(try #require(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name))) <= 7)
    }

    @Test("A note that isn't about how pesto or passata is made leaves the shop's jar", arguments: [
        ("300g passata, cooked until thick", "Passata"), ("300g passata (see notes)", "Passata"), ("300g passata, fresh basil", "Passata"),
        ("100g pesto, plus fresh basil", "Pesto"), ("100g pesto (homemade or shop-bought)", "Pesto"), ("100g pesto (not homemade)", "Pesto"),
        ("100g fresh or jarred pesto", "Jarred Pesto"),
    ] as [(String, String)])
    func aBoughtPestoOrPassataKeepsItsPlainName(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(try #require(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name))) >= 180)
    }

    @Test("An import drops the bracket of a food that pesto or jam is only made from or goes with", arguments: [
        ("50g parmesan (freshly grated), for the pesto", "Parmesan"), ("300g tomatoes (fresh), for passata", "Tomatoes"),
        ("200g gnocchi (fresh) with pesto", "Gnocchi With Pesto"), ("300g strawberries (fresh), for the jam", "Strawberries"),
        ("1 handful basil (fresh), for the pesto", "Basil"),
    ] as [(String, String)])
    func aBracketBeforeAnotherFoodIsDropped(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
    }

    @Test("A herb or fresh food beside pesto keeps for days", arguments: [
        ("Basil And Pesto", "Herbs & Fresh Spices"), ("Basil And Tomato Passata", "Herbs & Fresh Spices"), ("Tomatoes And Pesto", "Produce"),
        ("Pesto", "Dairy & Eggs"), ("Onion And Tomato Passata", "Produce"), ("Tomatoes And Tomato Passata", "Produce"),
        ("Tomato And Red Pesto", "Produce"), ("Red Pepper & Green Pesto", "Produce"), ("Tomato + Basil Pesto", "Produce"), ("Red Pepper/Basil Pesto", "Produce"),
    ] as [(String, String)])
    func freshFoodBesidePestoKeepsForDays(name: String, category: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: category)) <= 10)
    }

    @Test("A jar, spread or syrup bought to keep has its aisle and keeps for months", arguments: [
        ("Marmite", "Sauces & Condiments", 365), ("Vegemite", "Sauces & Condiments", 365), ("Yeast Extract", "Sauces & Condiments", 365),
        ("Golden Syrup", "Sweeteners", 360), ("Black Treacle", "Sweeteners", 360), ("Tomato Purée", "Sauces & Condiments", 365),
        ("Redcurrant Jelly", "Sauces & Condiments", 180), ("Red Currant Jelly", "Sauces & Condiments", 180),
        ("Mint Jelly", "Sauces & Condiments", 180), ("Quince Jelly", "Sauces & Condiments", 180),
        ("Jar Salsa", "Sauces & Condiments", 365), ("Jars Of Salsa", "Sauces & Condiments", 365), ("Jar Chunky Tomato Salsa", "Sauces & Condiments", 365),
        ("Jar Pickles", "Sauces & Condiments", 365), ("Jar Of Dill Pickles", "Sauces & Condiments", 365),
        ("Jar Lime Pickle", "Sauces & Condiments", 365), ("Jar Mincemeat", "Sauces & Condiments", 180),
        ("Small Jar Salsa", "Sauces & Condiments", 365), ("Crab Apple Jelly", "Sauces & Condiments", 180),
        ("Crabapple Jelly", "Sauces & Condiments", 180), ("Cranberry Jelly", "Sauces & Condiments", 180), ("Jar Cranberry Mincemeat", "Sauces & Condiments", 180),
        ("Jar Red Onion Salsa", "Sauces & Condiments", 365), ("Jar Mango Pickle", "Sauces & Condiments", 365), ("Large Jar Branston Pickle", "Sauces & Condiments", 365),
        ("Double Concentrated Tomato Purée", "Sauces & Condiments", 365), ("Tomato Puree", "Sauces & Condiments", 365),
    ] as [(String, String, Int)])
    func jarsSpreadsAndSyrupsKeepForMonths(name: String, aisle: String, days: Int) {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(shelfLife.days(name: name, category: aisle) == days)
    }

    @Test("Salsa, pickles and mincemeat that no jar holds, or that the cook made, never get a jar's months", arguments: [
        "Salsa", "Fresh Salsa", "Tomato Salsa", "Mango Salsa", "Pickles", "Mincemeat", "Beef Mincemeat", "Jar Beef Mincemeat", "Homemade Jar Salsa",
        "Fresh Jar Salsa", "Homemade Jar Pickles", "Jar Fridge Pickles", "Jar Tomatoes And Salsa", "Tomatoes And Jar Salsa", "Jar Mango Salsa", "Jar Salsa Verde",
        "Homemade Mint Jelly", "Strawberry Jelly", "Orange Jelly", "Jar Lamb Mincemeat", "Jar Prawn Pickle", "Jar Avocado Salsa",
    ])
    func whatMayBeFreshGetsNoLongDate(name: String) {
        #expect((shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) ?? 0) <= 7)
    }

    @Test("Fresh food flavoured with syrup, treacle or yeast extract, or beside tomato purée, keeps its own days", arguments: [
        "Treacle Cured Salmon", "Treacle Glazed Ham", "Treacle Bacon", "Golden Syrup Glazed Carrots", "Treacle And Eggs", "Golden Syrup And Milk",
        "Chicken With Yeast Extract", "Treacle Sausages", "Carrots With Treacle", "Milk Or Golden Syrup", "Marmite Chicken", "Onions And Tomato Purée", "Tomatoes And Tomato Purée", "Tomato Purée Soup",
        "Homemade Tomato Purée", "Homemade Tomato Puree", "Leftover Tomato Purée",
    ])
    func flavouredFreshFoodKeepsForDays(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 21)
    }

    @Test("Fresh food flavoured with honey, maple syrup, molasses or sugar files with the food and keeps for days", arguments: [
        ("Honey Glazed Ham", "Meat"), ("Maple Syrup Bacon", "Meat"), ("Molasses Bacon", "Meat"), ("Honey Roast Ham", "Meat"),
        ("Brown Sugar Ham", "Meat"), ("Sugar Cured Bacon", "Meat"), ("Maple Syrup And Black Pepper Sausages", "Meat"), ("Bacon Or Maple Syrup", "Meat"),
        ("Honey Glazed Ribs", "Meat"), ("Honey Beef Burgers", "Meat"), ("Honey & Mustard Ham", "Meat"), ("Honey Brown Sugar Ham", "Meat"), ("Honey Cure Bacon", "Meat"), ("Honey Chicken Bun", "Bakery"),
        ("Honey Yogurt 500g", "Dairy & Eggs"), ("Honey Yogurt 500 g Pot", "Dairy & Eggs"), ("Honey Roast Carrots 500g", "Produce"), ("Sugar Free Yogurt", "Dairy & Eggs"),
        ("Honey Garlic Chicken", "Poultry"), ("Maple Syrup Glazed Turkey", "Poultry"), ("Honey Chilli Chicken", "Poultry"),
        ("Honey Roast Salmon", "Seafood"), ("Maple Syrup Cured Trout", "Seafood"), ("Chicken With Maple Syrup", "Poultry"),
        ("Honey Roast Carrots", "Produce"), ("Carrots With Honey", "Produce"), ("Parsnips In Maple Syrup", "Produce"), ("Carrots & Honey", "Produce"),
        ("Honey And Lemon", "Produce"), ("Honey Yogurt", "Dairy & Eggs"), ("Milk Or Honey", "Dairy & Eggs"), ("Maple Syrup Croissants", "Bakery"),
    ] as [(String, String)])
    func foodFlavouredWithSweetenerKeepsForDays(name: String, aisle: String) throws {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 21)
    }

    @Test("Sweetened food whose name goes on, or whose aisle wasn't known, files with the food and keeps for days", arguments: [
        ("Sugar Free Strawberry Yogurt", "Dairy & Eggs"), ("Honey Coconut Yogurt", "Dairy & Eggs"), ("Honey Cinnamon Milk", "Dairy & Eggs"),
        ("Honey Yogurt 4 x 100g", "Dairy & Eggs"), ("Honey Milk 1 litre", "Dairy & Eggs"), ("Honey Milk 500 ml", "Dairy & Eggs"),
        ("Honey Yogurt Multipack", "Dairy & Eggs"), ("Honey Skyr", "Dairy & Eggs"), ("Honey Quark", "Dairy & Eggs"),
        ("Honey Fromage Frais", "Dairy & Eggs"), ("Maple Syrup Fromage Frais", "Dairy & Eggs"),
        ("Honey Mango Chunks", "Produce"), ("Honey Apple Slices", "Produce"), ("Honey Mustard Coleslaw", "Produce"),
        ("Honey Roast Carrot Soup", "Produce"), ("Honey Roast Parsnip Soup 600g", "Produce"), ("Honey Crumpets", "Bakery"),
        ("Honey Glazed Chipolatas", "Meat"), ("Honey Glazed Pigs In Blankets", "Meat"), ("Maple Syrup Pigs In Blankets", "Meat"),
        ("Pigs In Blankets With Honey", "Meat"), ("Honey Pigs In Blankets 12 Pack", "Meat"), ("Honey Carrot Soups", "Produce"),
        ("Maple Syrup Green Peppers", "Produce"), ("Honey Milk 2 Pints", "Dairy & Eggs"), ("Honey Milk 2 l", "Dairy & Eggs"),
        ("Honey Milk 1 liter", "Dairy & Eggs"), ("Honey Apple Wedges", "Produce"), ("Honey Carrot Cubes", "Produce"),
        ("Honey Orange Pieces", "Produce"), ("No-Sugar-Added Peaches", "Produce"), ("Honey Glazed Ribs To Share", "Meat"), ("Ham And Honey On Toast", "Meat"), ("Zero Sugar Strawberry Yogurt", "Dairy & Eggs"),
    ] as [(String, String)])
    func sweetenedFoodNamedAtLengthKeepsForDays(name: String, aisle: String) throws {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 21)
        #expect(try #require(shelfLife.days(name: name, category: "Sweeteners")) <= 21, "put away under Sweeteners before")
    }

    @Test("Yogurt, skyr, quark, kefir and milk flavoured with fruit, spice or nuts file with the dairy and keep a week", arguments: [
        "Strawberry Yogurt", "strawberry yoghurt", "Peach Yogurt 500g", "Cherry Yogurts 4 x 100g", "Strawberry Yogurt Pot", "Coconut Yoghurt, to serve",
        "Mango Skyr", "Strawberry Quark", "Strawberry Kefir", "Cherry Labneh", "Peanut Butter Fromage Frais", "Lemon Buttermilk",
        "Cinnamon Yogurt", "Coffee Yogurt", "Hazelnut Yogurt", "Peanut Butter Yogurt", "Vanilla Bean Yogurt", "Coconut Cream Yogurt", "Mint Yogurt",
        "Apple and Cinnamon Yogurt", "Strawberry & Banana Yogurt", "strawberry or peach yogurt", "Mango and Passionfruit Yogurt", "Mango and Passion Fruit Yogurt",
        "Lemon and Ginger Yogurt", "Strawberry Yogurt with Granola", "Coconut Yogurt (dairy free)",
        "Banana Milk", "Strawberry Milk 1 litre", "Cashew Milk", "Hazelnut Milk", "Goat Milk", "Goat's Milk Yogurt",
    ])
    func flavouredDairyKeepsAWeek(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(shelfLife.days(name: name, category: "Dairy & Eggs") == 7)
    }

    @Test("A food named after an animal keeps the food's days, not the meat's", arguments: [
        ("goat's cheese", 7), ("goat's cheese log", 7), ("goat's curd", 7), ("goat's butter", 30), ("duck eggs", 21), ("quail's eggs", 21), ("duck egg yolks", 2),
        ("lamb's lettuce", 3), ("beef tomatoes", 5), ("goat's cheese and lamb", 3), ("goat's cheese tart", 3), ("Goat's Cheese", 7), ("duck eggs and chicken", 1),
    ] as [(String, Int)])
    func foodNamedAfterAnAnimalKeepsItsOwnDays(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("A seasoning, cheese, butter, pepper, mushroom or berry named after an animal keeps as its own kind does", arguments: [
        ("chicken seasoning", "italian seasoning"), ("steak seasoning", "italian seasoning"), ("chicken salt", "salt"), ("goat's gouda", "gouda"), ("goat's brie", "brie"),
        ("goat's cream", "cream"), ("250g goat's butter", "butter"), ("goat's butter, softened", "butter"), ("goat´s cheese", "goat's cheese"),
        ("goat horn peppers", "bullhorn peppers"), ("turkey tail mushrooms", "mushrooms"), ("chicken of the woods", "mushrooms"), ("dried chicken of the woods", "dried mushrooms"), ("goose berries", "gooseberries"),
    ] as [(String, String)])
    func moreFoodNamedAfterAnAnimalKeepsAsItsKindDoes(name: String, kind: String) throws {
        let days = try #require(shelfLife.days(name: kind, category: CategoryClassifier.categorize(kind)))
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Food beside yogurt or milk, and food named after them, files and keeps as before", arguments: [
        ("strawberries and yogurt", "Produce", 3), ("strawberry & yogurt", "Produce", 3), ("strawberries and vanilla yogurt", "Produce", 3),
        ("cucumber and mint yogurt", "Herbs & Fresh Spices", 3), ("strawberries in yogurt", "Produce", 3), ("strawberry - yogurt", "Produce", 3),
        ("chicken in yogurt", "Poultry", 1), ("chicken with mint yogurt", "Poultry", 1), ("lamb and yogurt", "Meat", 3), ("cod in milk", "Seafood", 1),
        ("chicken and coconut yogurt", "Poultry", 1), ("chicken yogurt", "Poultry", 1), ("salmon honey yogurt", "Seafood", 1),
        ("lemon and plain yogurt", "Produce", 3), ("avocado and lime yogurt", "Produce", 3), ("flatbread and mint yogurt", "Herbs & Fresh Spices", 3),
        ("pitta and mint yogurt", "Herbs & Fresh Spices", 3), ("cucumber or mint yogurt", "Herbs & Fresh Spices", 3),
        ("cucumber and apple and mint yogurt", "Herbs & Fresh Spices", 3), ("hummus and lemon yogurt", "Produce", 3),
        ("curried goat yogurt", "Meat", 3), ("goat curry yogurt", "Meat", 3), ("honey salmon yogurt", "Seafood", 1), ("strawberries milk", "Produce", 3),
        ("coconut milk", "Canned & Jarred", 7), ("light coconut milk", "Canned & Jarred", 7), ("strawberry yogurt bar", "Produce", 3),
    ] as [(String, String, Int)])
    func foodBesideDairyKeepsItsDays(name: String, aisle: String, days: Int) {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(shelfLife.days(name: name, category: aisle) == days)
    }

    @Test("A flavoured yogurt filed by its flavour before keeps for days, not the flavour's months", arguments: [
        ("Apple And Cinnamon Yogurt", "Dried Spices & Seasonings"), ("Peanut Butter Yogurt", "Legumes & Pulses"),
        ("Hazelnut Yogurt", "Nuts & Seeds"), ("Coffee Yogurt", "Beverages"), ("Strawberry Yogurt", "Produce"),
    ])
    func flavouredDairyFiledBeforeKeepsAWeek(name: String, category: String) {
        #expect(shelfLife.days(name: name, category: category) == 7)
    }

    @Test("Milk the cook keeps with the drinks, tins or baking keeps for months", arguments: [
        ("Condensed Milk", "Baking Supplies"), ("Evaporated Milk", "Baking Supplies"), ("Oat Milk", "Beverages"), ("UHT Milk", "Beverages"),
        ("Strawberry Milk", "Beverages"), ("Coconut Yogurt", "Canned & Jarred"),
    ])
    func milkKeptInTheCupboardKeepsForMonths(name: String, category: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: category)) >= 180)
    }

    @Test("Skyr, quark, fromage frais, crumpets, chipolatas and pigs in blankets have an aisle and keep for days", arguments: [
        ("Skyr", "Dairy & Eggs"), ("Quark", "Dairy & Eggs"), ("Fromage Frais", "Dairy & Eggs"), ("Crumpets", "Bakery"),
        ("Chipolatas", "Meat"), ("Pigs In Blankets", "Meat"),
    ] as [(String, String)])
    func chilledFoodHasAnAisle(name: String, aisle: String) throws {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("Honey, syrup or sugar named for a flower, a fruit or its use is still the sweetener", arguments: [
        "Honey", "Clear Honey", "Orange Blossom Honey", "Lemon Honey", "Manuka Honey", "Maple Syrup", "Pure Maple Syrup", "Coconut Sugar", "Date Molasses",
        "Brown Sugar Or Honey", "Honey Or Maple Syrup", "Orange Blossom Honey Or Sugar", "Honey, for the ham", "Honey To Glaze The Ham", "Honey With Lemon", "Sugar In Milk",
        "Honey Drizzled Over Salmon", "Honey (for the carrots)",
        "Date Or Maple Syrup", "Pomegranate Or Date Molasses", "Beet Or Cane Sugar",
        "Honey 500 ml", "Honey 4 x 340g", "Maple Syrup 1 litre", "Sugar Cubes", "Honey Multipack",
        "Honey To Go On Crumpets", "Maple Syrup On Crumpets", "Clear Honey To Drizzle Over The Crumpets", "Honey To Glaze The Pigs In Blankets",
        "Honey To Stir Into The Fromage Frais", "Honey On Salmon",
    ])
    func aSweetenerStaysOne(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Sweeteners")
        #expect(try #require(shelfLife.days(name: name, category: "Sweeteners")) >= 180)
    }

    @Test("Cupboard food flavoured with honey or sugar isn't filed with the fresh food in its name", arguments: [
        "Honey Nut Corn Flakes", "Honey Date Bars", "Sugar Free Orange Squash", "Honey Lemon Lozenges",
        "Sugar Free Mints", "Sugar-Free Mints", "Honey Lemon And Ginger Tea", "Ham Cure Sugar", "Turkey Brine Sugar", "Honey Roast Ham Crisps",
        "Honey Beef Jerky", "Honey Pork Rub", "Honey Ham Glaze", "Honey Chicken Seasoning", "Honey Roast Chicken Gravy", "Honey Rib Marinade",
        "Lemon And Honey Dressing", "Fig And Honey Crackers", "Apple And Honey Granola", "Milk And Honey Soap", "Sugar Free Orange",
        "No Added Sugar Apple And Blackcurrant Squash", "Honey Garlic Chicken Sauce",
        "Honey Carrot Soup Mix", "Honey Coleslaw Dressing", "Sugar Free Tomato Soup", "Sugar Free Orange 1 litre", "Honey Milk Chocolate",
        "Zero Sugar Orange 2 litre", "Low Sugar Orange 1 litre", "Coke Zero Sugar Cherry 4 x 330ml", "No Sugar Orange 1 litre", "Honey And Lemon 500 ml",
        "Reduced Sugar Tomato Soup", "Honey Cup A Soup", "Instant Honey Carrot Soup", "Condensed Honey Tomato Soup", "Honey Pigs In Blankets Crisps",
        "Pigs In Blankets Crisps", "Pigs In Blankets Mayo",
    ])
    func sweetenedCupboardFoodIsNotFresh(name: String) {
        #expect(!["Produce", "Meat", "Poultry", "Seafood", "Dairy & Eggs", "Herbs & Fresh Spices"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("Dried fruit sweetened with honey or sugar keeps as long as the plain", arguments: [
        "Honey Raisins", "Honey Dried Mango", "Dried Cranberries With Sugar",
    ])
    func sweetenedDriedFruitKeepsForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) >= 180)
    }

    @Test("Syrup the cook keeps with the sweeteners stays there, whatever its fruit", arguments: ["Date Syrup", "Dates"])
    func fruitSyrupKeepsForMonths(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: "Sweeteners")) >= 180)
    }

    @Test("Fresh food that ends with its honey, syrup or sugar keeps no longer than the food alone", arguments: [
        ("Yogurt With Brown Sugar", "Yogurt"), ("Strawberry Yogurt With Brown Sugar", "Yogurt"), ("Yogurt With Dark Brown Sugar", "Yogurt"),
        ("Yogurt And Brown Sugar", "Yogurt"), ("Milk Or Brown Sugar", "Milk"), ("Eggs, Brown Sugar", "Eggs"),
        ("Carrots With Brown Sugar", "Carrots"), ("Carrots & Brown Sugar", "Carrots"), ("Carrots, Peeled, Brown Sugar", "Carrots"), ("Carrots In Brown Sugar", "Carrots"),
        ("Apples (Brown Sugar)", "Apples"), ("Strawberries With 2 Tbsp Brown Sugar", "Strawberries"), ("Brown Sugar And Carrots And Brown Sugar", "Carrots"),
        ("Croissants With Maple Syrup", "Croissants"), ("Crumpets With Maple Syrup", "Crumpets"), ("Bread + Maple Syrup", "Bread"),
        ("Chicken, Brown Sugar", "Chicken"), ("Ham Or Brown Sugar", "Ham"), ("Salmon (Brown Sugar)", "Salmon"),
        ("Honey Yogurt With Brown Sugar", "Yogurt"), ("Yogurt With Brown Sugar Pack", "Yogurt"), ("Yogurt With Brown Sugars", "Yogurt"),
        ("Chicken W Brown Sugar", "Chicken"), ("Chicken: Brown Sugar", "Chicken"), ("Pork Chops - Brown Sugar", "Pork Chops"), ("Chicken, Organic, Brown Sugar", "Chicken"),
    ] as [(String, String)])
    func foodEndingWithItsSweetenerKeepsAsLongAsTheFood(name: String, food: String) throws {
        let aisle = CategoryClassifier.categorize(food)
        let alone = try #require(shelfLife.days(name: food, category: aisle))
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= alone)
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= max(alone, 7))
    }

    @Test("Food before its sugar, honey or syrup files as the food alone does, and keeps no longer", arguments: [
        ("Bread With Brown Sugar", "Bread"), ("Bread - Brown Sugar", "Bread"), ("Bread W/ Brown Sugar", "Bread"), ("Buns With Honey", "Buns"),
        ("Hot Cross Buns With Maple Syrup", "Hot Cross Buns"), ("Butter With Brown Sugar", "Butter"), ("Butter And Brown Sugar", "Butter"),
        ("Butter, Brown Sugar", "Butter"), ("Potato Waffles And Brown Sugar", "Potato Waffles"), ("Oats With Honey", "Oats"), ("Flour Tortillas, Brown Sugar", "Flour Tortillas"),
        ("Yoghurts With Brown Sugar", "Yogurts"), ("Yoghurts", "Yogurts"), ("Yogurt Topped With Brown Sugar", "Yogurt"), ("Yogurt Drizzled With Honey", "Yogurt"),
        ("Yogurt; Brown Sugar", "Yogurt"), ("Yogurt - Brown Sugar", "Yogurt"), ("Yogurt – Maple Syrup", "Yogurt"), ("Yogurt: Brown Sugar", "Yogurt"),
        ("Apples Topped With Brown Sugar", "Apples"), ("Carrots Tossed In Honey", "Carrots"), ("Coconut Milk With Brown Sugar", "Coconut Milk"),
        ("Apples - Brown Sugar", "Apples"), ("Lemon And Ginger Tea With Honey", "Lemon And Ginger Tea"), ("Butter Or Margarine With Brown Sugar", "Butter Or Margarine"),
        ("Mint Tea With Honey", "Tea"), ("Pickled Onions With Honey", "Pickled Onions"), ("Pickled Beetroot And Honey", "Pickled Beetroot"),
        ("Yogurt Flavored With Honey", "Yogurt"), ("Yogurt Swirled With Honey", "Yogurt"), ("Apples Covered In Honey", "Apples"),
        ("Carrots Dusted With Sugar", "Carrots"), ("Apples Sprinkled With Sugar", "Apples"), ("Yogurt Sweetened With Honey", "Yogurt"),
        ("Apple Crumble With Brown Sugar", "Apple Crumble"), ("Lemon Cheesecake With Brown Sugar", "Lemon Cheesecake"), ("Banana Pancakes With Maple Syrup", "Banana Pancakes"),
        ("Apple Crumbles W/ Honey", "Apple Crumbles"), ("Blueberry Pancakes Drizzled With Honey", "Blueberry Pancakes"), ("Apple Crumble 500g With Brown Sugar", "Apple Crumble"),
        ("Strawberries And Rhubarb With Sugar", "Strawberries And Rhubarb"), ("Apples And Gooseberries With Sugar", "Apples And Gooseberries"),
        ("Peach Cobbler With Brown Sugar", "Peach Cobbler"), ("Apple Cobbler, Brown Sugar", "Apple Cobbler"), ("Apple Cobbler And Honey", "Apple Cobbler"),
        ("Apple Crisp With Brown Sugar", "Apple Crisp"), ("Apple Strudel With Brown Sugar", "Apple Strudel"), ("Apple Turnovers With Honey", "Apple Turnovers"),
        ("Lemon Drizzle With Sugar", "Lemon Drizzle"), ("Apple Crumble Topping With Brown Sugar", "Apple Crumble Topping"),
        ("Strawberry Shortcake With Sugar", "Strawberry Shortcake"), ("Lemon Mousse With Sugar", "Lemon Mousse"), ("Lemon Tiramisu With Sugar", "Lemon Tiramisu"),
        ("Apple Crumble Made With Brown Sugar", "Apple Crumble"), ("Apple Crumble - With Brown Sugar", "Apple Crumble"), ("Apple Crumble, With Brown Sugar", "Apple Crumble"),
        ("Apple Crumble - Made With Brown Sugar", "Apple Crumble"), ("Apple Crumble 500g Made With Honey", "Apple Crumble"),
        ("Apple Crumble Toppings With Brown Sugar", "Apple Crumble Toppings"),
        ("Bread - With Honey", "Bread"), ("Apple And Clementine With Honey", "Apple And Clementine"), ("Apple And Quince With Honey", "Apple And Quince"),
        ("Creme Fraiche And Sugar", "Creme Fraiche"), ("Crème Fraîche And Sugar", "Crème Fraîche"),
    ] as [(String, String)])
    func foodBeforeItsSweetenerFilesAsTheFood(name: String, food: String) throws {
        let aisle = CategoryClassifier.categorize(food)
        #expect(CategoryClassifier.categorize(name) == aisle)
        let alone = try #require(shelfLife.days(name: food, category: aisle))
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= alone)
        // Put away under Sweeteners before it had its aisle.
        #expect(try #require(shelfLife.days(name: name, category: "Sweeteners")) <= alone)
    }

    @Test("Food with no aisle of its own doesn't borrow its sweetener's years", arguments: [
        ("Rhubarb With Brown Sugar", "Rhubarb"), ("Brioche With Brown Sugar", "Brioche"), ("Custard With Brown Sugar", "Custard"),
        ("Pancakes With Maple Syrup", "Pancakes"), ("Waffles With Golden Syrup", "Waffles"), ("Honey Pancakes With Maple Syrup", "Pancakes"),
        ("Rhubarb And Brown Sugar", "Rhubarb"), ("Rhubarb, Brown Sugar", "Rhubarb"), ("Rhubarb - Brown Sugar", "Rhubarb"), ("Rhubarb 400g & Sugar", "Rhubarb 400g"),
        ("Pancakes, Maple Syrup", "Pancakes"), ("Pancake, Maple Syrup", "Pancakes"), ("Waffles, Maple Syrup", "Waffles"), ("Honey Waffles And Golden Syrup", "Waffles"),
        ("Brioche, Honey", "Brioche"), ("Custard And Sugar", "Custard"), ("Doughnuts And Sugar", "Doughnuts"),
        ("Porridge, Honey", "Porridge"), ("Gooseberries, Sugar", "Gooseberries"), ("Clementines - Honey", "Clementines"),
        ("Pancakes And 2 Tbsp Dark Brown Sugar", "Pancakes"), ("Rhubarb And Caster Sugar", "Rhubarb"), ("Pancakes, Maple Syrup, To Serve", "Pancakes"),
        ("Rhubarb Stalks, Brown Sugar", "Rhubarb Stalks"), ("Brioche Loaf, Honey", "Brioche Loaf"), ("Meringues And Sugar", "Meringues"),
    ] as [(String, String)])
    func foodWithNoAisleKeepsNoSweetenersYears(name: String, food: String) {
        #expect(CategoryClassifier.categorize(name) == "Other")
        #expect(shelfLife.days(name: name, category: "Other") == shelfLife.days(name: food, category: "Other"))
        #expect(shelfLife.days(name: name, category: "Sweeteners") == shelfLife.days(name: food, category: "Other"))
    }

    @Test("Every food known to have no aisle files as it does alone before its sugar", arguments: [
        "Biscuits", "Blondies", "Brownies", "Challah", "Cheesecake", "Churros", "Clafoutis", "Cobbler", "Crackers", "Crepes", "Crumble", "Dumplings", "Flapjacks",
        "Fool", "Fritters", "Galette", "Macaroons", "Mousse", "Muesli", "Panettone", "Parfait", "Pavlova", "Pikelets", "Pitta", "Popcorn", "Posset", "Pudding",
        "Roulade", "Shortbread", "Shortcake", "Strudel", "Syllabub", "Teacakes", "Tiramisu", "Toast", "Trifle", "Turnovers", "Wraps",
        "Blackcurrants", "Damsons", "Passionfruits", "Quinces", "Redcurrants", "Satsumas",
    ])
    func everyFoodWithNoAisleFilesAsItDoesAlone(food: String) {
        for name in ["\(food) And Brown Sugar", "\(food), Brown Sugar"] {
            #expect(CategoryClassifier.categorize(name) == CategoryClassifier.categorize(food))
        }
    }

    @Test("Food with no aisle leaves the line to other food after its comma", arguments: [("Pancakes, Eggs", "Dairy & Eggs"), ("Rhubarb, Butter", "Oils & Fats")])
    func foodWithNoAisleLeavesOtherFoodItsAisle(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
    }

    @Test("Meat between pancakes and their syrup keeps its aisle and days", arguments: [
        ("Pancakes, Bacon, Maple Syrup", "Pancakes, Bacon"), ("Pancakes, Chicken And Maple Syrup", "Pancakes, Chicken"), ("Waffles And Chicken And Honey", "Waffles And Chicken"),
    ] as [(String, String)])
    func meatBesideFoodWithNoAisleKeepsItsDays(name: String, food: String) throws {
        let aisle = CategoryClassifier.categorize(food)
        #expect(["Meat", "Poultry"].contains(aisle))
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 7)
    }

    @Test("A sweetener before or beside another, or with what sets it, is still the sweetener", arguments: [
        "Honey - Raw", "Thyme - Honey", "Greek Thyme - Honey", "Rosemary: Honey", "Orange - Honey", "Cherry - Honey", "Chestnut - Honey",
        "Acacia - Honey", "Manuka, Honey", "Clementine - Honey", "Silver Spoon, Brown Sugar", "Vanilla And Sugar", "Cocoa And Sugar", "Pancake Mix, Sugar",
        "Waffle & Pancake Maple Syrup", "Porridge & Toast Honey", "Rhubarb & Ginger Honey", "Rhubarb And Vanilla Sugar",
        "For The Crumble: Demerara Sugar", "For The Pancakes - Maple Syrup", "For The Custard, Caster Sugar", "Crumble: 75g Brown Sugar",
        "Lemon Drizzle - Honey", "Topping, Brown Sugar", "Coconut Sugar Made With Coconut", "Apple Honey Made With Apples", "Honey - With Lemon",
        "Honey: Orange Blossom", "Sugar; Brown", "Coconut: Brown Sugar", "Honey With Honeycomb", "Honeycomb With Honey",
        "Jam Sugar With Pectin", "Icing Sugar With Cornflour", "Brown Sugar With Molasses", "Erythritol With Monk Fruit", "Sweetener With Stevia", "Sweeteners With Stevia",
        "Sugar Substitute With Stevia", "Splenda With Stevia", "Canderel With Stevia", "Truvia With Stevia", "Fructose With Sugar", "Glucose With Sugar",
        "Dextrose With Sugar", "Sucralose With Stevia", "Xylitol With Stevia", "Allulose With Monk Fruit", "Stevia Blend With Monk Fruit", "Jaggery With Honey",
        "Agave Nectar With Honey", "Light With Honey", "500g With Honey", "Mints With Sugar", "Cinnamon And Brown Sugar",
        "Caster And Brown Sugar", "Light And Dark Brown Sugar", "Demerara - Brown Sugar", "Rice Or Maple Syrup", "Pancake Syrup With Maple Syrup",
        "Brown Sugar And Butter",
    ])
    func aSweetenerWithAnotherStaysOne(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Sweeteners")
        #expect(try #require(shelfLife.days(name: name, category: "Sweeteners")) >= 180)
    }

    @Test("Food cooked or topped with its sweetener keeps for days, not as long as it does raw and whole", arguments: [
        "Potatoes Roasted With Brown Sugar", "Onions Roasted With Honey", "Carrots Glazed With Honey", "Apples Baked With Brown Sugar", "Pears Poached In Honey",
        "Onions Caramelised With Brown Sugar", "Onions Caramelized With Brown Sugar", "Apples Topped With Brown Sugar", "Carrots Tossed In Brown Sugar",
    ])
    func foodCookedWithItsSweetenerKeepsForDays(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Produce")
        #expect(try #require(shelfLife.days(name: name, category: "Produce")) <= 3)
        #expect(try #require(shelfLife.days(name: name, category: "Vegetables")) <= 3)
    }

    @Test("Cupboard food before its sweetener isn't filed with the fresh food in its name", arguments: [
        "Corn Flakes With Honey", "Milk Chocolate With Honey", "Tomato Soup With Reduced Sugar", "Apple Crumble Mix With Brown Sugar", "Lemon Pancake Mix With Sugar",
        "Egg Noodles With Honey", "Cake Mix With Brown Sugar", "Apple Crisps With Brown Sugar",
    ])
    func cupboardFoodBeforeItsSweetenerIsNotFresh(name: String) {
        #expect(!["Produce", "Meat", "Poultry", "Seafood", "Dairy & Eggs", "Herbs & Fresh Spices", "Bakery"].contains(CategoryClassifier.categorize(name)))
    }

    @Test("Sweetener kept in the food's aisle by the cook keeps its years", arguments: [
        "Brown Sugar", "Dark Brown Sugar", "Brown Sugar And Maple Syrup", "Brown Sugar, Organic", "Brown Sugar (Large Pack)", "Honey, Raw",
        "Light And Dark Brown Sugar", "Light, Soft Brown Sugar", "Sugar, Brown",
    ])
    func aSweetenerAloneKeepsItsYears(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: "Bakery")) >= 365)
    }

    @Test("Sweetened food put away under Sweeteners before it had its aisle gets its own days", arguments: [
        ("Honey Glazed Ham", 21), ("Maple Syrup Bacon", 21), ("Honey Garlic Chicken", 3), ("Honey Yoghurt", 7), ("Honey Roast Parsnips", 14), ("Ham With Honey", 21),
    ] as [(String, Int)])
    func sweetenedFoodFiledBeforeKeepsForDays(name: String, atMost days: Int) throws {
        #expect(try #require(shelfLife.days(name: name, category: "Sweeteners")) <= days)
    }

    @Test("A jar of salsa or pickles the cook made, or that's sold chilled, says so on the list", arguments: [
        ("1 jar homemade salsa", "Jar Homemade Salsa"), ("1 jar salsa (homemade)", "Homemade Jar Salsa"), ("1 jar salsa, chilled", "Fresh Jar Salsa"),
        ("1 jar fresh salsa", "Jar Fresh Salsa"), ("1 jar pickles (see recipe)", "Homemade Jar Pickles"), ("1 jar pickles, homemade", "Homemade Jar Pickles"),
        ("1 jar pickles, chilled", "Fresh Jar Pickles"), ("1 jar pickles, refrigerated", "Fresh Jar Pickles"), ("1 jar mincemeat (homemade)", "Homemade Jar Mincemeat"),
        ("1 jar pickles, from the deli", "Fresh Jar Pickles"),
        ("1 jar pickles, made yesterday", "Homemade Jar Pickles"), ("200g tomato purée (homemade)", "Homemade Tomato Purée"),
        ("200g fresh tomato purée", "Fresh Tomato Purée"), ("200g tomato puree (homemade)", "Homemade Tomato Puree"),
        ("1 jar redcurrant jelly (homemade)", "Homemade Redcurrant Jelly"),
    ] as [(String, String)])
    func aMadeJarSaysSoOnTheList(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect((shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)) ?? 0) <= 7)
    }

    @Test("A jar of salsa or pickles put away before its name said \"homemade\" may be, so its date stays short", arguments: [
        ("Jar Salsa", "Other"), ("Jar Pickles", "Produce"),
    ] as [(String, String)])
    func aJarFiledBeforeKeepsItsDate(name: String, category: String) {
        #expect((shelfLife.days(name: name, category: category) ?? 0) <= 7)
    }

    @Test("Salsa in no jar keeps FoodKeeper's days for the fresh one", arguments: [("Salsa", 4), ("Fresh Salsa", 4), ("Homemade Salsa", 5)])
    func salsaKeepsItsOwnDays(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days)
    }

    @Test("Stock and broth file with the sauces and keep for a carton's week, whatever they're made from", arguments: [
        "Chicken Broth", "Beef Broth", "Lamb Broth", "Fish Broth", "Turkey Broth", "Chicken Stock", "Beef Stock", "Lamb Stock", "Fish Stock", "Ham Stock",
        "Vegetable Stock", "Vegetable Broth", "Mushroom Stock", "Bone Broth", "Chicken Bone Broth", "Beef Bone Broth",
        "Low-Sodium Chicken Broth", "Low Sodium Beef Broth", "Hot Chicken Broth", "Unsalted Chicken Stock", "500ml Chicken Broth", "Chicken Broth 500ml",
        "Beef Or Chicken Broth", "Low Sodium Chicken Or Vegetable Broth", "Chicken Broth Or Water", "Beef Broth Or Cold Water", "Chicken Stock Or Broth",
        "Beef Broth Or Chicken Stock", "500ml Beef Or Chicken Broth", "Less-Sodium Beef Broth", "Chicken Or Veg Stock", "Oxtail Broth", "Chicken Broth, Divided", "Chicken Broth, For The Red Sauce",
        "Chicken Broths", "Beef Stocks", "Jar Chicken Broth", "2 Jars Of Beef Stock", "Chicken Broth/Stock", "Chicken Stock / Broth", "Beef Broth/Beef Stock",
        // As often the wet one as the powder, so it takes the shorter date.
        "Chicken Bouillon", "Beef Bouillon", "Low-Sodium Chicken Bouillon", "Chicken Bouillon Or Broth", "Chicken Broth/Bouillon",
        "Chicken Stock, Preferably Homemade",
    ])
    func liquidStockKeepsForAWeek(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Sauces & Condiments")
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 7)
    }

    @Test("Broth put away with the meat it's named for before it had its aisle keeps for the week too", arguments: [
        ("Chicken Broth", "Poultry"), ("Beef Broth", "Meat"), ("Fish Stock", "Seafood"),
    ] as [(String, String)])
    func liquidStockFiledBeforeKeepsForAWeek(name: String, category: String) {
        #expect(shelfLife.days(name: name, category: category) == 7)
    }

    @Test("Stock and broth that's homemade, fresh or left over keeps for three days", arguments: [
        "Homemade Chicken Broth", "Homemade Beef Broth", "Homemade Chicken Stock", "Homemade Vegetable Stock", "Homemade Lamb Stock", "Homemade Fish Stock",
        "Homemade Stock", "Homemade Bone Broth", "Fresh Chicken Broth", "Fresh Chicken Stock", "Leftover Chicken Broth", "Chilled Chicken Stock",
        "Defrosted Chicken Stock", "Thawed Beef Broth", "Home Made Chicken Broth", "Home-Made Fish Stock", "Freshly Made Chicken Broth",
        "Homemade Veg Stock", "Homemade Shellfish Stock", "Homemade Or Store-Bought Chicken Broth",
        "Reserved Chicken Broth", "Reserved Stock", "Reserved Beef Broth", "Homemade Chicken Bouillon", "Homemade Chicken Broth/Stock", "Homemade Chicken Stock/Broth", "Homemade Jar Of Chicken Stock",
    ])
    func madeStockKeepsForThreeDays(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Sauces & Condiments")
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 3)
    }

    @Test("Meat or fish beside its stock stays with the meat and keeps no longer than it did", arguments: [
        ("Chicken And Broth", "Poultry"), ("Chicken Thighs In Broth", "Poultry"), ("Chicken Thighs In Chicken Broth", "Poultry"),
        ("Chicken Broth And Chicken Thighs", "Poultry"), ("Chicken Or Broth", "Poultry"), ("Beef Or Chicken Broth Or Pork", "Poultry"),
        ("500g Chicken 500ml Broth", "Poultry"), ("Chicken 500ml Stock", "Poultry"), ("Shredded Chicken Broth", "Poultry"), ("Beef With Broth", "Meat"),
        ("Beef, Broth", "Meat"), ("Beef & Broth", "Meat"), ("Beef - Broth", "Meat"), ("Beef / Broth", "Meat"), ("Beef + Broth", "Meat"),
        ("Chicken Broth, Chicken Thighs", "Poultry"), ("Beef Bones For Stock", "Meat"), ("Fish In Fish Stock", "Seafood"), ("Water Or Chicken", "Poultry"),
        // The meat or its own stock.
        ("500g Prawn Or 200ml Fish Stock", "Seafood"), ("500g Lamb Or 500ml Lamb Stock", "Meat"), ("500g Lamb Or Beef Broth", "Meat"),
        ("Organic Beef Or Beef Bone Broth", "Meat"), ("Chicken Or Chicken Broth", "Poultry"), ("Leftover Turkey Or Turkey Stock", "Poultry"),
        ("Leftover Turkey Or Vegetable Broth", "Poultry"), ("Fresh Fish Or Fish Stock", "Seafood"), ("Fresh Lamb Or Beef Broth", "Meat"),
        ("Beef Or Bone Broth", "Meat"), ("Shrimp Or Homemade Fish Stock", "Seafood"), ("Chicken Broth Or Chicken In Water", "Poultry"), ("Beef Or Chicken Or Broth", "Poultry"),
        ("Chicken/Broth", "Poultry"), ("Chicken / Stock", "Poultry"), ("Chicken Broth/Chicken", "Poultry"), ("Reserved Chicken", "Poultry"), ("Chicken And Bouillon", "Poultry"),
        ("Jar Of Chicken", "Poultry"), ("Chicken/Chicken Stock", "Poultry"), ("Reserved Chicken And Broth", "Poultry"),
    ] as [(String, String)])
    func foodBesideLiquidStockKeepsForDays(name: String, aisle: String) throws {
        #expect(CategoryClassifier.categorize(name) == aisle)
        #expect(try #require(shelfLife.days(name: name, category: aisle)) <= 3)
    }

    @Test("Stock the cook made, or that's fresh, says so on the list and keeps for three days", arguments: [
        ("4 cups homemade chicken broth", "Homemade Chicken Broth"), ("4 cups chicken broth (homemade)", "Homemade Chicken Broth"),
        ("4 cups chicken broth, homemade", "Homemade Chicken Broth"), ("500ml lamb stock (homemade)", "Homemade Lamb Stock"),
        ("500ml fish stock (see recipe)", "Homemade Fish Stock"), ("4 cups fresh chicken broth", "Fresh Chicken Broth"),
        ("4 cups chicken stock, fresh", "Fresh Chicken Stock"), ("500ml chicken stock, defrosted", "Fresh Chicken Stock"),
        ("500ml fish stock, left over", "Homemade Fish Stock"), ("500ml chicken broth, made from the bones", "Homemade Chicken Broth"),
        ("500ml chicken broth (made from the bones)", "Homemade Chicken Broth"), ("500ml chicken broth, reserved from poaching", "Homemade Chicken Broth"),
        ("4 cups homemade or store-bought chicken broth", "Homemade Or Store-Bought Chicken Broth"),
        // Stock that doesn't say what it's made from.
        ("500ml stock (homemade)", "Homemade Stock"), ("500ml stock, homemade", "Homemade Stock"), ("500ml hot stock (homemade)", "Homemade Hot Stock"),
        ("4 cups broth (homemade)", "Homemade Broth"), ("500ml stock (see recipe)", "Homemade Stock"), ("500ml stock, made from the bones", "Homemade Stock"), ("500ml chicken stock (chicken carcass, onion, carrot)", "Homemade Chicken Stock"),
        ("500ml chicken stock (simmer the bones for 2 hours)", "Homemade Chicken Stock"), ("500ml stock, chilled", "Fresh Stock"),
        ("500ml stock, fresh", "Fresh Stock"), ("500ml homemade stock", "Homemade Stock"), ("500ml fresh beef stock, preferably homemade", "Fresh Beef Stock"), ("1 cup reserved chicken broth", "Reserved Chicken Broth"),
    ] as [(String, String)])
    func madeStockSaysSoOnTheList(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)) == 3)
    }

    @Test("Stock any will do for, or that's only warmed, lists as the shop's", arguments: [
        ("4 cups chicken broth, homemade or store-bought", "Chicken Broth"), ("500ml chicken stock, fresh or from a cube", "Chicken Stock"),
        ("2 cups beef broth, divided", "Beef Broth"), ("500ml beef broth, warm", "Beef Broth"), ("500ml chicken broth, plus extra", "Chicken Broth"),
        ("500ml chicken stock, freshly boiled", "Chicken Stock"), ("500ml chicken stock, freshly made with a stock cube", "Chicken Stock"),
        ("4 cups store-bought chicken broth", "Store-Bought Chicken Broth"),
        ("4 cups chicken stock, preferably homemade", "Chicken Stock"), ("4 cups chicken stock (preferably homemade)", "Chicken Stock"), ("4 cups (preferably homemade) chicken stock", "Chicken Stock"),
        ("4 cups chicken stock, ideally fresh", "Chicken Stock"), ("4 cups stock, preferably homemade", "Stock"), ("500ml stock (homemade or shop-bought)", "Stock"),
        ("500ml stock, freshly boiled", "Stock"), ("500ml stock, to cover the bones", "Stock"), ("500ml chicken stock, to cover the bones", "Chicken Stock"), ("500ml stock (from a cube)", "Stock"),
    ] as [(String, String)])
    func shopStockListsPlain(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)) == 7)
    }

    @Test("Stock that says nothing else keeps its own date")
    func plainStockKeepsItsDate() {
        #expect(shelfLife.days(name: "Stock", category: "Sauces & Condiments") == 7)
        #expect(shelfLife.days(name: "Broth", category: "Sauces & Condiments") == 3)
        #expect(shelfLife.days(name: "Vegetable Bouillon", category: "Sauces & Condiments") == 365)
    }

    @Test("Broth that only says it was made isn't taken for the shop's", arguments: ["Made Chicken Broth", "Chicken Broth (Made)", "Made Fish Stock"])
    func madeBrothKeepsForDays(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 3)
    }

    @Test("Fresh stock cubes stay fresh on the list")
    func freshStockCubesSaySo() throws {
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 4, unit: "", name: "fresh beef stock cubes")))
        #expect(line.name == "Fresh Beef Stock Cubes")
    }

    @Test("Broth a line says is canned lists with the tins", arguments: [
        ("4 cups canned chicken broth", "Canned Chicken Broth"), ("1 cup chicken broth (canned)", "Canned Chicken Broth"),
        ("1 cup canned beef broth", "Canned Beef Broth"), ("1 cup canned chicken stock", "Canned Chicken Stock"),
    ] as [(String, String)])
    func cannedStockSaysSoOnTheList(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(CategoryClassifier.categorize(line.name) == "Canned & Jarred")
    }

    @Test("Broth in the freezer gets no date, and a tin of it keeps its aisle")
    func frozenAndTinnedStock() {
        #expect(shelfLife.days(name: "Chicken Broth", category: "Frozen") == nil)
        #expect(CategoryClassifier.categorize("Frozen Chicken Broth") == "Frozen")
        #expect(CategoryClassifier.categorize("Canned Chicken Broth") == "Canned & Jarred")
        #expect(CategoryClassifier.categorize("chicken broth", unit: "can") == "Canned & Jarred")
        #expect(shelfLife.days(name: "Lamb Broth", category: "Canned & Jarred") == 360)
    }

    @Test("Stock cubes, powder and granules file with the sauces and keep for a year, whatever they're made from", arguments: [
        "Beef Stock Cubes", "Beef Stock Cube", "Lamb Stock Cubes", "Chicken Stock Cubes", "Vegetable Stock Cubes", "Fish Stock Cube", "Stock Cubes",
        "Beef Stock Powder", "Beef Stock Granules", "Chicken Stock Granules", "Chicken Bouillon Powder", "Beef Bouillon Cubes", "Chicken Broth Cubes",
        "Oxo Cubes", "Beef Oxo Cubes", "Low Salt Beef Stock Cubes", "Reduced-Salt Beef Stock Cubes", "Beef Or Chicken Stock Cubes",
        "Beef Stock Cube, Crumbled", "Beef Stock Cubes (Optional)", "2 Beef Stock Cubes", "Beef Stock Cubes 80g", "Knorr Beef Stock Cubes", "Halal Beef Stock Cubes",
        "Very Low Salt Beef Stock Cubes", "Crumbled Beef Stock Cube", "Box Of Beef Stock Cubes",
        "Pork Stock Cubes", "Ham Stock Cubes", "Turkey Stock Granules", "Veal Stock Powder", "Duck Stock Cube", "Shrimp Bouillon Cube", "Goya Chicken Bouillon Cube",
        "Mushroom Stock Cubes", "Onion Stock Cubes", "Veggie Stock Cubes", "Beef Stock Cube, Dissolved In 500 ml Boiling Water",
    ])
    func dryStockKeepsForAYear(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Sauces & Condiments")
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 365)
    }

    @Test("Stock powder put away with the meat it's named for before it had its aisle keeps for a year too", arguments: [
        ("Chicken Bouillon Powder", "Poultry"), ("Beef Bouillon Cubes", "Meat"), ("Beef Broth Cubes", "Meat"),
    ] as [(String, String)])
    func dryStockFiledBeforeKeepsForAYear(name: String, category: String) {
        #expect(shelfLife.days(name: name, category: category) == 365)
    }

    @Test("Food beside a stock cube, and stock that's liquid, fresh or homemade, keeps for days", arguments: [
        "Beef And Stock Cubes", "Beef & Stock Cubes", "Beef, Stock Cubes", "Chicken And Beef Stock Cubes", "Chicken Thighs, Stock Cube", "Beef Or Stock Cube",
        "Beef Stock Cubes And Chicken Thighs", "Beef Cubes", "Diced Beef Cubes", "Beef Stock", "Chicken Stock", "Fresh Beef Stock", "Fresh Beef Stock Cubes",
        "Homemade Beef Stock Cubes", "Chicken Cooked In Stock Powder", "Beef Stock Cubes, Chicken Thighs", "Beef With Stock Cubes",
        // A comma left out.
        "500g Chicken 1 Stock Cube", "500g Beef 2 Stock Cubes", "Chicken 2 Oxo Cubes", "Chicken x 2 Stock Cubes", "Beef: 2 Stock Cubes", "Beef * Stock Cubes",
        "Beef Of Stock Cubes", "Chicken Knorr Stock Cube", "Chicken Beef Stock Cubes",
        "Homemade Chicken Stock Cubes", "Homemade Vegetable Stock Cubes", "Fresh Chicken Stock Cubes", "Defrosted Vegetable Stock Cubes",
        "Beef Or Organic Stock Cubes", "Beef Or A Stock Cube", "Beef • Stock Cubes", "Beef = Stock Cubes", "Beef. Stock Cubes", "Beef–Stock Cubes",
        "Beef - Stock Cubes", "Beef / Stock Cubes", "Beef + Stock Cubes", "Beef; Stock Cubes", "Beef Plus Stock Cubes", "Beef N Stock Cubes",
        "Diced Beef Stock Cubes", "Chilled Beef Stock Cubes", "Leftover Beef Stock Cubes",
    ])
    func foodBesideDryStockKeepsForDays(name: String) throws {
        #expect(try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name))) <= 7)
    }

    @Test("Stock cubes the cook made say so on the list, so they keep for days", arguments: [
        ("4 beef stock cubes (homemade)", "Homemade Beef Stock Cubes"), ("4 beef stock cubes, homemade", "Homemade Beef Stock Cubes"),
        ("4 homemade beef stock cubes", "Homemade Beef Stock Cubes"), ("4 chicken stock cubes (homemade)", "Homemade Chicken Stock Cubes"),
        ("4 beef stock cubes (chilled)", "Fresh Beef Stock Cubes"), ("4 beef stock cubes, defrosted", "Fresh Beef Stock Cubes"),
    ] as [(String, String)])
    func madeStockCubesKeepForDays(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(try #require(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name))) <= 7)
    }

    @Test("The water a stock cube is dissolved in doesn't make it fresh", arguments: [
        ("1 beef stock cube, dissolved in freshly boiled water", "Beef Stock Cube"), ("1 chicken stock cube (in 200ml fresh boiling water)", "Chicken Stock Cube"),
    ] as [(String, String)])
    func aDissolvedStockCubeKeepsForAYear(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)) == 365)
    }

    @Test("Stock cubes in the freezer get no date")
    func frozenStockCubesGetNoDate() {
        #expect(shelfLife.days(name: "Beef Stock Cubes", category: "Frozen") == nil)
        #expect(shelfLife.days(name: "Frozen Beef Stock Cubes", category: "Frozen") == nil)
    }

    @Test("Pasta sauce the cook made, or that's sold chilled, says so on the list and keeps for days", arguments: [
        ("400g homemade pasta sauce", "Homemade Pasta Sauce"), ("400g pasta sauce (homemade)", "Homemade Pasta Sauce"),
        ("400g pasta sauce, homemade", "Homemade Pasta Sauce"), ("400g pasta sauce (see recipe)", "Homemade Pasta Sauce"),
        ("400g fresh pasta sauce", "Fresh Pasta Sauce"), ("400g pasta sauce, chilled", "Fresh Pasta Sauce"),
        ("400g homemade tomato sauce", "Homemade Tomato Sauce"), ("400g tomato sauce (homemade)", "Homemade Tomato Sauce"),
        ("400g leftover spaghetti sauce", "Leftover Spaghetti Sauce"), ("400g homemade marinara sauce", "Homemade Marinara Sauce"),
        ("200g homemade pizza sauce", "Homemade Pizza Sauce"), ("400g homemade tomato pasta sauce", "Homemade Tomato Pasta Sauce"),
        ("400g homemade arrabiata sauce", "Homemade Arrabiata Sauce"), ("400g homemade tomato and basil sauce", "Homemade Tomato And Basil Sauce"),
        ("400g homemade ragu sauce", "Homemade Ragu Sauce"),
        ("400g homemade arrabbiata sauce", "Homemade Arrabbiata Sauce"), ("400g homemade bolognese sauce", "Homemade Bolognese Sauce"),
        ("400g pasta sauce (homemade tomato)", "Homemade Pasta Sauce"), ("400g pasta sauce, from step 1", "Homemade Pasta Sauce"),
        ("400g homemade pasta sauce (own-brand if short of time)", "Homemade Pasta Sauce"), ("400g mum's own pasta sauce", "Mum's Own Pasta Sauce"), ("400g carbonara sauce (homemade)", "Homemade Carbonara Sauce"),
    ] as [(String, String)])
    func aMadePastaSauceKeepsForDays(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(CategoryClassifier.categorize(line.name) == "Sauces & Condiments")
        #expect(shelfLife.days(name: line.name, category: "Sauces & Condiments") == 3)
    }

    @Test("Cooked or raw food in tomato sauce isn't said to be homemade", arguments: [
        ("200g cooked prawns in tomato sauce", "Prawns In Tomato Sauce"), ("200g raw prawns in tomato sauce", "Raw Prawns In Tomato Sauce"),
        ("400g baked beans in tomato sauce, cooked", "Baked Beans In Tomato Sauce"),
    ] as [(String, String)])
    func cookedFoodInSauceKeepsItsName(written: String, listed: String) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
    }

    @Test("Pasta sauce from the shop keeps its months", arguments: [
        ("400g pasta sauce", "Pasta Sauce", 365), ("400g pasta sauce (homemade or shop-bought)", "Pasta Sauce", 365),
        ("400g pasta sauce (not homemade)", "Pasta Sauce", 365), ("400g pasta sauce, plus fresh basil", "Pasta Sauce", 365),
        ("400g pasta sauce, see recipe notes", "Pasta Sauce", 365), ("400g pasta sauce, cooked chicken", "Pasta Sauce", 365),
        ("400g pasta sauce, plus homemade meatballs", "Pasta Sauce", 365), ("400g pasta sauce, used in step 2", "Pasta Sauce", 365),
        ("400g pasta sauce, plus extra for the fridge", "Pasta Sauce", 365), ("400g pasta sauce (such as Rao's Homemade)", "Pasta Sauce", 365),
        ("400g Rao's Homemade marinara sauce", "Rao's Homemade Marinara Sauce", 365), ("400g Newman's Own marinara sauce", "Newman's Own Marinara Sauce", 365),
        ("400g Tesco own pasta sauce", "Tesco Own Pasta Sauce", 365), ("400g home-style pasta sauce", "Home-Style Pasta Sauce", 365),
        ("400g homemade or store-bought pasta sauce", "Homemade Or Store-Bought Pasta Sauce", 365),
        ("400g own-brand pasta sauce", "Own-Brand Pasta Sauce", 365), ("100g own label pesto", "Own Label Pesto", 180),
        ("400g tomato sauce", "Tomato Sauce", 180), ("4 tbsp soy sauce", "Soy Sauce", 1095),
    ] as [(String, String, Int)])
    func aBoughtPastaSauceKeepsForMonths(written: String, listed: String, days: Int) throws {
        let parsed = IngredientLineParser.parse(written)
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)))
        #expect(line.name == listed)
        #expect(shelfLife.days(name: line.name, category: CategoryClassifier.categorize(line.name)) == days)
    }

    @Test("Frozen jam gets no date")
    func frozenJamGetsNoDate() {
        #expect(shelfLife.days(name: "Frozen Strawberry Jam", category: "Frozen") == nil)
    }

    // MARK: Rice, pasta, noodles and pulses that are no longer dry

    @Test("Cooked rice keeps one day, as the FSA says", arguments: [
        "Cooked Rice", "Boiled Rice", "Leftover Rice", "Rice, Cooked", "Cooked Brown Rice", "Cooked Basmati Rice", "Steamed Rice", "Fried Rice",
        "Egg Fried Rice", "Rice (Leftover)", "Leftover Rice And Beans", "Slow-Cooked Rice", "Leftover Rice Pouch", "Home-Cooked Rice",
        "Left Over Rice", "Left-over Rice", "Cooked Basmati", "Leftover Jasmine", "Cooked Arborio", "Homemade Rice", "Home-made Pilau Rice", "Chilled Rice",
        "Black Pepper Fried Rice", "Fried Rice With Peppers",
    ])
    func cookedRiceKeepsADay(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 1, "\(name)")
    }

    @Test("Cooked, leftover, fresh and homemade food from the dry aisles keeps for days, not months", arguments: [
        ("Cooked Lentils", 3), ("Cooked Puy Lentils", 3), ("Leftover Lentils", 3), ("Cooked Chickpeas", 3), ("Chickpeas, Cooked", 3),
        ("Boiled Chickpeas", 3), ("Cooked Kidney Beans", 3), ("Dried Beans, Cooked", 3), ("Leftover Baked Beans", 3),
        ("Cooked Pasta", 3), ("Leftover Pasta", 3), ("Leftover Spaghetti", 3), ("Leftover Pasta Bake", 3), ("Leftover Lasagne", 3),
        ("Cooked Noodles", 3), ("Cooked Rice Noodles", 3), ("Cooked Instant Noodles", 3), ("Fried Noodles", 3),
        ("Cooked Quinoa", 3), ("Leftover Couscous", 3), ("Cooked Barley", 3),
        ("Fresh Egg Noodles", 3), ("Fresh Rice Noodles", 3), ("Fresh Noodles", 3), ("Chilled Gnocchi", 3), ("Homemade Gnocchi", 3),
        ("Homemade Noodles", 3), ("Fresh Lasagne Sheets", 3), ("Fresh Pappardelle", 3), ("Homemade Pasta", 3), ("Fresh Pasta", 1), ("Fresh Spaghetti", 1),
        ("Left Over Pasta", 3), ("Left-over Lentils", 3), ("Home Made Pasta", 3), ("Home-made Gnocchi", 3), ("Handmade Pasta", 3), ("Freshly Made Noodles", 3),
        ("Leftover Instant Noodles", 3), ("Leftover Tagliatelle", 3), ("Leftover Rice Noodles", 3),
        ("Fresh Egg Pasta", 3), ("Fresh Cheese Ravioli", 3), ("Fresh Farfalle", 1), ("Fresh Raw Noodles", 3), ("Fresh Uncooked Pasta", 3),
        ("Fresh Prawns For The Noodles", 1), ("Fresh Chicken For The Ramen", 1), ("Fresh Lobster Ravioli", 1),
        ("Fresh Packet Noodles", 3), ("Fresh Noodles, 1 Packet", 3), ("Chilled Gnocchi Pouch", 3), ("Fresh Egg Noodles Or Udon Noodles", 3),
    ] as [(String, Int)])
    func cookedOrFreshDryAisleFoodKeepsForDays(name: String, days: Int) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == days, "\(name)")
    }

    @Test("Dry and packed food keeps its months, whatever its name says of cooking", arguments: [
        ("Rice", 365), ("Uncooked Rice", 180), ("Pre-Cooked Polenta", 180), ("Precooked Rice", 180), ("Parboiled Rice", 180), ("Par-Boiled Rice", 180), ("Easy Cook Rice", 180),
        ("Un-Cooked Lentils", 180), ("Rice For Egg Fried Rice", 180), ("Noodles For Leftover Chicken", 180), ("Lentils, Not Cooked", 180),
        ("Dried Or Fresh Noodles", 180), ("Fried Instant Noodles", 180), ("Refried Beans", 180), ("Homemade Granola", 180), ("Fresh Rice Flour", 180),
        ("Lentils", 180), ("Spaghetti", 730), ("Canned Or Cooked Chickpeas", 360),
        ("Leftover Uncooked Rice", 180), ("Leftover Dry Pasta", 180), ("Leftover Dried Lentils", 180), ("Leftover Raw Rice", 180), ("Leftover Rice Flour", 180),
        ("Leftover Cereal", 180), ("Dry Or Fresh Noodles", 180),
        ("Rice To Be Cooked", 180), ("Partially Cooked Rice", 180), ("Part-Cooked Rice", 180), ("Never Cooked Rice", 180),
        ("Egg Fried Rice Sauce", 180), ("Fried Rice Seasoning", 180), ("Leftover Rice Vinegar", 180), ("Leftover Rice Wine", 180), ("Leftover Rice Paper", 180), ("Leftover Rice Crackers", 180),
        ("Cooked Rice Pouches", 4), ("Cooked Lentils In A Packet", 180), ("Cooked Lentils Jar", 180), ("Salt & Pepper Fried Rice", 180), ("Leftover Jasmine Tea", 180),
        ("Packet Noodles", 180), ("Packet Or Fresh Noodles", 180), ("Homemade Or Packet Rice", 180), ("Lentil Pouch With Fresh Tomato", 180), ("Fresh Or Dried Packet Noodles", 180), ("Fresh Packet Instant Noodles", 180),
    ] as [(String, Int)])
    func dryFoodKeepsItsMonths(name: String, atLeast days: Int) throws {
        let kept = try #require(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)), "\(name)")
        #expect(kept >= days, "\(name)")
    }

    @Test("Cooked rice the cook keeps with the tins has the tins' date")
    func tinnedRiceKeepsItsMonths() throws {
        #expect(try #require(shelfLife.days(name: "Cooked Rice", category: "Canned & Jarred")) > 1)
    }

    @Test("Tofu keeps its own week, fresh or fried", arguments: ["Fresh Tofu", "Fried Tofu", "200g bean curd (fresh)"])
    func tofuKeepsItsWeek(name: String) {
        #expect(shelfLife.days(name: name, category: CategoryClassifier.categorize(name)) == 7, "\(name)")
    }

    @Test("Cooked food in the freezer still gets no date")
    func frozenCookedRiceGetsNoDate() {
        #expect(shelfLife.days(name: "Cooked Rice", category: "Frozen") == nil)
        #expect(shelfLife.days(name: "Frozen Cooked Rice", category: "Grains & Pasta") == nil)
    }
}
