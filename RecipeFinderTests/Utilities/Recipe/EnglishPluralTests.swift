import Foundation
import Testing
@testable import RecipeFinder

@Suite("EnglishPlural")
struct EnglishPluralTests {

    @Test("A plural folds to its singular", arguments: [
        ("blueberries", "blueberry"), ("cherries", "cherry"), ("anchovies", "anchovy"),
        ("tomatoes", "tomato"), ("potatoes", "potato"),
        ("peaches", "peach"), ("radishes", "radish"), ("boxes", "box"), ("glasses", "glass"),
        ("leaves", "leaf"), ("loaves", "loaf"), ("halves", "half"),
        ("carrots", "carrot"), ("eggs", "egg"), ("cheeses", "cheese"), ("glazes", "glaze"),
        ("olives", "olive"), ("cloves", "clove"), ("chives", "chive"),
        ("cookies", "cookie"), ("brownies", "brownie"), ("blondies", "blondie"), ("quiches", "quiche"), ("sloes", "sloe"),
        ("ceviches", "ceviche"),
        ("pies", "pie"), ("chillies", "chilli"), ("chilies", "chili"), ("geese", "goose"),
    ])
    func foldsPlural(plural: String, singular: String) {
        #expect(EnglishPlural.singular(plural) == singular)
    }

    @Test("A word that only looks plural is left alone", arguments: [
        "hummus", "asparagus", "couscous", "molasses", "swiss", "glass", "watercress", "citrus", "series", "species",
        "haggis", "clafoutis",
    ])
    func keepsLookalikes(word: String) {
        #expect(EnglishPlural.singular(word) == word)
    }

    @Test("A singular and a short word are left alone", arguments: [
        "blueberry", "cheese", "leaf", "egg", "gas", "pea", "olive",
    ])
    func keepsSingulars(word: String) {
        #expect(EnglishPlural.singular(word) == word)
    }

    /// `IngredientWordMatcher` skips pairs with different first letters, and `CategoryClassifier`'s keyword index doesn't.
    @Test("A plural and its singular start with the same letter", arguments: [
        "leaves", "loaves", "halves", "knives", "shelves", "calves", "wolves", "geese", "mice", "teeth", "feet",
        "children", "chilies", "chillies", "fungi", "cacti", "cherries", "peaches", "cookies", "carrots",
    ])
    func keepsTheFirstLetter(word: String) {
        #expect(EnglishPlural.singular(word) != word)
        #expect(EnglishPlural.singular(word).first == word.first)
    }
}

@Suite("SpeedProbe", .serialized)
struct SpeedProbe {
    static let foods = ["carrots with olive oil and chicken", "1 pepper stuffed with rice", "smoked paprika", "plain flour sifted",
                        "romano peppers", "red lentils", "unsalted butter melted", "fresh basil leaves", "coconut milk", "beef mince"]
        .map { IngredientWordMatcher.words(in: $0) }

    static func measure(_ name: String, _ times: Int, _ work: @escaping @Sendable (Int) -> Void) async {
        for lanes in [1, 3] {
            let took = await ContinuousClock().measure {
                await withTaskGroup(of: Void.self) { group in
                    for _ in 0..<lanes { group.addTask { for i in 0..<times { work(i) } } }
                }
            }
            print("SPEEDPROBE \(name) lanes=\(lanes) each=\(times) took=\(took)")
        }
    }

    @Test func probe() async {
        for round in 1...3 {
            await Self.measure("scan-old r\(round)", 300) { _ = CategoryClassifier.probeOld(Self.foods[$0 % 10]) }
            await Self.measure("scan-new r\(round)", 300) { _ = CategoryClassifier.probeNew(Self.foods[$0 % 10]) }
            await Self.measure("matches-old r\(round)", 20_000) { _ = OldWordMatcher.matches(textWords: Self.foods[$0 % 10], keyword: "olive oil") }
            await Self.measure("matches-new r\(round)", 20_000) { _ = IngredientWordMatcher.matches(textWords: Self.foods[$0 % 10], keyword: "olive oil") }
            let pattern = #"(?<!\b(red|stinky)[\s-]{1,2})\b(soy)?bean[\s-]*curds?\b(?![\s-]+(sheet|stick|skin|knot|roll)s?\b)"#
            await Self.measure("regex-string r\(round)", 2_000) { _ in
                _ = "carrots with olive oil".replacingOccurrences(of: pattern, with: "tofu", options: .regularExpression)
            }
            await Self.measure("regex-compile r\(round)", 2_000) { _ in _ = try? NSRegularExpression(pattern: pattern) }
        }
        #expect(Self.foods.allSatisfy { CategoryClassifier.probeOld($0) == CategoryClassifier.probeNew($0) })
    }
}
