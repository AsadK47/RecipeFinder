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

    @Test("Shown tags keep one per name, tidied, first spelling wins")
    func shownDedupesByNameKey() {
        let shown = RecipeTagList.shown(["Vegan", "Vegan", " vegan ", "", "  ", "Date   Night", "Spicy"])
        #expect(shown == ["Vegan", "Date Night", "Spicy"])
    }

    @Test("Shown tags are empty for no tags")
    func shownEmpty() {
        #expect(RecipeTagList.shown([]).isEmpty)
    }

    @Test("Removing a tag removes every twin of its name and keeps the rest")
    func removingDropsTwins() {
        let left = RecipeTagList.removing("Vegan", from: ["Vegan", "Spicy", " vegan", "VEGAN"])
        #expect(left == ["Spicy"])
    }

    @Test("Removing a tag that is not there changes nothing")
    func removingAbsentTag() {
        #expect(RecipeTagList.removing("Quick", from: ["Vegan", "Spicy"]) == ["Vegan", "Spicy"])
    }

    @MainActor
    @Test("A tag row shows each name once, so twins get no duplicate ids")
    func tagRowDedupes() {
        let row = TagRowView(tags: ["Vegan", "vegan", " Vegan ", "  ", "Spicy"])
        #expect(row.visibleTags == ["Vegan", "Spicy"])
        #expect(row.hiddenCount == 0)
    }

    @MainActor
    @Test("A tag row counts hidden tags after removing twins")
    func tagRowHiddenCountAfterDedupe() {
        let row = TagRowView(tags: ["A", "a", "B", "C", "D"], maxVisible: 2)
        #expect(row.visibleTags == ["A", "B"])
        #expect(row.hiddenCount == 2)
    }
}
