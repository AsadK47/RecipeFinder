import Testing
@testable import RecipeFinder

/// Guards ingredient-name sanitisation: the amount/unit and prep notes must never bleed into the displayed name,
/// and prep notes must not repeat a phrase alongside its own keyword ("cut, cut into cubes"). Inputs are `.capitalized`
/// to mirror `Ingredient.name`, which is what the formatter actually receives.
@Suite("IngredientNameFormatter sanitisation")
struct IngredientNameFormatterTests {

    @Test("Main name drops leading amount+unit and bare counts", arguments: [
        ("050 g chicken breast, cut into cubes, cut", "Chicken Breast"),
        ("1 chicken breast, cut into cubes", "Chicken Breast"),
        ("2-3 eggs, beaten", "Eggs"),
        ("1/4 tsp kosher salt", "Kosher Salt"),
        ("2 cups all-purpose flour, sifted", "All-Purpose Flour"),
        ("boneless skinless chicken thighs", "Chicken Thighs"),
    ])
    func mainName(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    /// The first comma can follow a descriptor rather than the food; an empty name never reaches Groceries.
    @Test("A name that opens with descriptors and a comma keeps its food", arguments: [
        ("skinless, boneless chicken thighs, cut into bite-sized pieces", "Chicken Thighs"),
        ("1.5 lbs boneless, skinless chicken breasts", "Chicken Breasts"),
        ("fresh, chopped, coriander", "Coriander"),
        ("chicken breast, boneless, skinless", "Chicken Breast"),
    ])
    func descriptorFirstNamesKeepTheirFood(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    /// Every unit spelling in `UnitConversion.unitSynonyms` comes off after a leading amount, not just a short list.
    @Test("Main name drops any unit spelling after a leading amount", arguments: [
        ("2 tablespoons olive oil", "Olive Oil"),
        ("3 cloves garlic, minced", "Garlic"),
        ("500 grams beef mince", "Beef Mince"),
        ("1 litre chicken stock", "Chicken Stock"),
        ("2 tins chickpeas, drained", "Chickpeas"),
        ("1 pinch sea salt", "Sea Salt"),
        ("1 tbsp. honey", "Honey"),
        ("2 fl oz double cream", "Double Cream"),
        ("1 pound potatoes", "Potatoes"),
        ("1 can (400g) chopped tomatoes", "Tomatoes"),
        ("2 tins (400g each) chickpeas, drained", "Chickpeas"),
        ("6 cloves (whole)", "Cloves"),
        ("400 g (14 oz) tomatoes", "Tomatoes"),
    ])
    func mainNameUnitSpellings(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    /// A unit word inside the name, or one that is only the start of a word ("l" in "lemons"), stays.
    @Test("Main name keeps unit-like words that are part of the food", arguments: [
        ("2 lemons", "Lemons"),
        ("1 cinnamon stick", "Cinnamon Stick"),
        ("1 green pepper", "Green Pepper"),
        ("garlic cloves", "Garlic Cloves"),
    ])
    func mainNameKeepsFoodWords(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("Prep notes de-duplicate and never repeat a phrase with its own keyword", arguments: [
        ("050 g chicken breast, cut into cubes, cut", "cut into cubes"),
        ("red pepper, cut into small cubes, cut", "cut into small cubes"),
        ("2-3 eggs, beaten", "beaten"),
        ("boneless skinless chicken thighs", "boneless, skinless"),
    ])
    func prepNotes(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractPreparationNotes(input.capitalized) == expected)
    }

    @Test("No prep notes when the name has none")
    func noPrep() {
        #expect(IngredientNameFormatter.extractPreparationNotes("Kosher Salt") == nil)
    }

    @Test("Match key is the lowercased main name, so decorated and plain names compare equal", arguments: [
        ("Fresh Basil", "basil"),
        ("  Chicken   Breast, diced ", "chicken breast"),
        ("2 Large Eggs (Room Temperature)", "large eggs"),
    ])
    func matchKey(input: String, expected: String) {
        #expect(IngredientNameFormatter.matchKey(input) == expected)
    }
}
