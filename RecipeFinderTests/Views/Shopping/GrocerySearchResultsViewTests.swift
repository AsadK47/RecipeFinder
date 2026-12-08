import Testing
import SwiftUI
import ViewInspector
@testable import RecipeFinder

/// Fast render-logic tests for the Groceries suggestions view using ViewInspector — proves the feature the
/// slow (flaky) `testGroceriesSearchResultsPassesAudit` UI test relies on, without a simulator. ViewInspector
/// tests "view is a function of its state"; presentation-timing races stay in the XCUITest/logic suites.
@MainActor
@Suite struct GrocerySearchResultsViewTests {

    private func make(
        searchText: String, results: [String], listName: String = "groceries",
        isAdded: @escaping (String) -> Bool = { _ in false }, onAdd: @escaping (String) -> Void = { _ in }
    ) -> GrocerySearchResultsView {
        let suggestions = GrocerySuggestions.make(query: searchText, search: { _ in results })
        return GrocerySearchResultsView(
            suggestions: suggestions,
            listName: listName,
            addedKeys: GrocerySuggestions.addedKeys(suggestions.rows.map(\.name).filter(isAdded)),
            onAdd: onAdd
        )
    }

    /// At home adds to the kitchen, so VoiceOver must say so rather than "groceries".
    @Test(arguments: [("groceries", false, "Add to groceries"), ("kitchen", false, "Add to kitchen"),
                      ("kitchen", true, "Already in kitchen")])
    func addButtonNamesTheListItAddsTo(listName: String, added: Bool, label: String) throws {
        let view = try make(searchText: "Apple", results: ["Apple"], listName: listName, isAdded: { _ in added })
            .inspect()
        let button = try view.find(ViewType.Button.self)
        #expect(try button.accessibilityLabel().string() == label)
    }

    @Test("Renders the suggestions header and a row per match")
    func rendersHeaderAndRows() throws {
        let view = try make(searchText: "Ap", results: ["Apple", "Apricot"]).inspect()
        _ = try view.find(text: "Suggested Ingredients")
        _ = try view.find(text: "Apple")
        _ = try view.find(text: "Apricot")
        // A novel (non-matching) query also offers a free-text "Add" row.
        _ = try view.find(text: "Add \"Ap\"")
    }

    @Test("No free-text add row when the query exactly matches a suggestion")
    func noFreeTextRowOnExactMatch() throws {
        let view = try make(searchText: "Apple", results: ["Apple"]).inspect()
        _ = try view.find(text: "Apple")
        #expect(throws: (any Error).self) { try view.find(text: "Add \"Apple\"") }
    }

    @Test("Tapping a suggestion's Add button reports it to the handler")
    func addButtonInvokesHandler() throws {
        var added: String?
        // Exact-match query ⇒ only the single result row renders, so there's exactly one Add button to tap.
        let view = try make(searchText: "Apple", results: ["Apple"], onAdd: { added = $0 }).inspect()
        try view.find(ViewType.Button.self).tap()
        #expect(added == "Apple")
    }

    /// The ✓ sits in the Add pill's own slot (pill hidden), so adding doesn't change the button's width and shift
    /// the row's text (challenger 2026-12-04: a 46 pt pill vs a fixed 52 pt ✓).
    @Test("Added and not-added rows keep the Add pill's width", arguments: [false, true])
    func addedKeepsThePillSlot(added: Bool) throws {
        let view = try make(searchText: "Apple", results: ["Apple"], isAdded: { _ in added }).inspect()
        // The stack whose first layer is the pill: the ✓ must be another layer of it, not a sibling beside it.
        let slot = try view.find(ViewType.ZStack.self) { stack in
            _ = try stack.view(PrimaryButtonLabel.self, 0)
            return true
        }
        #expect(try slot.view(PrimaryButtonLabel.self, 0).opacity() == (added ? 0 : 1))
        // The pill draws no image, so any image in the slot is the ✓.
        let tick = try? slot.find(ViewType.Image.self)
        #expect((tick != nil) == added)
    }
}
