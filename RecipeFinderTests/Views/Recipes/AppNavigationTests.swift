import Foundation
import Testing
@testable import RecipeFinder

/// Tab structure (Discover · Recipes · Plan · Groceries · Settings) and the Recipes "+" sheet that replaced the Import tab.
@Suite struct AppTabTests {

    @Test func tabsAreInDisplayOrder() {
        #expect(AppTab.allCases == [.discover, .recipes, .plan, .groceries, .settings])
        #expect(AppTab.allCases.map(\.title) == ["Discover", "Recipes", "Plan", "Groceries", "Settings"])
    }

    /// Owner 2026-12-10: the profile moved to its own last tab, called Settings, with the gear icon.
    @Test func settingsIsTheLastTabWithAGear() {
        #expect(AppTab.allCases.last == .settings)
        #expect(AppTab.settings.icon == "gearshape")
    }

    @Test func launchLandsOnDiscover() {
        #expect(AppTab.launchDefault == .discover)
    }

    @Test(arguments: [
        (Notification.Name.openDiscover, AppTab.discover),
        (.openRecipes, .recipes),
        (.openRecipe, .recipes),
        (.openGroceries, .groceries),
        (.openMealPlan, .plan),
    ])
    func navigationNotificationOpensItsTab(name: Notification.Name, tab: AppTab) {
        #expect(AppTab.destination(for: name) == tab)
    }

    /// `.openAddRecipe` opens the add sheet over the tab the cook is on (Plan's empty picker), not Recipes.
    @Test(arguments: [Notification.Name.cookingModeNextStep, .openAddRecipe, Notification.Name("Unrelated")])
    func otherNotificationsLeaveTheTabAlone(name: Notification.Name) {
        #expect(AppTab.destination(for: name) == nil)
    }

    @Test func everyTabHasAnIcon() {
        #expect(AppTab.allCases.allSatisfy { !$0.icon.isEmpty })
    }
}

@Suite struct AddRecipeOptionTests {

    /// Link and text go through the paste box at the top; these are the other ways in, in order.
    @Test func sheetOffersTheOtherWaysToAddInOrder() {
        #expect(AddRecipeOption.allCases == [.photo, .web, .otherApp, .manual])
    }

    /// The old Import tab's identifiers stay, so UI tests and screenshots keep finding each card.
    @Test func keepsImportIdentifiers() {
        #expect(AddRecipeOption.web.accessibilityID == "import.web")
        #expect(AddRecipeOption.photo.accessibilityID == "import.photo")
        #expect(AddRecipeOption.manual.accessibilityID == "import.wizard")
    }

    @Test func identifiersAndTitlesAreUnique() {
        let options = AddRecipeOption.allCases
        #expect(Set(options.map(\.accessibilityID)).count == options.count)
        #expect(Set(options.map(\.title)).count == options.count)
        #expect(options.allSatisfy { !$0.subtitle.isEmpty && !$0.icon.isEmpty })
    }
}

/// The "+" sheet's one paste box: links go to the link importer, everything else to the text reader.
@Suite struct AddRecipeInputTests {

    @Test(arguments: ["", "   ", "\n\n  \t"])
    func blankIsEmpty(raw: String) {
        #expect(AddRecipeInput.classify(raw) == .empty)
    }

    @Test(arguments: [
        ("https://www.bbcgoodfood.com/recipes/lemon-drizzle", "https://www.bbcgoodfood.com/recipes/lemon-drizzle"),
        ("  http://example.com/stew \n", "http://example.com/stew"),
        ("Made this last night!! https://cooking.example.org/pasta so good", "https://cooking.example.org/pasta"),
    ])
    func aLinkWithFewWordsIsALink(raw: String, expected: String) {
        #expect(AddRecipeInput.classify(raw) == .link(URL(string: expected) ?? URL(fileURLWithPath: "/")))
    }

    @Test func recipeTextIsText() {
        let raw = "Pancakes\n200 g flour\n2 eggs\n300 ml milk\nWhisk everything, then fry in a hot pan."
        #expect(AddRecipeInput.classify(raw) == .text(raw))
    }

    /// An Instagram-style caption with the recipe in it and a link at the end is read as the recipe text.
    @Test func longCaptionMentioningALinkIsText() {
        let raw = "Easy lemon cake: 200 g flour, 2 eggs, zest of two lemons, bake 30 min. More at https://example.com/cake"
        #expect(AddRecipeInput.classify(raw) == .text(raw))
    }

    @Test func textIsTrimmed() {
        #expect(AddRecipeInput.classify("  Nan's stew\nbeef, carrots  \n") == .text("Nan's stew\nbeef, carrots"))
    }

    @Test(arguments: ["ftp://example.com/recipe", "example dot com"])
    func nonWebLinksAreText(raw: String) {
        #expect(AddRecipeInput.classify(raw) == .text(raw))
    }
}

/// Add flow 2/3: a read link goes straight to the recipe screen unless the library already has that recipe.
@Suite struct AddRecipeLinkResultTests {

    @Test func newRecipeGoesStraightToReview() {
        #expect(AddRecipeLinkResult.decide(recipeName: "Lemon Cake", existingNames: ["Banana Bread"]) == .review)
    }

    @Test(arguments: ["lemon cake", "  Lemon   Cake ", "LEMON CAKE"])
    func sameNameIgnoringCaseAndSpacingAsksFirst(existing: String) {
        #expect(AddRecipeLinkResult.decide(recipeName: "Lemon Cake", existingNames: [existing]) == .duplicate)
    }

    @Test func unnamedRecipeIsNeverADuplicate() {
        #expect(AddRecipeLinkResult.decide(recipeName: "  ", existingNames: ["", "  "]) == .review)
    }

    @Test func emptyLibraryGoesStraightToReview() {
        #expect(AddRecipeLinkResult.decide(recipeName: "Lemon Cake", existingNames: []) == .review)
    }
}

@MainActor @Suite struct AddRecipeFlowSourceTests {

    @Test func sharedLinkIsReadAsLink() {
        guard case .link(let url) = AddRecipeImportFlow.Source.from("https://example.com/cake") else {
            Issue.record("Expected a link")
            return
        }
        #expect(url.host() == "example.com")
    }

    @Test func sharedCaptionIsReadAsText() {
        let caption = "Nan's lemon cake\n200 g flour\n2 eggs\nBake 30 minutes"
        guard case .text(let text) = AddRecipeImportFlow.Source.from(caption) else {
            Issue.record("Expected text")
            return
        }
        #expect(text == caption)
    }
}

/// Tester feedback 1: tapping a recipe's cuisine opens Recipes filtered to that cuisine.
@Suite struct RecipeBrowseRequestTests {

    private func recipe(_ name: String, cuisine: String?) -> RecipeModel {
        TestFixtures.recipe(name: name, prepTime: "10 min", cookingTime: "20 min", cuisine: cuisine)
    }

    @Test(arguments: [nil, "", "   ", "\n"] as [String?])
    func blankCuisineMakesNoRequest(cuisine: String?) {
        #expect(RecipeBrowseRequest(cuisine: cuisine) == nil)
    }

    @Test func survivesTheNotificationRoundTrip() {
        let request = RecipeBrowseRequest(cuisine: "Italian")
        let received = RecipeBrowseRequest(userInfo: request?.userInfo)
        #expect(received == request)
        #expect(received?.cuisine == "Italian")
    }

    @Test func plainOpenRecipesCarriesNoFilter() {
        #expect(RecipeBrowseRequest(userInfo: nil) == nil)
        #expect(RecipeBrowseRequest(userInfo: ["recipeId": "x"]) == nil)
    }

    @Test func cuisineIsTrimmed() {
        #expect(RecipeBrowseRequest(cuisine: "  Italian \n")?.cuisine == "Italian")
    }

    @Test func showsEveryRecipeOfThatCuisineWhateverTheSpelling() {
        let library = [recipe("Lasagne", cuisine: "Italian"), recipe("Risotto", cuisine: "italian "),
                       recipe("Tacos", cuisine: "Mexican"), recipe("Toast", cuisine: nil)]
        guard let request = RecipeBrowseRequest(cuisine: "Italian") else {
            Issue.record("Expected a request")
            return
        }
        let criteria = request.criteria(keepingSort: .nameAZ)
        #expect(criteria.apply(to: library).map { $0.name } == ["Lasagne", "Risotto"])
        #expect(criteria.activeCount == 1)
    }

    @Test func clearsOtherFiltersAndKeepsTheSort() {
        guard let request = RecipeBrowseRequest(cuisine: "Mexican") else {
            Issue.record("Expected a request")
            return
        }
        let criteria = request.criteria(keepingSort: .ratingHighLow)
        #expect(criteria.selectedCuisines == ["Mexican"])
        #expect(criteria.sortOrder == .ratingHighLow)
        #expect(criteria == RecipeFilterCriteria(selectedCuisines: ["Mexican"], sortOrder: .ratingHighLow))
    }
}

/// Siri / Shortcuts: "Open a Recipe" opens the page; "Start Cooking a Recipe" goes straight into cooking mode.
@Suite struct RecipeOpenRequestTests {

    private let id = UUID()

    @Test(arguments: [false, true])
    func survivesTheNotificationRoundTrip(startsCooking: Bool) {
        let request = RecipeOpenRequest(recipeId: id, startsCooking: startsCooking)
        #expect(RecipeOpenRequest(userInfo: request.userInfo) == request)
    }

    @Test func aPlainRecipeIdOpensThePageWithoutCooking() {
        let request = RecipeOpenRequest(userInfo: ["recipeId": id.uuidString])
        #expect(request == RecipeOpenRequest(recipeId: id, startsCooking: false))
    }

    @Test func noOrBadIdMakesNoRequest() {
        #expect(RecipeOpenRequest(userInfo: nil) == nil)
        #expect(RecipeOpenRequest(userInfo: ["recipeId": "not-a-uuid"]) == nil)
        #expect(RecipeOpenRequest(userInfo: ["startsCooking": "true"]) == nil)
    }

    @Test func siriSaysWhetherAnItemChangedGroceries() {
        #expect(AddToShoppingListIntent.reply(adding: "Onion", changed: true) == "Onion added to your groceries.")
        #expect(AddToShoppingListIntent.reply(adding: "Eggs", changed: false)
            == "Eggs already at the limit in your groceries.")
    }

    @Test func startCookingIntentStartsCooking() {
        #expect(StartCookingIntent.request(for: id) == RecipeOpenRequest(recipeId: id, startsCooking: true))
    }

    @Test func startCookingGoesAheadWhenNothingIsCooking() {
        #expect(StartCookingIntent.busyReply(starting: "Lasagne", whileCooking: nil) == nil)
    }

    @Test func startCookingSaysSoWhenThatRecipeIsAlreadyCooking() {
        #expect(StartCookingIntent.busyReply(starting: "Lasagne", whileCooking: "lasagne")
                == "You're already cooking lasagne.")
    }

    /// Same recipe by `nameKey`, and spoken without the stray newline a scraped name carries.
    @Test func startCookingKnowsTheSameRecipeDespiteSpacing() {
        #expect(StartCookingIntent.busyReply(starting: "Fish pie\n", whileCooking: "fish  pie\n")
                == "You're already cooking fish  pie.")
        #expect(StartCookingIntent.busyReply(starting: "Lasagne", whileCooking: "Dal\n")
                == "You're cooking Dal right now. Close it first, then ask again.")
    }

    @Test func voiceRepliesSpeakTheNameTrimmed() {
        #expect(OpenRecipeIntent.reply(opening: " Fish pie\n") == "Opening Fish pie.")
        #expect(StartCookingIntent.reply(starting: "Fish pie\n") == "Let's cook Fish pie.")
    }

    @Test func startCookingLeavesAnotherRecipeCookingAndSaysSo() {
        let reply = StartCookingIntent.busyReply(starting: "Lasagne", whileCooking: "Dal")
        #expect(reply == "You're cooking Dal right now. Close it first, then ask again.")
    }

    private static func recipe(_ name: String) -> RecipeModel {
        TestFixtures.recipe(
            name: name, prepTime: "5 min", cookingTime: "10 min",
            ingredients: TestFixtures.ingredients(["egg"]), instructions: ["Whisk"]
        )
    }

    /// A saved name with a stray newline (scraped titles) still answers "Open Fish pie" exactly.
    @Test func voiceFindsASavedNameWithATrailingNewline() {
        let recipes = [Self.recipe("Fish pie topping"), Self.recipe("Fish pie\n")]
        #expect(OpenRecipeIntent.recipe(named: "fish pie", in: recipes)?.name == "Fish pie\n")
    }

    @Test func voiceFallsBackToAPartOfTheName() {
        let recipes = [Self.recipe("Chicken soup"), Self.recipe("Dal")]
        #expect(OpenRecipeIntent.recipe(named: "chicken", in: recipes)?.name == "Chicken soup")
        #expect(OpenRecipeIntent.recipe(named: "Lasagne", in: recipes) == nil)
    }

    /// Siri answers with the recipe's current title: a rename synced while the app was closed reaches the plan only
    /// once ContentView mounts (`followRecipeNames`), so the intent reads the live recipe by id itself.
    @Test func whatsForDinnerSpeaksTheLiveRecipeName() {
        #expect(WhatsForDinnerIntent.dinnerName(planned: "Fish pie", live: "Smoked fish pie\n") == "Smoked fish pie")
    }

    /// The intent's wiring: the plan's recipe id is what's looked up, and its live title is what's spoken.
    @Test func whatsForDinnerLooksUpThePlannedRecipeById() {
        let plan = MealPlanModel(recipeId: id, recipeName: "Fish pie", date: Date(), mealTime: .dinner)
        let other = UUID()
        let titles = [id: "Smoked fish pie", other: "Dal"]
        #expect(WhatsForDinnerIntent.dinner(plan) { titles[$0] } == "Smoked fish pie")
        #expect(WhatsForDinnerIntent.dinner(plan) { _ in nil } == "Fish pie")
        #expect(WhatsForDinnerIntent.dinner(nil) { titles[$0] } == nil)
    }

    @Test func whatsForDinnerKeepsThePlannedNameWhenTheRecipeIsGoneOrBlank() {
        #expect(WhatsForDinnerIntent.dinnerName(planned: "Fish pie\n", live: nil) == "Fish pie")
        #expect(WhatsForDinnerIntent.dinnerName(planned: "Fish pie", live: "  \n") == "Fish pie")
    }

    @Test func whatsForDinnerReplies() {
        #expect(WhatsForDinnerIntent.reply(dinner: "Dal") == "Tonight's dinner is Dal.")
        #expect(WhatsForDinnerIntent.reply(dinner: nil)
            == "Nothing is planned for dinner tonight. Open RecipeFinder to add something.")
        #expect(WhatsForDinnerIntent.reply(dinner: " \n")
            == "Nothing is planned for dinner tonight. Open RecipeFinder to add something.")
    }

    @Test func openRecipeIntentOnlyOpensThePage() {
        #expect(OpenRecipeIntent.request(for: id) == RecipeOpenRequest(recipeId: id, startsCooking: false))
    }
}
