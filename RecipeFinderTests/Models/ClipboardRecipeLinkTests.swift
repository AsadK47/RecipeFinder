import Testing
import Foundation
@testable import RecipeFinder

/// The "+" sheet's paste box: which pasted link goes to the importer.
@Suite struct ClipboardRecipeLinkTests {

    @Test(arguments: [
        ("https://www.bbcgoodfood.com/recipes/lemon-drizzle", "https://www.bbcgoodfood.com/recipes/lemon-drizzle"),
        ("  http://example.com/stew  \n", "http://example.com/stew"),
        ("Made this last night!! https://cooking.example.org/pasta?x=1 so good", "https://cooking.example.org/pasta?x=1"),
        ("Try it (https://example.com/curry).", "https://example.com/curry"),
        ("HTTPS://EXAMPLE.COM/Soup", "HTTPS://EXAMPLE.COM/Soup"),
    ])
    func findsTheWebLinkInPastedText(pasted: String, expected: String) {
        #expect(ClipboardRecipeLink.url(in: [pasted])?.absoluteString == expected)
    }

    @Test(arguments: [
        "",
        "just some text about dinner",
        "ftp://example.com/recipe",
        "mailto:someone@example.com",
        "https://",
        "file:///Users/me/recipe.txt",
    ])
    func ignoresTextWithoutAWebLink(pasted: String) {
        #expect(ClipboardRecipeLink.url(in: [pasted]) == nil)
    }

    @Test func takesTheFirstLinkAcrossPastedItems() {
        let url = ClipboardRecipeLink.url(in: ["no link here", "https://a.example.com/1 https://b.example.com/2"])
        #expect(url?.absoluteString == "https://a.example.com/1")
    }

    @Test func noPastedItemsMeansNoLink() {
        #expect(ClipboardRecipeLink.url(in: []) == nil)
    }
}
