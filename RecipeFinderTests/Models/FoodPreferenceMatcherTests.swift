import Testing
import Foundation
@testable import RecipeFinder

/// Food preferences tailoring Discover: which allergens an ingredient line names (conservative — when unsure, it
/// counts), whether a recipe fits a diet, dislikes, and the feed input narrowed by them.
@Suite("FoodPreferenceMatcher")
struct FoodPreferenceMatcherTests {

    typealias Allergen = FoodPreferences.Allergen

    private static func recipe(_ name: String = "Dinner", _ ingredients: [String]) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "10 minutes", cookingTime: "20 minutes",
            baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private static func fits(_ ingredients: [String], name: String = "Dinner", _ preferences: FoodPreferences) -> Bool {
        FoodPreferenceMatcher.fits(recipe(name, ingredients), preferences)
    }

    // MARK: - Allergens in a line

    @Test("a line names the allergens it contains", arguments: [
        ("peanut butter", [Allergen.peanuts]),
        ("almond milk", [.treeNuts]),
        ("soy sauce", [.soya, .cerealsWithGluten]),
        ("light soya sauce", [.soya, .cerealsWithGluten]),
        ("plain flour", [.cerealsWithGluten]),
        ("2 large eggs", [.eggs]),
        ("egg yolks", [.eggs]),
        ("unsalted butter", [.milk]),
        ("double cream", [.milk]),
        ("grated parmesan", [.milk]),
        ("Greek yoghurt", [.milk]),
        ("prawns", [.crustaceans]),
        ("cod fillets", [.fish]),
        ("anchovies", [.fish]),
        ("fish sauce", [.fish]),
        ("mussels", [.molluscs]),
        ("oyster sauce", [.molluscs]),
        ("Dijon mustard", [.mustard]),
        ("tahini", [.sesame]),
        ("toasted sesame oil", [.sesame]),
        ("firm tofu", [.soya]),
        ("white miso", [.soya]),
        ("celery sticks", [.celery]),
        ("dry white wine", [.sulphites]),
        ("red wine vinegar", [.sulphites]),
        ("lupin flour", [.lupin]),
        ("walnuts", [.treeNuts]),
        ("cashews", [.treeNuts]),
        ("hazelnuts", [.treeNuts]),
        ("pistachios", [.treeNuts]),
        ("spaghetti", [.cerealsWithGluten]),
        ("rolled oats", [.cerealsWithGluten]),
        ("panko breadcrumbs", [.cerealsWithGluten]),
        ("hummus", [.sesame]),
        ("hazelnut chocolate", [.milk, .treeNuts]),
        ("pistachio cheesecake", [.milk, .eggs, .treeNuts]),
        ("coconut custard", [.milk, .eggs]),
        ("cous cous", [.cerealsWithGluten]),
        ("wholemeal", [.cerealsWithGluten]),
        ("pork sausages", [.cerealsWithGluten]),
        ("sponge cake", [.eggs, .cerealsWithGluten]),
        ("chocolate brownies", [.eggs, .milk, .cerealsWithGluten]),
        ("Thai red curry paste", [.crustaceans]),
        ("gluten-free oats or regular breadcrumbs", [.cerealsWithGluten])
    ])
    func lineNamesItsAllergens(line: String, expected: [Allergen]) {
        let found = FoodPreferenceMatcher.allergens(in: line)
        for allergen in expected {
            #expect(found.contains(allergen), "\"\(line)\" should count as \(allergen)")
        }
    }

    @Test("words that only look like an allergen don't count", arguments: [
        ("coconut milk", Allergen.milk),
        ("almond milk", .milk),
        ("oat milk", .milk),
        ("peanut butter", .milk),
        ("butter beans", .milk),
        ("cocoa butter", .milk),
        ("cream of tartar", .milk),
        ("coconut cream", .milk),
        ("eggplant", .eggs),
        ("butternut squash", .treeNuts),
        ("butternut squash", .milk),
        ("nutmeg", .treeNuts),
        ("coconut", .treeNuts),
        ("water chestnuts", .treeNuts),
        ("peanuts", .treeNuts),
        ("oyster mushrooms", .molluscs),
        ("rice noodles", .cerealsWithGluten),
        ("cornflour", .cerealsWithGluten),
        ("rice flour", .cerealsWithGluten),
        ("gluten-free flour", .cerealsWithGluten),
        ("ginger ale", .cerealsWithGluten),
        ("spaghetti squash", .cerealsWithGluten),
        ("dairy-free spread", .milk),
        ("ginger", .cerealsWithGluten),
        ("graham crackers", .milk),
        ("crab apples", .crustaceans),
        ("tamari", .cerealsWithGluten),
        ("buckwheat", .cerealsWithGluten),
        ("sweet potato", .eggs),
        ("rice cakes", .eggs),
        ("gluten-free bread", .cerealsWithGluten)
    ])
    func lookalikesDoNotCount(line: String, allergen: Allergen) {
        #expect(!FoodPreferenceMatcher.allergens(in: line).contains(allergen), "\"\(line)\" isn't \(allergen)")
    }

    @Test("a plain-vegetable line names no allergen", arguments: [
        "onion, diced", "2 carrots", "chickpeas", "olive oil", "lemon juice", "fresh coriander", "sweet potatoes",
        "basmati rice", "tinned tomatoes", "garlic cloves"
    ])
    func plainLinesAreClear(line: String) {
        #expect(FoodPreferenceMatcher.allergens(in: line).isEmpty, "\"\(line)\": \(FoodPreferenceMatcher.allergens(in: line))")
    }

    @Test("singular and plural both count")
    func pluralsCount() {
        #expect(FoodPreferenceMatcher.allergens(in: "1 egg").contains(.eggs))
        #expect(FoodPreferenceMatcher.allergens(in: "a few almonds").contains(.treeNuts))
        #expect(FoodPreferenceMatcher.allergens(in: "1 prawn").contains(.crustaceans))
    }

    @Test("a generic \"nuts\" counts as tree nuts and peanuts — when unsure, leave it out")
    func genericNutsCountAsBoth() {
        let found = FoodPreferenceMatcher.allergens(in: "mixed nuts")
        #expect(found.contains(.treeNuts))
        #expect(found.contains(.peanuts))
    }

    // MARK: - Recipes and allergens

    @Test("avoiding peanuts leaves out peanut butter cookies, by title or ingredient")
    func peanutButterCookies() {
        let avoid = FoodPreferences(avoid: [.peanuts])
        #expect(!Self.fits(["peanut butter", "sugar", "egg"], avoid))
        #expect(!Self.fits(["sugar", "egg"], name: "Peanut butter cookies", avoid))
        #expect(Self.fits(["sugar", "egg", "plain flour"], name: "Sugar cookies", avoid))
    }

    @Test("a gluten-free title doesn't clear the ingredients or the rest of the title")
    func freeClaimCoversItsOwnWords() {
        let glutenFree = FoodPreferences(diets: [.glutenFree])
        #expect(!Self.fits(["fish", "beer"], name: "Gluten-free bread and beer battered fish", glutenFree))
        #expect(!Self.fits(["plain flour"], name: "Gluten-free pancakes", glutenFree))
        #expect(Self.fits(["gluten-free flour", "milk"], name: "Gluten-free pancakes", glutenFree))
    }

    @Test("avoiding milk keeps a coconut-milk curry and leaves out a butter chicken")
    func coconutMilkIsNotMilk() {
        let avoid = FoodPreferences(avoid: [.milk])
        #expect(Self.fits(["coconut milk", "chickpeas", "onion"], name: "Chickpea curry", avoid))
        #expect(!Self.fits(["chicken", "butter", "tomatoes"], name: "Butter chicken", avoid))
    }

    @Test("avoiding tree nuts leaves out almond milk; aubergine and butternut stay")
    func treeNuts() {
        let avoid = FoodPreferences(avoid: [.treeNuts])
        #expect(!Self.fits(["almond milk", "oats"], name: "Porridge", avoid))
        #expect(Self.fits(["eggplant", "butternut squash", "nutmeg"], name: "Roast veg", avoid))
    }

    @Test("soy sauce rules out both soya and gluten")
    func soySauce() {
        #expect(!Self.fits(["soy sauce", "rice"], FoodPreferences(avoid: [.soya])))
        #expect(!Self.fits(["soy sauce", "rice"], FoodPreferences(diets: [.glutenFree])))
        #expect(Self.fits(["tamari", "rice"], FoodPreferences(diets: [.glutenFree])))
    }

    @Test("avoiding eggs keeps eggplant")
    func eggplantIsNotEgg() {
        let avoid = FoodPreferences(avoid: [.eggs])
        #expect(Self.fits(["eggplant", "olive oil"], name: "Grilled eggplant", avoid))
        #expect(!Self.fits(["eggs", "spinach"], name: "Omelette", avoid))
    }

    @Test("a recipe with no ingredients listed is left out once a diet or allergen is chosen")
    func unknownIngredientsAreLeftOut() {
        #expect(!Self.fits([], FoodPreferences(avoid: [.peanuts])))
        #expect(!Self.fits(["See recipe"], FoodPreferences(diets: [.vegetarian])))
        #expect(Self.fits([], FoodPreferences.empty))
    }

    // MARK: - Diets

    @Test("vegetarian leaves out meat and fish, keeps cheese and eggs")
    func vegetarian() {
        let veggie = FoodPreferences(diets: [.vegetarian])
        #expect(Self.fits(["cheddar", "eggs", "potatoes"], veggie))
        #expect(!Self.fits(["chicken thighs", "rice"], veggie))
        #expect(!Self.fits(["salmon", "rice"], veggie))
        #expect(!Self.fits(["onion"], name: "Chicken soup", veggie))
    }

    @Test("vegan also leaves out dairy, eggs and honey")
    func vegan() {
        let vegan = FoodPreferences(diets: [.vegan])
        #expect(Self.fits(["coconut milk", "chickpeas", "peanut butter"], vegan))
        #expect(!Self.fits(["butter", "flour"], vegan))
        #expect(!Self.fits(["honey", "oats"], vegan))
    }

    @Test("pescatarian keeps fish and seafood, leaves out meat", arguments: [
        (["salmon fillets", "lemon"], true),
        (["prawns", "fish stock", "rice"], true),
        (["fish sauce", "rice noodles"], true),
        (["mussels", "white wine"], true),
        (["cheddar", "potatoes"], true),
        (["chicken stock", "prawns"], false),
        (["bacon", "cod"], false),
        (["beef mince"], false),
        (["gelatine", "sugar"], false)
    ])
    func pescatarian(ingredients: [String], fits: Bool) {
        #expect(Self.fits(ingredients, FoodPreferences(diets: [.pescatarian])) == fits, "\(ingredients)")
    }

    @Test("gluten-free and dairy-free diets leave out gluten and milk")
    func glutenAndDairyFreeDiets() {
        #expect(!Self.fits(["pasta", "tomatoes"], FoodPreferences(diets: [.glutenFree])))
        #expect(Self.fits(["rice", "tomatoes"], FoodPreferences(diets: [.glutenFree])))
        #expect(!Self.fits(["rice", "parmesan"], FoodPreferences(diets: [.dairyFree])))
        #expect(Self.fits(["rice", "coconut milk"], FoodPreferences(diets: [.dairyFree])))
    }

    @Test("every chosen diet must fit")
    func dietsCombine() {
        let both = FoodPreferences(diets: [.vegetarian, .glutenFree])
        #expect(!Self.fits(["cheddar", "bread"], both))
        #expect(Self.fits(["cheddar", "potatoes"], both))
    }

    // MARK: - Dislikes

    @Test("a dislike leaves out recipes that list it, either number, whole words only")
    func dislikes() {
        let noMushrooms = FoodPreferences(dislikes: ["Mushrooms"])
        #expect(!Self.fits(["chestnut mushroom", "rice"], noMushrooms))
        #expect(!Self.fits(["rice"], name: "Mushroom risotto", noMushrooms))
        #expect(Self.fits(["rice", "peas"], noMushrooms))
        let noHam = FoodPreferences(dislikes: ["ham"])
        #expect(Self.fits(["graham crackers"], noHam))
    }

    @Test("a blank dislike leaves everything in")
    func blankDislike() {
        #expect(Self.fits(["rice"], FoodPreferences(dislikes: ["  "])))
    }

    // MARK: - Discover feed input

    @Test("suggestions keep only recipes that fit, in order; no preferences keeps everything")
    func suggestionsFilter() {
        let curry = Self.recipe("Curry", ["coconut milk", "chickpeas"])
        let satay = Self.recipe("Satay", ["peanuts", "chicken"])
        let salad = Self.recipe("Salad", ["lettuce", "tomato"])
        let all = [curry, satay, salad]
        #expect(FoodPreferenceMatcher.suggestions(from: all, for: FoodPreferences(avoid: [.peanuts])).map(\.name)
            == ["Curry", "Salad"])
        #expect(FoodPreferenceMatcher.suggestions(from: all, for: .empty).map(\.name) == ["Curry", "Satay", "Salad"])
    }

    @MainActor @Test("the discovery feed deals only recipes that fit the preferences it's given")
    func feedDealsOnlyFittingRecipes() {
        let recipes = (0..<24).map { i in
            Self.recipe(String(format: "Recipe %02d", i), i.isMultiple(of: 2) ? ["peanuts", "rice"] : ["rice", "peas"])
        }
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: recipes, kitchenItemNames: [], preferences: FoodPreferences(avoid: [.peanuts]))
        let dealt = feed.chapters.flatMap(\.recipes)
        #expect(!dealt.isEmpty)
        #expect(dealt.allSatisfy { !$0.ingredients.contains { $0.name.lowercased().contains("peanut") } })
    }

    @MainActor @Test("choosing preferences after the first deal drops what no longer fits from the chapters on screen")
    func feedDropsDealtRecipesThatNoLongerFit() {
        let recipes = (0..<24).map { i in
            Self.recipe(String(format: "Recipe %02d", i), i.isMultiple(of: 2) ? ["peanuts", "rice"] : ["rice", "peas"])
        }
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: recipes, kitchenItemNames: [])
        #expect(feed.chapters.flatMap(\.recipes).contains { $0.ingredients.contains { $0.name == "Peanuts" } })
        feed.update(recipes: recipes, kitchenItemNames: [], preferences: FoodPreferences(avoid: [.peanuts]))
        let dealt = feed.chapters.flatMap(\.recipes)
        #expect(!dealt.isEmpty)
        #expect(!dealt.contains { $0.ingredients.contains { $0.name == "Peanuts" } })
    }

    @Test("the Recently cooked row keeps only cooked recipes that fit, newest first")
    func recentlyCookedRowFitsPreferences() {
        var satay = Self.recipe("Satay", ["peanuts", "chicken"])
        satay.lastCookedAt = Date(timeIntervalSince1970: 3_000)
        var curry = Self.recipe("Curry", ["coconut milk", "chickpeas"])
        curry.lastCookedAt = Date(timeIntervalSince1970: 2_000)
        var salad = Self.recipe("Salad", ["lettuce", "tomato"])
        salad.lastCookedAt = Date(timeIntervalSince1970: 1_000)
        let neverCooked = Self.recipe("Soup", ["leeks"])
        let all = [salad, satay, neverCooked, curry]
        #expect(DiscoveryFeedModel.recentlyCooked(all, preferences: FoodPreferences(avoid: [.peanuts])).map(\.name)
            == ["Curry", "Salad"])
        #expect(DiscoveryFeedModel.recentlyCooked(all, preferences: .empty).map(\.name) == ["Satay", "Curry", "Salad"])
    }

    @Test("the row filters before it limits: five newer nut dishes don't hide an older one that fits")
    func recentlyCookedFiltersBeforeLimit() {
        let nutDishes = (0..<DiscoveryPool.recentlyCookedLimit).map { i in
            var dish = Self.recipe("Satay \(i)", ["peanuts", "rice"])
            dish.lastCookedAt = Date(timeIntervalSince1970: Double(10_000 + i))
            return dish
        }
        var salad = Self.recipe("Salad", ["lettuce", "tomato"])
        salad.lastCookedAt = Date(timeIntervalSince1970: 1_000)
        let row = DiscoveryFeedModel.recentlyCooked(nutDishes + [salad], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(row.map(\.name) == ["Salad"])
    }

    @MainActor @Test("the feed says too few fit when preferences leave no recipe, and clears it when some fit")
    func feedFitsTooFew() {
        let recipes = (0..<6).map { Self.recipe("Satay \($0)", ["peanuts", "rice"]) }
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: recipes, kitchenItemNames: [], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(feed.chapters.isEmpty)
        #expect(feed.fitsTooFew)
        feed.update(recipes: recipes, kitchenItemNames: [], preferences: .empty)
        #expect(!feed.fitsTooFew)
        #expect(!feed.chapters.isEmpty)
    }

    @MainActor @Test("one fitting recipe can't fill a chapter, so the feed still says too few fit")
    func feedOneFitIsTooFew() {
        let recipes = (0..<6).map { Self.recipe("Satay \($0)", ["peanuts", "rice"]) } + [Self.recipe("Salad", ["lettuce"])]
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: recipes, kitchenItemNames: [], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(feed.chapters.isEmpty)
        #expect(feed.fitsTooFew)
    }

    @MainActor @Test("with no preferences a bare feed isn't blamed on them")
    func noPreferencesIsNeverTooFew() {
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: [Self.recipe("Salad", ["lettuce"])], kitchenItemNames: [], preferences: .empty)
        #expect(!feed.fitsTooFew)
    }

    @MainActor @Test("an empty library isn't 'too few fit' — Discover shows its add-a-recipe invitation instead")
    func emptyLibraryIsNotTooFew() {
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: [], kitchenItemNames: [], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(!feed.fitsTooFew)
    }
}
