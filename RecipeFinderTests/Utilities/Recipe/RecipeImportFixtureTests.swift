import Foundation
import Testing
@testable import RecipeFinder

/// Real-world import robustness driven by full-page HTML fixtures (`RecipeHTMLFixtures`) — where `RecipeParserTests` uses clean synthetic markup, these prove the parser survives how real sites structure pages.
@Suite struct RecipeImportFixtureTests {

    // MARK: - Modern WordPress blog (JSON-LD @graph, @type array, HowToSection)

    @Test func modernWordPressBlog_extractsAllCoreFields() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.modernWordPressBlog)

        #expect(r.name == "Garlic Butter Chicken")
        #expect(r.ingredients.count == 5)
        #expect(r.ingredients.last == "Salt & pepper to taste") // entity decoded
        #expect(r.instructions.count == 3)                       // sections flattened to steps
        #expect(r.prepTime == 10)
        #expect(r.cookTime == 20)
        #expect(r.servings == 4)
        #expect(r.imageURL == "https://cdn.example.com/garlic-butter-chicken.jpg")
        #expect(r.confidence > 0.9)
    }

    // MARK: - Fully-qualified schema.org @type URL

    @Test func schemaOrgURLType_isRecognizedAsRecipe() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.schemaOrgURLType)

        #expect(r.name == "Classic Lemonade")
        #expect(r.ingredients.count == 4)
        #expect(r.instructions.count == 2)
        #expect(r.prepTime == 5)
        #expect(r.servings == 6)
        #expect(r.confidence > 0.9) // JSON-LD path, not the free-text fallback
    }

    // MARK: - Microdata-only page (itemprop, no JSON-LD)

    @Test func microdataOnly_extractsCoreFields() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.microdataOnly)

        #expect(r.name == "Hearty Beef Stew")
        #expect(r.ingredients.count == 5)
        #expect(r.ingredients.first == "2 lbs beef chuck, cubed")
        #expect(r.instructions.count == 3)
        #expect(r.prepTime == 20)
        #expect(r.cookTime == 120)
        #expect(r.servings == 6)
        #expect(r.imageURL == "https://cdn.example.com/beef-stew.jpg")
        #expect(r.confidence > 0.8) // structured microdata, not free-text guessing
    }

    // MARK: - RDFa-only page (vocab/typeof/property, no JSON-LD or microdata)

    @Test func rdfaOnly_extractsCoreFields() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.rdfaOnly)

        #expect(r.name == "Roasted Tomato Soup")
        #expect(r.ingredients.count == 5)
        #expect(r.ingredients.first == "2 lbs ripe tomatoes, halved")
        #expect(r.instructions.count == 3)
        #expect(r.prepTime == 15)
        #expect(r.cookTime == 40)
        #expect(r.servings == 4)
        #expect(r.imageURL == "https://cdn.example.com/tomato-soup.jpg")
        #expect(r.confidence > 0.8) // structured RDFa, not the free-text fallback
    }

    // MARK: - Plain blog, no structured data (free-text fallback)

    @Test func plainBlogNoStructuredData_extractsNameAndFullLists() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.plainBlogNoStructuredData)

        #expect(r.name == "Fluffy Pancakes")      // site-name suffix stripped
        #expect(r.ingredients.count == 7)          // heading not merged with first item
        #expect(r.ingredients.first == "2 cups all-purpose flour")
        #expect(r.instructions.count == 4)
    }

    // MARK: - JSON-LD single-value fields (not arrays)

    @Test func jsonLDSingleValues_handlesStringIngredientAndObjectInstruction() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.jsonLDSingleValues)

        #expect(r.name == "One-Ingredient Wonder")
        #expect(r.ingredients == ["1 cup magic"])
        #expect(r.instructions == ["Stir the magic until it shimmers, then serve."])
        #expect(r.confidence > 0.9) // still the JSON-LD path
    }

    // MARK: - Microdata container instructions

    @Test func microdataContainerInstructions_pullsStepsFromContainer() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.microdataContainerInstructions)

        #expect(r.name == "Simple Omelette")
        #expect(r.ingredients.count == 3)
        #expect(r.instructions.count == 3)
        #expect(r.instructions.first == "Beat the eggs with a pinch of salt.")
    }

    // MARK: - Recipe nested under WebPage.mainEntity

    @Test func jsonLDMainEntity_extractsRecipeFromMainEntity() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.jsonLDMainEntity)

        #expect(r.name == "Overnight Oats")
        #expect(r.ingredients.count == 4)
        #expect(r.instructions.count == 2)
        #expect(r.prepTime == 5)
        #expect(r.servings == 2)
        #expect(r.imageURL == "https://cdn.example.com/overnight-oats.jpg")
        #expect(r.confidence > 0.9) // JSON-LD path, not the free-text fallback
    }

    // MARK: - Trailing-comma JSON-LD (regression guard)

    @Test func jsonLDTrailingCommas_stillParsesViaJSONLD() {
        let r = RecipeParser.parse(html: RecipeHTMLFixtures.jsonLDTrailingCommas)

        #expect(r.name == "No-Knead Bread")
        #expect(r.ingredients.count == 4)
        #expect(r.instructions.count == 2)
        #expect(r.prepTime == 15)
        #expect(r.cookTime == 45)
        #expect(r.servings == 1)
        #expect(r.confidence > 0.9) // JSON-LD path wins (JSONSerialization tolerates trailing commas)
    }
}

/// Import 5/5: the in-app recipe browser's search URLs and its "Recipe found" badge.
@Suite struct WebRecipeSearchTests {

    @Test("Blank queries give no search page", arguments: WebRecipeSearchEngine.allCases)
    func blankQuery(engine: WebRecipeSearchEngine) {
        #expect(engine.searchURL(for: "   ") == nil)
    }

    @Test("Each engine searches its own site, query encoded", arguments: [
        (WebRecipeSearchEngine.duckDuckGo, "https://duckduckgo.com/?q=lemon%20cake%20recipe"),
        (.google, "https://www.google.com/search?q=lemon%20cake%20recipe"),
        (.bbcGoodFood, "https://www.bbcgoodfood.com/search?q=lemon%20cake"),
    ])
    func searchURL(engine: WebRecipeSearchEngine, expected: String) {
        #expect(engine.searchURL(for: " lemon cake ")?.absoluteString == expected)
    }

    @Test("DuckDuckGo is the default engine")
    func defaultEngine() {
        #expect(WebRecipeSearchEngine.default == .duckDuckGo)
    }

    @Test("Pages with schema.org Recipe data are detected; plain pages are not")
    func detectsRecipeData() {
        #expect(RecipeParser.hasRecipeData(html: RecipeHTMLFixtures.plainBlogNoStructuredData) == false)
        let page = #"<html><script type="application/ld+json">{"@type":"Recipe","name":"Soup","recipeIngredient":["1 onion"],"recipeInstructions":["Cook"]}</script></html>"#
        #expect(RecipeParser.hasRecipeData(html: page))
    }

    @Test("A malformed JSON-LD block is skipped and the next block's recipe is still found")
    func malformedJSONLDBlockSkipped() {
        let page = #"""
        <html><script type="application/ld+json">{"@type": "WebSite", "name": </script>
        <script type="application/ld+json">{"@type":"Recipe","name":"Soup","recipeIngredient":["1 onion"],"recipeInstructions":["Cook"]}</script></html>
        """#
        #expect(RecipeParser.extractJSONLD(from: page)?.name == "Soup")
        #expect(RecipeParser.hasRecipeData(html: page))
    }
}


/// Import from other apps: per-format parsers on hand-made samples in `Fixtures/OtherApps/` (no real user exports),
/// read from the source tree via `#filePath`.
@Suite("Import from other apps")
struct OtherAppImportTests {

    private func fixture(_ name: String) throws -> Data {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/OtherApps/\(name)")
        return try Data(contentsOf: url)
    }

    @Test("Paprika recipe maps every field")
    func paprika() throws {
        let recipe = try #require(PaprikaRecipeParser.parse(json: try fixture("paprika-lemon-drizzle.json")))
        #expect(recipe.name == "Lemon Drizzle Cake")
        #expect(recipe.ingredients.count == 5)          // blank line dropped
        #expect(recipe.ingredients.first == "225 g unsalted butter")
        #expect(recipe.instructions.count == 3)
        #expect(recipe.servings == 10)
        #expect(recipe.prepMinutes == 15)
        #expect(recipe.cookMinutes == 45)
        #expect(recipe.notes == "Drizzle while warm.")
        #expect(recipe.sourceURL == "https://example.com/lemon-drizzle")
        #expect(recipe.category == "Baking")
        #expect(recipe.photoData == Data("hello".utf8))
    }

    @Test("Mela recipe maps every field; empty strings and lists stay nil")
    func mela() throws {
        let recipe = try #require(MelaRecipeParser.parse(json: try fixture("mela-shakshuka.melarecipe")))
        #expect(recipe.name == "Shakshuka")
        #expect(recipe.ingredients == ["2 tbsp olive oil", "1 onion, sliced", "400 g chopped tomatoes", "4 eggs"])
        #expect(recipe.instructions.count == 3)
        #expect(recipe.servings == 2)
        #expect(recipe.prepMinutes == 10)
        #expect(recipe.cookMinutes == 65)
        #expect(recipe.notes == nil)
        #expect(recipe.sourceURL == nil)
        #expect(recipe.photoData == nil)
    }

    @Test("Unreadable or nameless JSON is rejected", arguments: ["not json", "{}", #"{"name": "  "}"#, "[1, 2]"])
    func rejectsBadJSON(text: String) {
        #expect(PaprikaRecipeParser.parse(json: Data(text.utf8)) == nil)
        #expect(MelaRecipeParser.parse(json: Data(text.utf8)) == nil)
    }

    @Test("CSV rows with quoted commas, quotes and newlines; nameless rows skipped")
    func csv() throws {
        let text = try #require(String(data: try fixture("recipes.csv"), encoding: .utf8))
        let recipes = CSVRecipeParser.parse(csv: text)
        #expect(recipes.map(\.name) == ["Tomato Soup", #"Fish, Chips "Deluxe""#])
        #expect(recipes[0].ingredients == ["4 tomatoes", "1 onion", "500 ml stock"])
        #expect(recipes[0].instructions.count == 2)
        #expect(recipes[0].servings == 4)
        #expect(recipes[0].prepMinutes == 10)
        #expect(recipes[0].cookMinutes == 25)
        #expect(recipes[1].prepMinutes == nil)
    }

    @Test("CSV without a name column imports nothing")
    func csvWithoutNameColumn() {
        #expect(CSVRecipeParser.parse(csv: "Ingredients,Instructions\nflour,mix\n").isEmpty)
        #expect(CSVRecipeParser.parse(csv: "").isEmpty)
    }

    @Test("CSV handles Windows line endings")
    func csvCRLF() {
        let recipes = CSVRecipeParser.parse(csv: "Title,Ingredients\r\nToast,bread\r\nTea,\"tea bag\r\nwater\"\r\n")
        #expect(recipes.map(\.name) == ["Toast", "Tea"])
        #expect(recipes[1].ingredients == ["tea bag", "water"])
    }

    private func sample(_ name: String, _ ingredients: [String] = ["1 onion"]) -> OtherAppRecipe {
        OtherAppRecipe(name: name, ingredients: ingredients, instructions: ["Cook"])
    }

    @Test("Duplicates of the library or of the same export are skipped")
    func dedupe() {
        let existing = OtherAppImportPlanner.plan([sample("Soup")], existing: [], source: "Paprika").recipes
        let plan = OtherAppImportPlanner.plan(
            [sample(" soup "), sample("Stew"), sample("STEW"), sample("Stew", ["2 carrots"])],
            existing: existing, source: "Paprika"
        )
        #expect(plan.recipes.map(\.name) == ["Stew", "Stew"])
        #expect(plan.skippedDuplicates == 2)
        #expect(plan.summary == "Imported 2 recipes, skipped 2 duplicates.")
    }

    @Test("A recipe saved before imports kept a bracket is still a duplicate")
    func dedupeIgnoresBrackets() {
        let existing = RecipeModel(name: "Soup", category: "Main", difficulty: "Easy", prepTime: "", cookingTime: "", baseServings: 4,
                                   ingredients: [Ingredient(baseQuantity: 200, unit: "g", name: "peas"), Ingredient(baseQuantity: 1, unit: "", name: "corn , warmed")],
                                   prePrepInstructions: [], instructions: ["Cook"], notes: "")
        let plan = OtherAppImportPlanner.plan([sample("Soup", ["200g peas (frozen)", "1 corn (canned), warmed"])], existing: [existing], source: "Mela")
        #expect(plan.recipes.isEmpty)
        #expect(plan.skippedDuplicates == 1)
    }

    @Test("A recipe saved before imports read a scant half cup is still a duplicate")
    func dedupeIgnoresWhereAHeapWordStands() {
        let existing = RecipeModel(name: "Cake", category: "Main", difficulty: "Easy", prepTime: "", cookingTime: "", baseServings: 4,
                                   ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "scant 1/2 cup sugar"), Ingredient(baseQuantity: 0.5, unit: "cup", name: "scant milk")],
                                   prePrepInstructions: [], instructions: ["Cook"], notes: "")
        let plan = OtherAppImportPlanner.plan([sample("Cake", ["1 scant 1/2 cup sugar", "scant 1/2 cup milk"])], existing: [existing], source: "Mela")
        #expect(plan.recipes.isEmpty)
        #expect(plan.skippedDuplicates == 1)
    }

    @Test("A recipe saved with the amount after \"and\" on its line is still a duplicate")
    func dedupeIgnoresWhoseAmountFollowsAnd() {
        let existing = RecipeModel(name: "Soup", category: "Main", difficulty: "Easy", prepTime: "", cookingTime: "", baseServings: 4,
                                   ingredients: [Ingredient(baseQuantity: 0.5, unit: "tsp", name: "salt and black pepper")],
                                   prePrepInstructions: [], instructions: ["Cook"], notes: "")
        let plan = OtherAppImportPlanner.plan([sample("Soup", ["salt and 1/2 tsp black pepper"])], existing: [existing], source: "Mela")
        #expect(plan.recipes.isEmpty)
        #expect(plan.skippedDuplicates == 1)
    }

    @Test("Embedded photos travel with their recipe")
    func photos() {
        var withPhoto = sample("Cake")
        withPhoto.photoData = Data([1, 2, 3])
        let plan = OtherAppImportPlanner.plan([withPhoto, sample("Bread")], existing: [], source: "Mela")
        #expect(plan.photos.count == 1)
        #expect(plan.photos[plan.recipes[0].id] == Data([1, 2, 3]))
    }

    @Test("Summary wording", arguments: [
        (1, 0, "Imported 1 recipe."), (3, 0, "Imported 3 recipes."), (0, 1, "Imported 0 recipes, skipped 1 duplicate.")
    ])
    func summary(imported: Int, skipped: Int, expected: String) {
        let recipes = (0..<imported).map { _ in
            OtherAppImportPlanner.makeModel(sample("X"), source: "CSV", builder: RecipeImportBuilder())
        }
        #expect(OtherAppImportPlanner.Plan(recipes: recipes, skippedDuplicates: skipped).summary == expected)
    }

    @Test("Imported recipe keeps amounts, times, notes, source and its text for re-import")
    func model() throws {
        let recipe = try #require(PaprikaRecipeParser.parse(json: try fixture("paprika-lemon-drizzle.json")))
        let model = OtherAppImportPlanner.makeModel(recipe, source: "Paprika", builder: RecipeImportBuilder())
        #expect(model.ingredients.first?.baseQuantity == 225)
        #expect(model.ingredients.first?.unit == "g")
        #expect(model.prepTime == "15 minutes")
        #expect(model.cookingTime == "45 minutes")
        #expect(model.baseServings == 10)
        #expect(model.category == "Baking")
        #expect(model.notes == "Drizzle while warm.\n\nImported from Paprika\nhttps://example.com/lemon-drizzle")
        #expect(model.sourceText?.hasPrefix("Lemon Drizzle Cake\n\nIngredients\n225 g unsalted butter") == true)
    }
}

/// Export containers: zip (stored + deflate entries), gzip and file-type detection, on fixtures generated with
/// Python's zipfile/gzip so they match what real exporters write.
@Suite("Import from other apps — export files")
struct OtherAppExportReaderTests {

    private func fixture(_ name: String) throws -> Data {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/OtherApps/\(name)")
        return try Data(contentsOf: url)
    }

    @Test("File type from the extension", arguments: [
        ("Export.paprikarecipes", OtherAppExportReader.Format.paprika),
        ("one.PaprikaRecipe", .paprika), ("All.melarecipes", .mela), ("x.melarecipe", .mela), ("list.CSV", .csv)
    ])
    func format(name: String, expected: OtherAppExportReader.Format) {
        #expect(OtherAppExportReader.format(forFileName: name) == expected)
    }

    @Test("Other files are refused with a readable message")
    func unsupported() {
        #expect(OtherAppExportReader.format(forFileName: "photo.jpg") == nil)
        #expect(throws: OtherAppExportError.unsupportedFile) {
            try OtherAppExportReader.read(Data(), fileName: "photo.jpg")
        }
        #expect(OtherAppExportError.unsupportedFile.errorDescription == "This isn't a Paprika, Mela or CSV export.")
    }

    @Test("A Paprika export reads every recipe and counts the broken one")
    func paprikaBundle() throws {
        let contents = try OtherAppExportReader.read(try fixture("sample.paprikarecipes"),
                                                     fileName: "sample.paprikarecipes")
        #expect(contents.format == .paprika)
        #expect(contents.recipes.map(\.name) == ["Lemon Drizzle Cake", "Tomato Soup"])
        #expect(contents.unreadable == 1)
    }

    @Test("A single Paprika recipe (gzip with a file name in its header)")
    func paprikaSingle() throws {
        let contents = try OtherAppExportReader.read(try fixture("lemon-drizzle.paprikarecipe"),
                                                     fileName: "lemon-drizzle.paprikarecipe")
        #expect(contents.recipes.first?.ingredients.count == 5)
        #expect(contents.unreadable == 0)
    }

    @Test("A Mela export skips folders and macOS metadata, reads stored and deflated entries")
    func melaBundle() throws {
        let contents = try OtherAppExportReader.read(try fixture("sample.melarecipes"), fileName: "sample.melarecipes")
        #expect(contents.recipes.map(\.name) == ["Shakshuka", "Plain Toast"])
        #expect(contents.unreadable == 0)
    }

    @Test("A single Mela recipe and a CSV file")
    func singleFiles() throws {
        let mela = try OtherAppExportReader.read(try fixture("mela-shakshuka.melarecipe"), fileName: "a.melarecipe")
        #expect(mela.recipes.map(\.name) == ["Shakshuka"])
        let csv = try OtherAppExportReader.read(try fixture("recipes.csv"), fileName: "recipes.csv")
        #expect(csv.recipes.count == 2)
    }

    @Test("Damaged archives throw instead of crashing", arguments: [
        Data(), Data("PK not really a zip".utf8), Data(repeating: 0xff, count: 64)
    ])
    func damagedZip(data: Data) {
        #expect(throws: OtherAppExportError.damaged) { try ZipArchive.entries(in: data) }
    }

    @Test("A truncated zip throws")
    func truncatedZip() throws {
        let data = try fixture("sample.melarecipes")
        #expect(throws: OtherAppExportError.damaged) { try ZipArchive.entries(in: data.prefix(data.count - 30)) }
    }

    /// A stored-entry zip whose central directory has one record per `localFor` item, each pointing at the local
    /// header of `files[localFor[i]]` — so records can share a local entry, as a crafted zip bomb does.
    private func storedZip(files: [Data], localFor: [Int]) -> Data {
        func le16(_ v: Int) -> [UInt8] { [UInt8(v & 0xff), UInt8((v >> 8) & 0xff)] }
        func le32(_ v: Int) -> [UInt8] { le16(v & 0xffff) + le16((v >> 16) & 0xffff) }
        var bytes: [UInt8] = []
        var offsets: [Int] = []
        for (index, file) in files.enumerated() {
            offsets.append(bytes.count)
            let name = Array("r\(index).json".utf8)
            let header: [[UInt8]] = [
                le32(0x0403_4b50), le16(20), le16(0), le16(0), le16(0), le16(0), le32(0),
                le32(file.count), le32(file.count), le16(name.count), le16(0), name, [UInt8](file)
            ]
            bytes += header.flatMap { $0 }
        }
        let directoryStart = bytes.count
        for (record, local) in localFor.enumerated() {
            let name = Array("c\(record).json".utf8)
            let size = files[local].count
            let entry: [[UInt8]] = [
                le32(0x0201_4b50), le16(20), le16(20), le16(0), le16(0), le16(0), le16(0), le32(0),
                le32(size), le32(size), le16(name.count), le16(0), le16(0), le16(0), le16(0),
                le32(0), le32(offsets[local]), name
            ]
            bytes += entry.flatMap { $0 }
        }
        let end: [[UInt8]] = [
            le32(0x0605_4b50), le16(0), le16(0), le16(localFor.count), le16(localFor.count),
            le32(bytes.count - directoryStart), le32(directoryStart), le16(0)
        ]
        return Data(bytes + end.flatMap { $0 })
    }

    private let tenBytes = Data("0123456789".utf8)

    @Test("A Mela export counts a non-JSON entry as unreadable and keeps the readable one")
    func melaBundleWithBrokenEntry() throws {
        let good = Data(#"{"title": "Plain Toast"}"#.utf8)
        let zip = storedZip(files: [good, Data("not json".utf8)], localFor: [0, 1])
        let contents = try OtherAppExportReader.read(zip, fileName: "mixed.melarecipes")
        #expect(contents.recipes.map(\.name) == ["Plain Toast"])
        #expect(contents.unreadable == 1)
    }

    @Test("A Paprika export counts an entry that isn't gzip as unreadable and keeps the readable one")
    func paprikaBundleWithUngzippedEntry() throws {
        let good = try fixture("lemon-drizzle.paprikarecipe")
        let zip = storedZip(files: [good, Data(#"{"name": "Not gzipped"}"#.utf8)], localFor: [0, 1])
        let contents = try OtherAppExportReader.read(zip, fileName: "mixed.paprikarecipes")
        #expect(contents.recipes.map(\.name) == ["Lemon Drizzle Cake"])
        #expect(contents.unreadable == 1)
    }

    @Test("A well-formed stored zip within its limits reads every entry")
    func withinLimits() throws {
        let zip = storedZip(files: [tenBytes, tenBytes, tenBytes], localFor: [0, 1, 2])
        let entries = try ZipArchive.entries(in: zip, limits: .init(totalSize: 30, entryCount: 3))
        #expect(entries.map(\.data) == [tenBytes, tenBytes, tenBytes])
    }

    @Test("Many records pointing at one local entry are refused (zip bomb by reuse)")
    func repeatedLocalHeader() {
        let zip = storedZip(files: [tenBytes], localFor: [0, 0, 0])
        #expect(throws: OtherAppExportError.damaged) { try ZipArchive.entries(in: zip) }
    }

    @Test("An export that unpacks past the total size cap is refused")
    func totalSizeCap() {
        let zip = storedZip(files: [tenBytes, tenBytes, tenBytes], localFor: [0, 1, 2])
        #expect(throws: OtherAppExportError.tooLarge) {
            try ZipArchive.entries(in: zip, limits: .init(totalSize: 25, entryCount: 3))
        }
    }

    // sample.melarecipes: shakshuka deflates 254 → 432 bytes, plus a 48-byte stored entry (480 unpacked, 302 packed).
    @Test("Deflated entries count their unpacked size toward the cap")
    func deflatedSizeCounts() throws {
        let data = try fixture("sample.melarecipes")
        #expect(throws: OtherAppExportError.tooLarge) {
            try ZipArchive.entries(in: data, limits: .init(totalSize: 400, entryCount: 100))
        }
        #expect(try ZipArchive.entries(in: data, limits: .init(totalSize: 480, entryCount: 100)).count == 2)
    }

    // sample.paprikarecipes: the two gzipped recipes unpack to 543 + 103 bytes.
    @Test("Paprika's gzipped recipes share the same size budget")
    func paprikaGzipBudget() throws {
        let data = try fixture("sample.paprikarecipes")
        #expect(throws: OtherAppExportError.tooLarge) {
            try OtherAppExportReader.read(data, fileName: "sample.paprikarecipes",
                                          limits: .init(totalSize: 600, entryCount: 100))
        }
        let contents = try OtherAppExportReader.read(data, fileName: "sample.paprikarecipes",
                                                     limits: .init(totalSize: 646, entryCount: 100))
        #expect(contents.recipes.count == 2)
    }

    @Test("An over-limit export says so, with a way forward")
    func tooLargeMessage() {
        #expect(OtherAppExportError.tooLarge.errorDescription?.contains("smaller batches") == true)
    }

    @Test("An export with more entries than the cap is refused")
    func entryCountCap() {
        let zip = storedZip(files: [tenBytes, tenBytes, tenBytes], localFor: [0, 1, 2])
        #expect(throws: OtherAppExportError.tooLarge) {
            try ZipArchive.entries(in: zip, limits: .init(totalSize: 1_000, entryCount: 2))
        }
    }

    @Test("Default limits fit a big real library")
    func defaultLimits() {
        #expect(ZipArchive.Limits().totalSize == 500_000_000)
        #expect(ZipArchive.Limits().entryCount == 10_000)
    }

    @Test("Damaged gzip throws", arguments: [Data(), Data("not gzip at all, really".utf8)])
    func damagedGzip(data: Data) {
        #expect(throws: OtherAppExportError.damaged) { try Gzip.decompress(data) }
    }
}

/// In-app browser rules: when the import button shows, what the address bar says, recent searches.
@Suite("Web search browsing")
struct WebSearchBrowsingTests {

    private let recipePage = URL(string: "https://www.example-recipes.com/lemon-cake")

    @Test("Import is hidden with nothing loaded, while loading, and on search results", arguments: [
        "https://duckduckgo.com/?q=lemon%20cake%20recipe", "https://html.duckduckgo.com/html/?q=cake",
        "https://www.google.com/search?q=cake", "https://www.google.co.uk/search?q=cake",
        "https://www.bbcgoodfood.com/search?q=cake"
    ])
    func hiddenOnResults(results: String) {
        #expect(WebSearchBrowsing.offer(for: URL(string: results), isLoading: false, recipeDetected: true) == .hidden)
        #expect(WebSearchBrowsing.offer(for: nil, isLoading: false, recipeDetected: false) == .hidden)
        #expect(WebSearchBrowsing.offer(for: recipePage, isLoading: true, recipeDetected: true) == .hidden)
    }

    @Test("Recipe pages get the import pill; other pages a quiet try-anyway link")
    func offers() {
        #expect(WebSearchBrowsing.offer(for: recipePage, isLoading: false, recipeDetected: true) == .recipeFound)
        #expect(WebSearchBrowsing.offer(for: recipePage, isLoading: false, recipeDetected: false) == .tryAnyway)
        let bbcRecipe = URL(string: "https://www.bbcgoodfood.com/recipes/lemon-drizzle-cake")
        #expect(WebSearchBrowsing.offer(for: bbcRecipe, isLoading: false, recipeDetected: true) == .recipeFound)
    }

    @Test("Recipe detection uses the importer's reader, not only JSON-LD")
    func detection() {
        #expect(WebSearchBrowsing.looksLikeRecipe(html: RecipeHTMLFixtures.plainBlogNoStructuredData))
        #expect(WebSearchBrowsing.looksLikeRecipe(html: RecipeHTMLFixtures.microdataOnly))
        #expect(!WebSearchBrowsing.looksLikeRecipe(html: "<html><body><h1>About us</h1><p>We love food.</p></body></html>"))
    }

    @Test("Address bar shows the site, not the full link", arguments: [
        ("https://www.bbcgoodfood.com/recipes/x", "bbcgoodfood.com"), ("https://m.allrecipes.com/a", "allrecipes.com"),
        ("https://cooking.nytimes.com/r/1", "cooking.nytimes.com")
    ])
    func siteName(link: String, expected: String) {
        #expect(WebSearchBrowsing.siteName(for: URL(string: link)) == expected)
        #expect(WebSearchBrowsing.siteName(for: nil).isEmpty)
    }

    @Test("Recent searches: newest first, no repeats, blanks ignored, capped")
    func recent() {
        var list = RecentWebSearches.adding("Lemon cake", to: [])
        list = RecentWebSearches.adding("  ", to: list)
        list = RecentWebSearches.adding("Soup", to: list)
        list = RecentWebSearches.adding("lemon CAKE", to: list)
        #expect(list == ["lemon CAKE", "Soup"])
        let many = (1...10).reduce([String]()) { RecentWebSearches.adding("q\($1)", to: $0) }
        #expect(many.count == RecentWebSearches.limit)
        #expect(many.first == "q10")
        #expect(RecentWebSearches.decode(RecentWebSearches.encode(list)) == list)
        #expect(RecentWebSearches.decode("").isEmpty)
    }
}
