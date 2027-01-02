import Testing
import Foundation
@testable import RecipeFinder

/// Deliberately loose wall-clock budgets guarding the render hot path: they catch order-of-magnitude regressions (e.g. dropping `normalize`/`categorize` memoization, which once made tab switching crawl), not run-to-run jitter.
/// If one fails, don't bump the number reflexively — check first whether a cache or memoization was removed.
@Suite("Performance budgets")
struct PerformanceBudgetTests {

    /// A handful of repeated inputs, mimicking how filtering hits the same
    /// ingredients across many recipes.
    private static let ingredientSamples = [
        "2 cups all-purpose flour",
        "1 tbsp extra virgin olive oil",
        "canned coconut milk",
        "3 large free-range eggs",
        "fresh basil leaves, chopped"
    ]

    private static let itemSamples = [
        "chicken breast", "frozen peas", "vanilla ice cream", "cheddar cheese",
        "spaghetti", "olive oil", "tomato paste", "fresh basil"
    ]

    @Test("IngredientNormalizer.normalize stays within budget over many repeated calls")
    func normalizeBudget() {
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            for i in 0..<100_000 {
                _ = IngredientNormalizer.normalize(Self.ingredientSamples[i % Self.ingredientSamples.count])
            }
        }
        #expect(elapsed < .milliseconds(300))
    }

    @Test("CategoryClassifier.categorize stays within budget over many repeated calls")
    func categorizeBudget() {
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            for i in 0..<100_000 {
                _ = CategoryClassifier.categorize(Self.itemSamples[i % Self.itemSamples.count])
            }
        }
        #expect(elapsed < .milliseconds(300))
    }

    /// Looking for the flavour at the start of a part asks its aisle again for each length: 200 words took 26 seconds.
    @Test("CategoryClassifier.categorize stays within budget for a 200-word line with a flavour")
    func longFlavouredLineBudget() {
        let line = "carrots with " + Array(repeating: "lovely", count: 200).joined(separator: " ") + " chicken and honey"
        let elapsed = ContinuousClock().measure { _ = CategoryClassifier.categorize(line) }
        #expect(elapsed < .seconds(10))
    }

    /// A long paste with no section headers checks every line for a label; a large pattern compiled for each one
    /// takes milliseconds a line.
    @Test("TextRecipeParser.parse stays within budget for a 1,000-line paste")
    func longPasteBudget() {
        let text = "Rindereintopf\n" + (1...1_000).map { "\($0) g beef" }.joined(separator: "\n") + "\nBrown the beef."
        let elapsed = ContinuousClock().measure { _ = TextRecipeParser.parse(text) }
        #expect(elapsed < .seconds(5))
    }

    /// Endless discovery: a 350-recipe library with a 30-item kitchen rebuilds its feed (pool + first page) — what
    /// runs on the main thread on each Recipes appear and library change — then pages 60 chapters.
    @MainActor @Test("DiscoveryFeedModel.update stays within budget for a 350-recipe library")
    func discoveryFeedBudget() {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let words: [String] = (0..<120).map { (n: Int) -> String in
            String(letters[n % 26]) + String(letters[(n / 26) % 26]) + "root"
        }
        let categories = ["Main", "Dessert", "Side"]
        let cuisines: [String?] = ["Italian", "Indian", nil]
        var recipes: [RecipeModel] = []
        for i in 0..<350 {
            let ingredients: [Ingredient] = (0..<12).map { offset in
                Ingredient(baseQuantity: 1, unit: "", name: words[(i * 7 + offset) % 120])
            }
            let cooked = i % 5 == 0
            let lastCooked: Date? = cooked ? Date(timeIntervalSinceNow: -86_400 * Double(i)) : nil
            recipes.append(RecipeModel(
                name: "Recipe \(i)", category: categories[i % 3], difficulty: "Basic",
                prepTime: "10 min", cookingTime: "\(i % 50) min", baseServings: 2,
                ingredients: ingredients, prePrepInstructions: [], instructions: ["Cook"], notes: "",
                isFavorite: i % 17 == 0, cookCount: cooked ? 2 : 0, lastCookedAt: lastCooked,
                cuisine: cuisines[i % 3]
            ))
        }
        let kitchen = Array(words.prefix(30))
        // Best of three fresh feeds: one busy-runner stall shouldn't fail the budget (main went red at 0.565 s on
        // 15 Nov); a real regression slows every run. The caches it leans on stay warm, as they do in the app.
        let clock = ContinuousClock()
        var best = Duration.seconds(60)
        var chapterCount = 0
        for _ in 0..<3 {
            let feed = DiscoveryFeedModel(seed: 1)
            let elapsed = clock.measure {
                feed.update(recipes: recipes, kitchenItemNames: kitchen)
                feed.update(recipes: recipes, kitchenItemNames: kitchen)
                for _ in 0..<20 {
                    if let last = feed.chapters.last { feed.chapterAppeared(last) }
                }
            }
            best = min(best, elapsed)
            chapterCount = feed.chapters.count
        }
        #expect(chapterCount >= 60)
        #expect(best < .milliseconds(500))
    }

    /// Food preferences narrow the feed's input on every rebuild: every allergen, three diets and every dislike chip
    /// over a 350-recipe library of realistic lines.
    @Test("FoodPreferenceMatcher.suggestions stays within budget for a 350-recipe library")
    func foodPreferencesBudget() {
        let lines = [
            "2 cups plain flour", "1 tbsp extra virgin olive oil", "400ml coconut milk", "3 large free-range eggs",
            "fresh basil leaves, chopped", "1 onion, finely diced", "500g chicken thighs", "2 tbsp light soy sauce",
            "100g unsalted butter", "1 tsp ground cumin", "a handful of roasted cashews", "salt and pepper"
        ]
        let recipes = (0..<350).map { i in
            RecipeModel(
                name: "Recipe \(i)", category: "Main", difficulty: "Basic", prepTime: "10 min", cookingTime: "20 min",
                baseServings: 2,
                ingredients: (0..<12).map { Ingredient(baseQuantity: 1, unit: "", name: lines[(i + $0 * 5) % lines.count]) },
                prePrepInstructions: [], instructions: ["Cook"], notes: ""
            )
        }
        let preferences = FoodPreferences(
            diets: [.vegetarian, .pescatarian, .glutenFree], avoid: Set(FoodPreferences.Allergen.allCases),
            dislikes: ["mushrooms"] + CommonDislike.allCases.map(\.title)
        )
        let lenient = FoodPreferences(avoid: [.lupin])
        // Plant-only lines get past every allergen, so the diet checks (`DietaryInference`, pescatarian) run too.
        let plantLines = [
            "1 onion, finely diced", "2 carrots", "400g chickpeas", "1 tbsp olive oil", "fresh coriander",
            "basmati rice", "tinned tomatoes", "3 garlic cloves", "1 tsp ground cumin", "spinach", "lemon juice",
            "salt and pepper"
        ]
        let plantRecipes = recipes.map { recipe in
            RecipeModel(
                name: recipe.name, category: "Main", difficulty: "Basic", prepTime: "10 min", cookingTime: "20 min",
                baseServings: 2, ingredients: plantLines.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
                prePrepInstructions: [], instructions: ["Cook"], notes: ""
            )
        }
        let diets = FoodPreferences(diets: [.vegetarian, .vegan, .pescatarian], avoid: Set(FoodPreferences.Allergen.allCases))
        let clock = ContinuousClock()
        var best = Duration.seconds(60)
        for _ in 0..<3 {
            best = min(best, clock.measure {
                _ = FoodPreferenceMatcher.suggestions(from: recipes, for: preferences)
                _ = FoodPreferenceMatcher.suggestions(from: recipes, for: lenient)
                _ = FoodPreferenceMatcher.suggestions(from: plantRecipes, for: diets)
                _ = FoodPreferenceMatcher.suggestions(from: plantRecipes, for: FoodPreferences(diets: [.pescatarian]))
            })
        }
        #expect(best < .milliseconds(400), "\(best)")
    }

    /// Groceries header search: typing "garlic granules" letter by letter works out each prefix's suggestions once
    /// (catalog search + aisle per row) — the work that used to run on every render (Inbox 2026-12-07).
    @Test("GrocerySuggestions.make stays within budget while a word is typed")
    func grocerySuggestionsBudget() {
        let typed = "garlic granules"
        let prefixes = (1...typed.count).map { String(typed.prefix($0)) }
        let clock = ContinuousClock()
        var best = Duration.seconds(60)
        for _ in 0..<3 {
            best = min(best, clock.measure {
                for prefix in prefixes { _ = GrocerySuggestions.make(query: prefix) }
            })
        }
        #expect(best < .milliseconds(400))
    }

    /// A page cut off inside a `<script>` (owner #39): a lazy script regex rescanned to the end from every later
    /// opening tag, so the import stalled on the page text.
    @Test("cleanHTML stays within budget on a page with unclosed scripts")
    func cleanHTMLUnclosedScriptBudget() {
        let html = "<p>Flour</p>" + String(repeating: "<script>var a = 1;", count: 4_000)
        let clock = ContinuousClock()
        var best = Duration.seconds(60)
        for _ in 0..<3 {
            best = min(best, clock.measure { _ = RecipeParser.cleanHTML(html) })
        }
        #expect(best < .milliseconds(250), "\(best)")
    }
}
