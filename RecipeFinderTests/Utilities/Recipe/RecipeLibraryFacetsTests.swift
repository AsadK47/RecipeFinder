import Testing
import Foundation
@testable import RecipeFinder

/// The filter sheet's courses, tags and cuisines, derived from the library.
@Suite struct RecipeLibraryFacetsTests {

    private static func recipe(_ category: String, tags: [String] = [], cuisine: String? = nil) -> RecipeModel {
        RecipeModel(
            name: category, category: category, difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: [], notes: "",
            tags: tags, cuisine: cuisine
        )
    }

    @Test func emptyLibraryHasNoChoices() {
        #expect(RecipeLibraryFacets(recipes: []) == RecipeLibraryFacets())
    }

    @Test func coursesAreKnownOnesSortedOnce() {
        let facets = RecipeLibraryFacets(recipes: [
            Self.recipe("Soup"), Self.recipe("Dinner"), Self.recipe("Breakfast"), Self.recipe("Soup"), Self.recipe("main")
        ])
        #expect(facets.categories == ["Breakfast", "Soup"])
    }

    @Test func tagsAreSortedOnce() {
        let facets = RecipeLibraryFacets(recipes: [
            Self.recipe("Main", tags: ["quick", "vegan"]), Self.recipe("Side", tags: ["quick", "Batch"])
        ])
        #expect(facets.tags == ["Batch", "quick", "vegan"])
    }

    /// One chip per tag whatever its spelling drift, like cuisines — else " vegan" and "vegan" show as two chips.
    @Test func tagsFollowTheFilterSpellingRules() {
        let facets = RecipeLibraryFacets(recipes: [
            Self.recipe("Main", tags: ["vegan", " Vegan\n", "  "]), Self.recipe("Side", tags: ["quick  dinner", "Quick dinner"])
        ])
        #expect(facets.tags == ["quick dinner", "vegan"])
    }

    /// Chips read A–Z whatever the case — else "Vegan" sorts before "apple" and capitalised tags jump the queue.
    @Test func tagsSortIgnoringCase() {
        let facets = RecipeLibraryFacets(recipes: [Self.recipe("Main", tags: ["Vegan", "apple", "Batch", "dinner"])])
        #expect(facets.tags == ["apple", "Batch", "dinner", "Vegan"])
    }

    /// Numbers in a tag sort by value, so "5-ingredient" comes before "10-ingredient".
    @Test func tagsSortNumbersByValue() {
        let facets = RecipeLibraryFacets(recipes: [Self.recipe("Main", tags: ["10-ingredient", "5-ingredient"])])
        #expect(facets.tags == ["5-ingredient", "10-ingredient"])
    }

    @Test func cuisinesSortIgnoringCase() {
        let recipes = [Self.recipe("Main", cuisine: "Thai"), Self.recipe("Main", cuisine: "indian"), Self.recipe("Main", cuisine: "Greek")]
        #expect(RecipeLibraryFacets(recipes: recipes).cuisines == ["Greek", "indian", "Thai"])
    }

    @Test func cuisinesFollowTheFilterSpellingRules() {
        let recipes = [
            Self.recipe("Main", cuisine: "Italian"), Self.recipe("Main", cuisine: " italian "),
            Self.recipe("Main", cuisine: "Thai"), Self.recipe("Main")
        ]
        #expect(RecipeLibraryFacets(recipes: recipes).cuisines == ["Italian", "Thai"])
    }

    @Test func cuisineChipsTidyInnerSpacing() {
        let recipes = [Self.recipe("Main", cuisine: "Middle  Eastern"), Self.recipe("Main", cuisine: "middle eastern")]
        #expect(RecipeLibraryFacets(recipes: recipes).cuisines == ["Middle Eastern"])
    }

    /// The filter sheet lists difficulty easiest first, the same list the recipe editor offers.
    @Test func difficultiesMatchTheEditorEasiestFirst() {
        #expect(RecipeLibraryFacets.difficulties == ["Basic", "Intermediate", "Expert"])
        #expect(RecipeLibraryFacets.difficulties == RecipeWizardBuilder.difficultyLevels)
    }

    /// Active filter chips list chosen difficulties easiest first, whatever order the set holds them in.
    @Test func chosenDifficultiesRunEasiestFirst() {
        #expect(RecipeLibraryFacets.orderedDifficulties(["Expert", "Basic", "Intermediate"]) == ["Basic", "Intermediate", "Expert"])
        #expect(RecipeLibraryFacets.orderedDifficulties(["Expert", "Basic"]) == ["Basic", "Expert"])
    }

    /// A difficulty the editor doesn't offer still gets a chip, after the known ones, so it can be removed.
    @Test func unknownChosenDifficultiesFollowSorted() {
        #expect(RecipeLibraryFacets.orderedDifficulties(["hard", "Basic", "Easy"]) == ["Basic", "Easy", "hard"])
    }

    @Test func noChosenDifficultiesGiveNoChips() {
        #expect(RecipeLibraryFacets.orderedDifficulties([]).isEmpty)
    }

    /// Active filter chips for courses, tags and cuisines read A–Z ignoring case, like the filter sheet — a `Set`'s
    /// own order can shuffle between renders.
    @Test func chosenNamesRunAToZIgnoringCase() {
        #expect(RecipeLibraryFacets.ordered(["Vegan", "apple", "Batch", "dinner", "10-min", "5-min"])
            == ["5-min", "10-min", "apple", "Batch", "dinner", "Vegan"])
    }

    /// Chosen diets follow the filter sheet's order, then any others A–Z, so each can still be removed.
    @Test func chosenDietsFollowTheSheetOrder() {
        #expect(RecipeLibraryFacets.ordered(["Vegan", "keto", "Vegetarian", "Halal"], by: RecipeFilterCriteria.dietaryFilterOptions)
            == ["Vegetarian", "Vegan", "Halal", "keto"])
    }

    @Test func noChosenNamesGiveNoChips() {
        #expect(RecipeLibraryFacets.ordered([]).isEmpty)
    }
}
