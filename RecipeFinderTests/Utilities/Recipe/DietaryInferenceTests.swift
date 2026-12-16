import Testing
import Foundation
@testable import RecipeFinder

@Suite("DietaryInference")
struct DietaryInferenceTests {

    private static func recipe(_ name: String = "Dinner", _ ingredients: [String]) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "10 minutes", cookingTime: "20 minutes",
            baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: [], notes: ""
        )
    }

    private static func infer(_ ingredients: [String], name: String = "Dinner") -> DietaryInfo {
        DietaryInference.infer(recipe(name, ingredients))
    }

    @Test("a plant-only recipe is vegetarian and vegan")
    func plantOnlyIsVegan() {
        let info = Self.infer(["onion, diced", "chickpeas", "coconut milk", "peanut butter", "eggplants", "butternut squash"])
        #expect(info.isVegetarian)
        #expect(info.isVegan)
    }

    @Test("any meat or fish ingredient means neither vegetarian nor vegan", arguments: [
        "boneless chicken thighs", "lamb mince", "fish sauce", "cod fillets", "beef broth", "prawns",
        "worcestershire sauce", "halal gelatin powder", "dried kelp and anchovy stock pack", "yeo's laksa paste",
        "kimchi, packed", "nuoc mam cham, optional", "lard", "bacon", "dripping", "smoked lardons", "guanciale, diced",
        "speck", "'nduja paste", "calf liver", "chicken livers", "trout fillets", "monkfish tail", "clams, scrubbed",
        "pickled herring", "a clam", "mini marshmallows", "parmigiano reggiano, grated", "grana padano",
        "non-vegan sausages", "not vegetarian sausages"
    ])
    func meatIsNotVegetarian(ingredient: String) {
        let info = Self.infer(["onion", ingredient])
        #expect(!info.isVegetarian)
        #expect(!info.isVegan)
    }

    @Test("a plain or unnamed stock counts as meat; a vegetable stock doesn't", arguments: [
        ("chicken stock", false), ("cold water or stock, for the slurry", false), ("hot vegetable stock", true),
        ("vegetable bouillon powder, optional", true), ("mushroom broth", true)
    ])
    func stockNeedsAVegetableWord(ingredient: String, vegetarian: Bool) {
        #expect(Self.infer([ingredient]).isVegetarian == vegetarian)
    }

    @Test("mushrooms and quail eggs named after animals stay vegetarian", arguments: [
        "oyster mushrooms", "seafood mushrooms, trimmed", "hard boiled quail eggs, optional"
    ])
    func animalNamedPlantsStayVegetarian(ingredient: String) {
        #expect(Self.infer([ingredient]).isVegetarian)
    }

    @Test("eggs, cheese and milk named after the animal stay vegetarian", arguments: [
        "quails eggs", "quail's eggs, boiled", "goats cheese", "goat cheese, crumbled", "goat's cheese log",
        "goats' cheese", "soft goat's milk cheese", "goat milk", "goat's butter", "goat yoghurt"
    ])
    func eggsAndDairyNamedAfterTheAnimalStayVegetarian(ingredient: String) {
        let info = Self.infer([ingredient])
        #expect(info.isVegetarian)
        #expect(!info.isVegan)
    }

    @Test("the animal itself is still meat", arguments: [
        "quails", "whole quail", "goat curry cuts", "diced goats", "goat shoulder", "500g goat, yoghurt-marinated",
        "4 quail, eggs reserved for glaze", "diced goat (milk-fed)", "goat/butter", "goat's cheese and lamb",
        "goat cheese-stuffed lamb", "goat marinated in yoghurt", "1 kg diced goat, yoghurt to marinate",
        "quail eggs wrapped in bacon", "goat & cheese platter"
    ])
    func theAnimalIsStillMeat(ingredient: String) {
        #expect(!Self.infer([ingredient]).isVegetarian)
    }

    @Test("oyster sauce is not vegetarian")
    func oysterSauceIsNotVegetarian() {
        #expect(!Self.infer(["oyster sauce"]).isVegetarian)
    }

    @Test("parmesan is made with animal rennet, so it isn't vegetarian")
    func parmesanIsNotVegetarian() {
        #expect(!Self.infer(["parmesan, grated"]).isVegetarian)
    }

    @Test("dairy, eggs and honey are vegetarian but not vegan", arguments: [
        "large free-range eggs", "unsalted butter", "double cream", "milk, dairy or non-dairy", "lactose-free milk",
        "greek yoghurt", "ghee", "honey", "mature cheddar", "dark chocolate", "egg noodles", "chow mein noodles", "curd", "kaya jam",
        "oil or fat of choice, for frying", "ricotta", "feta, crumbled", "halloumi, sliced", "brie", "gruyère, grated",
        "gruyere", "crème fraîche", "creme fraiche", "labneh", "kefir"
    ])
    func animalProductsAreVegetarianOnly(ingredient: String) {
        let info = Self.infer([ingredient])
        #expect(info.isVegetarian)
        #expect(!info.isVegan)
    }

    @Test("plant versions of dairy words stay vegan", arguments: [
        "coconut cream", "almond milk", "oat milk", "vegan butter", "cream of tartar", "cocoa butter", "bean curd", "unsweetened plant-based milk"
    ])
    func plantDairyStaysVegan(ingredient: String) {
        #expect(Self.infer([ingredient]).isVegan)
    }

    @Test("full-fat coconut milk is still vegan")
    func fullFatPlantMilkStaysVegan() {
        #expect(Self.infer(["full-fat canned coconut milk"]).isVegan)
    }

    @Test("a recipe its author titled Vegan is vegan, but a meat word still rules it out")
    func veganTitleIsTrusted() {
        #expect(Self.infer(["plain flour", "dark chocolate"], name: "Vegan Chocolate Chip Cookies").isVegan)
        #expect(!Self.infer(["chicken", "rice"], name: "Vegan-ish Chicken Bowl").isVegan)
    }

    @Test("a meat word in the recipe's name rules it out even if the list doesn't say")
    func meatInTheNameIsNotVegetarian() {
        #expect(!Self.infer(["onion", "korma paste"], name: "Chicken korma").isVegetarian)
    }

    @Test("a quoted meat word in the name is a plant stand-in; the list decides (owner #46)", arguments: [
        "Moroccan Jackfruit 'Lamb' with Lemon Couscous", "“Pulled Pork” Jackfruit Buns", "Jackfruit \"Chicken\" Curry"
    ])
    func quotedStandInInTheNameStaysVegan(name: String) {
        let info = Self.infer(["young green jackfruit", "chickpeas", "couscous"], name: name)
        #expect(info.isVegetarian)
        #expect(info.isVegan)
    }

    @Test("an apostrophe or an unclosed quote isn't a stand-in", arguments: [
        "Shepherd's Pie with Lamb", "'Nduja Pasta", "Lamb's 'Best' Stew"
    ])
    func apostropheKeepsTheMeatWord(name: String) {
        #expect(!Self.infer(["onion", "potatoes"], name: name).isVegetarian)
    }

    @Test("a quoted meat word with no stand-in named keeps its meat", arguments: ["\"Beef Wellington\"", "“Beef” Wellington"])
    func quotedMeatWithoutStandInIsNotVegetarian(name: String) {
        #expect(!Self.infer(["fillet", "puff pastry"], name: name).isVegetarian)
    }

    @Test("a quoted stand-in doesn't hide real meat in the list")
    func quotedStandInWithRealMeatIsNotVegetarian() {
        #expect(!Self.infer(["lamb shoulder", "couscous"], name: "Slow-Roast 'Lamb' Couscous").isVegetarian)
    }

    @Test("vegan before a meat word makes it a plant one (owner #46)", arguments: [
        "vegan kimchi, optional", "vegan sausages", "vegan worcestershire sauce"
    ])
    func meatFreeQualifierStaysVegan(ingredient: String) {
        let info = Self.infer(["onion", ingredient])
        #expect(info.isVegetarian)
        #expect(info.isVegan)
    }

    @Test("vegetarian before a meat word isn't vegan: it can still hold egg or milk", arguments: [
        "vegetarian parmesan, grated", "vegetarian sausages"
    ])
    func vegetarianQualifierIsNotVegan(ingredient: String) {
        #expect(!Self.infer(["onion", ingredient]).isVegan)
    }

    @Test("a recipe with no real ingredient list isn't tagged", arguments: [[String](), ["See recipe"]])
    func unknownIngredientsAreNotTagged(ingredients: [String]) {
        let info = Self.infer(ingredients)
        #expect(!info.isVegetarian)
        #expect(!info.isVegan)
    }

    @Test("only vegetarian and vegan are inferred — allergen and diet flags are never guessed")
    func allergenFlagsAreNeverGuessed() {
        let info = Self.infer(["rice", "water", "salt"])
        #expect(!info.isGlutenFree && !info.isDairyFree && !info.isNutFree && !info.isLowCarb && !info.isKeto)
    }

    @Test("matching is case-insensitive")
    func caseInsensitive() {
        #expect(!Self.infer(["Chicken Breast"]).isVegetarian)
        #expect(!Self.infer(["EGGS"]).isVegan)
    }

    /// Steps that name a dairy word but call for a plant one (the ingredient list says which) or a cooker setting.
    private static let plantStepExceptions: Set<String> = [
        "Multicooker Idli Dosa Batter|yogurt"
    ]

    @Test("a bundled recipe tagged Vegan never asks for an animal product in its method")
    func veganSeedMethodsArePlantOnly() {
        let recipes = BundledRecipeCatalog.load()
        #expect(!recipes.isEmpty)
        // A recipe its author titled Vegan uses dairy words for plant versions throughout ("the buttercream").
        let tagged = recipes.filter { $0.dietaryInfo.isVegan && !DietaryInference.words(in: $0.name).contains("vegan") }
        var used: Set<String> = []
        for recipe in tagged {
            for step in recipe.prePrepInstructions + recipe.instructions {
                for word in Self.unqualifiedAnimalWords(in: step) {
                    let key = "\(recipe.name)|\(word)"
                    if Self.plantStepExceptions.contains(key) {
                        used.insert(key)
                    } else {
                        Issue.record("\(recipe.name) is tagged Vegan but its method says: \(step)")
                    }
                }
            }
        }
        // A fixed or renamed recipe's exception must go, so it can't cover a later step under that name.
        #expect(used == Self.plantStepExceptions)
    }

    /// Each animal-product word in the step that no plant word qualifies ("butter", not "vegan butter").
    private static func unqualifiedAnimalWords(in step: String) -> [String] {
        let words = DietaryInference.words(in: step)
        return words.indices.compactMap { index in
            let pair = Array(words[max(0, index - 1)...index])
            guard DietaryInference.animalProductWords.contains(words[index]),
                  DietaryInference.containsAnimalProduct(pair) else { return nil }
            return words[index]
        }
    }

    @Test("a plural the word lists don't spell out still rules the tag out", arguments: [
        ("2 whole chickens", false, false), ("duck legs", false, false), ("turkeys", false, false),
        ("1 mussel", false, false), ("stocks, warmed", false, false), ("gravies", false, false),
        ("soft cheeses", true, false), ("double creams", true, false), ("ladyfinger", true, false),
    ])
    func pluralsStillCount(ingredient: String, vegetarian: Bool, vegan: Bool) {
        let info = Self.infer(["onion", ingredient])
        #expect(info.isVegetarian == vegetarian)
        #expect(info.isVegan == vegan)
    }
}
