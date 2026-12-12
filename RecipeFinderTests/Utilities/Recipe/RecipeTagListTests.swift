import Testing
@testable import RecipeFinder

@Suite("RecipeTagList")
struct RecipeTagListTests {

    @Test("Adds a new tag, trimmed")
    func addsNewTagTrimmed() {
        #expect(RecipeTagList.adding("  Spicy \n", to: ["Vegan"]) == ["Vegan", "Spicy"])
    }

    @Test("Inner spacing is made one space")
    func collapsesInnerSpacing() {
        #expect(RecipeTagList.adding("Date   Night", to: []) == ["Date Night"])
    }

    @Test("A blank tag is not added", arguments: ["", "   ", "\n\t"])
    func blankNotAdded(input: String) {
        #expect(RecipeTagList.adding(input, to: ["Vegan"]) == nil)
    }

    @Test("A tag that differs only in case or spacing is not added twice",
          arguments: ["vegan", "VEGAN", " vegan ", "Vegan"])
    func sameNameNotAddedTwice(input: String) {
        #expect(RecipeTagList.adding(input, to: ["Vegan"]) == nil)
    }

    @Test("A suggestion already a tag in another case is hidden")
    func suggestionsHideSameName() {
        let shown = RecipeTagList.suggestions(["Quick", "Vegan", "Date Night"], excluding: ["vegan", " date  night"])
        #expect(shown == ["Quick"])
    }
}
