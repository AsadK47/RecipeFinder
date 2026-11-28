import Testing
@testable import RecipeFinder

@Suite("Legal document dates")
struct LegalDocumentTests {

    /// Each page shows the day its own text last changed (git log of the view file), not the other document's.
    @Test(arguments: [
        (LegalDocument.privacyPolicy, "28 November 2026"),
        (LegalDocument.termsOfService, "15 November 2026"),
    ])
    func showsTheDayItsOwnTextLastChanged(document: LegalDocument, expected: String) {
        #expect(document.lastUpdated == expected)
    }
}
