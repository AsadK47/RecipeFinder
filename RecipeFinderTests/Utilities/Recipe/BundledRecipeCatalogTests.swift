import Testing
import Foundation
import CryptoKit
@testable import RecipeFinder

/// Build-time generator + drift gate for the bundled recipe collection. The raw pasted corpus
/// (`RecipeSeed/recipes_source.json`, test-only) is parsed here, off-device, into structured
/// `RecipeSeed/recipes_seed.json`, which the app only decodes on first launch (`BundledRecipeCatalog`).
/// If the committed output is stale (source or parser changed), the drift test rewrites it and fails —
/// review the diff, rebuild, re-run.
@Suite("BundledRecipeCatalog")
struct BundledRecipeCatalogTests {

    struct SourceEntry: Decodable {
        let name: String
        let rawText: String
    }

    // MARK: - Generator

    /// Parses raw entries into sample recipes with name-derived stable ids. Drops unparseable entries and
    /// duplicate names (the corpus has a few, and some overlap the hard-coded starters). Bundled recipes carry no
    /// photo: hotlinking source-site images leaked the user's IP and showed others' copyrighted photos.
    static func generate(from entries: [SourceEntry], curated: [String: CuratedEntry] = [:]) -> [RecipeModel] {
        var seen = Set(SeedRecipeProvider.recipes.map { normalised($0.name) })
        var recipes: [RecipeModel] = []
        for entry in entries {
            guard let prefill = TextRecipeParser.parse(entry.rawText) else { continue }
            var model = makeModel(from: prefill, entry: entry)
            // A human-reviewed version (recipes_curated.json, keyed by the stable id) replaces the raw parse.
            if let review = curated[model.id.uuidString] {
                guard review.action != "drop" else { continue }
                if let fixed = review.recipe { model = apply(fixed, to: model, sourceURL: sourceURL(in: entry.rawText)) }
            }
            guard seen.insert(normalised(model.name)).inserted else { continue }
            // So the Vegetarian / Vegan filters find bundled recipes (other flags are never guessed).
            model.dietaryInfo = DietaryInference.infer(model)
            recipes.append(model)
        }
        return recipes
    }

    // MARK: - Curated reviews

    /// One reviewed recipe from `recipes_curated.json` (see tools/recipe-review/BRIEF.md for how they're produced).
    struct CuratedEntry: Decodable {
        let action: String          // keep | fix | drop
        let recipe: CuratedRecipe?
        /// The method (pre-prep, steps, notes) is written in our own words, not the source's (BACKLOG
        /// "Recipes in our own words"); `ownWordsMethodsCopyNoSourceRun` holds it to that.
        var ownWords: Bool? = nil
    }

    struct CuratedRecipe: Decodable {
        struct Item: Decodable { let quantity: Double; let unit: String; let name: String }
        let name: String
        let category: String
        let difficulty: String
        let prepMinutes: Int
        let cookMinutes: Int
        let servings: Int
        let ingredients: [Item]
        let prePrep: [String]
        let steps: [String]
        let notes: String
    }

    /// Builds the shipped recipe from its curated version, keeping the parsed model's stable id, photo and source link.
    static func apply(_ curated: CuratedRecipe, to parsed: RecipeModel, sourceURL: String?) -> RecipeModel {
        let idKey = parsed.id.uuidString
        return RecipeModel(
            id: parsed.id,
            name: curated.name,
            category: curated.category,
            difficulty: curated.difficulty,
            prepTime: "\(curated.prepMinutes) minutes",
            cookingTime: "\(curated.cookMinutes) minutes",
            baseServings: max(1, curated.servings),
            ingredients: curated.ingredients.enumerated().map { index, item in
                Ingredient(id: stableUUID("\(idKey)#curated#\(index)"), baseQuantity: item.quantity, unit: item.unit, name: item.name)
            },
            prePrepInstructions: curated.prePrep,
            instructions: curated.steps,
            notes: notes(curated.notes, sourceURL: sourceURL),
            imageName: parsed.imageName,
            isSampleRecipe: true
        )
    }

    /// Sorted, pretty output so regenerations are deterministic and the committed diff is reviewable.
    static func encode(_ recipes: [RecipeModel]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(recipes)
    }

    private static func makeModel(from prefill: RecipeWizardView.PrefilledRecipeData, entry: SourceEntry) -> RecipeModel {
        let rawName = prefill.name
            .flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
            ?? entry.name
        let name = cleanTitle(rawName)
        let key = normalised(name)
        let source = sourceURL(in: entry.rawText)

        let ingredients = cleanIngredientLines(prefill.ingredients ?? [])
            .enumerated()
            .map { index, line -> Ingredient in
                let parsed = IngredientLineParser.parse(line)
                return Ingredient(id: stableUUID("\(key)#\(index)"), baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)
            }

        return RecipeModel(
            id: stableUUID(key),
            name: name,
            category: prefill.category ?? "Main",
            difficulty: RecipeWizardBuilder.normalizeDifficulty(prefill.difficulty ?? ""),
            prepTime: prefill.prepTime.map { "\($0) minutes" } ?? "10 minutes",
            cookingTime: prefill.cookTime.map { "\($0) minutes" } ?? "30 minutes",
            baseServings: prefill.servings ?? 4,
            ingredients: ingredients.isEmpty
                ? [Ingredient(id: stableUUID("\(key)#0"), baseQuantity: 1, unit: "", name: "See recipe")]
                : ingredients,
            prePrepInstructions: prefill.prePrepInstructions ?? [],
            instructions: cleanSteps(prefill.instructions ?? []),
            notes: notes(prefill.notes ?? "", sourceURL: source),
            imageName: nil,
            isSampleRecipe: true,
            cuisine: prefill.cuisine
        )
    }

    /// Strips paste junk from titles: URLs/domains, recipe-card labels ("PREP TIME"), serving numbers, a trailing
    /// "Video", and a description glued onto the name. A title that was only a URL becomes its slug.
    static func cleanTitle(_ raw: String) -> String {
        var title = raw
        let slug = sourceURL(in: raw).flatMap { URL(string: $0)?.pathComponents.last(where: { $0 != "/" }) }
        let patterns = [
            #"https?://\S+"#,                                        // full URLs
            #"\S+\.(com|co\.uk|net|org)\S*"#,                       // bare domains
            #"\b(PREP|COOK|ADDITIONAL|TOTAL) TIME\b"#,               // recipe-card labels
            #"\s+Serves\s+[\d.\s]+$"#,                              // "Serves 2.0 0.71…"
            #"\s+[\d.]+\s+bites?\s+serving$"#,                      // "18.0 bites serving"
            #"\s+Video$"#,
            #"[\u0E00-\u0E7F]+"#,                                    // garbled Thai combining glyphs from the paste
        ]
        for pattern in patterns {
            title = title.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        // A description glued on ("Apam Balik A delicious Malaysian…"): cut at the sentence start.
        if title.count > 60, let cut = title.range(of: #"\s(A|An|This)\s[a-z]"#, options: .regularExpression),
           title.distance(from: title.startIndex, to: cut.lowerBound) >= 10 {
            title = String(title[..<cut.lowerBound])
        }
        title = title.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–|")))
        if title.isEmpty, let slug {
            title = slug.replacingOccurrences(of: "-", with: " ").capitalized
        }
        return title.isEmpty ? raw : title
    }

    /// Drops pasted section headers ("Optional:", "For Serving:") and the equipment/notes list that some recipe cards
    /// append after the ingredients — they showed up as tickable, add-to-cart ingredients.
    static func cleanIngredientLines(_ lines: [String]) -> [String] {
        var kept: [String] = []
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if line.range(of: #"^(equipment|notes?)\b"#, options: [.regularExpression, .caseInsensitive]) != nil { break }
            if line.hasSuffix(":") { continue }
            kept.append(line)
        }
        return kept
    }

    /// Cuts the recipe card's trailing Notes / Video / Nutrition blocks, which the paste turned into cooking steps.
    static func cleanSteps(_ steps: [String]) -> [String] {
        let tail = #"^(notes?|video|nutrition|calories)\b"#
        guard let cut = steps.firstIndex(where: {
            $0.trimmingCharacters(in: .whitespaces).range(of: tail, options: [.regularExpression, .caseInsensitive]) != nil
        }) else { return steps }
        // Keep at least one step — a recipe whose first "step" is a note still needs something to cook from.
        return cut == 0 ? steps : Array(steps[..<cut])
    }

    /// Moves the source URL to the last notes line so `RecipeModel.importedFromURL` picks it up (credit + photo).
    static func notes(_ notes: String, sourceURL: String?) -> String {
        guard let sourceURL else { return notes }
        let body = notes.components(separatedBy: "\n")
            .filter { !$0.contains(sourceURL) }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return body.isEmpty ? sourceURL : body + "\n\n" + sourceURL
    }

    static func sourceURL(in rawText: String) -> String? {
        guard let range = rawText.range(of: #"https?://[^\s]+"#, options: .regularExpression) else { return nil }
        return String(rawText[range])
    }

    /// Deterministic UUID (SHA-256 of the key, RFC 4122 v5-style bits) so re-seeding and regeneration are idempotent.
    static func stableUUID(_ key: String) -> UUID {
        var bytes = Array(SHA256.hash(data: Data("bundled-recipe:\(key)".utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    private static func normalised(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Resolve the seed directory from the source tree (walk up from this file).
    private static func seedDirectory() -> URL? {
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for _ in 0..<8 {
            let candidate = dir.appendingPathComponent("RecipeFinder/RecipeSeed")
            if FileManager.default.fileExists(atPath: candidate.appendingPathComponent("recipes_source.json").path) {
                return candidate
            }
            dir = dir.deletingLastPathComponent()
        }
        return nil
    }

    private static func loadSource() throws -> [SourceEntry] {
        let dir = try #require(seedDirectory(), "RecipeSeed/recipes_source.json not found from \(#filePath)")
        return try JSONDecoder().decode([SourceEntry].self, from: Data(contentsOf: dir.appendingPathComponent("recipes_source.json")))
    }

    /// Optional: a missing map just means no photos.
    private static func loadCurated() throws -> [String: CuratedEntry] {
        let dir = try #require(seedDirectory())
        let data = try Data(contentsOf: dir.appendingPathComponent("recipes_curated.json"))
        return try JSONDecoder().decode([String: CuratedEntry].self, from: data)
    }

    // MARK: - Drift gate

    @Test("committed recipes_seed.json matches the generator (rewrites it when stale)")
    func committedCatalogMatchesGenerator() throws {
        let dir = try #require(Self.seedDirectory())
        let fresh = try Self.encode(Self.generate(from: Self.loadSource(), curated: Self.loadCurated()))
        let outputURL = dir.appendingPathComponent("recipes_seed.json")
        guard (try? Data(contentsOf: outputURL)) != fresh else { return }
        try fresh.write(to: outputURL)
        Issue.record("recipes_seed.json was stale and has been regenerated — review the diff, rebuild, and re-run.")
    }

    @Test("generation is deterministic")
    func generationIsDeterministic() throws {
        let source = try Self.loadSource()
        let curated = try Self.loadCurated()
        #expect(try Self.encode(Self.generate(from: source, curated: curated))
                == Self.encode(Self.generate(from: source, curated: curated)))
    }

    @Test("every bundled recipe has a human review — new source recipes can't ship unreviewed")
    func everyRecipeIsCurated() throws {
        let curated = try Self.loadCurated()
        let unreviewed = Self.generate(from: try Self.loadSource())
            .filter { curated[$0.id.uuidString] == nil }
            .map(\.name)
        #expect(unreviewed.isEmpty, "Review these (tools/recipe-review/BRIEF.md) and add them to recipes_curated.json: \(unreviewed)")
    }

    // MARK: - Own words

    /// Lower-cased runs of `length` consecutive words, URLs ignored (the source link is credit, not method text).
    /// Seven words is a copied clause; at six the hits are stock kitchen phrases and ingredient lists ("oven to
    /// 180C 160C fan gas"), facts nobody owns. A pass is a floor, not proof: a reviewer still reads each batch.
    static func wordRuns(_ text: String, length: Int = 7) -> Set<String> {
        let words = text.replacingOccurrences(of: #"https?://\S+"#, with: " ", options: .regularExpression)
            .lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        guard words.count >= length else { return [] }
        return Set((0...(words.count - length)).map { words[$0..<($0 + length)].joined(separator: " ") })
    }

    @Test("a 7-word run matches across case and punctuation; a reworded sentence shares none")
    func wordRunsFindCopiedClauses() {
        let source = Self.wordRuns("Heat the oil in a large pan over a medium heat. https://example.com/a/b/c/d/e/f")
        #expect(!Self.wordRuns("HEAT the oil, in a large pan;").isDisjoint(with: source))
        #expect(Self.wordRuns("Warm the oil in a big pan on a medium heat.").isDisjoint(with: source))
        #expect(Self.wordRuns("example com a b c d e").isDisjoint(with: source))
        #expect(Self.wordRuns("Too short to count.").isEmpty)
    }

    @Test("a method rewritten in our own words shares no 7-word run with any of its source texts")
    func ownWordsMethodsCopyNoSourceRun() throws {
        let curated = try Self.loadCurated()
        // A duplicated name has several source texts (often different sites); the method must copy none of them.
        var sourceRuns: [String: Set<String>] = [:]
        for entry in try Self.loadSource() {
            guard let prefill = TextRecipeParser.parse(entry.rawText) else { continue }
            let id = Self.makeModel(from: prefill, entry: entry).id.uuidString
            guard curated[id]?.ownWords == true else { continue }
            sourceRuns[id, default: []].formUnion(Self.wordRuns(entry.rawText))
        }
        for (id, source) in sourceRuns {
            let recipe = try #require(curated[id]?.recipe)
            let copied = (recipe.prePrep + recipe.steps + [recipe.notes])
                .flatMap { Self.wordRuns($0).intersection(source) }
            #expect(copied.isEmpty, "\(recipe.name) still repeats its source: \(copied.sorted().prefix(3))")
        }
        // Batches 1–14 + the two renamed in 513679a + 20 breakfasts (owner #43): every curated recipe, so a lost
        // flag or source link fails here.
        #expect(sourceRuns.count >= 352, "only \(sourceRuns.count) recipes are marked ownWords")
    }

    /// Owner #43: Shuffle cycled 7 breakfasts (5 pancakes); these 20 were written for RecipeFinder.
    static let addedBreakfasts = [
        "Creamy Porridge with Berries", "Overnight Oats", "Apple Bircher Muesli", "Crunchy Honey Granola",
        "Berry Yoghurt Pots", "Banana Oat Smoothie", "Green Breakfast Smoothie", "Soft Scrambled Eggs on Toast",
        "Masala Omelette", "Egg Bhurji", "Shakshuka", "Turkish Eggs", "Huevos Rancheros", "Breakfast Burritos",
        "Baked Egg Muffins", "Cinnamon French Toast", "Garlic Mushrooms on Toast", "Kanda Poha", "Smoked Salmon Bagels",
        "Fruit Salad with Lime and Mint"
    ]

    @Test("the bundle ships the 20 added breakfasts, each a timed Breakfast with a method (owner #43)")
    func addedBreakfastsShip() {
        let bundled = Dictionary(BundledRecipeCatalog.load().map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        for name in Self.addedBreakfasts {
            guard let recipe = bundled[name] else {
                Issue.record("\(name) is missing from recipes_seed.json")
                continue
            }
            #expect(recipe.category == "Breakfast", "\(name)")
            #expect(recipe.isSampleRecipe, "\(name)")
            #expect(recipe.prepTime != "0 minutes", "\(name) needs a prep time")
            #expect(recipe.instructions.count >= 3, "\(name)")
        }
        #expect(bundled.values.filter { $0.category == "Breakfast" }.count >= 27)
    }

    @Test("every bundled recipe's method is written in our own words")
    func everyCuratedRecipeIsOwnWords() throws {
        let unflagged = try Self.loadCurated().values.filter { $0.recipe != nil && $0.ownWords != true }
        #expect(unflagged.isEmpty, "not yet in our own words: \(unflagged.compactMap { $0.recipe?.name }.sorted())")
    }

    // MARK: - Generator behaviour

    @Test("source URL becomes the importedFromURL line and is hidden from displayed notes")
    func sourceURLMovesToLastNotesLine() {
        let notes = Self.notes("Lovely curry.\nhttps://example.com/curry", sourceURL: "https://example.com/curry")
        let recipe = RecipeModel(name: "Curry", category: "Main", difficulty: "Easy", prepTime: "5 minutes",
                                 cookingTime: "10 minutes", baseServings: 2, ingredients: [],
                                 prePrepInstructions: [], instructions: [], notes: notes)
        #expect(recipe.importedFromURL?.absoluteString == "https://example.com/curry")
        #expect(Self.sourceURL(in: "Curry\nhttps://example.com/curry\nIngredients") == "https://example.com/curry")
        #expect(Self.notes("", sourceURL: nil).isEmpty)
    }

    @Test("duplicate names and starter names are dropped")
    func duplicatesAreDropped() {
        let raw = "Ingredients\n200g rice\n1 onion\nMethod\nCook the rice."
        let entries = [
            SourceEntry(name: "Rice", rawText: "Rice\n" + raw),
            SourceEntry(name: "rice", rawText: "rice\n" + raw),
            SourceEntry(name: "Greek Salad", rawText: "Greek Salad\n" + raw),
        ]
        let names = Self.generate(from: entries).map { $0.name.lowercased() }
        #expect(names.filter { $0 == "rice" }.count <= 1)
        #expect(!names.contains("greek salad"))
    }

    @Test("generated recipes never carry a photo, even when the source page had one")
    func generatedRecipesHaveNoImage() {
        let raw = "Ingredients\n200g rice\n1 onion\nMethod\nCook the rice."
        let recipes = Self.generate(from: [SourceEntry(name: "Rice", rawText: "Rice\nhttps://example.com/rice\n" + raw)])
        #expect(recipes.first?.imageName == nil)
        #expect(recipes.first?.importedFromURL?.absoluteString == "https://example.com/rice")
    }

    @Test("generated recipes are tagged vegetarian / vegan from their ingredients")
    func generatedRecipesAreDietTagged() {
        let veg = Self.generate(from: [SourceEntry(name: "Dal", rawText: "Dal\nIngredients\n200g lentils\n1 onion\nMethod\nCook.")])
        let meat = Self.generate(from: [SourceEntry(name: "Stew", rawText: "Stew\nIngredients\n500g beef\n1 onion\nMethod\nCook.")])
        #expect(veg.first?.dietaryInfo.isVegan == true)
        #expect(meat.first?.dietaryInfo.isVegetarian == false)
    }

    @Test("the shipped collection answers the Vegetarian and Vegan filters; no meat or fish dish is vegetarian")
    func shippedCollectionIsDietTagged() {
        let recipes = BundledRecipeCatalog.load()
        #expect(recipes.contains { $0.dietaryInfo.isVegetarian })
        #expect(recipes.contains { $0.dietaryInfo.isVegan })
        for meat in ["chicken", "beef", "pork", "lamb", "fish", "prawn", "shrimp", "anchovy", "gelatin"] {
            #expect(!recipes.contains { $0.dietaryInfo.isVegetarian && $0.ingredients.contains { $0.name.localizedCaseInsensitiveContains(meat) } }, "\(meat)")
        }
        // Whole words, written out here rather than read from DietaryInference, so a word dropped from its lists
        // can't pass ("grana" sits inside "pomegranate", "liver" inside "slivered").
        let meatWords = ["lardons", "guanciale", "speck", "nduja", "liver", "livers", "trout", "monkfish", "clam", "clams",
                         "herring", "marshmallow", "marshmallows", "parmigiano", "grana"]
        let dairyWords = ["ricotta", "feta", "halloumi", "brie", "gruyère", "gruyere", "crème", "creme", "labneh", "kefir"]
        for recipe in recipes {
            let words = Set(recipe.ingredients.flatMap { DietaryInference.words(in: $0.name) })
            if recipe.dietaryInfo.isVegetarian {
                #expect(words.isDisjoint(with: meatWords), "\(recipe.name) is tagged Vegetarian")
            }
            if recipe.dietaryInfo.isVegan {
                #expect(words.isDisjoint(with: dairyWords), "\(recipe.name) is tagged Vegan")
            }
        }
        let untaggedVegan = recipes.filter { $0.name.localizedCaseInsensitiveContains("vegan") && !$0.dietaryInfo.isVegan }
        #expect(untaggedVegan.isEmpty, "Titled Vegan but not tagged: \(untaggedVegan.map(\.name))")
        #expect(!recipes.contains { $0.dietaryInfo.isGlutenFree || $0.dietaryInfo.isNutFree || $0.dietaryInfo.isDairyFree })
    }

    /// Owner #46: both jackfruit dishes list only plants (the bao's kimchi is a vegan one) but weren't tagged.
    @Test("the plant-only jackfruit dishes are tagged Vegan", arguments: [
        "FE860029-E310-5DE8-A92C-0A513B166441", "6E9CF688-1DA0-51C8-8677-E2E1E95267C3"
    ])
    func jackfruitDishesAreVegan(id: String) throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.id.uuidString == id })
        #expect(recipe.dietaryInfo.isVegan)
        #expect(recipe.dietaryInfo.isVegetarian)
    }

    @Test("no bundled title claims a diet its tags never carry (gluten-free, dairy-free, lactose-free, nut-free, keto, low-carb)")
    func titlesClaimNoUntaggedDiet() {
        // Bundled recipes are tagged Vegetarian / Vegan only, so a title promising any other diet is a claim the
        // recipe's own tags contradict — an allergen promise nobody checked.
        let claims = ["gluten-free", "gluten free", "dairy-free", "dairy free", "lactose-free", "lactose free", "nut-free", "nut free",
                      "keto", "low-carb", "low carb"]
        let claiming = BundledRecipeCatalog.load().filter { recipe in
            claims.contains { recipe.name.localizedCaseInsensitiveContains($0) }
        }
        #expect(claiming.isEmpty, "Titles claim an untagged diet: \(claiming.map(\.name))")
    }

    @Test("a note offering a vegan or vegetarian swap names every ingredient it has to swap",
          arguments: [("vegan", true), ("vegetarian", false)])
    func swapNotesNameEveryIngredientToSwap(diet: String, vegan: Bool) throws {
        // "Use vegetarian oyster sauce to make it vegan" on a recipe with egg noodles sends a vegan cook wrong
        // (reviewer 2026-11-25). Each line the diet rules out must be named by one of its words in the note.
        let offer = try Regex("(?i)\\b(make (it|this)( \\w+)? \(diet)|\(diet) version|keep it \(diet)|for a \(diet))")
        var swapWords = DietaryInference.meatWords.union(DietaryInference.stockWords)
        if vegan { swapWords.formUnion(DietaryInference.animalProductWords) }
        let unnamed = BundledRecipeCatalog.load().compactMap { recipe -> String? in
            // The source URL's slug ("…/vegetable-lo-mein") isn't advice the cook reads.
            let note = recipe.notes.components(separatedBy: "http").first ?? ""
            guard note.contains(offer) else { return nil }
            let noteWords = Set(DietaryInference.words(in: note))
            let missed = recipe.ingredients.map(\.name).filter { name in
                let words = DietaryInference.words(in: name)
                let ruledOut = DietaryInference.containsMeat(words)
                    || (vegan && DietaryInference.containsAnimalProduct(words))
                return ruledOut && !words.contains { swapWords.contains($0) && noteWords.contains($0) }
            }
            return missed.isEmpty ? nil : "\(recipe.name): \(missed)"
        }
        #expect(unnamed.isEmpty, "\(diet) swap notes miss ingredients: \(unnamed)")
    }

    @Test("no bundled step or note tells the cook to wash or rinse raw poultry or meat")
    func noStepWashesRawMeat() throws {
        // FSA: washing raw poultry or meat splashes germs round the kitchen — pat it dry instead. Herbal Chicken Soup rinses
        // the chicken after blanching it, so it's no longer raw.
        let washesRaw = try Regex(
            #"(?i)\b(wash|rins)\w*\b[^.!?]*\b(chicken|turkey|duck|poultry|wings?|drumsticks?|thighs?|legs?|lamb|mutton|beef|goat|pork|meat)\b"#
                + #"|(?i)\bgive the (chicken|turkey|duck|wings|drumsticks|thighs|legs|lamb|meat) a (wash|rinse)\b"#
                + #"|(?i)\bchicken with baking soda\b[^.!?]*\brins"#
        )
        let blanchedFirst: Set<String> = ["Chinese Herbal Chicken Soup"]
        let unsafe = BundledRecipeCatalog.load().flatMap { recipe in
            (recipe.prePrepInstructions + recipe.instructions + [recipe.notes])
                .filter { !blanchedFirst.contains(recipe.name) && $0.contains(washesRaw) }
                .map { "\(recipe.name): \($0)" }
        }
        #expect(unsafe.isEmpty, "Steps wash raw poultry or meat: \(unsafe)")
    }

    @Test("Tuna Pasta Bake boils its pasta, drains the carrots and cooks every vegetable it lists")
    func tunaPastaBakeMethodIsComplete() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Tuna Pasta Bake" })
        let steps = recipe.instructions
        let boilsPasta = try #require(steps.firstIndex { $0.localizedCaseInsensitiveContains("pasta") && $0.localizedCaseInsensitiveContains("boiling") })
        let bakes = try #require(steps.firstIndex { $0.localizedCaseInsensitiveContains("baking tray") })
        #expect(boilsPasta < bakes, "the pasta goes into the oven raw")
        #expect(steps.contains { $0.localizedCaseInsensitiveContains("carrots") && $0.localizedCaseInsensitiveContains("drain") })
        // Each row cooking mode should chip on some step, with the list's amount (tomato paste: all 2 tbsp).
        let used = steps.flatMap { StepIngredientMatcher.uses(in: $0, from: recipe.ingredients) }
        for name in ["leek", "mushrooms", "chillies, diced", "bell pepper", "carrots", "tomato paste", "parsley"] {
            let index = try #require(recipe.ingredients.firstIndex { $0.name.lowercased().hasPrefix(name) })
            #expect(used.contains { $0.index == index }, "no step uses the \(name)")
        }
        let paste = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "tomato paste" })
        #expect(!used.contains { $0.index == paste && $0.stepGivesAmount }, "a step uses only part of the tomato paste")
    }

    @Test("Yule Log whips its 150ml cream, fills and rolls the sponge and covers it with the ganache")
    func yuleLogIsAssembled() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Yule Log" })
        let steps = recipe.instructions
        let ganache = try #require(steps.firstIndex { $0.localizedCaseInsensitiveContains("make the ganache") })
        let whips = try #require(steps.firstIndex { $0.contains("150ml") && $0.localizedCaseInsensitiveContains("whip") })
        let fills = try #require(steps.firstIndex { $0.localizedCaseInsensitiveContains("whipped cream") && $0.localizedCaseInsensitiveContains("roll") })
        let covers = try #require(steps.lastIndex { $0.localizedCaseInsensitiveContains("ganache") && $0.localizedCaseInsensitiveContains("log") })
        #expect(ganache < covers && whips < fills && fills < covers)
        #expect(!recipe.notes.localizedCaseInsensitiveContains("doesn't explain"))
    }

    @Test("Seafood Paella cooks its listed parsley into the rice")
    func seafoodPaellaUsesItsParsley() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Seafood Paella" })
        let parsley = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "dried parsley" })
        let rice = try #require(recipe.instructions.firstIndex { $0.localizedCaseInsensitiveContains("arborio rice") })
        let used = StepIngredientMatcher.uses(in: recipe.instructions[rice], from: recipe.ingredients)
        #expect(used.contains { $0.index == parsley }, "no step uses the dried parsley")
    }

    @Test("Lemon Drizzle Cake's steps show the cake sugar and the drizzle sugar each on their own step")
    func lemonDrizzleSugarsSplit() throws {
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Lemon Drizzle Cake" })
        let cake = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "caster sugar, for the cake" })
        let drizzle = try #require(recipe.ingredients.firstIndex { $0.name.lowercased() == "caster sugar, for the drizzle" })
        let creams = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains("cake sugar") })
        let stirs = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains("drizzle sugar") })
        #expect(StepIngredientMatcher.uses(in: creams, from: recipe.ingredients).map(\.index).filter { [cake, drizzle].contains($0) } == [cake])
        #expect(StepIngredientMatcher.uses(in: stirs, from: recipe.ingredients).map(\.index).filter { [cake, drizzle].contains($0) } == [drizzle])
    }

    @Test("Mandarin Coconut Sponge Cake sweetens the cream with icing sugar and makes the cornstarch optional")
    func mandarinSpongeCornstarchIsOptional() throws {
        // The source's "1 tbsp cornstarch/ 3 tbsp icing sugar" reads as either-or; double cream holds firm peaks alone.
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == "Mandarin Coconut Sponge Cake" })
        let whip = try #require(recipe.instructions.first { $0.localizedCaseInsensitiveContains("double cream") && $0.localizedCaseInsensitiveContains("whisk") })
        #expect(whip.localizedCaseInsensitiveContains("icing sugar"))
        #expect(whip.localizedCaseInsensitiveContains("cornstarch") && whip.localizedCaseInsensitiveContains("if you like"),
                "the cornstarch reads as required: \(whip)")
    }

    @Test("no bundled title names a person or brand with a possessive (Mary Berry's, Pret's)")
    func titlesNameNoPersonOrBrand() throws {
        // A person's or shop's name in a title implies their endorsement (owner 2026-11-26). Family words are fine.
        let possessive = try Regex(#"\b([A-Z][a-z]+)['’]s\b"#)
        let allowed: Set<String> = ["Shepherd", "Mum", "Mom", "Grandma", "Nan", "Granny", "Nana"]
        let named = BundledRecipeCatalog.load().filter { recipe in
            recipe.name.matches(of: possessive).contains { match in
                !allowed.contains(String(recipe.name[match.range].dropLast(2)))
            }
        }
        #expect(named.isEmpty, "Titles name a person or brand: \(named.map(\.name))")
    }

    /// Brands (and a baker's channel) the bundled titles once named without a possessive (owner #42), plus the ones a new import is likeliest
    /// to bring. Generic appliance words (pressure cooker, air fryer, slow cooker) say the same thing without one.
    static let titleBrands = ["Instant Pot", "Ninja", "Foodi", "Ferrero", "Rocher", "Biscoff", "Nutella",
                              "Oreo", "Kit Kat", "KitKat", "Cadbury", "Thermomix", "Crock-Pot", "Crockpot",
                              "Kinder", "Reese", "Hershey", "Twix", "Snickers", "Maltesers", "Toblerone", "Cupcake Jemma"]

    @Test("no bundled title names a brand (owner #42)")
    func titlesNameNoBrand() {
        let named = BundledRecipeCatalog.load().filter { recipe in
            Self.titleBrands.contains { brand in
                recipe.name.range(of: "\\b\(NSRegularExpression.escapedPattern(for: brand))\\b", options: [.regularExpression, .caseInsensitive]) != nil
            }
        }
        #expect(named.isEmpty, "Titles name a brand: \(named.map(\.name))")
    }

    @Test("an untouched copy titled with a brand refreshes to today's generic title (owner #42)", arguments: [
        ("Instant Pot Butter Chicken", "Pressure Cooker Butter Chicken"),
        ("Ninja Foodi Congee", "Pressure Cooker Ginger Congee"),
        ("Ferrero Rocher Milkshake", "Hazelnut Chocolate Milkshake"),
        ("Lotus Biscoff Frappe", "Spiced Caramel Coffee Frappe"),
        ("Vanilla Cake (Cupcake Jemma)", "Vanilla Cake"),
        ("Instant Pot Idli Dosa Batter", "Multicooker Idli Dosa Batter"),
    ])
    func brandTitledCopyRefreshes(oldName: String, newName: String) throws {
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        // The newest copy installs hold: history is written oldest first.
        var old = try #require(history.last { $0.name == oldName }, "history should hold \(oldName)")
        old.isSampleRecipe = true
        let refreshed = try #require(BundledRecipeCatalog.staleSampleRefreshes(library: [old], current: current, history: history).first)
        #expect(refreshed.id == old.id)
        #expect(refreshed.name == newName)
    }

    @Test("Junk pasted into titles is cleaned", arguments: [
        ("Chapati PREP TIME COOK TIME ADDITIONAL TIME TOTAL TIME", "Chapati"),
        ("Seafood paella recipe Serves 2.0 0.7111111111 0.5555555556", "Seafood paella recipe"),
        ("Chocolate cornflake clusters 18.0 bites serving", "Chocolate cornflake clusters"),
        ("Red Velvet Cupcakes https://www.nigella.com/recipes/red-velvet-cupcakes", "Red Velvet Cupcakes"),
        ("https://www.japanesecooking101.com/matcha-pound-cake-recipe/", "Matcha Pound Cake Recipe"),
        ("Easy & Simple Apam Balik A delicious Malaysian street food pancake filled with sweet creamed corn", "Easy & Simple Apam Balik"),
        ("Tarka Dhal", "Tarka Dhal"),
    ])
    func cleansTitles(raw: String, expected: String) {
        #expect(Self.cleanTitle(raw) == expected)
    }

    @Test("Section headers are dropped and the trailing equipment list is cut from ingredients")
    func cleansIngredientLines() {
        let lines = ["Tandoori Marinade:", "500 g chicken", "1 tbsp oil", "For Serving:", "1 lemon",
                     "Equipment", "Baking Rack", "Instant Pot"]
        #expect(Self.cleanIngredientLines(lines) == ["500 g chicken", "1 tbsp oil", "1 lemon"])
    }

    @Test("Trailing Notes / Video / Nutrition blocks are cut from the steps")
    func cleansSteps() {
        let steps = ["Marinate the chicken.", "Grill for 10 minutes.", "Notes Note 1: use thighs",
                     "Nutrition Serving: 1 serving | Calories: 439kcal"]
        #expect(Self.cleanSteps(steps) == ["Marinate the chicken.", "Grill for 10 minutes."])
        #expect(Self.cleanSteps(["Notes: only a note"]) == ["Notes: only a note"])
    }

    // MARK: - Bundled output (what the app ships)

    @Test("bundled catalog decodes from the app bundle with unique, sample-flagged recipes")
    func bundledCatalogLoads() {
        let recipes = BundledRecipeCatalog.load()
        let ids = Set(recipes.map(\.id))
        #expect(recipes.count > 300)
        #expect(ids.count == recipes.count)
        #expect(ids.isDisjoint(with: SeedRecipeProvider.recipes.map(\.id)))
        #expect(recipes.allSatisfy { $0.isSampleRecipe })
        #expect(recipes.allSatisfy { !$0.name.isEmpty && !$0.ingredients.isEmpty })
        // No third-party photos: nothing is fetched from recipe sites while browsing.
        #expect(recipes.allSatisfy { $0.imageName == nil })
    }

    @Test("seeding starters + bundled catalog persists every recipe without counting toward badges")
    @MainActor
    func seedingPersistsAll() async {
        let persistence = PersistenceController(inMemory: true)
        let all = SeedRecipeProvider.recipes + BundledRecipeCatalog.load()
        #expect(await persistence.seedRecipes(all))
        #expect(persistence.fetchRecipeCount() == all.count)
        #expect(persistence.fetchCollectedRecipeCount() == 0)
    }

    // MARK: - Stale-sample refresh (devices seeded before curation keep old copies)

    private static let sampleID = UUID()

    private static func sample(
        name: String = "Chicken Chow Mein",
        ingredients: [String] = ["noodles", "chicken"],
        instructions: [String] = ["Fry.", "Serve."],
        imageName: String? = "https://example.com/old.jpg",
        isSampleRecipe: Bool = true
    ) -> RecipeModel {
        RecipeModel(
            id: sampleID, name: name, category: "Main", difficulty: "Basic", prepTime: "10 minutes",
            cookingTime: "10 minutes", baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: instructions, notes: "", imageName: imageName,
            isSampleRecipe: isSampleRecipe
        )
    }

    private static let oldVersion = sample(ingredients: ["Fry the noodles", "Serve hot"], instructions: [])
    private static let currentVersion = sample(imageName: "https://example.com/new.jpg")

    private static func refreshed(_ stored: RecipeModel) -> [RecipeModel] {
        BundledRecipeCatalog.staleSampleRefreshes(
            library: [stored], current: [currentVersion], history: [oldVersion]
        )
    }

    @Test("an unedited pre-curation copy is replaced with the current bundled content")
    func unedited_isRefreshed() {
        let result = Self.refreshed(Self.oldVersion)
        #expect(result.count == 1)
        #expect(result.first?.ingredients.map(\.name) == Self.currentVersion.ingredients.map(\.name))
        #expect(result.first?.instructions == Self.currentVersion.instructions)
        #expect(result.first?.imageName == Self.currentVersion.imageName)
        #expect(result.first?.isSampleRecipe == true)
    }

    @Test("an untouched copy from before diet tagging picks up its Vegetarian / Vegan tags")
    func untagged_isRefreshedWithTags() {
        let untagged = Self.sample(name: "Dal", ingredients: ["lentils", "onion"])
        var tagged = untagged
        tagged.dietaryInfo = DietaryInfo(isVegetarian: true, isVegan: true)
        let result = BundledRecipeCatalog.staleSampleRefreshes(library: [untagged], current: [tagged], history: [untagged])
        #expect(result.first?.dietaryInfo.isVegan == true)
    }

    @Test("refresh keeps favourite, rating, cook history, photos and tags")
    func refresh_preservesUserState() {
        var stored = Self.oldVersion
        let cookedAt = Date(timeIntervalSince1970: 1_000_000)
        stored.isFavorite = true
        stored.rating = 4
        stored.cookCount = 3
        stored.lastCookedAt = cookedAt
        stored.photoNames = ["dish.jpg"]
        stored.tags = ["weeknight"]
        let result = Self.refreshed(stored).first
        #expect(result?.isFavorite == true)
        #expect(result?.rating == 4)
        #expect(result?.cookCount == 3)
        #expect(result?.lastCookedAt == cookedAt)
        #expect(result?.photoNames == ["dish.jpg"])
        #expect(result?.tags == ["weeknight"])
    }

    @Test("a hero photo the user chose survives the refresh")
    func refresh_keepsUserHeroPhoto() {
        var stored = Self.oldVersion
        stored.imageName = "local-hero.jpg"
        #expect(Self.refreshed(stored).first?.imageName == "local-hero.jpg")
    }

    @Test("a copy the user edited is left alone")
    func edited_isUntouched() {
        let edited = Self.sample(ingredients: ["Fry the noodles", "Serve hot", "My extra chilli"], instructions: [])
        #expect(Self.refreshed(edited).isEmpty)
    }

    @Test("a copy already matching the current bundle needs no write")
    func current_isUntouched() {
        #expect(Self.refreshed(Self.currentVersion).isEmpty)
    }

    @Test("a user recipe that shares the id but isn't a sample is left alone")
    func nonSample_isUntouched() {
        let mine = Self.sample(ingredients: ["Fry the noodles", "Serve hot"], instructions: [], isSampleRecipe: false)
        #expect(Self.refreshed(mine).isEmpty)
    }

    @Test("refresh runs once per version, and again when the version is bumped", arguments: [
        (0, 1, true), (1, 1, false), (1, 2, true), (2, 1, false),
    ])
    func refresh_runsOncePerVersion(lastRun: Int, current: Int, expected: Bool) {
        #expect(BundledRecipeCatalog.needsSampleRefresh(lastRunVersion: lastRun, currentVersion: current) == expected)
    }

    @Test("shipped history decodes and only holds versions of recipes still in the bundle")
    func bundledHistoryLoads() {
        let history = BundledRecipeCatalog.loadHistory()
        let currentIDs = Set(BundledRecipeCatalog.load().map(\.id))
        #expect(history.count > 100)
        #expect(history.allSatisfy { currentIDs.contains($0.id) })
    }

    /// The seed and history files only change when shipped recipes do, and those fixes reach installs only through a
    /// `sampleRefreshVersion` bump. Changed the seed? Regenerate the history (`tools/seed-history.py`), bump the
    /// version, then update all three pins here. Only adding recipes (owner #43's breakfasts) needs no bump: there is
    /// no older copy of them to refresh, so the history is unchanged.
    @Test("the shipped seed and history files never change without a sampleRefreshVersion bump")
    func historyChangeBumpsRefreshVersion() throws {
        #expect(BundledRecipeCatalog.sampleRefreshVersion == 32)
        #expect(try Self.bundledDigest("recipes_seed_history")
                == "64ff4bd05386c160b701abf9f58a58ee31d632b64fa2bc5efbe88c658ccf2446",
                "recipes_seed_history.json changed: bump sampleRefreshVersion and update the pins")
        #expect(try Self.bundledDigest("recipes_seed")
                == "a30afb356d8ddab9279e71938c270f8947b2237bb9e89665b0cd0a159be9aa16",
                "recipes_seed.json changed: regenerate the history, bump sampleRefreshVersion and update the pins")
    }

    private static func bundledDigest(_ resource: String) throws -> String {
        let url = try #require(Bundle.main.url(forResource: resource, withExtension: "json"))
        return SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }

    @Test("an untouched copy titled with an untagged diet claim refreshes to today's title",
          arguments: ["Apple Jalebi (Gluten-Free, Vegan)", "Dairy-Free Tangzhong Bread", "Lactose-Free Meat Lasagne"])
    func claimTitledCopyRefreshes(oldName: String) throws {
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        var old = try #require(history.first { $0.name == oldName }, "history should hold \(oldName)")
        old.isSampleRecipe = true
        let result = BundledRecipeCatalog.staleSampleRefreshes(library: [old], current: current, history: history)
        let refreshed = try #require(result.first)
        #expect(refreshed.id == old.id)
        #expect(refreshed.name != oldName)
        #expect(!refreshed.name.localizedCaseInsensitiveContains("free"))
    }

    @Test("an untouched copy titled with a person's or brand's name refreshes to today's title and method",
          arguments: ["Mary Berry's Fish Pie", "Pret's Dark Chocolate and Almond Butter Vegan Cookies"])
    func namedTitleCopyRefreshes(oldName: String) throws {
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        var old = try #require(history.first { $0.name == oldName }, "history should hold \(oldName)")
        old.isSampleRecipe = true
        let result = BundledRecipeCatalog.staleSampleRefreshes(library: [old], current: current, history: history)
        let refreshed = try #require(result.first)
        let today = try #require(current.first { $0.id == old.id })
        #expect(refreshed.id == old.id)
        #expect(refreshed.name == today.name)
        #expect(!refreshed.name.contains("'s"))
        #expect(refreshed.instructions == today.instructions)
        #expect(refreshed.instructions != old.instructions)
    }

    /// The two renamed in 513679a, then one each from batches 2 (Chicken Chow Mein), 3 (Chicken Pad Thai), 4 (Chicken
    /// Mei Fun), 5 (Tandoori Chicken), 6 (Aloo Sabzi Tikki), 7 (Hotteok), 8 (Mapo Tofu), 9 (Seafood Paella), 10 (Tomato Tofu
    /// Soup), 11 (Sichuan-Style Braised Tofu), 12 (Tofu Stir Fry), 13 (Thai Green
    /// Curry Chicken) and 14 (Instant Pot Chana Dal, now
    /// Pressure Cooker Chana Dal) so a history built from the wrong lineage fails.
    @Test("an untouched copy of a recipe rewritten in our own words refreshes to the new method",
          arguments: ["A7171E82-38B8-5C8D-91F6-8F004D896647", "3F5C06D9-1262-54CD-A359-6D37A3FD3BCE",
                      "6A2A2B42-B113-5303-A512-E1C97CD1E9A1", "A2911071-2672-504E-AFF4-E31293269D02",
                      "241CB5B8-553D-52BD-9274-93DE5108730C", "121924F5-4885-59C1-8CAC-C01E908AEC64",
                      "BCA90B1E-DD21-5B2C-9DB6-A8D5A5E2826A", "EC3E8906-3498-5A23-AD00-508C9378516D",
                      "17FC693F-C77C-53BB-87CF-5E61D145FD48",
                      "093183E1-D12B-5F24-B001-8CB48D35CA2B", "CAFEC7B3-9904-5670-922A-47B1D8C0F50D",
                      "F465EC5D-6ED8-554C-AAF0-801AF9CA5570", "E8B6F0F5-8C83-56D0-B3C2-637264DDC3A7",
                      "71BF5C23-5644-5761-89B3-0F54666DDB82", "F763E2EA-686D-52AC-9421-97788B8FC1C2",
                      "C95E40E6-B30D-5D95-9C46-847A272D570E", "4F5BEAEE-200D-5697-9CA0-1B4910366DFE",
                      "B4C371EB-4F51-5FB4-861E-2B15AAE68515", "0FCDF6C9-DFD0-51EC-9153-F40B8AE66112"])
    func ownWordsCopyRefreshes(id: String) throws {
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        let today = try #require(current.first { $0.id.uuidString == id })
        // The newest shipped version is the one most installs hold: history is written oldest first.
        // The newest copy with the copied method; a later rename (owner #42, Instant Pot → Pressure Cooker) ships too.
        var old = try #require(history.last { $0.id == today.id && $0.instructions != today.instructions },
                               "history should hold \(today.name)'s copied method")
        // That copy differs only in the method (and the brand in a renamed title); an older pre-curation copy would also refresh.
        let renamed = today.name.replacingOccurrences(of: "Pressure Cooker", with: "Instant Pot")
        #expect([today.name, renamed].contains(old.name) && old.ingredients.map { $0.name } == today.ingredients.map { $0.name })
        old.isSampleRecipe = true
        let refreshed = try #require(BundledRecipeCatalog.staleSampleRefreshes(library: [old], current: current, history: history).first)
        #expect(refreshed.id == today.id)
        #expect(refreshed.instructions == today.instructions)
        #expect(refreshed.instructions != old.instructions)
    }

    /// The source's method melts 85 g and grates 15 g, but its ingredients list said 200 g, so cooks bought twice
    /// the chocolate the mousse uses. An untouched copy of the old list refreshes to the corrected amount.
    @Test("the bundled chocolate aquafaba mousse lists the 100 g its method uses, and old copies refresh")
    func aquafabaMousseChocolateAmount() throws {
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        let today = try #require(current.first { $0.id.uuidString == "917722D6-7FAB-58D3-9C18-F119F7F4DEF3" })
        let chocolate = try #require(today.ingredients.first { $0.name.lowercased() == "dark chocolate" })
        #expect(chocolate.baseQuantity == 100 && chocolate.unit == "g")
        var old = try #require(history.last { $0.id == today.id }, "history should hold the 200 g copy")
        #expect(old.ingredients.first { $0.name.lowercased() == "dark chocolate" }?.baseQuantity == 200)
        old.isSampleRecipe = true
        let refreshed = try #require(BundledRecipeCatalog.staleSampleRefreshes(library: [old], current: current, history: history).first)
        #expect(refreshed.ingredients.first { $0.name.lowercased() == "dark chocolate" }?.baseQuantity == 100)
    }

    /// Sticky Asian Wings, Baked Smoked Turkey Legs and Slow Cooker Chicken Curry: installs holding the copy that
    /// washed raw poultry pick up the "pat dry" step. The newest washing copy, not the newest copy: a later rewrite (Slow
    /// Cooker Chicken Curry, own-words batch 10) ships pat-dry versions into the history too.
    @Test("an untouched copy that washed raw poultry refreshes to the pat-dry method",
          arguments: ["1FB2DE54-91A7-5A0B-A2E6-76874066CE96", "DC7B1424-7563-50D1-9371-5B2FDD47459F",
                      "3AD23F04-AAAD-5DF6-BFB1-76EFD1696965"])
    func poultryWashCopyRefreshes(id: String) throws {
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        let today = try #require(current.first { $0.id.uuidString == id })
        let washes = { (recipe: RecipeModel) in
            recipe.instructions.contains { $0.localizedCaseInsensitiveContains("wash") || $0.localizedCaseInsensitiveContains("rinse") }
        }
        var old = try #require(history.last { $0.id == today.id && washes($0) }, "history should hold \(today.name)'s washing step")
        old.isSampleRecipe = true
        let refreshed = try #require(BundledRecipeCatalog.staleSampleRefreshes(library: [old], current: current, history: history).first)
        #expect(refreshed.instructions == today.instructions)
        #expect(!refreshed.instructions.contains { $0.localizedCaseInsensitiveContains("wash") })
    }

    @Test("an old copy seeded through the store still matches its shipped version after the round trip")
    @MainActor
    func roundTrippedOldCopy_isRecognisedAsUnedited() async {
        let persistence = PersistenceController(inMemory: true)
        let history = BundledRecipeCatalog.loadHistory()
        let current = BundledRecipeCatalog.load()
        guard let old = history.first(where: { $0.name == "鷄肉炒麵" }) else {
            Issue.record("history should hold the pre-curation 鷄肉炒麵")
            return
        }
        var seeded = old
        seeded.isSampleRecipe = true
        #expect(await persistence.seedRecipes([seeded]))
        let stored = await persistence.fetchRecipesAsync()
        let result = BundledRecipeCatalog.staleSampleRefreshes(library: stored, current: current, history: history)
        let fresh = current.first { $0.id == old.id }
        #expect(result.count == 1)
        #expect(result.first?.instructions == fresh?.instructions)
    }

    @Test func sampleRefresh_onlyCompletesWithBothBundleAndHistory() {
        let r = RecipeModel(name: "Dal", category: "Main", difficulty: "Easy", prepTime: "", cookingTime: "",
                            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: [], notes: "")
        #expect(BundledRecipeCatalog.canCompleteSampleRefresh(current: [r], history: [r]))
        #expect(!BundledRecipeCatalog.canCompleteSampleRefresh(current: [], history: [r]))
        #expect(!BundledRecipeCatalog.canCompleteSampleRefresh(current: [r], history: []))
    }

    @Test("refresh keeps the user's servings when the base is unchanged")
    func refresh_keepsServingsWhenBaseUnchanged() {
        var stored = Self.oldVersion
        stored.currentServings = 6
        #expect(Self.refreshed(stored).first?.currentServings == 6)
    }

    @Test("refresh resets servings to the new base when the recipe's base servings changed")
    func refresh_resetsServingsWhenBaseChanged() {
        var stored = Self.oldVersion
        stored.currentServings = 6
        let current = RecipeModel(
            id: Self.sampleID, name: "Chicken Chow Mein", category: "Main", difficulty: "Basic",
            prepTime: "10 minutes", cookingTime: "10 minutes", baseServings: 4,
            ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "noodles")],
            prePrepInstructions: [], instructions: ["Fry."], notes: "", isSampleRecipe: true
        )
        let result = BundledRecipeCatalog.staleSampleRefreshes(library: [stored], current: [current], history: [Self.oldVersion])
        #expect(result.first?.currentServings == 4)
    }

    @Test("a copy matching any of several shipped versions of the same recipe is refreshed")
    func refresh_matchesAnyHistoryVersion() {
        let older = Self.sample(ingredients: ["noodles"], instructions: ["Cook."])
        let result = BundledRecipeCatalog.staleSampleRefreshes(
            library: [older], current: [Self.currentVersion], history: [Self.oldVersion, older]
        )
        #expect(result.count == 1)
        #expect(result.first?.instructions == Self.currentVersion.instructions)
    }

    @Test("an empty stored image name doesn't override the current bundled image")
    func refresh_emptyImageNameTakesBundledImage() {
        var stored = Self.oldVersion
        stored.imageName = ""
        #expect(Self.refreshed(stored).first?.imageName == Self.currentVersion.imageName)
    }

    @Test("existing installs drop hotlinked sample photos but keep the user's own photo and recipes")
    func remoteSamplePhotosAreCleared() {
        var hotlinked = Self.currentVersion
        hotlinked.imageName = "https://example.com/new.jpg"
        var ownPhoto = Self.currentVersion
        ownPhoto.imageName = "RecipeImages/mine.jpg"
        var userRecipe = Self.currentVersion
        userRecipe.isSampleRecipe = false
        let cleared = BundledRecipeCatalog.remoteImageRemovals(library: [hotlinked, ownPhoto, userRecipe])
        #expect(cleared.count == 1)
        #expect(cleared.first?.imageName == nil)
    }

    @Test("sample updates refresh stale copies and clear their remote photo in one pass")
    func sampleUpdates_refreshAndClear() {
        var current = Self.currentVersion
        current.imageName = nil
        let updates = BundledRecipeCatalog.sampleUpdates(library: [Self.oldVersion], current: [current], history: [Self.oldVersion])
        #expect(updates.count == 1)
        #expect(updates.first?.instructions == current.instructions)
        #expect(updates.first?.imageName == nil)
    }

    @Test("a copy is unchanged since its snapshot only if its text and carried-over user state match")
    func isUnchangedSinceSnapshot() throws {
        let snapshot = try #require(SeedRecipeProvider.recipes.first)
        #expect(BundledRecipeCatalog.isUnchanged(snapshot, since: snapshot))
        let changes: [(inout RecipeModel) -> Void] = [
            { $0.ingredients = [] }, { $0.isFavorite.toggle() }, { $0.rating = 3 }, { $0.photoNames.append("p.jpg") },
            { $0.tags.append("weeknight") }, { $0.imageName = "mine.jpg" }, { $0.currentServings += 1 },
            { $0.isSampleRecipe.toggle() }
        ]
        for change in changes {
            var stored = snapshot
            change(&stored)
            #expect(!BundledRecipeCatalog.isUnchanged(stored, since: snapshot))
        }
        var cooked = snapshot
        cooked.cookCount += 1
        #expect(BundledRecipeCatalog.isUnchanged(cooked, since: snapshot))
    }
}
