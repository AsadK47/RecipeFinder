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
