import Testing
import SwiftUI
import ViewInspector
@testable import RecipeFinder

/// Notes section body: imported recipes link back to the original page; hand-written ones show no link.
@MainActor @Suite struct RecipeNotesContentTests {
    @Test func importedRecipeShowsViewOriginal() throws {
        let url = try #require(URL(string: "https://example.com/stew"))
        let view = try RecipeNotesContent(notes: "Serve hot.", originalURL: url).inspect()
        _ = try view.find(ViewType.Link.self)
    }

    @Test func noURLShowsNoLink() throws {
        let view = try RecipeNotesContent(notes: "Serve hot.", originalURL: nil).inspect()
        #expect(throws: (any Error).self) { try view.find(ViewType.Link.self) }
    }

    @Test func urlOnlyStillShowsTheLink() throws {
        let url = try #require(URL(string: "https://example.com/stew"))
        let view = try RecipeNotesContent(notes: "", originalURL: url).inspect()
        _ = try view.find(ViewType.Link.self)
    }
}
