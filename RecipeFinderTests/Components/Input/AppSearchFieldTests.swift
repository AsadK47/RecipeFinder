import Testing
@testable import RecipeFinder

/// At accessibility sizes `AppSearchField` wraps (`axis: .vertical`), where Return types a newline; `takingReturn`
/// turns that newline back into a submit.
@Suite("Search field Return")
struct AppSearchFieldTests {

    @Test("Text without a newline is left alone and not submitted")
    func plainText() {
        let result = AppSearchField.takingReturn(from: "chicken curry")
        #expect(result.text == "chicken curry")
        #expect(!result.submitted)
    }

    @Test("Return at the end submits and is stripped")
    func trailingReturn() {
        let result = AppSearchField.takingReturn(from: "rice\n")
        #expect(result.text == "rice")
        #expect(result.submitted)
    }

    @Test("A pasted line break becomes a space and does not submit", arguments: [
        ("eggs\nmilk", "eggs milk"), ("eggs\r\nmilk", "eggs milk"), ("eggs\n\nmilk", "eggs milk")
    ])
    func pastedInnerNewlines(input: String, expected: String) {
        let result = AppSearchField.takingReturn(from: input)
        #expect(result.text == expected)
        #expect(!result.submitted)
    }

    @Test("A paste ending in a newline keeps its words apart and submits")
    func pastedTrailingNewline() {
        let result = AppSearchField.takingReturn(from: "egg\r\nfried rice\n")
        #expect(result.text == "egg fried rice")
        #expect(result.submitted)
    }

    @Test("A lone Return submits empty text")
    func loneReturn() {
        let result = AppSearchField.takingReturn(from: "\n")
        #expect(result.text.isEmpty)
        #expect(result.submitted)
    }

    @Test("Empty text is not submitted")
    func empty() {
        let result = AppSearchField.takingReturn(from: "")
        #expect(result.text.isEmpty)
        #expect(!result.submitted)
    }
}
