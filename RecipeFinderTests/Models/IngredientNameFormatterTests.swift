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

    @Test("How a food fills its cup isn't its name", arguments: [
        ("packed brown sugar", "Brown Sugar"),
        ("1 cup firmly packed brown sugar", "Brown Sugar"),
        ("lightly-packed fresh mint leaves", "Mint Leaves"),
        ("packed and chopped parsley", "Parsley"),
        ("slightly softened butter", "Butter"),
        ("lightly salted butter", "Lightly Salted Butter"),
        ("oil-packed tuna", "Oil-Packed Tuna"),
        ("packed in oil", "Packed In Oil"),
        ("packed cup basil leaves", "Packed Cup Basil Leaves"),
        ("packed tablespoons brown sugar", "Packed Tablespoons Brown Sugar"),
        ("packed with oil tuna", "Packed With Oil Tuna"),
        ("packed down brown sugar", "Packed Down Brown Sugar"),
    ])
    func packingIsNotTheName(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("How finely a food is cut isn't its name", arguments: [
        ("finely chopped onion", "Onion"),
        ("very finely chopped fresh parsley", "Parsley"),
        ("Roughly-chopped walnuts", "Walnuts"),
        ("thinly sliced/diced carrots", "Carrots"),
        ("peeled and coarsely grated ginger", "Ginger"),
        ("fresh, finely chopped basil", "Basil"),
        ("lightly beaten eggs", "Eggs"),
        ("lightly salted butter", "Lightly Salted Butter"),
        ("finely ground almonds", "Finely Ground Almonds"),
        ("freshly ground black pepper", "Freshly Ground Black Pepper"),
        ("freshly squeezed lemon juice", "Freshly Squeezed Lemon Juice"),
        ("very cold water", "Very Cold Water"),
        ("finely - chopped onion", "Onion"),
        ("finely sliced/smoked salmon", "Finely Sliced/Smoked Salmon"),
        ("fresh-frozen peas", "Fresh-Frozen Peas"),
        ("finely minced beef", "Finely Minced Beef"),
    ])
    func howFinelyIsNotTheName(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    /// Groceries lists a name with no food as written ("Frozen, thawed"), so a note must not stand in for one.
    @Test("A note left after the descriptors is not the food", arguments: [
        "frozen, thawed", "canned, drained and rinsed", "fresh, to taste", "boneless, cut into chunks",
        "fresh, finely chopped", "frozen, thawed (optional)", "canned, rinsed under cold water",
        "frozen, partially thawed", "canned, undrained", "frozen, room temperature", "fresh, torn",
    ])
    func aNoteIsNoFood(input: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized).isEmpty)
    }

    @Test("The food is found past a note or a joining word", arguments: [
        ("canned, drained, chickpeas", "Chickpeas"),
        ("peeled and deveined, prawns", "Prawns"),
        ("fresh or dried white noodles, medium thickness", "White Noodles"),
        ("fresh, or frozen peas", "Peas"),
        ("skinless and boneless chicken thighs", "Chicken Thighs"),
        ("bone-in, skin-on chicken thighs", "Skin-On Chicken Thighs"),
        ("bone in, skin on chicken thighs", "Skin On Chicken Thighs"),
        ("bone-in/skin-on, chicken thighs", "Chicken Thighs"),
        ("skin-on, bone-in, chicken breasts", "Chicken Breasts"),
        ("bone-in, cut up, skinless chicken, cleaned", "Chicken"),
        ("skin on, chicken thighs", "Chicken Thighs"),
        ("bone-in + skin-on, chicken", "Chicken"),
        ("skin-on&bone-in, chicken", "Chicken"),
    ])
    func foodPastANoteIsFound(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    /// A bracket ends the name only once a food stands before it; "fresh (or frozen) peas" has its food behind it.
    @Test("The food is found behind a bracket that follows descriptors alone", arguments: [
        ("fresh (or frozen) peas", "Peas"),
        ("200 g fresh (or frozen) peas, thawed", "Peas"),
        ("fresh (or frozen), chopped spinach", "Spinach"),
        ("fresh (or frozen) peas (thawed)", "Peas"),
        ("boneless (skinless) (about 4) chicken thighs", "Chicken Thighs"),
        ("fresh (or frozen (thawed)) peas", "Peas"),
        ("canned, drained (400 g) chickpeas", "Chickpeas"),
        ("canned (in juice) pineapple", "Pineapple"),
        ("1 can (400g) chopped tomatoes (drained)", "Tomatoes"),
        ("2 cups (250g) all-purpose (plain) flour", "Flour"),
        ("1 can (400g) whole (peeled) tomatoes", "Tomatoes"),
    ])
    func foodBehindABracketIsFound(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("A bracket after the food still ends the name", arguments: [
        ("fresh peas (or frozen) thawed", "Peas"),
        ("salt (sea) and pepper", "Salt"),
        ("fresh basil (or parsley) leaves (chopped)", "Basil"),
        ("3 cloves (about 1 tbsp) (minced)", "Cloves"),
        ("chicken (boneless", "Chicken"),
        ("2 tins (400g (14oz) tomatoes", "Tomatoes"),
    ])
    func aBracketAfterTheFoodEndsTheName(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("A note behind a bracket is not the food", arguments: [
        "frozen (thawed) for 2 hours", "fresh (or frozen), to taste", "frozen (thawed) and drained", "fresh (or frozen",
        "frozen (thawed) before using",
    ])
    func aNoteBehindABracketIsNoFood(input: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized).isEmpty)
    }

    /// Groceries then lists the line as written, so the coriander isn't lost.
    @Test("A food inside the bracket is not replaced by the word behind it", arguments: [
        "fresh (coriander) leaves", "grated (parmesan) extra", "minced (beef) 500 g",
    ])
    func aFoodInsideABracketGivesNoName(input: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized).isEmpty)
    }

    /// "in" and "without" open a note, but the food can follow what the tin holds or leaves out.
    @Test("The food is found behind what it's packed in or without", arguments: [
        ("canned, in juice pineapple", "Pineapple"),
        ("canned, in its own juice pineapple (400 g)", "Pineapple"),
        ("canned, in 100% juice pineapple", "Pineapple"),
        ("canned, low sodium in water tuna", "Tuna"),
        ("canned, in olive oil sardines, drained", "Sardines"),
        ("canned, in oil or brine tuna", "Tuna"),
        ("canned, in juice sliced peaches", "Peaches"),
        ("canned, without added salt chickpeas", "Chickpeas"),
        ("canned, without skin or bones salmon", "Salmon"),
        ("canned, without sugar added, peaches", "Peaches"),
        ("canned, in oil flaked, tuna", "Tuna"),
        ("canned, in water solid (5 oz) tuna", "Tuna"),
        ("canned, in juice whole (400g) tomatoes", "Tomatoes"),
        ("canned, in heavy syrup peaches", "Peaches"),
        ("canned, in light syrup pears", "Pears"),
        ("canned, in natural fruit juice mango", "Mango"),
        ("canned, in spring water tuna", "Tuna"),
        ("canned, in sunflower oil tuna", "Tuna"),
        ("canned, in vegetable oil sardines", "Sardines"),
        ("canned, without added sugar peaches", "Peaches"),
        ("frozen, without stones cherries", "Cherries"),
        ("canned, in water water chestnuts", "Water Chestnuts"),
        ("frozen, without salt sugar snap peas", "Sugar Snap Peas"),
        ("canned, in oil or brine salt cod", "Salt Cod"),
        ("canned, in salt water tuna", "Tuna"),
        ("canned, in light sugar syrup peaches", "Peaches"),
        ("canned, in salt water water chestnuts", "Water Chestnuts"),
        ("canned, in water lightly salted peanuts", "Lightly Salted Peanuts"),
        ("canned, in juice  pineapple", "Pineapple"),
        ("canned, in water salt tuna", "Tuna"),
        ("canned, in spring water olive oil tuna", "Tuna"),
        ("canned, in fruit juice light syrup peaches", "Peaches"),
        ("canned, without skin bones salmon", "Salmon"),
        ("canned, in oil brine or water tuna", "Tuna"),
        ("canned, in water added salt chickpeas", "Chickpeas"),
        ("canned, in salt brine olives", "Olives"),
        ("canned, without salt water chestnuts", "Water Chestnuts"),
        ("canned, without sugar added water chestnuts", "Water Chestnuts"),
        ("canned, in water water chestnut slices", "Water Chestnut Slices"),
        ("frozen, without salt sugar snaps", "Sugar Snaps"),
        ("canned, in salt water spinach", "Spinach"),
        ("canned, in water chestnuts", "Chestnuts"),
    ])
    func foodBehindAPackingNoteIsFound(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("A packing note with no food behind it gives no name", arguments: [
        "canned, in juice", "canned, in water or broth", "canned, in light coconut milk", "canned, in juice reserved",
        "canned, in juice, reserved", "canned, in water unsalted", "canned, in juice, unsweetened",
        "canned, in water no salt added", "canned, in water 400 g", "canned, in water for 10 minutes",
        "canned, in oil of choice", "frozen, in water bath", "canned, in water & vinegar", "fresh, without stems",
        "canned, without salt added", "canned, in juice preferably", "cooked, in oil over medium heat",
        "canned, in juice rather than syrup", "canned, in juice instead of syrup", "canned, in water lightly salted",
        "canned, in juice lightly sweetened", "cooked, in water till tender", "canned, in water salt added",
        "canned, in water salt", "canned, in water natural juice", "canned, in water light",
        "canned, in water salt and vinegar", "canned, in water salt to taste", "cooked, in water salt until tender",
        "frozen, without salt sugar or preservatives", "cooked, in water oil for frying", "canned, in water no salt",
        "cooked, in water til tender", "canned, in juice slightly sweetened",
    ])
    func aPackingNoteIsNoFood(input: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized).isEmpty)
    }

    /// The cook buys by the cut, so it stays in the name when the food follows it.
    @Test("A cut written straight before the food stays in the name", arguments: [
        ("bone-in chicken thighs", "Bone-In Chicken Thighs"),
        ("fresh, bone-in pork chops", "Bone-In Pork Chops"),
        ("canned, low-sodium chickpeas", "Low-Sodium Chickpeas"),
        ("chicken thighs, bone-in and skin-on", "Chicken Thighs"),
    ])
    func aCutBeforeAFoodStays(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("A note joined by a hyphen or slash is not the food", arguments: [
        "canned, well-drained", "fresh, finely-chopped", "canned, drained/rinsed", "frozen, room-temperature",
        "canned, low-sodium", "canned, well–drained",
    ])
    func aJoinedNoteIsNoFood(input: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized).isEmpty)
    }

    @Test("Descriptors joined by a symbol come off the food", arguments: [
        ("boneless & skinless chicken thighs", "Chicken Thighs"),
        ("fresh and/or frozen berries", "Berries"),
        ("boneless/skinless chicken thighs", "Chicken Thighs"),
        ("fresh / frozen peas", "Peas"),
        ("boneless + skinless chicken", "Chicken"),
        ("boneless&skinless chicken", "Chicken"),
        ("fresh - peas", "Peas"),
        ("fresh – peas", "Peas"),
    ])
    func joinedDescriptorsComeOff(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("Foods joined by a symbol, or named with a hyphen, stay whole", arguments: [
        ("salt & pepper", "Salt & Pepper"),
        ("cilantro and/or mint, chopped", "Cilantro And/Or Mint"),
        ("fresh parsley/coriander, chopped", "Parsley/Coriander"),
        ("canned, dry-cured ham", "Dry-Cured Ham"),
        ("fresh half-and-half", "Half-And-Half"),
        ("fresh/smoked salmon", "Fresh/Smoked Salmon"),
        ("m&m chocolates", "M&M Chocolates"),
    ])
    func joinedFoodsStayWhole(input: String, expected: String) {
        #expect(IngredientNameFormatter.extractMainName(input.capitalized) == expected)
    }

    @Test("A food that opens with a note word keeps it", arguments: [
        ("canned, crushed tomatoes", "Crushed Tomatoes"),
        ("fresh, about 200 g spinach", "About 200 G Spinach"),
        ("cooked, dry sherry", "Dry Sherry"),
        ("freshly ground black pepper, or to taste", "Freshly Ground Black Pepper"),
        ("in öl eingelegte tomaten, gehackt", "In Öl Eingelegte Tomaten"),
        ("salt and black pepper", "Salt And Black Pepper"),
        ("1 can 7 up", "Up"),
        ("fresh, up to 2 lbs chicken", "Up To 2 Lbs Chicken"),
    ])
    func noteWordsInAFoodStay(input: String, expected: String) {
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
