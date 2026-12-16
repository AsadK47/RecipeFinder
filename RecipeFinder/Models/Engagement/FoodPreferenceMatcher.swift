import Foundation

/// Whether a recipe fits the cook's `FoodPreferences`, for tailoring Discover. Conservative by design: any word that
/// might be the allergen counts ("mixed nuts" is tree nuts *and* peanuts, stock may hold celery, chocolate may hold
/// milk), and a recipe with no ingredients listed is left out — a recipe wrongly hidden costs a scroll, one wrongly
/// shown could hurt someone. Still never a safety claim: the feed says "Always check labels."
/// Vegetarian / vegan come from `DietaryInference` (one home for the meat and animal-product words); the allergen
/// words live here, in `FoodAllergenWords`.
enum FoodPreferenceMatcher {

    typealias Allergen = FoodPreferences.Allergen

    // Memoized: the feed re-checks the same lines on every rebuild (`MemoCache`, as in `KitchenRecipeMatcher`).
    private static let allergenCache = MemoCache<String, Set<Allergen>>(maxSize: 8000)
    private static let dietCache = MemoCache<String, DietaryInfo>(maxSize: 2000)
    private static let pescatarianLineCache = MemoCache<String, Bool>(maxSize: 8000)

    /// The allergens one ingredient line (or title) may contain. Checked clause by clause ("gluten-free oats or
    /// breadcrumbs" → "gluten-free oats" | "breadcrumbs"), so a "gluten free" claim only clears the words it describes.
    static func allergens(in text: String) -> Set<Allergen> {
        allergenCache.value(for: text) { text in
            var found = Set<Allergen>()
            for words in clauses(of: text) {
                let singulars = words.map(EnglishPlural.singular)
                for allergen in Allergen.allCases where !found.contains(allergen) {
                    if FoodAllergenWords.rule(for: allergen).matches(words: words, singulars: singulars) {
                        found.insert(allergen)
                    }
                }
            }
            return found
        }
    }

    private static let clauseBreaks: Set<String> = ["or", "and", "with", "plus"]

    /// The line's words, split at punctuation and at "or" / "and" / "with" / "plus".
    private static func clauses(of text: String) -> [[String]] {
        var result: [[String]] = []
        for part in text.split(whereSeparator: { ",;/()&+".contains($0) }) {
            var clause: [String] = []
            for word in DietaryInference.words(in: String(part)) {
                if clauseBreaks.contains(word) {
                    if !clause.isEmpty { result.append(clause) }
                    clause = []
                } else {
                    clause.append(word)
                }
            }
            if !clause.isEmpty { result.append(clause) }
        }
        return result
    }

    static func fits(_ recipe: RecipeModel, _ preferences: FoodPreferences) -> Bool {
        guard preferences.narrowsSuggestions else { return true }
        if !dislikes(in: recipe, preferences).isEmpty { return false }
        guard !preferences.diets.isEmpty || !preferences.excludedAllergens.isEmpty else { return true }
        // Nothing listed (or the "See recipe" placeholder): we can't tell, so leave it out.
        guard hasKnownIngredients(recipe) else { return false }
        if !avoidedAllergens(in: recipe, preferences).isEmpty { return false }
        return unmetDiets(preferences.diets, recipe).isEmpty
    }

    /// Whether any ingredient line says what it is (not empty, not the "See recipe" placeholder).
    static func hasKnownIngredients(_ recipe: RecipeModel) -> Bool {
        recipe.ingredients.contains { DietaryInference.words(in: $0.name) != ["see", "recipe"] }
    }

    /// The allergens the title or any ingredient line may contain, in the FSA's order.
    static func allergens(in recipe: RecipeModel) -> [Allergen] {
        var found = Set<Allergen>()
        for text in recipe.ingredients.map(\.name) + [recipe.name] {
            found.formUnion(allergens(in: text))
        }
        return Allergen.allCases.filter(found.contains)
    }

    /// The allergens the cook leaves out (chosen, or implied by gluten-free / dairy-free) that `recipe` may contain.
    static func avoidedAllergens(in recipe: RecipeModel, _ preferences: FoodPreferences) -> [Allergen] {
        let excluded = preferences.excludedAllergens
        guard !excluded.isEmpty else { return [] }
        return allergens(in: recipe).filter(excluded.contains)
    }

    /// The cook's dislikes the title or an ingredient line names, as typed.
    static func dislikes(in recipe: RecipeModel, _ preferences: FoodPreferences) -> [String] {
        let dislikes = preferences.cleanDislikes
        guard !dislikes.isEmpty else { return [] }
        let lines = (recipe.ingredients.map(\.name) + [recipe.name]).map(CommonDislike.Line.init)
        return dislikes.filter { dislike in
            let rule = CommonDislike.Rule(dislike)
            return lines.contains { rule.matches($0) }
        }
    }

    /// The feed's input: recipes that fit, in their order.
    static func suggestions(from recipes: [RecipeModel], for preferences: FoodPreferences) -> [RecipeModel] {
        guard preferences.narrowsSuggestions else { return recipes }
        return recipes.filter { fits($0, preferences) }
    }

    /// The chosen diets `recipe` doesn't keep to (gluten-free and dairy-free are checked as allergens instead).
    static func unmetDiets(_ diets: Set<FoodPreferences.Diet>, _ recipe: RecipeModel) -> Set<FoodPreferences.Diet> {
        let needsInference = diets.contains(.vegetarian) || diets.contains(.vegan)
        let inferred = needsInference ? inferredDiet(recipe) : DietaryInfo()
        var unmet = Set<FoodPreferences.Diet>()
        if diets.contains(.vegetarian), !inferred.isVegetarian { unmet.insert(.vegetarian) }
        if diets.contains(.vegan), !inferred.isVegan { unmet.insert(.vegan) }
        // Vegetarian (or vegan) already rules out meat, so pescatarian needs its own check only without them.
        if diets.contains(.pescatarian), !needsInference, !isPescatarian(recipe) { unmet.insert(.pescatarian) }
        return unmet
    }

    /// `DietaryInference.infer`, memoized by the title and ingredient names it reads.
    private static func inferredDiet(_ recipe: RecipeModel) -> DietaryInfo {
        let key = ([recipe.name] + recipe.ingredients.map(\.name)).joined(separator: "\u{1}")
        return dietCache.value(for: key) { _ in DietaryInference.infer(recipe) }
    }

    /// Vegetarian, or meat-free once fish and seafood are set aside (a fish stock counts as fish, not meat).
    private static func isPescatarian(_ recipe: RecipeModel) -> Bool {
        (recipe.ingredients.map(\.name) + [recipe.name]).allSatisfy { line in
            pescatarianLineCache.value(for: line, compute: isPescatarianLine)
        }
    }

    private static func isPescatarianLine(_ text: String) -> Bool {
        let words = DietaryInference.words(in: DietaryInference.withoutAnimalsNamingProducts(text))
        guard DietaryInference.containsMeat(words) else { return true }
        let withoutSeafood = words.filter { !FoodAllergenWords.isSeafood($0) }
        guard withoutSeafood.count < words.count else { return false }
        return !DietaryInference.containsMeat(withoutSeafood.filter { !DietaryInference.stockWords.contains($0) })
    }
}

/// The words that may mean each of the FSA's 14 allergens, and the neighbours that make a word something else
/// ("coconut milk", "butter beans", "oyster mushrooms"). One home for these lists.
enum FoodAllergenWords {

    typealias Allergen = FoodPreferences.Allergen

    /// How one allergen is spotted in a line's words.
    struct Rule: Sendable {
        /// Words or runs of words that count (singular or plural), each with the words right before it that make it
        /// something else ("coconut" milk, "rice" noodles; "almond" croissant still has butter, so it has none).
        /// Keyed by first word, so a line is checked word by word, not term by term.
        let termsByFirstWord: [String: [Term]]
        /// Runs of words that never count, though they hold a term ("cream of tartar", "butter beans").
        let exempt: [[String]]
        /// A claim in the clause that rules the allergen out ("gluten free", "dairy free").
        let freeClaim: [String]?

        struct Term: Sendable {
            let words: [String]
            let notAfter: Set<String>
        }

        init(
            _ terms: [String],
            notAfter qualifiers: [String: Set<String>] = [:],
            exempt: [String] = [],
            freeClaim: String? = nil
        ) {
            let built = terms.map { Term(words: Self.singularWords($0), notAfter: qualifiers[$0] ?? []) }
            self.termsByFirstWord = Dictionary(grouping: built.filter { !$0.words.isEmpty }, by: { $0.words[0] })
            self.exempt = exempt.map(Self.singularWords)
            self.freeClaim = freeClaim.map { $0.split(separator: " ").map(String.init) }
        }

        /// `words` as written (lowercased), `singulars` the same words folded by `EnglishPlural`.
        func matches(words rawWords: [String], singulars words: [String]) -> Bool {
            if let freeClaim, Self.occurs(freeClaim, in: rawWords) != nil { return false }
            var blocked = Set<Int>()
            for phrase in exempt {
                var from = 0
                while let start = Self.occurs(phrase, in: words, from: from) {
                    blocked.formUnion(start..<(start + phrase.count))
                    from = start + 1
                }
            }
            for (start, word) in words.enumerated() {
                for term in termsByFirstWord[word] ?? [] where Self.has(term.words, in: words, at: start) {
                    if !blocked.isDisjoint(with: start..<(start + term.words.count)) { continue }
                    if start > 0, term.notAfter.contains(words[start - 1]) { continue }
                    return true
                }
            }
            return false
        }

        private static func has(_ phrase: [String], in words: [String], at start: Int) -> Bool {
            start + phrase.count <= words.count && phrase.indices.allSatisfy { words[start + $0] == phrase[$0] }
        }

        private static func occurs(_ phrase: [String], in words: [String], from: Int = 0) -> Int? {
            guard !phrase.isEmpty, from < words.count else { return nil }
            return (from..<words.count).first { has(phrase, in: words, at: $0) }
        }

        private static func singularWords(_ text: String) -> [String] {
            text.split(separator: " ").map { EnglishPlural.singular(String($0)) }
        }
    }

    static func rule(for allergen: Allergen) -> Rule {
        rules[allergen] ?? Rule([])
    }

    /// Fish, crustaceans and molluscs — what a pescatarian eats.
    static func isSeafood(_ word: String) -> Bool {
        seafoodSingulars.contains(EnglishPlural.singular(word))
    }

    /// Words before milk, butter, cream, cheese… that make them plant-based. Starts from `DietaryInference`'s list.
    private static let plantQualifiers = DietaryInference.plantQualifiers.union([
        "rice", "hemp", "pea", "hazelnut", "macadamia", "flax", "pistachio", "walnut", "quinoa", "shea", "tofu"
    ])

    /// Every listed term gets the same qualifiers.
    private static func each(_ terms: [String], _ qualifiers: Set<String>) -> [String: Set<String>] {
        Dictionary(uniqueKeysWithValues: terms.map { ($0, qualifiers) })
    }

    private static let fishWords = [
        "fish", "anchovy", "anchovies", "basa", "bass", "bonito", "bottarga", "bream", "carp", "catfish", "caviar",
        "cod", "coley", "dashi", "eel", "fishcake", "gravadlax", "haddock", "hake", "halibut", "herring", "katsuobushi",
        "kimchi", "kipper", "laksa", "lox", "mackerel", "monkfish", "mullet", "nuoc", "pilchard", "plaice", "pollock",
        "pollack", "roe", "salmon", "sardine", "seafood", "snapper", "sole", "sprat", "surimi", "swordfish", "tilapia",
        "trout", "tuna", "turbot", "whitebait", "whiting", "worcestershire", "caesar", "nam pla", "furikake",
        "tom yum"
    ]
    private static let crustaceanWords = [
        "crab", "crabmeat", "prawn", "shrimp", "lobster", "langoustine", "crayfish", "crawfish", "scampi", "krill",
        "belacan", "shellfish", "seafood", "kimchi", "curry paste", "laksa", "tom yum"
    ]
    private static let molluscWords = [
        "mussel", "clam", "oyster", "scallop", "squid", "calamari", "octopus", "cuttlefish", "snail", "escargot",
        "whelk", "cockle", "winkle", "abalone", "conch", "vongole", "shellfish", "seafood"
    ]

    private static let seafoodSingulars = Set(
        // Single words only ("curry paste" isn't a word to drop); a Caesar dressing isn't seafood to eat.
        (fishWords + crustaceanWords + molluscWords)
            .filter { !$0.contains(" ") && $0 != "caesar" }
            .map(EnglishPlural.singular)
    )

    private static let rules: [Allergen: Rule] = [
        .celery: Rule(["celery", "celeriac", "stock", "bouillon", "broth", "gravy", "mirepoix", "soffritto"]),

        .cerealsWithGluten: Rule(
            [
                "wheat", "flour", "gluten", "bread", "breadcrumb", "breaded", "battered", "batter", "panko", "pasta",
                "spaghetti", "macaroni", "penne", "fusilli", "rigatoni", "linguine", "tagliatelle", "fettuccine",
                "pappardelle", "lasagne", "lasagna", "ravioli", "tortellini", "orzo", "gnocchi", "noodle", "vermicelli",
                "udon", "ramen", "soba", "couscous", "bulgur", "bulghur", "semolina", "barley", "rye", "spelt", "farro",
                "freekeh", "seitan", "oat", "oatmeal", "porridge", "malt", "malted", "beer", "ale", "lager", "stout",
                "pastry", "filo", "phyllo", "crust", "pie", "crumble", "cracker", "biscuit", "cookie", "cake",
                "cheesecake", "pancake", "waffle", "crepe", "crêpe", "tortilla", "pitta", "pita", "naan", "roti",
                "chapati", "paratha", "bagel", "brioche", "croissant", "crouton", "baguette", "ciabatta", "focaccia",
                "sourdough", "flatbread", "cornbread", "shortbread", "gingerbread", "breadstick", "bun", "crumpet",
                "muffin", "scone", "wafer", "digestive", "graham", "matzo", "matzah", "bran", "durum", "kamut",
                "einkorn", "triticale", "roux", "dumpling", "wonton", "gyoza", "pizza", "pretzel", "dough", "stuffing",
                "yorkshire", "bechamel", "béchamel", "soy sauce", "soya sauce", "shoyu", "teriyaki", "hoisin",
                "worcestershire", "gochujang", "cous cous", "doughnut", "donut", "wholewheat", "wholemeal",
                "wheatgerm", "tart", "brownie", "sponge", "wrap", "granola", "muesli", "flapjack", "samosa", "sausage",
                "suet", "rusk", "sausagemeat", "chipolata"
            ],
            notAfter: [
                "flour": [
                    "rice", "almond", "coconut", "chickpea", "gram", "corn", "maize", "potato", "tapioca", "cassava",
                    "buckwheat", "quinoa", "sorghum", "millet", "teff", "arrowroot", "banana", "lupin", "soy", "soya",
                    "chestnut", "hemp", "flax", "pea", "lentil"
                ],
                "pasta": ["rice", "lentil", "chickpea", "corn", "quinoa", "konjac", "bean", "pea"],
                "noodle": ["rice", "glass", "cellophane", "kelp", "konjac", "shirataki", "mung", "thread", "potato"],
                "vermicelli": ["rice"],
                "cracker": ["rice"],
                "cake": ["rice"],
                "tortilla": ["corn", "maize"]
            ],
            exempt: ["ginger ale", "spaghetti squash", "pasta sauce", "pizza sauce"],
            freeClaim: "gluten free"
        ),

        .crustaceans: Rule(crustaceanWords, exempt: ["crab apple"]),

        .eggs: Rule(
            [
                "egg", "yolk", "albumen", "mayonnaise", "mayo", "aioli", "hollandaise", "bearnaise", "béarnaise",
                "meringue", "custard", "omelette", "omelet", "frittata", "quiche", "pavlova", "brioche", "eggnog",
                "carbonara", "ladyfinger", "savoiardi", "challah", "pancake", "waffle", "crepe", "crêpe", "yorkshire",
                "lemon curd", "lime curd", "orange curd", "cake", "cheesecake", "sponge", "brownie", "mousse",
                "souffle", "soufflé", "macaron", "tiramisu", "choux", "eclair", "éclair", "profiterole", "fresh pasta"
            ],
            notAfter: each(
                ["egg", "mayo", "mayonnaise", "aioli", "custard", "meringue"],
                ["vegan", "plant", "based", "flax", "chia", "aquafaba"]
            ).merging(["cake": ["rice"]]) { first, _ in first },
            exempt: ["egg replacer", "egg substitute"]
        ),

        .fish: Rule(fishWords),

        .lupin: Rule(["lupin", "lupini", "lupine"]),

        .milk: Rule(
            [
                "milk", "butter", "buttermilk", "buttercream", "cream", "cheese", "cheesecake", "cheddar", "mozzarella",
                "parmesan", "parmigiano", "pecorino", "grana", "feta", "halloumi", "brie", "camembert", "gouda",
                "gruyere", "gruyère", "emmental", "edam", "stilton", "ricotta", "mascarpone", "paneer", "labneh",
                "quark", "burrata", "manchego", "provolone", "roquefort", "gorgonzola", "taleggio", "fontina",
                "yoghurt", "yogurt", "kefir", "ghee", "whey", "casein", "lactose", "curd", "custard", "creme", "crème",
                "fraiche", "fraîche", "ganache", "frosting", "nutella", "raita", "tzatziki", "bechamel", "béchamel",
                "alfredo", "gelato", "chocolate", "dairy", "lassi", "kulfi", "malai", "khoya", "brioche", "croissant",
                "pesto", "margarine", "pancake", "waffle", "crepe", "crêpe", "yorkshire", "carbonara"
            ],
            notAfter: each(
                // Not chocolate, custard or cheesecake: "hazelnut chocolate" and "coconut custard" usually hold milk.
                ["milk", "butter", "cream", "cheese", "yoghurt", "yogurt", "curd", "kefir"],
                plantQualifiers
            ),
            exempt: ["cream of tartar", "butter bean", "butter lettuce", "dairy free"],
            freeClaim: "dairy free"
        ),

        .molluscs: Rule(molluscWords, exempt: ["oyster mushroom"]),

        .mustard: Rule([
            "mustard", "dijon", "piccalilli", "mayonnaise", "mayo", "vinaigrette", "dressing", "remoulade", "panch"
        ]),

        .treeNuts: Rule([
            "almond", "hazelnut", "walnut", "cashew", "pecan", "brazil", "pistachio", "macadamia", "nut", "praline",
            "marzipan", "frangipane", "amaretti", "amaretto", "gianduja", "nutella", "pesto", "baklava", "nougat",
            "dukkah", "duqqa", "romesco"
        ]),

        .peanuts: Rule(["peanut", "groundnut", "satay", "arachis", "nut"]),

        .sesame: Rule([
            "sesame", "tahini", "tahina", "hummus", "houmous", "hummous", "halva", "halvah", "gomasio", "gomashio",
            "furikake", "za atar", "zaatar", "zatar", "dukkah", "duqqa", "benne"
        ]),

        .soya: Rule([
            "soy", "soya", "soybean", "tofu", "tempeh", "edamame", "miso", "tamari", "shoyu", "natto", "tvp",
            "textured vegetable protein", "teriyaki", "hoisin", "ponzu", "yuba", "bean curd", "kecap", "kicap",
            "doenjang", "gochujang", "lecithin"
        ]),

        .sulphites: Rule([
            "wine", "sherry", "vermouth", "cider", "prosecco", "champagne", "cava", "marsala", "madeira", "vinegar",
            "balsamic", "raisin", "sultana", "currant", "dried fruit", "dried apricot", "mixed peel", "glace cherry",
            "glacé cherry", "sulphite", "sulfite", "sulphur dioxide", "beer", "ale", "lager", "pickle", "gherkin",
            "cornichon", "caper", "pickled", "prune", "dried fig", "dried mango", "dried cranberry", "dried cherry",
            "dried apple", "dried pear", "dried peach", "dried pineapple", "dried banana", "dried blueberry",
            "dried mixed fruit",
            // FSA: "meat products such as sausages" are often preserved with sulphites.
            "sausage", "sausagemeat", "chipolata"
        ])
    ]
}
