import Foundation
import Testing
@testable import RecipeFinder

/// `-seed-showcase` (App Store frames): the named recipes exist with a picture, and the week starts tonight.
@MainActor @Suite struct ShowcaseSeedTests {
    private static let allNames = ShowcaseSeed.dinnerNames + ShowcaseSeed.cookbook.map(\.name)

    private func recipe(_ name: String) -> RecipeModel {
        RecipeModel(name: name, category: "Main", difficulty: "Basic", prepTime: "", cookingTime: "", baseServings: 2,
                    ingredients: [], prePrepInstructions: [], instructions: [], notes: "")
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
        #expect(ShowcaseSeed.groceryRecipeCount >= 3, "APP-STORE.md frame 4 needs 3+ recipes")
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

    @Test func groceriesComeFromTheFirstPlannedDinners() {
        let library = ShowcaseSeed.dinnerNames.map(recipe)
        #expect(ShowcaseSeed.groceryRecipes(from: library).map(\.name)
                == Array(ShowcaseSeed.dinnerNames.prefix(ShowcaseSeed.groceryRecipeCount)))
    }
}
