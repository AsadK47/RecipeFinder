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

    @Test("Ginger by the piece keeps as long as ginger", arguments: ["Piece Ginger", "Thumb Of Ginger", "Thumb-Sized Of Ginger", "Cm Fresh Ginger"])
    func gingerByThePieceKeepsAsGinger(name: String) {
        #expect(ShelfLife.shared.days(name: name, category: "Herbs & Fresh Spices") == ShelfLife.shared.days(name: "Ginger", category: "Herbs & Fresh Spices"))
    }
}
