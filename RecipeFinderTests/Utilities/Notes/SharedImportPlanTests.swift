import Testing
import Foundation
@testable import RecipeFinder

/// Routing of the share extension's inbox on the Recipes tab and the gate for silently saving a finished recipe.
@Suite struct SharedImportPlanTests {

    private static func extracted(_ name: String) -> ExtractedRecipeData {
        ExtractedRecipeData(
            name: name, description: nil, matchedIngredients: [], rawIngredients: ["1 egg"],
            rawText: "1 egg", instructions: ["mix"], sourceURL: URL(fileURLWithPath: "/x"),
            cookTimeMinutes: nil, prepTimeMinutes: nil, servings: nil,
            difficulty: nil, category: nil, cuisine: nil, imageURL: nil
        )
    }

    private static func recipe(
        _ name: String, ingredients: [String] = ["egg"], steps: [String] = ["Whisk"]
    ) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: steps, notes: ""
        )
    }

    // MARK: - Routing

    @Test func emptyInboxDoesNothing() {
        let plan = SharedImportPlan(payloads: [])
        #expect(plan.extracted.isEmpty)
        #expect(plan.interactive == nil)
        #expect(plan.requeued.isEmpty)
    }

    @Test func everyFinishedRecipeIsSaved() {
        let plan = SharedImportPlan(payloads: [.extracted(Self.extracted("Soup")), .extracted(Self.extracted("Stew"))])
        #expect(plan.extracted.map { $0.name } == ["Soup", "Stew"])
        #expect(plan.interactive == nil)
        #expect(plan.requeued.isEmpty)
    }

    @Test func firstLinkOpensASheetAndLaterSharesWaitInOrder() {
        let plan = SharedImportPlan(payloads: [
            .url("https://a.test"), .text("pasta"), .extracted(Self.extracted("Soup")), .url("https://b.test")
        ])
        #expect(plan.interactive == .url("https://a.test"))
        #expect(plan.requeued == [.text("pasta"), .url("https://b.test")])
        #expect(plan.extracted.map { $0.name } == ["Soup"])
    }

    @Test func textFirstOpensTheWizardAndALaterLinkWaits() {
        let plan = SharedImportPlan(payloads: [.text("2 eggs, whisk"), .url("https://a.test")])
        #expect(plan.interactive == .text("2 eggs, whisk"))
        #expect(plan.requeued == [.url("https://a.test")])
    }

    @Test func aFinishedRecipeBeforeALinkDoesNotTakeTheSheet() {
        let plan = SharedImportPlan(payloads: [.extracted(Self.extracted("Soup")), .url("https://a.test")])
        #expect(plan.interactive == .url("https://a.test"))
        #expect(plan.requeued.isEmpty)
        #expect(plan.extracted.map { $0.name } == ["Soup"])
    }

    @Test func waitingSharesGoBackToTheirOwnSlotInOrder() {
        let plan = SharedImportPlan(payloads: [
            .url("https://a.test"), .text("pasta"), .url("https://b.test"), .text("soup")
        ])
        var stored: [String] = []
        plan.requeue(storeURL: { stored.append("url:" + $0) }, storeText: { stored.append("text:" + $0) })
        #expect(stored == ["text:pasta", "url:https://b.test", "text:soup"])
    }

    @Test func nothingWaitingStoresNothing() {
        var stored: [String] = []
        SharedImportPlan(payloads: [.url("https://a.test")])
            .requeue(storeURL: { stored.append($0) }, storeText: { stored.append($0) })
        #expect(stored.isEmpty)
    }

    // MARK: - Verdict

    @Test func newCompleteRecipeIsAdded() {
        #expect(SharedImportPlan.verdict(for: Self.recipe("Soup"), existingNames: ["Stew"]) == .add)
    }

    @Test(arguments: ["Soup", "soup", "  SOUP ", "Soup "])
    func sameNameIgnoringCaseAndSpacesIsADuplicate(existing: String) {
        #expect(SharedImportPlan.verdict(for: Self.recipe(" Soup"), existingNames: [existing]) == .duplicate)
    }

    /// Same rule as `String.nameKey` everywhere else: a scraped "Soup\n" is the saved "Soup", not a twin.
    @Test(arguments: [("Soup\n", "Soup"), ("Soup", "soup\n"), ("\tSoup", "Soup"), ("Soup\r\n", "SOUP")])
    func nameDifferingByANewlineIsADuplicate(shared: String, existing: String) {
        #expect(SharedImportPlan.verdict(for: Self.recipe(shared), existingNames: [existing]) == .duplicate)
    }

    /// One rule with the link import (`AddRecipeLinkResult`): inner spacing doesn't make a twin either.
    @Test(arguments: [("Fish  pie", "Fish pie"), ("Fish pie", "fish \t pie"), ("Fish\npie", "FISH PIE")])
    func nameDifferingByInnerSpacingIsADuplicate(shared: String, existing: String) {
        #expect(SharedImportPlan.verdict(for: Self.recipe(shared), existingNames: [existing]) == .duplicate)
    }

    @Test func missingIngredientsOrStepsIsIncomplete() {
        #expect(SharedImportPlan.verdict(for: Self.recipe("Soup", ingredients: []), existingNames: []) == .incomplete)
        #expect(SharedImportPlan.verdict(for: Self.recipe("Soup", steps: []), existingNames: []) == .incomplete)
    }

    @Test func duplicateWinsOverIncomplete() {
        let half = Self.recipe("Soup", ingredients: [], steps: [])
        #expect(SharedImportPlan.verdict(for: half, existingNames: ["soup"]) == .duplicate)
    }

    // MARK: - Import toast kind (a failure never shows a ✓)

    @Test func savedShowsATick() {
        #expect(RecipeImportNote.saved("Imported \"Soup\"").symbol == "checkmark.circle.fill")
    }

    @Test func importedIsASavedNoteNamingTheRecipe() {
        let note = RecipeImportNote.imported(name: "Soup")
        #expect(note == .saved("Imported \"Soup\""))
        #expect(note.symbol == "checkmark.circle.fill")
    }

    @Test func addedIsASavedNoteNamingTheRecipe() {
        let note = RecipeImportNote.added(name: "Soup")
        #expect(note == .saved("Added \"Soup\""))
        #expect(note.symbol == "checkmark.circle.fill")
    }

    @Test(arguments: RecipeImportNote.SaveSource.allCases)
    func everySaveSourceShowsATick(source: RecipeImportNote.SaveSource) {
        #expect(source.note(name: "Soup").kind == .saved)
    }

    @Test func saveSourcesKeepTheirWords() {
        #expect(RecipeImportNote.SaveSource.imported.note(name: "Soup") == .imported(name: "Soup"))
        #expect(RecipeImportNote.SaveSource.added.note(name: "Soup") == .added(name: "Soup"))
    }

    @Test func failedSaveNeverShowsATick() {
        let note = RecipeImportNote.saveFailed(name: "Soup")
        #expect(note == .failed("Couldn't save \"Soup\". Please try again."))
        #expect(note.symbol == "exclamationmark.circle.fill")
    }

    @Test func sharedTextWithoutARecipeNeverShowsATick() {
        #expect(RecipeImportNote.noRecipeInText == .failed("Couldn't find a recipe in the shared text"))
        #expect(RecipeImportNote.noRecipeInText.symbol != "checkmark.circle.fill")
    }

    @Test func duplicateShareIsANoticeNotASuccess() {
        let note = RecipeImportNote.forShare(.duplicate, name: "Soup")
        #expect(note == .notice("\"Soup\" is already in your recipes"))
        #expect(note?.symbol == "info.circle.fill")
    }

    @Test func incompleteShareIsAFailure() {
        #expect(RecipeImportNote.forShare(.incomplete, name: "Soup")
            == .failed("Couldn't read a full recipe from that share"))
    }

    @Test func addedShareWaitsForTheSave() {
        #expect(RecipeImportNote.forShare(.add, name: "Soup") == nil)
    }
}

/// `String.nameKey` — the one "same named thing?" rule: case, outer and inner spacing ignored.
@Suite struct NameKeyTests {
    @Test(arguments: [
        ("Fish pie", "fish pie"), ("  Fish pie\n", "fish pie"), ("Fish  pie", "fish pie"),
        ("Fish \t\n pie", "fish pie"), ("", ""), ("   ", ""),
    ])
    func keyIgnoresCaseAndSpacing(name: String, key: String) {
        #expect(name.nameKey == key)
    }

    @Test func differentWordsStayDifferent() {
        #expect("Fishpie".nameKey != "Fish pie".nameKey)
    }
}
