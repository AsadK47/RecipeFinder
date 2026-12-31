import Foundation
import Testing
@testable import RecipeFinder

@Suite("Common foods no keyword names have an aisle")
struct PlainFoodAisleTests {
    @Test("Each files where a shop keeps it", arguments: [
        ("Ginger", "Herbs & Fresh Spices"), ("Piece Ginger", "Herbs & Fresh Spices"), ("Thumb Of Ginger", "Herbs & Fresh Spices"),
        ("Thumb-Sized Of Ginger", "Herbs & Fresh Spices"), ("Pandan Leaves", "Herbs & Fresh Spices"),
        ("Ground Ginger", "Dried Spices & Seasonings"), ("Five Spice Powder", "Dried Spices & Seasonings"),
        ("Chaat Masala", "Dried Spices & Seasonings"), ("Carom Seeds", "Dried Spices & Seasonings"),
        ("Chana Dal", "Legumes & Pulses"), ("Split Moong Dal", "Legumes & Pulses"), ("Whole Skinless Urad Dal", "Legumes & Pulses"),
        ("Dark Chocolate", "Baking Supplies"), ("% Dark Chocolate", "Baking Supplies"), ("70% dark chocolate", "Baking Supplies"),
        ("Mini Semi-Sweet Chocolate Chips", "Baking Supplies"), ("Cornflour", "Baking Supplies"), ("Vanilla Essence", "Baking Supplies"),
        ("Panko Breadcrumbs", "Grains & Pasta"), ("Lasagne Sheets", "Grains & Pasta"), ("Besan", "Grains & Pasta"),
        ("Mixed Nuts", "Nuts & Seeds"), ("Ground Flaxseed", "Nuts & Seeds"), ("Mirin", "Sauces & Condiments"),
        ("Matcha Powder", "Beverages"), ("Swede", "Produce"), ("Mixed Berries", "Produce"), ("Ground Meat", "Meat"),
    ] as [(String, String)])
    func filesWithItsAisle(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
    }

    @Test("Other spellings and kinds file with them", arguments: [
        ("Fresh Ginger", "Herbs & Fresh Spices"), ("Root Ginger", "Herbs & Fresh Spices"), ("Rutabaga", "Produce"),
        ("Amchoor", "Dried Spices & Seasonings"), ("Amchur Powder", "Dried Spices & Seasonings"), ("Dried Ginger", "Dried Spices & Seasonings"),
        ("Fajita Seasoning", "Dried Spices & Seasonings"), ("Five Spice", "Dried Spices & Seasonings"),
        ("Moong Dal", "Legumes & Pulses"), ("Toor Dal", "Legumes & Pulses"), ("Urad Dal", "Legumes & Pulses"), ("Mung Dal", "Legumes & Pulses"),
        ("Chana Daal", "Legumes & Pulses"), ("Split Chana Dal", "Legumes & Pulses"),
        ("Cooking Chocolate", "Baking Supplies"), ("Semi-Sweet Chocolate", "Baking Supplies"), ("White Chocolate Chips", "Baking Supplies"),
        ("Plain Chocolate", "Baking Supplies"), ("Dark Chocolate Chunks", "Baking Supplies"),
        ("Panko", "Grains & Pasta"), ("Tagliatelle", "Grains & Pasta"), ("Lasagne", "Grains & Pasta"), ("White Breadcrumbs", "Grains & Pasta"),
        ("Flaxseed", "Nuts & Seeds"), ("Knob Of Ginger", "Herbs & Fresh Spices"), ("1 inch ginger", "Herbs & Fresh Spices"),
    ] as [(String, String)])
    func otherSpellingFilesWithThem(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
    }

    @Test("A recipe's line lists under the food's aisle", arguments: [
        ("fresh ginger, peeled and grated", "Ginger", "Herbs & Fresh Spices"),
        ("thumb-sized piece ginger, smashed", "Thumb-Sized Ginger", "Herbs & Fresh Spices"),
        ("chana dal, rinsed and drained", "Chana Dal", "Legumes & Pulses"),
        ("dark chocolate, chopped, for the mousse", "Dark Chocolate", "Baking Supplies"),
        ("cornflour, for thickening", "Cornflour", "Baking Supplies"),
    ] as [(String, String, String)])
    func recipeLineFilesWithItsAisle(line: String, name: String, aisle: String) throws {
        let item = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 1, unit: "", name: line)))
        #expect(item.name == name)
        #expect(CategoryClassifier.categorize(item.name) == aisle)
    }

    @Test("Another food with the word in its name keeps its own aisle", arguments: [
        ("Ginger Beer", "Beverages"), ("Ginger Biscuits", "Other"), ("Ginger Chicken", "Poultry"), ("Ginger Paste", "Sauces & Condiments"),
        ("Pickled Ginger", "Sauces & Condiments"), ("Chocolate Mousse", "Other"), ("Chocolate Cake", "Bakery"),
        ("Tarka Dal", "Other"), ("Dal", "Other"), ("Ginger And Lamb", "Meat"), ("Vanilla Ice Cream", "Frozen"),
        ("Chocolate And Ginger", "Other"),
    ] as [(String, String)])
    func otherFoodKeepsItsAisle(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
    }

    @Test("Fresh food keeps for days in its new aisle", arguments: [
        ("Ginger", 14), ("Thumb Of Ginger", 14), ("Pandan Leaves", 3), ("Mixed Berries", 3), ("Ground Meat", 3), ("Stew Meat", 3),
    ] as [(String, Int)])
    func freshFoodKeepsForDays(name: String, longest: Int) throws {
        let days = try #require(ShelfLife.shared.days(name: name, category: CategoryClassifier.categorize(name)))
        #expect(days <= longest)
    }

    @Test("Ginger by the piece keeps as long as ginger", arguments: ["Piece Ginger", "Thumb Of Ginger", "Thumb-Sized Of Ginger", "2 cm piece ginger", "Ginger Pieces", "Root Ginger"])
    func gingerByThePieceKeepsAsGinger(name: String) {
        #expect(ShelfLife.shared.days(name: name, category: "Herbs & Fresh Spices") == ShelfLife.shared.days(name: "Ginger", category: "Herbs & Fresh Spices"))
    }

    @Test("A cut piece of another food doesn't keep as long as the whole", arguments: [
        ("Piece Of Pumpkin", "Produce", 3), ("Piece Melon", "Produce", 3), ("Piece Of Ham", "Meat", 3), ("Piece Of Parmesan", "Dairy & Eggs", 7),
    ] as [(String, String, Int)])
    func cutPieceKeepsItsShortDate(name: String, category: String, days: Int) {
        #expect(ShelfLife.shared.days(name: name, category: category) == days)
    }

    @Test("Chocolate keeps for months, chips too", arguments: ["Dark Chocolate", "Chocolate Chips", "Mini Semi-Sweet Chocolate Chips"])
    func chocolateKeepsForMonths(name: String) {
        #expect(ShelfLife.shared.days(name: name, category: "Baking Supplies") == 365)
    }

    @Test("A note that names another kind is read", arguments: [
        ("ground meat, vegan", "Other"), ("ground meat (plant-based)", "Other"), ("ground meat, browned", "Meat"),
        ("ginger, ground", "Dried Spices & Seasonings"), ("ginger (dried)", "Dried Spices & Seasonings"),
        ("ginger, crystallised", "Other"), ("ginger, washed and dried", "Herbs & Fresh Spices"),
    ] as [(String, String)])
    func noteNamingAnotherKindIsRead(line: String, aisle: String) {
        #expect(CategoryClassifier.categorize(line) == aisle)
    }

    @Test("A tin still says so", arguments: [("canned ginger", "Canned Ginger"), ("chana dal, canned", "Canned Chana Dal")] as [(String, String)])
    func tinStillSaysSo(line: String, name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 1, unit: "", name: line)))
        #expect(item.name == name)
        #expect(CategoryClassifier.categorize(item.name) == "Canned & Jarred")
    }

    @Test("Chocolate of any kind, cut or shape files with the baking", arguments: [
        "Milk Chocolate", "Milk Chocolate Bar", "Milk Chocolate Chips", "milk chocolate, chopped", "Milk Or Dark Chocolate Chips", "Dark Chocolate Or Milk Chocolate",
        "Chocolate Chips Or Chunks", "Chocolate Chips Or Chopped Chocolate", "Chocolate Sprinkles Or Chips", "Dark Or Semi-Sweet Chocolate",
        "Shaved Chocolate", "Grated Dark Chocolate", "Chocolate Shavings", "White Chocolate Buttons", "34% milk chocolate", "Vegan Chocolate Chips",
        "Unsweetened Chocolate", "Good Quality Milk Chocolate", "Baking Chocolate",
        "White Chocolate And Milk Chocolate Chips", "Finely Chopped Milk Chocolate", "Bar Of Milk Chocolate", "Belgian Milk Chocolate", "Chocolate Drops",
        "Semi-Sweet Chocolate Morsels", "Gluten-Free Chocolate Chips", "Dairy-Free Chocolate", "Squares Of Dark Chocolate", "Melted Dark Chocolate",
    ])
    func chocolateFilesWithTheBaking(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Baking Supplies")
        #expect(ShelfLife.shared.days(name: name, category: "Baking Supplies") == 365)
    }

    @Test("Milk, or food chocolate flavours, isn't chocolate", arguments: [
        ("Chocolate Milk", "Dairy & Eggs"), ("Milk", "Dairy & Eggs"), ("Milk Or Chocolate", "Dairy & Eggs"), ("Chocolate Or Milk", "Dairy & Eggs"),
        ("Chocolate Milk Or Dark Chocolate", "Dairy & Eggs"), ("Dark Chocolate Milk", "Dairy & Eggs"),
        ("Milk Chocolate Yogurt", "Dairy & Eggs"), ("White Chocolate Mousse", "Other"), ("Chocolate Chip Cookies", "Bakery"), ("Chocolate Chip", "Baking Supplies"),
        ("Milk Chocolate Ice Cream", "Frozen"), ("Chocolate Sauce", "Sauces & Condiments"),
    ] as [(String, String)])
    func foodChocolateFlavoursKeepsItsAisle(name: String, aisle: String) {
        #expect(CategoryClassifier.categorize(name) == aisle)
    }

    @Test("Milk beside chocolate keeps for days, not chocolate's year", arguments: [
        "milk, chocolate", "milk (chocolate)", "milk (or dark chocolate)", "milk, dark and white chocolate chips", "milk - chocolate", "milk/chocolate",
        "milk & dark chocolate", "milk and chocolate", "milk and dark chocolate", "milk or chopped chocolate", "milk and melted chocolate", "chocolate milk",
    ])
    func milkBesideChocolateKeepsForDays(name: String) throws {
        #expect(CategoryClassifier.categorize(name) == "Dairy & Eggs")
        #expect(try #require(ShelfLife.shared.days(name: name, category: "Dairy & Eggs")) <= 7)
    }
}
