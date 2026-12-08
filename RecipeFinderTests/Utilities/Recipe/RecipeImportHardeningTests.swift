import Testing
import Foundation
@testable import RecipeFinder

/// Import hardening regressions: short instruction steps must survive JSON-LD parsing, and text-heuristic
/// servings must reject implausible values. (New tests use Swift Testing per repo convention.)
@Suite struct RecipeImportHardeningTests {

    private func jsonLD(instructions: [String]) -> String {
        let steps = instructions.map { "{\"@type\":\"HowToStep\",\"text\":\"\($0)\"}" }.joined(separator: ", ")
        return """
        <html><head>
        <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "Recipe",
          "name": "Short Steps",
          "recipeIngredient": ["1 cup flour", "2 eggs"],
          "recipeInstructions": [\(steps)]
        }
        </script>
        </head><body></body></html>
        """
    }

    @Test("Short instruction steps are kept, not dropped as noise")
    func shortStepsSurvive() {
        let result = RecipeParser.parse(html: jsonLD(instructions: ["Serve hot.", "Stir.", "Rest for ten minutes before slicing."]))
        #expect(result.instructions == ["Serve hot.", "Stir.", "Rest for ten minutes before slicing."])
    }

    @Test("Implausible text-heuristic servings are rejected", arguments: [
        ("Serves: 0", Int?.none),
        ("Makes 999999 servings", Int?.none),
        ("Serves: 4", Int?.some(4)),
        ("Servings: 12", Int?.some(12)),
    ])
    func servingsBounds(text: String, expected: Int?) {
        #expect(RecipeParser.extractServings(from: text) == expected)
    }

    @Test("Table and definition cells don't glue into the next cell's text", arguments: [
        ("<dl><dt>Prep time</dt><dd>20 mins</dd><dt>Cook time</dt><dd>1 hour</dd></dl>", "Prep time 20 mins\nCook time 1 hour"),
        ("<table><tr><th>Amount</th><th>Ingredient</th></tr><tr><td>200g</td><td>flour</td></tr></table>",
         "Amount Ingredient\n200g flour"),
        ("<TABLE><TR><TD>2 tbsp</TD><TD>oil</TD></TR></TABLE>", "2 tbsp oil"),
        // A term/definition pair is one line, so an amount stays with its ingredient (challenger 2026-12-08).
        ("<dl><dt>200g</dt><dd>plain flour</dd><dt>2</dt><dd>eggs</dd></dl>", "200g plain flour\n2 eggs"),
    ])
    func cellsKeepABreak(html: String, expected: String) {
        #expect(RecipeParser.cleanHTML(html) == expected)
    }

    @Test("A yield cell keeps its number apart from the next cell's time", arguments: [
        "<table><tr><td>Serves</td><td>4</td><td>20 mins</td></tr></table>",
        "<dl><dd>Serves 4</dd><dd>20 mins</dd></dl>",
        // Glued, "Serves42" is a plausible yield, so this one fails on a revert without the 1–100 bound's help.
        "<table><tr><td>Serves</td><td>4</td><td>2 hours</td></tr></table>",
    ])
    func yieldCellStaysApart(html: String) {
        #expect(RecipeParser.extractServings(from: RecipeParser.cleanHTML(html)) == 4)
    }

    @Test("A definition term keeps its value on its line for label readers", arguments: [
        "<dl><dt>Difficulty</dt><dd>Easy</dd></dl>",
        "<dl>\n<dt>Difficulty:</dt>\n<dd>Easy</dd>\n<dt>Serves</dt>\n<dd>4</dd>\n</dl>",
    ])
    func definitionTermKeepsItsValue(html: String) {
        #expect(RecipeParser.extractDifficulty(from: RecipeParser.cleanHTML(html)) == Difficulty.basic.rawValue)
    }
}
