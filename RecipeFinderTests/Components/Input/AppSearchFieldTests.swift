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

    @Test("Every pasted newline is stripped", arguments: ["egg\nfried rice", "egg\r\nfried rice\n", "\n"])
    func pastedNewlines(input: String) {
        let result = AppSearchField.takingReturn(from: input)
        let hasNewline = result.text.contains { $0.isNewline }
        #expect(!hasNewline)
        #expect(result.submitted)
    }

    @Test("Empty text is not submitted")
    func empty() {
        let result = AppSearchField.takingReturn(from: "")
        #expect(result.text.isEmpty)
        #expect(!result.submitted)
    }
}
