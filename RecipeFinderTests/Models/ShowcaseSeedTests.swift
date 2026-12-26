import Foundation
import Testing
@testable import RecipeFinder

/// `-seed-showcase` (App Store frames): the named recipes exist with a picture, and the week
/// Plan shows is full, with the first name tonight.
@MainActor @Suite struct ShowcaseSeedTests {
    private static let allNames = ShowcaseSeed.dinnerNames + ShowcaseSeed.cookbook.map(\.name)

    private func recipe(_ name: String) -> RecipeModel {
        TestFixtures.recipe(name: name, prepTime: "", cookingTime: "")
    }

    /// A renamed or removed bundled recipe would drop out of the frames quietly; this names it.
    @Test func everyShowcaseRecipeIsBundledWithAPicture() {
        let bundled = BundledRecipeCatalog.load()
        let byName = Dictionary(bundled.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        for name in Self.allNames {
            let found = byName[name]
            #expect(found != nil, "Not in the bundle: \(name)")
            if let found {
                #expect(BundledRecipeArt.availableIDs.contains(found.id.uuidString), "No picture: \(name)")
            }
        }
    }

    @Test func namesAreDistinctAndCookbookIsNotOnThePlan() {
        #expect(Set(Self.allNames).count == Self.allNames.count)
        #expect(ShowcaseSeed.dinnerNames.count >= ShowcaseSeed.plannedNights)
        #expect(ShowcaseSeed.plannedNights >= 5, "APP-STORE.md frame 3 needs 5+ nights")
        #expect(ShowcaseSeed.cookbook.count >= 4, "APP-STORE.md frame 6 needs 4+ pages")
        #expect(ShowcaseSeed.cookbook.allSatisfy { (1...5).contains($0.rating) && $0.daysAgo > 0 })
    }

    @Test func pickKeepsTheGivenOrderAndLeavesOutUnknownNames() {
        let library = ["B", "A", "C"].map(recipe)
        #expect(ShowcaseSeed.pick(["C", "Missing", "A"], from: library).map(\.name) == ["C", "A"])
    }

    @Test func dinnersFillConsecutiveNightsFromTonight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
        let library = ShowcaseSeed.dinnerNames.reversed().map(recipe)
        let plans = ShowcaseSeed.dinnerPlans(from: library, today: today, calendar: calendar)
        #expect(plans.count == ShowcaseSeed.plannedNights)
        #expect(plans.map(\.recipeName) == Array(ShowcaseSeed.dinnerNames.prefix(ShowcaseSeed.plannedNights)))
        #expect(plans.allSatisfy { $0.mealTime == .dinner })
        for (offset, plan) in plans.enumerated() {
            let expected = try #require(calendar.date(byAdding: .day, value: offset, to: today))
            #expect(calendar.isDate(plan.date, inSameDayAs: expected), "Night \(offset): \(plan.date)")
        }
        let ids = Dictionary(library.map { ($0.name, $0.id) }, uniquingKeysWith: { first, _ in first })
        #expect(plans.allSatisfy { ids[$0.recipeName] == $0.recipeId })
    }

    /// Plan shows Monday to Sunday, and a past day only as what was cooked: whatever day the frame is taken, every day
    /// of the week on screen has its dinner, tonight's is still the first name, and each dish shows once.
    @Test(arguments: 21...27)
    func theWeekOnScreenIsFullWhateverTheDay(dayOfMonth: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        // Monday 21 to Sunday 27 December 2026.
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: dayOfMonth, hour: 9)))
        let library = ShowcaseSeed.dinnerNames.map(recipe)
        let plans = ShowcaseSeed.dinnerPlans(from: library, today: today, calendar: calendar)

        let shown = plans.filter { $0.isShown(now: today, recipes: library, calendar: calendar) }
        let onScreen = PlanWeek.nights(weeksFromNow: 0, today: today, calendar: calendar).map { night in
            shown.filter { $0.isOn(night, calendar: calendar) }.map(\.recipeName)
        }
        #expect(onScreen.map(\.count) == Array(repeating: 1, count: 7))
        #expect(Set(onScreen.flatMap { $0 }).count == 7)
        let tonight = plans.filter { $0.isOn(today, calendar: calendar) }
        #expect(tonight.map(\.recipeName) == [ShowcaseSeed.dinnerNames[0]])
        // Groceries still buys for the seven nights ahead, and for them alone.
        #expect(plans.filter { !$0.isCompleted }.count == ShowcaseSeed.plannedNights)
        #expect(plans.allSatisfy { $0.isCompleted == ($0.date < today) })
    }

    /// A library that lacks some of the names plans the ones it has and leaves the last nights free.
    @Test(arguments: 0...3)
    func aShortLibraryPlansWhatItHas(count: Int) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        let sunday = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 9)))
        let library = ShowcaseSeed.dinnerNames.prefix(count).map(recipe)
        let plans = ShowcaseSeed.dinnerPlans(from: library, today: sunday, calendar: calendar)
        #expect(plans.filter { !$0.isCompleted }.map(\.recipeName) == library.map(\.name))
        #expect(plans.filter { $0.isCompleted }.count == (count == 0 ? 0 : 6))
    }

    /// Frame 4: three of the dinners measure garlic by the spoon and three by the clove, and it's one thing to buy.
    @Test func groceriesListGarlicOnce() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.filter { $0.name == "Garlic" } == [.init(name: "Garlic", quantity: 9, unit: "clove")])
    }

    /// Frame 4: one dinner needs a bunch of coriander, another handfuls and two some to serve, and it's one thing to buy.
    @Test func groceriesListFreshCorianderOnce() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.filter { $0.name == "Coriander" } == [.init(name: "Coriander", quantity: 2, unit: "bunch")])
    }

    /// Frame 4: two dinners count red bell peppers and one weighs them, and it's one thing to buy.
    @Test func groceriesListRedBellPepperOnce() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.filter { $0.name == "Red Bell Pepper" } == [.init(name: "Red Bell Pepper", quantity: 6, unit: "")])
    }

    /// Frame 4: one dinner wants a "bay leaf" and another "bay leaves" (2 for two, planned for four), one thing to buy.
    @Test func groceriesListBayLeavesOnce() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.filter { $0.name.hasPrefix("Bay ") } == [.init(name: "Bay Leaf", quantity: 5, unit: "")])
    }

    /// Frame 4: four dinners count onions of two sizes and one measures a third of a cup, and it's one thing to buy.
    @Test func groceriesListOnionsAndTomatoesWithoutTheirSize() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.filter { $0.name.hasSuffix("Onion") || $0.name.hasSuffix("Onions") } == [
            .init(name: "Onion", quantity: 8, unit: ""), .init(name: "Red Onion", quantity: 1, unit: ""),
        ])
        #expect(toBuy.filter { $0.name == "Tomato" } == [.init(name: "Tomato", quantity: 2, unit: "")])
    }

    /// Frame 4: Classic Beef Ragu measures its carrot by the cup, and shops sell whole ones.
    @Test func groceriesListACarrotNotACup() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.filter { $0.name.contains("Carrot") } == [.init(name: "Carrot", quantity: 1, unit: "")])
    }

    /// Classic Beef Ragu simmers with dried basil and finishes with fresh leaves: two things to buy, so both are listed,
    /// beside the green curry's Thai basil.
    @Test func groceriesListDriedAndFreshBasil() {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        #expect(toBuy.map(\.name).filter { $0.contains("Basil") }.sorted()
            == ["Basil Leaves", "Dried Basil", "Thai Basil Leaves"])
    }

    /// Frame 4: Classic Beef Ragu's tomatoes come in a can, so they're with the tins, not the fresh vegetables in view.
    @Test func groceriesListCannedTomatoesWithTheTins() throws {
        let library = BundledRecipeCatalog.load()
        let summary = WeekShoppingSummary(
            meals: ShowcaseSeed.dinnerPlans(from: library, today: Date()), recipes: library)
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates
        let tomatoes = try #require(toBuy.first { $0.name.hasSuffix("Whole Tomatoes") })
        #expect(tomatoes.name == "Canned Whole Tomatoes")
        #expect(CategoryClassifier.categorize(tomatoes.name, unit: tomatoes.unit) == "Canned & Jarred")
    }

    /// Frame 5 shows a timer running mid-recipe: the chosen step of tonight's dinner has a time in it and is neither
    /// the first nor the last step (the UI test steps to "Step 5 of 8").
    @Test func cookingFrameStepIsATimedMidRecipeStep() throws {
        let tonight = try #require(ShowcaseSeed.dinnerNames.first)
        let recipe = try #require(BundledRecipeCatalog.load().first { $0.name == tonight })
        let plan = CookingPlan(prePrep: recipe.prePrepInstructions, steps: recipe.instructions)
        let step = ShowcaseSeed.cookingFrameStep
        // testZZZZZZShowcaseFrames steps to the literal "Step 5 of 8"; change both together.
        #expect(step == 5)
        #expect(step > 1 && step < recipe.instructions.count, "Step \(step) of \(recipe.instructions.count)")
        let index = 1 + recipe.prePrepInstructions.count + step - 1
        try #require(plan.items.indices.contains(index))
        #expect(plan.positionDescription(at: index) == "Step 5 of 8")
        #expect((plan.timerMinutes(at: index) ?? 0) > 0, "No timer in: \(plan.items[index].displayText)")
    }
}

/// `-import-fixture` (App Store frame 1): any pasted link reads the local showcase page, which imports cleanly — a
/// name, amounts, times, steps and a bundled picture — and doesn't clash with a bundled recipe's name.
@MainActor @Suite struct ShowcaseImportFixtureTests {
    private func importFixture() async throws -> RecipeImportOutcome {
        let url = try #require(URL(string: ShowcaseImportFixture.pastedLink))
        return try await RecipeImportPipeline(fetcher: ShowcaseImportFixture.Fetcher()).fetchAndParse(from: url)
    }

    @Test func pageReadsAsACompleteRecipe() async throws {
        let outcome = try await importFixture()
        #expect(outcome.data.name == ShowcaseImportFixture.recipeName)
        #expect(outcome.data.rawIngredients.count >= 8)
        #expect(outcome.data.instructions.count >= 5)
        #expect(outcome.data.servings == 6)
        #expect(outcome.data.prepTimeMinutes == 20)
        #expect(outcome.data.cookTimeMinutes == 45)
    }

    /// The review screen shows no "We couldn't read this one well" banner and no section outlined.
    @Test func reviewOpensWithoutTheLowConfidenceBanner() async throws {
        let outcome = try await importFixture()
        var prefill = RecipeWizardView.PrefilledRecipeData(recipe: RecipeImportBuilder().build(from: outcome.data))
        prefill.sourceConfidence = outcome.confidence
        let assessment = ImportQuality.assess(prefill)
        #expect(!assessment.isLow, "score \(assessment.score)")
        #expect(assessment.missing.isEmpty, "missing \(assessment.missing)")
    }

    @Test func pictureIsABundledIllustration() async throws {
        let outcome = try await importFixture()
        #expect(BundledRecipeArt.fileURL(for: outcome.data.imageURL) != nil, "No file for \(outcome.data.imageURL ?? "nil")")
    }

    /// A bundled recipe of the same name would raise "Recipe Already Saved" over the frame.
    @Test func nameIsNotABundledRecipe() {
        let names = BundledRecipeCatalog.load().map(\.name)
        #expect(AddRecipeLinkResult.decide(recipeName: ShowcaseImportFixture.recipeName, existingNames: names) == .review)
    }

    @Test func anyLinkAnswersWithThePage() async throws {
        let url = try #require(URL(string: "https://example.org/anything"))
        let (data, response) = try await ShowcaseImportFixture.Fetcher().fetch(URLRequest(url: url))
        #expect(response.statusCode == 200)
        #expect(response.url == url)
        #expect(String(decoding: data, as: UTF8.self).contains(ShowcaseImportFixture.recipeName))
    }
}
