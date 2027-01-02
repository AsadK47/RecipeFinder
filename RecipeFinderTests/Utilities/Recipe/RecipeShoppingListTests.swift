import Testing
import Foundation
@testable import RecipeFinder

/// Pure recipe-ingredient → shopping-line mapping (regression: detail-view "add to groceries" dropped unit + quantity).
@Suite struct RecipeShoppingListTests {

    private func ing(_ name: String, qty: Double, unit: String) -> Ingredient {
        Ingredient(baseQuantity: qty, unit: unit, name: name)
    }

    @Test func carriesUnitAndQuantity() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("flour", qty: 200, unit: "g")))
        #expect(item.quantity == 200)
        #expect(item.unit == "g")
        #expect(!item.name.isEmpty)
    }

    @Test func fractionalQuantityRoundsToNearestWhole() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("milk", qty: 1.5, unit: "cups")))
        #expect(item.quantity == 2)
        #expect(item.unit == "cups")
    }

    @Test func subHalfQuantityFloorsAtOne() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("vanilla", qty: 0.2, unit: "tsp")))
        #expect(item.quantity == 1)
    }

    @Test func unitlessIngredientKeepsEmptyUnit() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("eggs", qty: 3, unit: "")))
        #expect(item.quantity == 3)
        #expect(item.unit == "")
    }

    @Test func emptyNameReturnsNil() {
        #expect(RecipeShoppingList.item(from: ing("", qty: 1, unit: "")) == nil)
    }

    // MARK: - Cupboard measures, unit step-down, scaling

    @Test func cupboardMeasureBecomesOneUnitlessItem() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("salt", qty: 0.125, unit: "tsp")))
        #expect(item.quantity == 1)
        #expect(item.unit == "")   // "Salt", not "1 tsp" rounded up from ⅛
    }

    @Test func fractionalKilogramsStepDownToGrams() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("potatoes", qty: 0.5, unit: "kg")))
        #expect(item.quantity == 500)
        #expect(item.unit == "g")
    }

    @Test func wholeKilogramsKeepTheirUnit() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("potatoes", qty: 2, unit: "kg")))
        #expect(item.quantity == 2)
        #expect(item.unit == "kg")
    }

    @Test func scaleFactorAppliesToTheAmount() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("flour", qty: 200, unit: "g"), scaleFactor: 2))
        #expect(item.quantity == 400)
    }

    /// Part of a bunch is a whole one to buy: 2.9 handfuls need two.
    @Test(arguments: [(1.45, 2), (2.25, 3), (1, 1), (0.5, 1), (1.0000001, 1)])
    func scaledHandfulsRoundUpToWholeBunches(scale: Double, bunches: Int) throws {
        let herb = ing("fresh coriander", qty: 2, unit: "handful")
        let item = try #require(RecipeShoppingList.item(from: herb, scaleFactor: scale))
        #expect(item.quantity == bunches)
        #expect(item.unit == "bunch")
    }

    /// Shops sell fresh herbs by the bunch, about two handfuls (30 g and 15 g of coriander in `NutritionDatabase`).
    @Test(arguments: [(1, "handful", "fresh coriander", 1), (2, "handfuls", "coriander, chopped", 1),
                      (3, "handful", "mint leaves", 2), (4, "Handfuls", "cilantro", 2), (0.5, "handful", "parsley", 1),
                      (2, "handful", "basil", 1), (2, "handful", "fresh dill", 1), (2, "handful", "chives, snipped", 1)])
    func handfulsOfAFreshHerbAreBoughtByTheBunch(amount: Double, unit: String, name: String, bunches: Int) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: amount, unit: unit)))
        #expect(item.unit == "bunch")
        #expect(item.quantity == bunches)
    }

    @Test(arguments: ["baby spinach", "raisins, optional", "curry leaves, torn", "cilantro and/or mint, chopped",
                      "dried mint", "frozen parsley", "coriander seeds"])
    func handfulsOfAnythingElseStayHandfuls(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 2, unit: "handful")))
        #expect(item.unit == "handful")
        #expect(item.quantity == 2)
    }

    /// A bunch comes with its leaves and stems, so naming them doesn't make another thing to buy.
    @Test(arguments: [("coriander leaves, to serve", "handful", "Coriander"), ("fresh mint leaves", "bunch", "Mint"),
                      ("coriander leaves and stems, chopped", "handful", "Coriander"),
                      ("cilantro leaves & stalks", "handfuls", "Cilantro"), ("parsley stalks", "handful", "Parsley"),
                      ("Basil Leaves", "Bunches", "Basil"), ("mint leaf", "handful", "Mint"),
                      ("coriander leaf and stem", "handful", "Coriander"), ("parsley stalk", "bunch", "Parsley"),
                      ("cilantro leaves and tender stems", "handful", "Cilantro")])
    func leavesAndStemsOfAFreshHerbAreTheHerb(written: String, unit: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 1, unit: unit)))
        #expect(item.name == listed)
        #expect(RecipeShoppingList.canonicalUnitKey(item.unit) == "bunch")
        #expect(!item.namesItsKind)
    }

    @Test(arguments: [("curry leaves, torn", "handful", "Curry Leaves"), ("Thai basil leaves", "bunch", "Thai Basil Leaves"),
                      ("coriander leaves, frozen", "handful", "Frozen Coriander Leaves"), ("dried mint leaves", "handful", "Dried Mint"),
                      ("mint leaves and coriander", "handful", "Mint Leaves And Coriander"),
                      ("coriander leaves", "cup", "Coriander Leaves"), ("mint leaves", "", "Mint Leaves")])
    func otherLeavesKeepTheirName(written: String, unit: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 1, unit: unit)))
        #expect(item.name == listed)
        #expect(item.unit == unit)
    }

    /// A jar on the spice shelf, not the fresh leaf the plain name reads as.
    @Test(arguments: [("dried basil", "tsp", "Dried Basil"), ("Dried Thyme", "tsp", "Dried Thyme"),
                      ("dried parsley, optional", "", "Dried Parsley"), ("rosemary, dried and crushed", "tsp", "Dried Rosemary"),
                      ("dried mint leaves, crushed", "tbsp", "Dried Mint"), ("dried basil (or 1 tbsp fresh)", "tsp", "Dried Basil"),
                      ("thyme (dried)", "tsp", "Dried Thyme"), ("dried parsley", "g", "Dried Parsley"),
                      ("dried red chillies", "", "Dried Red Chillies"), ("dried chillies, optional", "", "Dried Chillies"),
                      ("whole dried red chillies", "", "Whole Dried Red Chillies"),
                      ("red chilli, dried", "tsp", "Dried Red Chilli"), ("dried red chili", "", "Dried Red Chili"),
                      ("dried chilies", "", "Dried Chilies"), ("dried mint leaf", "tsp", "Dried Mint"),
                      ("dried sage", "tsp", "Dried Sage"), ("dried dill", "tbsp", "Dried Dill"),
                      ("dill weed, dried", "tsp", "Dried Dill"), ("dried tarragon", "tsp", "Dried Tarragon"),
                      ("dried rubbed sage", "tsp", "Dried Sage"), ("crushed dried sage leaves", "tsp", "Dried Sage"),
                      ("dried crushed rosemary", "tsp", "Dried Rosemary"), ("dried parsley flakes", "tbsp", "Dried Parsley"),
                      ("dried green chillies", "", "Dried Green Chillies"), ("dried chiles", "", "Dried Chiles"),
                      ("dried red chile", "", "Dried Red Chile"), ("sage, dried and rubbed", "tsp", "Dried Sage")])
    func driedHerbsAndChilliesAreNamedDried(written: String, unit: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 1, unit: unit)))
        #expect(item.name == listed)
        #expect(CategoryClassifier.categorize(item.name) == "Dried Spices & Seasonings")
    }

    @Test(arguments: [("fresh basil", "tsp", "Basil"), ("fresh thyme (or 1 tsp dried), optional", "sprig", "Thyme"),
                      ("basil", "tsp", "Basil"), ("fresh or dried thyme", "tsp", "Thyme"),
                      ("parsley, washed and dried", "cup", "Parsley"), ("parsley, dried", "bunch", "Parsley"),
                      ("basil leaves, chopped", "tbsp", "Basil Leaves"), ("dried thyme or oregano", "tsp", "Thyme Or Oregano"),
                      ("dried oregano", "tsp", "Oregano"), ("dried bay leaf", "", "Bay Leaf"),
                      ("red chillies", "", "Red Chillies"), ("red chillies, washed and dried", "", "Red Chillies"),
                      ("dried cranberries", "g", "Dried Cranberries"),
                      ("basil, crushed", "tsp", "Basil"), ("parsley, dried and chopped", "tbsp", "Parsley"),
                      ("dried kashmiri chillies", "", "Kashmiri Chillies"),
                      ("fresh sage, chopped", "tbsp", "Sage"), ("dill", "tsp", "Dill"), ("fresh or dried dill", "tsp", "Dill"),
                      ("dill, washed and dried", "cup", "Dill"), ("dried sage and onion stuffing", "g", "Sage And Onion Stuffing"),
                      ("green chillies", "", "Green Chillies"), ("dried chilli flakes", "tsp", "Chilli Flakes"),
                      ("dried leaves", "", "Leaves")])
    func everythingElseKeepsItsName(written: String, unit: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 1, unit: unit)))
        #expect(item.name == listed)
    }

    /// The jar is another thing to buy than the fresh food, however the recipe writes it.
    @Test(arguments: [("onions, pickled", "Pickled Onions"), ("pickled onions, drained", "Pickled Onions"),
                      ("garlic, pickled", "Pickled Garlic"), ("onions (pickled), drained", "Pickled Onions"),
                      ("jalapeños, pickled and sliced", "Pickled Jalapeños"), ("ginger, pickled, to serve", "Pickled Ginger"),
                      ("red cabbage, Pickled", "Pickled Red Cabbage"), ("pickled gherkins, pickled", "Pickled Gherkins"),
                      ("beetroot, pickled, drained and rinsed", "Pickled Beetroot"), ("onions, pickled, finely chopped, optional", "Pickled Onions"),
                      ("onions, pickled, thinly sliced, plus fresh dill to serve", "Pickled Onions")])
    func pickledFoodIsNamedPickled(written: String, listed: String) throws {
        #expect(try #require(RecipeShoppingList.item(from: ing(written, qty: 4, unit: ""))).name == listed)
    }

    /// Pickled by the cook, or pickled beside something else: the fresh food is what to buy.
    @Test(arguments: [("onions", "Onions"), ("red onion, sliced and pickled", "Red Onion"),
                      ("cucumber, pickled in vinegar", "Cucumber"), ("onions, pickled or fresh", "Onions"),
                      ("onions, not pickled", "Onions"), ("onions, for the pickled salad", "Onions"),
                      ("onions or garlic, pickled", "Onions Or Garlic"), ("onions and garlic, pickled", "Onions And Garlic"),
                      ("onions & garlic, pickled", "Onions & Garlic"), ("onions with garlic, pickled", "Onions With Garlic"),
                      ("onions plus garlic, pickled", "Onions Plus Garlic"), ("onions, pickled (or fresh)", "Onions"),
                      ("onions, pickled, or fresh", "Onions"), ("onions, pickled (see recipe below)", "Onions"),
                      ("onions, pickled (homemade)", "Onions"), ("onions, pickled (see below)", "Onions"), ("onions, pickled (or raw)", "Onions")])
    func pickledByTheCookBuysTheFreshFood(written: String, listed: String) throws {
        #expect(try #require(RecipeShoppingList.item(from: ing(written, qty: 4, unit: ""))).name == listed)
    }

    /// A tin on the shelf, not the fresh food the plain name reads as.
    @Test(arguments: [("canned whole tomatoes", "oz", "Canned Whole Tomatoes"), ("canned tomatoes", "g", "Canned Tomatoes"),
                      ("canned mandarins, drained", "g", "Canned Mandarins"), ("canned creamed corn", "ml", "Canned Creamed Corn"),
                      ("canned diced tomatoes", "g", "Canned Tomatoes"), ("canned grass jelly", "g", "Canned Grass Jelly"),
                      ("chopped canned tomatoes", "cup", "Canned Tomatoes"),
                      ("canned tomatoes (or 500 g fresh)", "g", "Canned Tomatoes"), ("tomatoes, canned", "g", "Canned Tomatoes"),
                      ("sweetcorn, tinned and drained", "g", "Canned Sweetcorn"), ("canned tuna", "g", "Canned Tuna"),
                      ("canned ham", "g", "Canned Ham"), ("canned quail eggs", "", "Canned Quail Eggs"), ("quail eggs (canned)", "", "Canned Quail Eggs"), ("canned chicken", "g", "Canned Chicken"),
                      ("tomatoes, canned undrained", "g", "Canned Tomatoes"), ("pineapple (canned, rinsed)", "g", "Canned Pineapple"),
                      ("tomatoes, canned and rinsed", "g", "Canned Tomatoes"), ("canned tomatoes, or fresh", "g", "Canned Tomatoes"),
                      ("canned diced tomatoes & green chiles", "g", "Canned Tomatoes & Green Chiles"),
                      ("canned peas and carrots", "g", "Canned Peas And Carrots"), ("1/2 cup canned corn", "", "Canned Corn"),
                      ("canned salmon with bones", "g", "Canned Salmon With Bones"), ("canned prawns", "g", "Canned Prawns")])
    func cannedFoodAlsoSoldFreshIsNamedCanned(written: String, unit: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 2, unit: unit)))
        #expect(item.name == listed)
        #expect(CategoryClassifier.categorize(item.name, unit: item.unit) == "Canned & Jarred")
    }

    /// The buy name drops the amount and the cut, which say that the meat lost its comma: 500 g is no seasoning.
    @Test(arguments: [("diced chicken seasoning", 500, "g", "Chicken And Seasoning", "Poultry"), ("chicken seasoning", 500, "g", "Chicken And Seasoning", "Poultry"),
                      ("chicken seasoning, to taste", 500, "g", "Chicken And Seasoning", "Poultry"), ("diced chicken salt", 500, "g", "Chicken And Salt", "Poultry"),
                      ("skinless fish seasoning", 500, "g", "Fish And Seasoning", "Seafood"), ("steak seasoning", 1, "kg", "Steak And Seasoning", "Meat"),
                      ("beef seasoning", 1, "lb", "Beef And Seasoning", "Meat"), ("pork seasoning", 8, "oz", "Pork And Seasoning", "Meat"),
                      ("chicken seasoning", 2, "", "Chicken And Seasoning", "Poultry"), ("diced chicken seasoning", 0, "", "Chicken And Seasoning", "Poultry"),
                      ("chicken seasoning", 2, "pieces", "Chicken And Seasoning", "Poultry"), ("beef seasoning", 1, "slice", "Beef And Seasoning", "Meat"),
                      ("chicken seasoning sachets", 2, "", "Chicken Seasoning Sachets", "Dried Spices & Seasonings"),
                      ("diced chicken seasoning", 50, "g", "Chicken And Seasoning", "Poultry"),
                      ("chicken seasoning", 2, "tsp", "Chicken Seasoning", "Dried Spices & Seasonings"), ("steak seasoning", 3, "tbsp", "Steak Seasoning", "Dried Spices & Seasonings"),
                      ("chicken seasoning (optional)", 1, "", "Chicken Seasoning", "Dried Spices & Seasonings"), ("chicken seasoning", 0, "", "Chicken Seasoning", "Dried Spices & Seasonings"), ("chicken seasoning", 10, "g", "Chicken Seasoning", "Dried Spices & Seasonings"),
                      ("chicken seasoning", 1, "oz", "Chicken Seasoning", "Dried Spices & Seasonings"), ("chicken seasoning", 1, "packet", "Chicken Seasoning", "Dried Spices & Seasonings"),
                      ("chicken seasoning", 0.25, "cup", "Chicken Seasoning", "Dried Spices & Seasonings"),
                      ("chicken salt", 1, "tsp", "Chicken Salt", "Dried Spices & Seasonings")] as [(String, Double, String, String, String)])
    func meatThatLostItsCommaBeforeSeasoningIsListedAsMeat(written: String, quantity: Double, unit: String, listed: String, aisle: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: quantity, unit: unit)))
        #expect(item.name == listed)
        #expect(CategoryClassifier.categorize(item.name, unit: item.unit) == aisle)
    }

    /// What the food is packed in, or how it's cut, is no reason to list it as fresh, or with the oils and the drinks.
    @Test(arguments: [("canned tuna in olive oil", "Canned Tuna In Olive Oil"), ("canned pineapple in juice", "Canned Pineapple In Juice"),
                      ("canned whole tomatoes in juice", "Canned Whole Tomatoes In Juice"),
                      ("canned tomatoes with their juices", "Canned Tomatoes With Their Juices"),
                      ("canned mackerel in tomato sauce", "Canned Mackerel In Tomato Sauce"),
                      ("tuna, canned in water", "Canned Tuna"), ("tuna, tinned in olive oil, drained", "Canned Tuna"),
                      ("tuna, canned in water or oil", "Canned Tuna"), ("tuna, canned in water and drained", "Canned Tuna"),
                      ("tuna in olive oil, canned", "Canned Tuna In Olive Oil"), ("pineapple (canned in its own juice)", "Canned Pineapple"),
                      ("tomatoes, canned whole", "Canned Tomatoes"), ("tomatoes, canned and chopped", "Canned Tomatoes"),
                      ("tomatoes, chopped, canned", "Canned Tomatoes"), ("peaches, cut in half, canned in light syrup", "Canned Peaches"),
                      ("pineapple, canned in heavy syrup", "Canned Pineapple"), ("peaches, canned in fruit juice", "Canned Peaches"),
                      ("sardines, canned in soybean oil", "Canned Sardines"), ("tuna, canned in extra virgin olive oil", "Canned Tuna"),
                      ("tuna, canned in sunflower or vegetable oil", "Canned Tuna"), ("tuna, canned in salted spring water", "Canned Tuna"),
                      ("salmon, canned in brine, drained", "Canned Salmon"), ("mackerel, canned in tomato sauce", "Canned Mackerel"),
                      ("tomatoes, canned in their natural juices", "Canned Tomatoes"), ("tomatoes, canned in juice, undrained", "Canned Tomatoes"),
                      ("tomatoes, crushed, tinned", "Canned Tomatoes"), ("tomatoes, peeled, canned, drained", "Canned Tomatoes"),
                      ("tuna, flaked, canned in water and rinsed", "Canned Tuna"),
                      ("canned lentil soup with ham", "Canned Lentil Soup With Ham")])
    func cannedFoodIsNamedCannedWhateverItsPackedIn(written: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 200, unit: "g")))
        #expect(item.name == listed)
        #expect(CategoryClassifier.categorize(item.name, unit: item.unit) == "Canned & Jarred")
    }

    @Test("Fish keeps what it's packed in, so it lists with the tins", arguments: [
        ("anchovies, packed in oil", "Anchovies In Oil"), ("anchovy fillets (in olive oil), drained", "Anchovy Fillets In Olive Oil"),
        ("tuna (in spring water)", "Tuna In Spring Water"), ("oil-packed tuna", "Tuna In Oil"),
        ("tuna (in water drained)", "Tuna In Water"), ("145g oil-packed anchovies, chopped", "Anchovies In Oil"),
        ("sardines in canola oil", "Sardines In Canola Oil"), ("sardines in vegetable oil", "Sardines In Vegetable Oil"),
        ("tuna chunks in brine, drained", "Tuna Chunks In Brine"), ("anchovies packed in oil", "Anchovies In Oil"),
        ("skinless & boneless sardines in olive oil", "Sardines In Olive Oil"),
        ("skinless and boneless sardines (in olive oil)", "Sardines In Olive Oil"),
        ("oil-packed anchovy fillets, minced", "Anchovy Fillets In Oil"), ("Tuna (In Water, Rinsed)", "Tuna In Water"),
    ])
    func packedFishListsWithTheTins(line: String, name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 145, unit: "g", name: line)))
        #expect(item.name == name)
        #expect(CategoryClassifier.categorize(item.name) == "Canned & Jarred")
    }

    @Test("Fish that isn't a tin keeps its plain name", arguments: [
        ("tuna (packed in oil), seared", "Tuna"), ("fresh tuna, packed in oil", "Tuna"), ("tuna, marinated in oil", "Tuna"),
        ("tuna", "Tuna"), ("tuna, canned in water", "Canned Tuna"), ("oil-packed tuna, chilled", "Tuna"),
        ("fresh oil-packed tuna", "Tuna"), ("fresh sardines in rapeseed oil", "Sardines"), ("fresh sprats in oil", "Sprats"),
        ("mackerel fillets in oil, skin on", "Mackerel Fillets"),
        ("tuna in olive oil, chilled", "Tuna"), ("sardines, in oil for frying", "Sardines"),
    ])
    func fishBesideItsOilKeepsItsName(line: String, name: String) {
        #expect(RecipeShoppingList.item(from: Ingredient(baseQuantity: 145, unit: "g", name: line))?.name == name)
    }

    /// "White Anchovy Fillets In Vegetable Oil" was listed as "Vegetable Oil", so nobody bought the fish.
    @Test("Fish sold chilled in oil lists as the fish, with the seafood", arguments: [
        ("white anchovy fillets in vegetable oil", "White Anchovy Fillets In Vegetable Oil"),
        ("white anchovies in extra virgin olive oil", "White Anchovies In Extra Virgin Olive Oil"),
        ("tuna steaks in vegetable oil", "Tuna Steaks In Vegetable Oil"), ("salmon in canola oil", "Salmon In Canola Oil"),
    ])
    func chilledFishInOilListsAsTheFish(line: String, name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 145, unit: "g", name: line)))
        #expect(item.name == name)
        #expect(CategoryClassifier.categorize(item.name) == "Seafood")
    }

    @Test("Fish counted in cans says so already, so its name stays plain")
    func packedFishByTheCanKeepsItsName() {
        #expect(RecipeShoppingList.item(from: Ingredient(baseQuantity: 2, unit: "can", name: "tuna (in spring water)"))?.name == "Tuna")
    }

    /// The tin is another food's, fresh does too, or the plain name has its own aisle.
    @Test(arguments: [("chicken thigh fillets, in canned tomato sauce", "Chicken Thigh"), ("beef, canned tomato sauce", "Beef"),
                      ("chicken thigh fillets, sliced, in canned tomatoes", "Chicken Thigh"), ("tuna, canned in water or fresh", "Tuna"),
                      ("tuna, not canned in oil", "Tuna"), ("tomatoes, fresh, not canned", "Tomatoes"),
                      ("prawns in garlic, canned tomatoes", "Prawns In Garlic"), ("tomatoes, roasted, with canned beans", "Tomatoes"),
                      ("chickpeas, canned in water", "Chickpeas"), ("canned chickpeas in water", "Chickpeas In Water"),
                      ("tuna in olive oil", "Tuna In Olive Oil"), ("tomatoes, chopped (canned optional)", "Tomatoes"),
                      ("onions, diced, canned, chopped tomatoes", "Onions"), ("chicken, diced, canned (tomatoes)", "Chicken"),
                      ("mushrooms, chopped or canned", "Mushrooms"), ("beef and carrots, canned", "Beef And Carrots"),
                      ("tomatoes, roasted, canned", "Tomatoes"), ("beef, canned in red wine", "Beef"),
                      ("tuna in salad, canned", "Tuna In Salad")])
    func aTinNamedInANoteIsNotAlwaysTheFoods(written: String, listed: String) throws {
        #expect(try #require(RecipeShoppingList.item(from: ing(written, qty: 200, unit: "g"))).name == listed)
    }

    /// Fresh does too, the unit already says it's a tin, or the plain name has its own aisle.
    @Test(arguments: [("corn, canned, frozen or fresh", "cup", "Corn"), ("fresh or canned pineapple", "g", "Pineapple"),
                      ("tomatoes", "g", "Tomatoes"), ("tomato, chopped (or 200 g canned chopped tomatoes)", "cup", "Tomato"),
                      ("canned tomatoes", "can", "Tomatoes"), ("canned chickpeas, drained", "g", "Chickpeas"),
                      ("canned tomato sauce", "cup", "Tomato Sauce"), ("full-fat canned coconut milk", "ml", "Coconut Milk"),
                      ("canned or frozen corn", "g", "Corn"), ("tomatoes, not canned", "g", "Tomatoes"),
                      ("beef mince and canned tomatoes", "g", "Ground Beef"), ("large shrimp or canned crab", "g", "Shrimp"),
                      ("chicken thigh fillets with canned tomatoes", "g", "Chicken Thigh"),
                      ("beef mince & canned tomatoes", "g", "Ground Beef"), ("beef mince + canned tomatoes", "g", "Ground Beef"),
                      ("beef mince plus canned tomatoes", "g", "Ground Beef"), ("beef mince/canned tomatoes", "g", "Ground Beef"),
                      ("canned tomatoes and beef mince", "g", "Ground Beef"), ("canned crab meat or large shrimp", "g", "Shrimp"),
                      ("canned diced tomatoes with minced garlic", "g", "Garlic"), ("large shrimp - not canned", "g", "Shrimp"),
                      ("chicken thigh fillets in canned tomatoes", "g", "Chicken Thigh")])
    func otherCannedLinesKeepTheirName(written: String, unit: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(written, qty: 2, unit: unit)))
        #expect(item.name == listed)
    }

    /// Shops sell bell peppers whole, about 120 g each (`NutritionDatabase`); a little over still takes one.
    @Test(arguments: [(227, "g", "red bell pepper, sliced into thin strips", 2), (120, "grams", "bell peppers", 1),
                      (56.7, "g", "Red Bell Pepper", 1), (150, "g", "yellow bell pepper", 1), (151, "g", "yellow bell pepper", 2),
                      (0.5, "kg", "green bell pepper, cut into 2 cm squares", 4), (1, "lb", "orange bell pepper, diced", 4),
                      (8, "oz", "large red bell pepper, seeded and chopped", 2), (240, "g", "red bell pepper, to serve", 2),
                      (240, "g", "red or yellow bell peppers, de-seeded, cut in half", 2)] as [(Double, String, String, Int)])
    func weighedBellPeppersAreBoughtWhole(amount: Double, unit: String, name: String, count: Int) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: amount, unit: unit)))
        #expect(item.quantity == count)
        #expect(item.unit == "")
        #expect(!item.isCupboardMeasure)
    }

    @Test func weighedBellPeppersFollowTheServings() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("red bell pepper", qty: 227, unit: "g"), scaleFactor: 2))
        #expect(item.quantity == 4)
        #expect(item.unit == "")
    }

    /// 450 g for 11 of 5 servings is 990.0000000000001 g, which is still 8 peppers.
    @Test func scalingNeverAddsABellPepper() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("red bell pepper", qty: 450, unit: "g"), scaleFactor: 11.0 / 5))
        #expect(item.quantity == 8)
        #expect(item.unit == "")
    }

    /// Minis, jars and frozen bags aren't whole fresh peppers, and neither is a line naming a second food or its own count.
    @Test(arguments: ["mini bell peppers", "roasted red bell peppers", "red bell pepper, roasted", "frozen bell peppers",
                      "bell pepper, frozen", "red bell peppers from a jar", "bell pepper paste", "red pepper flakes",
                      "black pepper", "red pepper", "red bell pepper and onion", "red bell pepper, onion, chopped",
                      "dried bell pepper", "bell peppers, thawed", "bell peppers, defrosted", "red bell peppers, drained",
                      "red bell peppers, rinsed", "red bell peppers, undrained",
                      "red bell peppers, if using jarred", "red bell pepper and orange", "red bell pepper and pepper",
                      "red bell pepper (3 small)"])
    func otherWeighedPeppersKeepTheirWeight(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 200, unit: "g")))
        #expect(item.quantity == 200)
        #expect(item.unit == "g")
    }

    @Test func cupsOfBellPepperStayCups() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("red bell pepper, diced", qty: 2, unit: "cups")))
        #expect(item.quantity == 2)
        #expect(item.unit == "cups")
    }

    // Typed and apart from `@Test`: a table of tuples inline can time out the type checker (AGENT_LESSONS 83).
    private typealias GarlicCase = (amount: Double, unit: String, name: String, cloves: Int)
    nonisolated private static let garlicByWeightOrLength: [GarlicCase] = [
        (14.2, "g", "garlic, cut into small triangles", 3), (250, "g", "garlic, minced", 50), (5, "grams", "Garlic", 1),
        (2, "g", "garlic", 1), (6.25, "g", "garlic", 1), (6.2500001, "g", "garlic", 1), (6.26, "g", "garlic", 2), (11, "g", "fresh garlic, peeled", 2), (12, "g", "minced garlic", 3),
        (1, "oz", "garlic, crushed", 6), (0.1, "kg", "garlic, whole", 20), (0.25, "lb", "garlic, finely chopped", 23),
        (15, "g", "garlic (or 1 tsp garlic powder)", 3), (15, "g", "garlic, sliced, to serve", 3),
        (15, "g", "garlic, unpeeled", 3), (15, "g", "garlic, slivered", 3), (15, "g", "garlic, mashed", 3),
        (15, "g", "garlic, bashed", 3), (15, "g", "garlic (cut in half)", 3),
        (2, "inch", "garlic", 2), (1, "inches", "garlic, grated", 1), (0.5, "inch", "garlic", 1),
        (30, "g", "garlic cloves", 6), (30, "g", "garlic cloves, crushed", 6), (5, "g", "garlic clove", 1),
        (30, "g", "peeled garlic cloves", 6), (30, "g", "whole garlic", 6), (30, "g", "cloves of garlic", 6),
        (30, "g", "cloves garlic", 6), (30, "g", "whole garlic cloves, unpeeled", 6),
    ]

    /// Garlic is bought by the head and cooked by the clove, about 5 g (`NutritionDatabase`) and an inch long.
    @Test(arguments: garlicByWeightOrLength)
    private func garlicByWeightOrLengthIsCountedInCloves(_ garlic: GarlicCase) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(garlic.name, qty: garlic.amount, unit: garlic.unit)))
        #expect(item.name == "Garlic")
        #expect(item.quantity == garlic.cloves)
        #expect(item.unit == "clove")
        #expect(!item.isCupboardMeasure)
        #expect(!item.namesItsKind)
    }

    /// "3 garlic cloves" is imported with no unit; the bundled recipes write "3 cloves" of "garlic".
    @Test(arguments: ["garlic cloves", "garlic cloves, crushed", "garlic clove, minced", "large garlic cloves", "fat garlic cloves, sliced",
                      "peeled garlic cloves", "whole garlic cloves, peeled", "minced garlic cloves", "fresh garlic cloves", "big garlic clove",
                      "garlic cloves, peeled and bashed, for the marinade", "cloves of garlic", "garlic cloves, skin on",
                      "garlic cloves, left whole", "garlic cloves (about 15 g)"])
    func garlicNamedByTheCloveIsCountedInCloves(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 3, unit: "")))
        #expect(item == .init(name: "Garlic", quantity: 3, unit: "clove"))
    }

    /// How an imported recipe may word them: how they look, how they're cut with no comma before it, "2 x".
    @Test(arguments: ["garlic cloves peeled and finely chopped", "garlic cloves minced or grated", "peeled and crushed garlic cloves",
                      "cloves of garlic peeled and sliced", "plump garlic cloves", "juicy garlic cloves", "organic garlic cloves",
                      "medium-sized garlic cloves", "good-sized garlic cloves, crushed", "x garlic cloves", "garlic cloves, germ removed",
                      "garlic cloves, thickly sliced", "garlic cloves, coarsely chopped", "garlic cloves, trimmed", "freshly minced garlic cloves",
                      "garlic cloves peeled & chopped", "garlic cloves - minced"])
    func garlicClovesWordedAnotherWayAreCountedInCloves(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 3, unit: "")))
        #expect(item == .init(name: "Garlic", quantity: 3, unit: "clove"))
    }

    @Test(arguments: ["garlic bulb", "garlic bulbs", "bulb garlic", "bulb of garlic", "head garlic", "head of garlic", "garlic heads",
                      "whole head of garlic", "whole garlic bulb", "large head of garlic", "garlic head, halved", "organic garlic bulb",
                      "garlic bulb, cloves separated and peeled", "garlic bulb (about 10 cloves)", "head of garlic cloves"])
    func aBulbOfGarlicIsAHeadOfGarlic(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 2, unit: "")))
        #expect(item == .init(name: "Garlic", quantity: 2, unit: "head"))
    }

    /// Twelve cloves or twelve heads: as written is safer than either.
    @Test(arguments: ["garlic bulb cloves", "bulb garlic cloves", "head garlic cloves", "garlic head cloves"])
    func clovesNamedWithABulbAreNotHeads(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 12, unit: "")))
        #expect(item == .init(name: name.capitalized, quantity: 12, unit: ""))
    }

    @Test func halfAHeadOfGarlicIsOneToBuy() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("head of garlic", qty: 0.5, unit: "")))
        #expect(item == .init(name: "Garlic", quantity: 1, unit: "head"))
    }

    /// Powder is what to use without garlic, so the garlic is what's bought.
    @Test(arguments: ["or 1 tsp garlic powder", ", or 1 tsp garlic powder", "[or 1 tsp garlic powder]", "(or 1 tsp garlic powder)",
                      "or ½ teaspoon of garlic powder", "or 1/4 tsp. garlic granules", "or 1 tspn garlic powder", "or garlic powder",
                      "or 1-2 tsp granulated garlic", "OR 1 TSP GARLIC POWDER", "or 1tsp garlic powder", ", crushed or 1 tsp garlic powder",
                      "or 1 tsp garlic powder, crushed", ", crushed (or 1 tsp garlic paste)", "or 1 tsp dried garlic", "/ or 1 tsp garlic powder",
                      "or use 1 tsp garlic powder", "or 1 tsp garlic powder, or 1 tsp garlic granules", "or 1 teaspoon jarred minced garlic",
                      "or 2 tsp minced garlic (from a jar)", "(3 cloves or 1 tsp garlic powder)", "or 1 tsp garlic powder instead", "or 1 tsp garlic powder for the rub",
                      "or 1 tsp garlic powder if you prefer", "or 1 tsp garlic salt to taste, crushed", "[or two tsp garlic powder instead]", "or  1\u{00A0}tsp garlic powder"])
    func garlicWithASwapIsListedAsGarlic(swap: String) throws {
        for (unit, name) in [("", "garlic cloves"), ("clove", "garlic"), ("clove", "garlic, minced")] {
            let item = try #require(RecipeShoppingList.item(from: ing("\(name) \(swap)", qty: 3, unit: unit)))
            #expect(item == .init(name: "Garlic", quantity: 3, unit: "clove"))
        }
    }

    @Test(arguments: ["1 tsp", "2 tsps", "1 tbsp", "2 tbsp.", "1 teaspoon", "2 tablespoons", "1 gram", "3 g", "5 ml", "a pinch of", "2 pinches", "a dash of",
                      "an equivalent", "about 1 tsp", "1 level tsp", "1 heaped tsp", "1 heaping teaspoon", "1 rounded tsp", "a scant tsp",
                      "a small pinch", "a big pinch", "one teaspoon", "half a teaspoon", "1 tsp (3 g)"])
    func aSwapIsReadWhateverItsAmount(amount: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing("garlic cloves or \(amount) garlic powder", qty: 3, unit: "")))
        #expect(item == .init(name: "Garlic", quantity: 3, unit: "clove"))
    }

    @Test(arguments: ["garlic powder", "garlic granules", "garlic flakes", "garlic paste", "garlic purée", "garlic puree", "garlic salt",
                      "dried garlic", "granulated garlic", "powdered garlic", "minced garlic", "lazy garlic"])
    func aSwapIsReadWhateverItsKind(kind: String) throws {
        for joiner in [" or", ", or", "; or", " and/or", " and / or"] {
            let item = try #require(RecipeShoppingList.item(from: ing("garlic cloves\(joiner) \(kind)", qty: 3, unit: "")))
            #expect(item == .init(name: "Garlic", quantity: 3, unit: "clove"))
        }
    }

    /// Dropping it with the swap would leave it off the list.
    @Test(arguments: [("garlic cloves or 1 tbsp garlic paste and 1 inch ginger", "Ginger"), ("garlic or garlic salt and pepper", "Pepper"),
                      ("garlic or granulated garlic and onion powder", "Onion Powder"), ("garlic cloves or garlic paste plus ginger", "Ginger"),
                      ("garlic cloves or garlic paste & ginger", "Ginger"), ("garlic cloves or garlic paste + ginger", "Ginger"),
                      ("garlic cloves or garlic paste/ginger", "Ginger"), ("garlic cloves or garlic paste with ginger", "Ginger"),
                      ("garlic cloves or 1 tsp garlic powder and 1 onion", "Onion"), ("garlic cloves or garlic paste or shallots", "Shallots"),
                      ("garlic cloves or garlic paste - 1 onion", "Onion"), ("garlic or garlic salt chicken wings", "Chicken Wings"),
                      ("garlic or lazy garlic bread", "Bread"), ("garlic or garlic paste then ginger", "Ginger"),
                      ("garlic or garlic paste for the ginger and rice", "Rice"), ("garlic [or garlic paste and ginger]", "Ginger")])
    func aFoodAfterTheSwapStaysOnTheLine(name: String, food: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 3, unit: "")))
        #expect(item.name.contains(food))
    }

    /// The first food is the one to buy, whichever kind it is.
    @Test(arguments: [("roasted garlic cloves or 1 tsp garlic powder", "Roasted Garlic Cloves"), ("garlic paste or 1 tsp garlic powder", "Garlic Paste"),
                      ("frozen garlic cloves or 1 tsp garlic powder", "Frozen Garlic Cloves"), ("onion and garlic or 1 tsp garlic powder", "Onion And Garlic"),
                      ("garlic powder or 3 garlic cloves", "Garlic Powder"), ("garlic powder or garlic granules", "Garlic Powder"),
                      ("garlic powder", "Garlic Powder"), ("onion powder or garlic powder", "Garlic Powder"),
                      ("fresh or dried garlic", "Garlic"), ("dried garlic or garlic powder", "Garlic Powder"), ("garlic or onion powder", "Onion Powder"),
                      ("garlic or ginger", "Garlic Or Ginger"), ("garlic bread or garlic butter", "Garlic Bread Or Garlic Butter")])
    func otherSwapsKeepTheirName(name: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 3, unit: "")))
        #expect(item.name == listed)
        #expect(item.quantity == 3)
        #expect(item.unit.isEmpty)
    }

    @Test func aSpoonfulOfGarlicClovesIsListedAsGarlic() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("garlic cloves, minced", qty: 1, unit: "tbsp")))
        #expect(item == .init(name: "Garlic", quantity: 1, unit: "", isCupboardMeasure: true))
    }

    /// A jar, a frozen bag, another kind or the spice keeps its own name and count.
    @Test(arguments: [("whole garlic", "Whole Garlic"), ("garlic", "Garlic"), ("roasted garlic bulb", "Roasted Garlic Bulb"),
                      ("garlic bulb, roasted", "Garlic Bulb"), ("black garlic bulb", "Black Garlic Bulb"), ("bulb fennel", "Bulb Fennel"),
                      ("garlic cloves and whole cloves", "Garlic And Whole Cloves"), ("garlic and whole cloves", "Garlic And Whole Cloves"),
                      ("cloves and garlic", "Cloves And Garlic"), ("garlic bulb and cloves", "Garlic Bulb And Cloves"),
                      ("garlic bulb & whole cloves", "Garlic Bulb & Whole Cloves"), ("garlic bulb/cloves", "Garlic Bulb/Cloves"),
                      ("garlic bulb + cloves", "Garlic Bulb + Cloves"), ("garlic & cloves", "Garlic & Cloves"),
                      ("garlic bulb; cloves", "Garlic Bulb; Cloves"), ("garlic bulb – whole cloves", "Garlic Bulb – Whole Cloves"),
                      ("garlic bulb - cloves", "Garlic Bulb - Cloves"), ("garlic bulb • cloves", "Garlic Bulb • Cloves"),
                      ("garlic bulb | cloves", "Garlic Bulb | Cloves"), ("large bulbs and garlic", "Large Bulbs And Garlic"),
                      ("garlic (about 3 cloves)", "Garlic"), ("black garlic cloves", "Black Garlic Cloves"),
                      ("garlic cloves, pickled", "Pickled Garlic Cloves"), ("roasted garlic cloves", "Roasted Garlic Cloves"),
                      ("frozen garlic cloves", "Frozen Garlic Cloves"), ("garlic cloves, drained", "Garlic Cloves"),
                      ("garlic cloves and ginger", "Garlic And Ginger"), ("garlic and cloves", "Garlic And Cloves"), ("cloves", "Cloves")])
    func otherCountedGarlicKeepsItsName(name: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 3, unit: "")))
        #expect(item.name == listed)
        #expect(item.quantity == 3)
        #expect(item.unit.isEmpty)
    }

    @Test func weighedGarlicFollowsTheServings() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("garlic", qty: 25, unit: "g"), scaleFactor: 11.0 / 5))
        #expect(item.quantity == 11)
        #expect(item.unit == "clove")
    }

    /// Another kind, a jar, a frozen bag or a second food isn't cloves off a fresh head.
    @Test(arguments: ["garlic powder", "garlic granules", "garlic, dried", "smoked garlic", "garlic, smoked", "black garlic",
                      "garlic, pickled", "frozen garlic", "garlic, frozen, chopped", "garlic, thawed", "garlic, drained",
                      "jarred garlic", "garlic paste", "ginger garlic paste", "garlic butter", "garlic bread", "garlic chives",
                      "wild garlic", "garlic and ginger", "garlic, ginger", "frozen garlic cloves", "black garlic cloves", "garlic cloves, drained",
                      "garlic cloves in oil", "garlic and cloves", "garlic or cloves", "whole cloves", "whole cloves, garlic", "garlic sauce", "garlic in oil", "garlic, in brine", "cloves", "ginger"])
    func otherWeighedGarlicKeepsItsWeight(name: String) throws {
        for unit in ["g", "inch"] {
            let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 200, unit: unit)))
            #expect(item.quantity == 200)
            #expect(item.unit == unit)
        }
    }

    /// Rounded to the nearest, as "1¼ cloves" of "garlic" is; a weight goes up to the next clove.
    @Test func partOfAGarlicCloveRoundsAsClovesDo() throws {
        for (amount, unit, name) in [(4.4, "", "garlic cloves"), (4.4, "clove", "garlic")] {
            let item = try #require(RecipeShoppingList.item(from: ing(name, qty: amount, unit: unit)))
            #expect(item == .init(name: "Garlic", quantity: 4, unit: "clove"))
        }
    }

    @Test func aHeadOfGarlicClovesIsAHeadOfGarlic() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("garlic cloves", qty: 2, unit: "head")))
        #expect(item == .init(name: "Garlic", quantity: 2, unit: "head"))
    }

    @Test(arguments: ["garlic, peeled", "garlic cloves, peeled"])
    func cupsOfGarlicStayCups(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 2, unit: "cup")))
        #expect(item.name == "Garlic")
        #expect(item.quantity == 2)
        #expect(item.unit == "cup")
    }

    /// A size alone isn't another thing to buy.
    @Test(arguments: [("medium onion, diced", "Onion"), ("Small Onions", "Onions"), ("small to medium yellow onion", "Yellow Onion"),
                      ("large red onion, cut into 2 cm squares", "Red Onion"), ("medium tomatoes, chopped", "Tomatoes"),
                      ("small bay leaves", "Bay Leaves"), ("small brown onion", "Brown Onion"), ("small white onions", "White Onions"),
                      ("large carrots, peeled", "Carrots"), ("small carrot, grated", "Carrot")])
    func aSizeAloneLeavesTheName(name: String, listed: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 2, unit: "")))
        #expect(item.name == listed)
        #expect(item.quantity == 2)
    }

    /// Eggs are sold by size, and the rest name another food.
    @Test(arguments: [("large eggs", "Large Eggs"), ("small spring onions, sliced", "Small Spring Onions"),
                      ("small tapioca pearls", "Small Tapioca Pearls"), ("medium firm tofu", "Medium Firm Tofu"),
                      ("large", "Large"), ("small potatoes", "Small Potatoes"), ("onion, diced", "Onion"),
                      ("baby carrots", "Baby Carrots")])
    func otherSizesStayInTheName(name: String, listed: String) throws {
        #expect(try #require(RecipeShoppingList.item(from: ing(name, qty: 2, unit: ""))).name == listed)
    }

    /// Chicken Kothu Roti's 40 small red onions are 3 medium, so they never add up with ordinary ones.
    @Test(arguments: [(40, "small red onions (or 3 medium onions), roughly chopped", "Small Red Onions"),
                      (10, "small onions, peeled", "Small Onions"), (9, "small onions, peeled", "Onions"),
                      (12, "medium onions", "Onions"), (12, "small to medium onions", "Onions"),
                      (12, "small carrots", "Small Carrots")])
    func manySmallOnionsKeepTheirSize(count: Double, name: String, listed: String) throws {
        #expect(try #require(RecipeShoppingList.item(from: ing(name, qty: count, unit: ""))).name == listed)
    }

    /// It's the recipe's own count that tells, not the servings.
    @Test func aSmallOnionForManyIsStillAnOnion() throws {
        #expect(try #require(RecipeShoppingList.item(from: ing("small onion", qty: 1, unit: ""), scaleFactor: 12)).name == "Onion")
    }

    /// A scaled 1.25 cups can come out a hair over, which is still one onion.
    @Test func scalingNeverAddsAnOnion() throws {
        #expect(try #require(RecipeShoppingList.item(from: ing("onion", qty: 1.2500001, unit: "cup"))).quantity == 1)
    }

    /// A chopped onion fills about a cup; a little over still takes one.
    @Test(arguments: [(0.33, "cup", "onion, diced", 1), (1, "cups", "Onions", 1), (1.25, "cup", "onion, finely chopped", 1),
                      (1.3, "cups", "brown onion, diced", 2), (1.5, "cups", "red onions, peeled and sliced", 2), (3, "cup", "large yellow onion, minced", 3),
                      (1, "cup", "onion, chopped, to serve", 1)])
    func cupsOfOnionAreBoughtWhole(amount: Double, unit: String, name: String, count: Int) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: amount, unit: unit)))
        #expect(item.quantity == count)
        #expect(item.unit == "")
        #expect(!item.isCupboardMeasure)
    }

    /// A cup of cut carrot is about 1.6 of them; a little over still takes no extra one.
    @Test(arguments: [(0.33, "cup", "carrot, finely diced", 1), (1, "cup", "carrots, grated", 2),
                      (1.4, "cups", "carrots", 2), (1.5, "cups", "carrots, peeled and chopped", 3),
                      (2, "cups", "carrots, diced into bite-sized pieces", 3), (2, "cup", "carrots, shredded", 3),
                      (1, "cup", "medium carrots, cut into matchsticks", 2), (2, "cups", "shredded carrots", 3),
                      (1, "cup", "peeled and grated carrot", 2), (1, "cup", "carrots cut into chunks", 2)] as [(Double, String, String, Int)])
    func cupsOfCarrotAreBoughtWhole(amount: Double, unit: String, name: String, count: Int) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: amount, unit: unit)))
        #expect(item.quantity == count)
        #expect(item.unit == "")
        #expect(!item.isCupboardMeasure)
    }

    /// Two cups for four are four cups, and seven carrots, for eight.
    @Test func cupsOfCarrotFollowTheServings() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("carrots, shredded", qty: 2, unit: "cup"), scaleFactor: 2))
        #expect(item.quantity == 7)
    }

    /// Weighed carrots are sold loose or in bags by weight, so they keep it.
    @Test func weighedCarrotsKeepTheirWeight() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("carrot, julienned", qty: 40, unit: "g")))
        #expect(item.quantity == 40)
        #expect(item.unit == "g")
    }

    /// A bag, a jar, another kind or a second food isn't a whole fresh onion or carrot.
    @Test(arguments: ["frozen onion", "onion, frozen", "onion masala, frozen or thawed", "crispy fried onions", "pickled onions, drained",
                      "onion, fried", "green onion, chopped", "spring onions", "onion powder", "onion and celery, diced",
                      "onion rings", "small white onions, peeled", "whole onions, peeled",
                      "onion, carrot, chopped", "carrot and onion, diced", "carrots or parsnips, chopped", "carrots & celery, diced",
                      "baby carrots", "small carrots, peeled", "carrot juice", "frozen carrots", "carrots, thawed", "canned carrots",
                      "canned peas and carrots", "pickled carrots", "carrot sticks", "carrot strips", "carrot matchsticks",
                      "sliced carrot pieces", "onion slices", "tomatoes, chopped", "Paxo sage and onion stuffing mix"])
    func otherCupsStayCups(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 2, unit: "cups")))
        #expect(item.quantity == 2)
        #expect(item.unit == "cups")
    }

    /// Weighed onions are weighed out or bagged at the shop, so they keep their weight.
    @Test func weighedOnionsKeepTheirWeight() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("onion, sliced", qty: 500, unit: "g")))
        #expect(item.quantity == 500)
        #expect(item.unit == "g")
    }

    // MARK: - Every spelling `UnitConversion.canonicalUnit` knows (Smell 10)

    @Test(arguments: ["Tbs", "tbsp.", "Tablespoons", "cucharadita", "c. à soupe", "Pinches", "大さじ"])
    func anySpellingOfACupboardMeasureBecomesOneUnitlessItem(unit: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing("salt", qty: 0.5, unit: unit)))
        #expect(item.quantity == 1)
        #expect(item.unit == "")
    }

    @Test(arguments: [("kilo", "g", 500), ("Kilograms", "g", 500), ("litros", "ml", 500), ("Litre", "ml", 500),
                      ("lb", "oz", 8), ("Pounds", "oz", 8)])
    func anySpellingOfABulkUnitStepsDown(unit: String, smaller: String, quantity: Int) throws {
        let item = try #require(RecipeShoppingList.item(from: ing("potatoes", qty: 0.5, unit: unit)))
        #expect(item.quantity == quantity)
        #expect(item.unit == smaller)
    }

    @Test("A name made of descriptors alone is listed as written, never dropped")
    func aNameOfDescriptorsAloneIsStillListed() throws {
        let item = try #require(RecipeShoppingList.item(from: ing("frozen", qty: 200, unit: "g")))
        #expect(item.name == "Frozen")
        #expect(item.quantity == 200)
        #expect(RecipeShoppingList.item(from: ing(" \n", qty: 1, unit: "")) == nil)
    }

    @Test("A name of descriptors and notes is listed as written, not by its note", arguments: [
        "Frozen, Thawed", "Canned, Drained And Rinsed",
    ])
    func aNoteIsNotListedAsTheFood(name: String) throws {
        #expect(try #require(RecipeShoppingList.item(from: ing(name, qty: 200, unit: "g"))).name == name)
    }

    // MARK: - Salt and pepper: one line, two things to buy

    private func listed(_ name: String, qty: Double = 0, unit: String = "") -> [String] {
        RecipeShoppingList.items(from: ing(name, qty: qty, unit: unit)).map { "\($0.name) \($0.quantity)\($0.unit)" }
    }

    @Test("A line of salt and pepper lists both, however it's worded", arguments: [
        "salt and pepper", "Salt & pepper", "salt/pepper", "salt + pepper", "salt, pepper", "salt 'n' pepper", "pepper and salt",
        "salt and pepper, to taste", "Salt and pepper to taste", "salt and pepper (to taste)", "salt & pepper, for the breadcrumbs",
        "salt and freshly ground black pepper", "sea salt and freshly-ground black pepper", "fine sea salt and black pepper",
        "kosher salt and freshly cracked black pepper, to taste", "flaky sea salt and pepper", "Salt, freshly ground black pepper",
        "salt to taste and black pepper", "salt, to taste & black pepper", "salt and 1/2 tsp black pepper", "salt and a pinch of pepper",
        "each salt and pepper", "salt and pepper, as needed", "salt and pepper for seasoning", "salt and pepper, to taste, optional",
        "salt and black pepper, freshly ground", "black pepper, freshly ground, and salt", "sea salt flakes and pepper", "pepper and salt flakes",
        "salt and pepper to season", "salt and freshly ground black pepper to serve", "salt and pepper, as desired",
        "salt and freshly ground black pepper (1/2 tsp each)", "salt (1 tsp) and pepper (1/2 tsp)", "salt and pepper, a pinch of each",
        "black pepper and sea salt", "salt plus pepper", "a large pinch of salt and pepper", "some salt and pepper", "1tsp salt and pepper",
        "salt; pepper", "freshly ground salt and pepper", "salt and pepper, if desired",
        "fine sea salt and freshly grated black pepper", "celtic sea salt and black pepper",
    ])
    func saltAndPepperListsBoth(line: String) {
        #expect(listed(line) == ["Salt 1", "Black Pepper 1"])
    }

    @Test("Salt and pepper keeps the kind of pepper", arguments: [
        ("salt and white pepper", "White Pepper 1"), ("sea salt and ground white pepper, to taste", "White Pepper 1"),
        ("salt and black peppercorns", "Black Peppercorns 1"), ("salt and 10 black peppercorns", "Black Peppercorns 1"),
    ])
    func saltAndPepperKeepsTheKindOfPepper(line: String, pepper: String) {
        #expect(listed(line) == ["Salt 1", pepper])
    }

    @Test("Salt with both kinds of pepper lists all three", arguments: [
        "salt and freshly ground black and white pepper", "salt, white and black pepper", "black and white pepper, and salt",
    ])
    func saltWithBothPeppersListsAllThree(line: String) {
        #expect(listed(line) == ["Salt 1", "Black Pepper 1", "White Pepper 1"])
    }

    @Test("Any amount of salt and pepper is one of each", arguments: ["tsp", "pinch", "tbsp", "g", ""])
    func anyAmountOfSaltAndPepperIsOneOfEach(unit: String) {
        #expect(listed("salt and pepper", qty: 2, unit: unit) == ["Salt 1", "Black Pepper 1"])
    }

    /// Another food in the line would be lost by a split, and food named after the two isn't seasoning.
    @Test("A line with more than salt and pepper lists as one food", arguments: [
        "salt and pepper chicken", "salt & pepper halloumi", "salt and pepper crisps", "salt and pepper seasoning", "salt and red pepper",
        "salt and bell pepper", "salt and peppers", "salt and pepper to taste paprika", "salt and cayenne pepper", "salt or pepper",
        "salt and black or white pepper", "garlic salt and pepper", "unsalted butter and pepper", "salt and vinegar", "lemon zest, salt and pepper",
        "salt and pink peppercorns", "salt", "black pepper", "lemon pepper salt",
        "pepper flakes and salt", "salt and pepper flakes", "salt and pepper to season the chicken", "salt and pepper mix",
        "salted butter and pepper", "salt and pepper with paprika", "salt pepper",
        "salt and 1 small pepper", "salt and 1 pepper", "salt and a small pepper, finely sliced", "1 small pepper and salt",
    ])
    func aLineWithMoreThanSaltAndPepperIsntSplit(line: String) throws {
        let ingredient = ing(line, qty: 1, unit: "")
        let whole = try #require(RecipeShoppingList.item(from: ingredient))
        #expect(RecipeShoppingList.items(from: ingredient) == [whole])
    }

    // MARK: - Three seasonings or more in one line, each a thing to buy

    @Test("A line naming three seasonings or more lists each", arguments: [
        ("salt, pepper and garlic powder", ["Salt 1", "Black Pepper 1", "Garlic Powder 1"]),
        ("salt and pepper, garlic powder", ["Salt 1", "Black Pepper 1", "Garlic Powder 1"]),
        ("salt, pepper, paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("salt and pepper to taste and paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("Olive oil, salt and pepper", ["Olive Oil 1", "Salt 1", "Black Pepper 1"]),
        ("olive oil, sea salt & freshly ground black pepper, to taste", ["Olive Oil 1", "Salt 1", "Black Pepper 1"]),
        ("salt, black pepper, freshly ground, and paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("salt, white pepper + sugar", ["Salt 1", "White Pepper 1", "Sugar 1"]),
        ("1/2 tsp salt, 1/4 tsp pepper and a pinch of cayenne pepper", ["Salt 1", "Black Pepper 1", "Cayenne 1"]),
        ("paprika, garlic powder, onion powder and salt (1/2 tsp each)", ["Paprika 1", "Garlic Powder 1", "Onion Powder 1", "Salt 1"]),
        ("sea salt flakes, black pepper, olive oil", ["Salt 1", "Black Pepper 1", "Olive Oil 1"]),
        ("salt; pepper; paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("salt plus pepper plus 1tbsp paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("unsalted butter, melted, salt and pepper", ["Unsalted Butter 1", "Salt 1", "Black Pepper 1"]),
        ("salt, salt, pepper and paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
    ] as [(String, [String])])
    func aLineOfSeasoningsListsEach(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("\"Dried\" and \"ground\" hold for the herbs or spices that follow", arguments: [
        ("dried basil, oregano and thyme", ["dried basil", "dried oregano", "dried thyme"]),
        ("dried thyme, salt and basil", ["dried thyme", "salt", "dried basil"]),
        ("dried bay leaves, thyme and oregano", ["dried bay leaves", "dried thyme", "dried oregano"]),
        ("dried basil, thyme and bay leaves", ["dried basil", "dried thyme", "bay leaves"]),
        ("fresh thyme, dried basil and parsley", ["fresh thyme", "dried basil", "dried parsley"]),
        ("dried thyme, cumin and coriander", ["dried thyme", "cumin", "coriander"]),
        ("ground turmeric, cumin and coriander", ["ground turmeric", "ground cumin", "ground coriander"]),
        ("ground cumin, fennel seeds and mustard seeds", ["ground cumin", "fennel seeds", "mustard seeds"]),
        ("ground cumin, coriander and turmeric", ["ground cumin", "ground coriander", "turmeric"]),
        ("ground cumin, smoked paprika and coriander", ["ground cumin", "smoked paprika", "ground coriander"]),
        ("ground cinnamon, ginger and nutmeg", ["ground cinnamon", "ground ginger", "ground nutmeg"]),
    ])
    func aKindHoldsForTheFoodsThatFollow(line: String, apart: [String]) {
        #expect(listed(line) == apart.flatMap { listed($0) })
        #expect(listed(line).count == 3)
    }

    @Test("The first food keeps the line's amount, the others are one each")
    func theFirstSeasoningKeepsTheAmount() {
        let butter = ing("butter, salt and pepper", qty: 50, unit: "g")
        #expect(listed(butter.name, qty: 50, unit: "g") == ["Butter 50g", "Salt 1", "Black Pepper 1"])
        #expect(RecipeShoppingList.items(from: butter, scaleFactor: 2).map(\.quantity) == [100, 1, 1])
        #expect(listed("salt, pepper and paprika", qty: 2, unit: "tsp") == ["Salt 1", "Black Pepper 1", "Paprika 1"])
    }

    @Test("A counted pepper before other seasonings is the vegetable")
    func aCountedPepperIsTheVegetable() {
        #expect(listed("pepper, salt and paprika", qty: 2) == ["Pepper 2"])
        #expect(listed("fresh pepper, salt and butter", qty: 1) == listed("fresh pepper", qty: 1))
        #expect(listed("pepper, salt and paprika", qty: 2, unit: "tsp") == ["Black Pepper 1", "Salt 1", "Paprika 1"])
    }

    // MARK: - Two seasonings with a comma between them

    @Test("Two seasonings with a comma between them are two things to buy", arguments: [
        ("salt, paprika", ["Salt 1", "Paprika 1"]),
        ("Salt; paprika", ["Salt 1", "Paprika 1"]),
        ("salt, and paprika", ["Salt 1", "Paprika 1"]),
        ("salt, plus paprika, to taste", ["Salt 1", "Paprika 1"]),
        ("salt, salt and paprika", ["Salt 1", "Paprika 1"]),
        ("salt to taste, a pinch of cayenne pepper", ["Salt 1", "Cayenne 1"]),
        ("olive oil, sea salt", ["Olive Oil 1", "Salt 1"]),
        ("black pepper, freshly ground, olive oil", ["Black Pepper 1", "Olive Oil 1"]),
        ("butter, melted and salt", ["Butter 1", "Salt 1"]),
        ("garlic powder, salt", ["Garlic Powder 1", "Salt 1"]),
        ("cinnamon, sugar", ["Cinnamon 1", "Sugar 1"]),
        ("butter (unsalted), salt", ["Unsalted Butter 1", "Salt 1"]),
        ("salt, olive oil (extra virgin)", ["Salt 1", "Olive Oil 1"]),
        ("parsley (chopped), butter", ["Parsley 1", "Butter 1"]),
    ])
    func twoSeasoningsWithACommaListBoth(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("Of two seasonings, the first keeps the line's amount and \"dried\" holds for the second")
    func twoSeasoningsKeepAmountAndKind() {
        #expect(listed("butter, salt", qty: 50, unit: "g") == ["Butter 50g", "Salt 1"])
        #expect(listed("dried basil, oregano") == listed("dried basil") + listed("dried oregano"))
    }

    @Test("A pepper by size or weight before another seasoning is the vegetable", arguments: ["", "large", "g", "cup"])
    func aMeasuredPepperIsTheVegetable(unit: String) {
        #expect(listed("pepper, olive oil", qty: 2, unit: unit) == listed("pepper", qty: 2, unit: unit))
        #expect(listed("black pepper, olive oil", qty: 2, unit: unit).count == 2)
        #expect(listed("pepper, olive oil", qty: 2, unit: "tsp") == ["Black Pepper 1", "Olive Oil 1"])
    }

    /// The second words say which of the first to buy, or both are the flavours of one food.
    @Test("One seasoning said twice, or two joined without a comma, lists as before", arguments: [
        "butter, unsalted", "butter, melted", "butter, unsalted butter", "oil, vegetable oil", "sugar, brown sugar", "soy sauce, light soy sauce",
        "black pepper, freshly ground", "paprika, smoked paprika", "cumin, cumin seeds", "olive oil, plus extra", "olive oil, plus extra olive oil",
        "basil, dried basil", "butter, or olive oil", "salt, or soy sauce", "salt & paprika, to taste", "salt and paprika, optional",
        "garlic powder and butter, melted", "salt & paprika; to taste",
        "salt + paprika, salt", "salt and paprika; to taste", "smoked paprika, paprika", "bay leaf, bay leaves", "salt, vinegar", "salt, paprika crisps", "salt, garlic bread", "garlic, cloves", "garlic, cloves, minced", "cloves, garlic", "garlic, minced", "garlic, garlic powder", "salt, garlic butter", "paprika, 1 pepper",
    ])
    func oneSeasoningSaidTwiceIsntSplit(line: String) throws {
        let ingredient = ing(line, qty: 1, unit: "tbsp")
        let whole = try #require(RecipeShoppingList.item(from: ingredient))
        #expect(SeasoningLine.seasonings(in: line) == nil)
        #expect(RecipeShoppingList.items(from: ingredient) == [whole])
    }

    /// Without it, a plan with 100 ml of any soy sauce would cover the light one.
    @Test("A food keeps the kind its line names", arguments: ["light soy sauce, sugar and salt", "salt, sugar and light soy sauce"])
    func aSeasoningKeepsItsKind(line: String) throws {
        let apart = try #require(RecipeShoppingList.item(from: ing("light soy sauce", qty: 2, unit: "tbsp")))
        #expect(apart.namesItsKind)
        #expect(RecipeShoppingList.items(from: ing(line, qty: 2, unit: "tbsp")).contains(apart))
    }

    /// A split would lose the other food, or buy the flavours of one.
    @Test("A line with a food that isn't a seasoning lists as before", arguments: [
        "salt, pepper and lemon crisps", "olive oil, salt and pepper crisps", "basil, oregano and thyme sauce",
        "salt, pepper and paprika or cayenne", "olive oil, butter or vegetable oil, salt", "salt, pepper and chicken",
        "salt, paprika and 1 pepper", "salt, paprika and red pepper", "salt, pepper, paprika seasoning",
        "ginger, salt, pepper and oil", "fresh/dried basil, oregano and thyme", "cumin, ground, coriander, salt", "basil, oregano and thyme, dried", "basil, oregano and thyme (dried)", "salt, paprika/cumin and pepper",
        "salt and paprika", "salt, salt", "salt, pepper and garlic bread", "salt, pepper and garlic paste", "salt, pepper and roasted garlic",
        "salt, pepper and 1 head of garlic cloves", "salt, pepper and 1-2-3 garlic cloves", "salt, pepper and 3/16 garlic clove", "salt, pepper, 11/2 garlic cloves", "salt, pepper and tone garlic cloves", "salt, pepper and 1-2 peppers", "salt, garlic, cloves and pepper", "salt, garlic, 2 cloves, pepper", "garlic and paprika",
        "salt, white and red pepper, paprika", "salt, black and red pepper, paprika", "butter, garlic nan, coriander", "salt, pepper, 2 cloves of paprika", "salt, pepper and 0x10 garlic cloves", "salt, black and paprika",
    ])
    func aLineWithAnotherFoodIsntSplit(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    // MARK: - Garlic, counted bay leaves and both peppers among seasonings

    @Test("Garlic and bay leaves among seasonings are listed, by the number the line gives", arguments: [
        ("salt, pepper and garlic", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
        ("salt, garlic", ["Salt 1", "Garlic 1"]),
        ("olive oil, garlic, salt", ["Olive Oil 1", "Garlic 1", "Salt 1"]),
        ("salt, pepper and minced garlic", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
        ("salt, pepper, 2 garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper, 3 cloves of garlic, crushed", ["Salt 1", "Black Pepper 1", "Garlic 3clove"]),
        ("salt, pepper and a clove of garlic", ["Salt 1", "Black Pepper 1", "Garlic 1clove"]),
        ("olive oil, 2 large garlic cloves", ["Olive Oil 1", "Garlic 2clove"]),
        ("salt, pepper, 2 crushed garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("2 garlic cloves, salt, pepper", ["Garlic 2clove", "Salt 1", "Black Pepper 1"]),
        ("salt, pepper, 2 garlic", ["Salt 1", "Black Pepper 1", "Garlic 2"]),
        ("salt, cloves, cinnamon", ["Salt 1", "Cloves 1", "Cinnamon 1"]),
        ("salt, pepper, garlic (2 cloves)", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper, 1/2 tsp garlic", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
        ("salt, garlic, ground cloves", ["Salt 1", "Garlic 1", "Ground Cloves 1"]),
        ("salt, pepper, 2 small garlic cloves, peeled and sliced", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper, 2 medium peeled garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper and grated garlic", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
        ("salt, pepper and sliced garlic", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
    ] as [(String, [String])])
    func garlicAmongSeasoningsIsListed(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    /// The most of a range, as a line of its own reads it (`IngredientLineParser`).
    @Test("Garlic and bay leaves count in fractions, words and ranges, and garlic in heads", arguments: [
        ("½ garlic clove", "Garlic 1clove"), ("1/2 garlic clove", "Garlic 1clove"), ("half a garlic clove", "Garlic 1clove"),
        ("1½ garlic cloves", "Garlic 2clove"), ("1 1/2 garlic cloves", "Garlic 2clove"), ("1-1/2 garlic cloves", "Garlic 2clove"),
        ("2\u{00A0}½ garlic cloves", "Garlic 3clove"), ("1⁄2 garlic clove", "Garlic 1clove"),
        ("two garlic cloves", "Garlic 2clove"), ("three cloves of garlic, crushed", "Garlic 3clove"), ("Six garlic cloves", "Garlic 6clove"),
        ("2-3 garlic cloves", "Garlic 3clove"), ("2 – 3 garlic cloves", "Garlic 3clove"), ("2 to 3 garlic cloves", "Garlic 3clove"),
        ("two or three garlic cloves", "Garlic 3clove"), ("½-1 garlic clove", "Garlic 1clove"), ("garlic (2-3 cloves)", "Garlic 3clove"),
        ("four garlic cloves", "Garlic 4clove"), ("five garlic cloves", "Garlic 5clove"), ("ten garlic cloves", "Garlic 10clove"),
        ("1/2 a garlic clove", "Garlic 1clove"), ("one and a half garlic cloves", "Garlic 2clove"), ("half of a head of garlic", "Garlic 1head"),
        ("one half garlic clove", "Garlic 1clove"), ("half an garlic clove", "Garlic 1clove"), ("1/3 garlic clove", "Garlic 1clove"),
        ("1½-2 garlic cloves", "Garlic 2clove"), ("2—3 garlic cloves", "Garlic 3clove"),
        ("garlic cloves 2-3", "Garlic 3clove"), ("2 or 3 garlic cloves", "Garlic 3clove"),
        ("one bay leaf", "Bay Leaf 1"), ("1-2 bay leaves", "Bay Leaves 2"), ("two dried bay leaves", "Bay Leaves 2"),
        ("1 head of garlic", "Garlic 1head"), ("a head of garlic", "Garlic 1head"), ("2 garlic bulbs", "Garlic 2head"),
        ("a whole head of garlic", "Garlic 1head"), ("1 large garlic bulb, peeled", "Garlic 1head"), ("half a head of garlic", "Garlic 1head"),
        ("one teaspoon of paprika", "Paprika 1"), ("1-2 tsp paprika", "Paprika 1"), ("½ tsp paprika", "Paprika 1"),
    ])
    func amountsHoweverWrittenAreRead(food: String, row: String) {
        #expect(listed("salt, pepper, \(food)") == ["Salt 1", "Black Pepper 1", row])
        #expect(listed("olive oil, \(food)") == ["Olive Oil 1", row])
    }

    @Test("An amount beside a comma or an \"and\" stays with its own food", arguments: [
        ("salt, bay leaves 1-2, pepper", ["Salt 1", "Bay Leaves 2", "Black Pepper 1"]), ("salt,2-3 garlic cloves,pepper", ["Salt 1", "Garlic 3clove", "Black Pepper 1"]),
        ("salt,pepper,1/2 garlic clove", ["Salt 1", "Black Pepper 1", "Garlic 1clove"]),
        ("salt, garlic and a half tsp paprika", ["Salt 1", "Garlic 1", "Paprika 1"]),
        ("salt, one/two garlic cloves, pepper", ["Salt 1"]), ("salt, garlic, 2 and ½ tsp paprika", ["Salt 1"]),
    ])
    func anAmountStaysWithItsFood(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A fraction or a head in the line scales before it's rounded", arguments: [("½ garlic clove", 4.0, 2, "clove"), ("one half garlic clove", 4, 2, "clove"), ("one-half garlic clove", 4, 2, "clove"), ("1½ bay leaves", 2, 3, ""), ("half a head of garlic", 4, 2, "head")])
    func aWrittenAmountScalesBeforeRounding(food: String, factor: Double, quantity: Int, unit: String) throws {
        let last = try #require(RecipeShoppingList.items(from: ing("salt, pepper, \(food)", qty: 0, unit: ""), scaleFactor: factor).last)
        #expect(last.quantity == quantity)
        #expect(last.unit == unit)
    }

    @Test("Cloves beside garlic powder, granules or salt are the spice", arguments: ["garlic powder", "garlic granules", "garlic salt"])
    func clovesBesideDryGarlicAreTheSpice(garlic: String) {
        #expect(listed("\(garlic), cloves, cinnamon") == listed(garlic) + ["Cloves 1", "Cinnamon 1"])
    }

    @Test("\"Garlic and onion powder\" is two powders, and with a comma the garlic is fresh", arguments: [
        ("salt, garlic and onion powder", ["Salt 1", "Garlic Powder 1", "Onion Powder 1"]),
        ("onion & garlic granules, salt", ["Onion Granules 1", "Garlic Granules 1", "Salt 1"]),
        ("salt, minced garlic and onion powder", ["Salt 1", "Minced Garlic 1", "Onion Powder 1"]),
        ("salt, fresh garlic and onion powder", ["Salt 1", "Fresh Garlic 1", "Onion Powder 1"]),
        ("salt, garlic and chilli powder", ["Salt 1", "Garlic Powder 1", "Chilli Powder 1"]),
        ("salt, garlic, onion powder", ["Salt 1", "Garlic 1", "Onion Powder 1"]),
        ("salt, garlic and garlic powder", ["Salt 1", "Garlic 1", "Garlic Powder 1"]),
    ])
    func garlicAndOnionPowderIsTwoPowders(line: String, foods: [String]) {
        #expect(listed(line) == foods.map { $0.replacingOccurrences(of: " 1", with: "") }.flatMap { listed($0) })
    }

    @Test("Bay leaves among seasonings list as they do alone", arguments: [("salt, pepper, 2 bay leaves", 2.0), ("salt, pepper, 1 bay leaf", 1), ("salt, pepper, 3 dried bay leaves", 3)])
    func countedBayLeavesAreListed(line: String, count: Double) {
        let alone = line.contains("dried") ? "dried bay leaves" : count == 1 ? "bay leaf" : "bay leaves"
        #expect(listed(line) == ["Salt 1", "Black Pepper 1"] + listed(alone, qty: count))
    }

    @Test("A number in the line scales with the recipe, and the first food keeps the line's own amount")
    func aCountedSeasoningScales() {
        #expect(RecipeShoppingList.items(from: ing("salt, pepper, 2 garlic cloves", qty: 1, unit: "tsp"), scaleFactor: 2).map(\.quantity) == [1, 1, 4])
        #expect(listed("garlic cloves, salt and pepper", qty: 3) == ["Garlic 3clove", "Salt 1", "Black Pepper 1"])
        #expect(listed("garlic, salt and pepper", qty: 3, unit: "cloves") == listed("garlic", qty: 3, unit: "cloves") + ["Salt 1", "Black Pepper 1"])
    }

    @Test("Black and white pepper among seasonings are both listed", arguments: [
        ("salt, black and white pepper, and paprika", ["Salt 1", "Black Pepper 1", "White Pepper 1", "Paprika 1"]),
        ("salt, freshly ground white and black pepper, garlic powder", ["Salt 1", "White Pepper 1", "Black Pepper 1", "Garlic Powder 1"]),
    ])
    func bothPeppersAmongSeasoningsAreListed(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    // MARK: - Onions, lemons and limes among seasonings

    @Test("Onions, lemons and limes among seasonings are listed, by the number the line gives", arguments: [
        ("lemon, salt and pepper", ["Lemon 1", "Salt 1", "Black Pepper 1"]),
        ("salt, pepper and 1 onion", ["Salt 1", "Black Pepper 1", "Onion 1"]),
        ("salt, pepper and an onion", ["Salt 1", "Black Pepper 1", "Onion 1"]),
        ("salt, pepper and two onions", ["Salt 1", "Black Pepper 1", "Onions 2"]),
        ("salt, pepper and half an onion", ["Salt 1", "Black Pepper 1", "Onion 1"]),
        ("salt, pepper, 1/2 of a red onion", ["Salt 1", "Black Pepper 1", "Red Onion 1"]),
        ("salt, pepper, 2 large onions, finely chopped", ["Salt 1", "Black Pepper 1", "Onions 2"]),
        ("olive oil, 2-3 lemons", ["Olive Oil 1", "Lemons 3"]),
        ("2 limes, salt", ["Limes 2", "Salt 1"]),
        ("onion, garlic, salt", ["Onion 1", "Garlic 1", "Salt 1"]),
        ("salt, pepper, 4 spring onions", ["Salt 1", "Black Pepper 1", "Spring Onions 4"]),
        ("onion, black pepper", ["Onion 1", "Black Pepper 1"]),
        ("sea salt, onion, pepper", ["Salt 1", "Onion 1", "Black Pepper 1"]),
        ("salt, half a lemon, half a lime", ["Salt 1", "Lemon 1", "Lime 1"]),
        ("salt, half a large red onion", ["Salt 1", "Red Onion 1"]),
        ("salt, pepper, 1 extra-large onion", ["Salt 1", "Black Pepper 1", "Onion 1"]),
        ("salt, pepper and .5 onion", ["Salt 1", "Black Pepper 1", "Onion 1"]),
        ("lemon and lime juice, salt", ["Lemon Juice 1", "Lime Juice 1", "Salt 1"]),
    ] as [(String, [String])])
    func produceAmongSeasoningsIsListed(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("An onion or lemon in the line lists as it does alone, whatever its kind", arguments: [
        "onion", "red onion", "white onion", "brown onions", "yellow onion", "spring onions", "green onions", "lemon", "lemons", "lime", "limes", "chopped onion", "sliced lemon",
    ])
    func produceListsAsItDoesAlone(food: String) {
        #expect(listed("salt, pepper, 2 \(food)") == ["Salt 1", "Black Pepper 1"] + listed(food, qty: 2))
        #expect(listed("\(food), salt and pepper", qty: 2) == listed(food, qty: 2) + ["Salt 1", "Black Pepper 1"])
    }

    @Test("A pepper beside onion powder is the seasoning", arguments: [
        ("onion powder, garlic powder, pepper", ["Onion Powder 1", "Garlic Powder 1", "Black Pepper 1"]),
        ("garlic and onion granules, pepper, paprika", ["Garlic Granules 1", "Onion Granules 1", "Black Pepper 1", "Paprika 1"]),
    ])
    func pepperBesideOnionPowderIsTheSeasoning(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A decimal amount doesn't lose the foods beside it", arguments: [
        ("olive oil, .5 tsp salt, .25 tsp pepper", ["Olive Oil 1", "Salt 1", "Black Pepper 1"]),
        (".3 tsp salt, pepper, 1.5 tsp paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("salt, pepper, .5 garlic clove", ["Salt 1", "Black Pepper 1", "Garlic 1clove"]),
    ])
    func aDecimalKeepsEachFood(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A number of onions in the line scales with the recipe")
    func aCountedOnionScales() {
        #expect(RecipeShoppingList.items(from: ing("salt, pepper, half an onion", qty: 0, unit: ""), scaleFactor: 4).map(\.quantity) == [1, 1, 2])
        #expect(RecipeShoppingList.items(from: ing("salt, .25 onion, .75 lemon", qty: 0, unit: ""), scaleFactor: 8).map(\.quantity) == [1, 2, 6])
        #expect(RecipeShoppingList.items(from: ing("onion, salt and pepper", qty: 1, unit: ""), scaleFactor: 3).map(\.quantity) == [3, 1, 1])
    }

    @Test("Onions, lemons and limes are listed by a bunch, a weight, a decimal or the fruit a juice comes from", arguments: [
        ("salt, pepper, 1 bunch spring onions", ["Salt 1", "Black Pepper 1", "Spring Onions 1bunch"]),
        ("salt, pepper, a small bunch of spring onions", ["Salt 1", "Black Pepper 1", "Spring Onions 1bunch"]),
        ("salt, bunch of spring onions", ["Salt 1", "Spring Onions 1bunch"]),
        ("salt, 2 bunches green onions", ["Salt 1", "Green Onions 2bunch"]),
        ("salt, green onions", ["Salt 1", "Green Onions 1"]),
        ("salt, pepper, 200g onions", ["Salt 1", "Black Pepper 1", "Onions 200g"]),
        ("salt, pepper, 200 g red onions, sliced", ["Salt 1", "Black Pepper 1", "Red Onions 200g"]),
        ("salt, 1.5kg onions", ["Salt 1", "Onions 1500g"]),
        ("salt, 1.5 lemons", ["Salt 1", "Lemons 2"]),
        ("salt, 0.5 lemon", ["Salt 1", "Lemon 1"]),
        ("salt, 10.5 limes", ["Salt 1", "Limes 11"]),
        ("salt, pepper, 1.5 garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper and 1-1.5 garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper and 1.5-2 garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 2clove"]),
        ("salt, pepper, 1 whole lemon", ["Salt 1", "Black Pepper 1", "Lemon 1"]),
        ("salt, pepper and juice of 1 lemon", ["Salt 1", "Black Pepper 1", "Lemon 1"]),
        ("olive oil, juice of 2 large lemons, salt", ["Olive Oil 1", "Lemons 2", "Salt 1"]),
        ("salt, juice of half a lime", ["Salt 1", "Lime 1"]),
        ("salt, pepper, zest and juice of 2 limes", ["Salt 1", "Black Pepper 1", "Limes 2"]),
        ("salt, grated zest of 1 lemon, juice of 1 lemon", ["Salt 1", "Lemon 1"]),
        ("salt, 1 red and 1 white onion", ["Salt 1", "Red Onion 1", "White Onion 1"]),
        ("salt, 2 large red and 1 brown onion", ["Salt 1", "Red Onion 2", "Brown Onion 1"]),
        ("lemon, sliced, salt", ["Lemon 1", "Salt 1"]),
        ("lemon, juiced, salt", ["Lemon 1", "Salt 1"]),
        ("onion, quartered, salt", ["Onion 1", "Salt 1"]),
        ("salt, nutmeg, grated", ["Salt 1", "Nutmeg 1"]),
        ("salt, the juice of 1 lemon", ["Salt 1", "Lemon 1"]),
        ("salt, freshly squeezed juice of 2 limes", ["Salt 1", "Limes 2"]),
        ("salt, zest of 1 lemon, juice of 3 lemons", ["Salt 1", "Lemon 3"]),
        ("olive oil, juice of 2 lemons (about 6 tbsp), salt", ["Olive Oil 1", "Lemons 2", "Salt 1"]),
        ("juice of 2 lemons (6 tbsp) and juice of 2 limes, salt", ["Lemons 2", "Limes 2", "Salt 1"]),
        ("juice of 2 lemons (6 tbsp); salt", ["Lemons 2", "Salt 1"]),
        ("butter, and sugar", ["Butter 1", "Sugar 1"]),
        ("pepper (1 tsp), 2 onions", ["Black Pepper 1", "Onions 2"]),
        ("juice of 2 lemons (6 tbsp), salt and pepper", ["Lemons 2", "Salt 1", "Black Pepper 1"]),
        ("salt, zest of 3 lemons, juice of 1 lemon", ["Salt 1", "Lemons 3"]),
        ("salt, 1 onion, 200g onion", ["Salt 1", "Onion 1"]),
        ("salt, 2 lb onions", ["Salt 1", "Onions 2lbs"]),
        ("salt, 3 lbs onions", ["Salt 1", "Onions 3lbs"]),
        ("salt, 8 oz onions", ["Salt 1", "Onions 8oz"]),
        ("onion, peeled and thinly sliced, salt, pepper", ["Onion 1", "Salt 1", "Black Pepper 1"]),
        ("salt, garlic, minced, onion, diced", ["Salt 1", "Garlic 1", "Onion 1"]),
    ] as [(String, [String])])
    func produceIsListedHoweverItsMeasured(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A weight in words or decimals, or half a bunch, keeps every food in the line", arguments: [
        ("salt, 1.3kg onions", ["Salt 1", "Onions 1300g"]),
        ("salt, 1.3 kg red onions, sliced", ["Salt 1", "Red Onions 1300g"]),
        ("salt, .3kg onions", ["Salt 1", "Onions 300g"]),
        ("salt, 1-1.3kg onions", ["Salt 1", "Onions 1300g"]),
        ("salt, 200 grams onions", ["Salt 1", "Onions 200g"]),
        ("salt, 200 grams of onions", ["Salt 1", "Onions 200g"]),
        ("salt, pepper, 200grams onions", ["Salt 1", "Black Pepper 1", "Onions 200g"]),
        ("salt, 2 kilos onions", ["Salt 1", "Onions 2kg"]),
        ("salt, 1 pound onions", ["Salt 1", "Onions 1lbs"]),
        ("salt, a pound of lemons", ["Salt 1", "Lemons 1lbs"]),
        ("salt, half a pound of red onions", ["Salt 1", "Red Onions 8oz"]),
        ("salt, 8 ounces onions", ["Salt 1", "Onions 8oz"]),
        ("salt, half a bunch of spring onions", ["Salt 1", "Spring Onions 1bunch"]),
        ("salt, 1/2 of a small bunch of spring onions", ["Salt 1", "Spring Onions 1bunch"]),
        ("salt, 2.0 lemons", ["Salt 1", "Lemons 2"]),
        ("salt, 2.0kg onions", ["Salt 1", "Onions 2kg"]),
        ("salt, 200g red and 100g white onion", ["Salt 1", "Red Onion 200g", "White Onion 100g"]),
        ("salt, 200 grams red and 1.3 kg white onions", ["Salt 1", "Red Onion 200g", "White Onions 1300g"]),
        ("salt, 1.3kg red and 200 g white onions", ["Salt 1", "Red Onion 1300g", "White Onions 200g"]),
        ("salt, 200g red and 1 white onion", ["Salt 1", "Red Onion 200g", "White Onion 1"]),
        ("salt, 1.3kg red and 1.7kg white onions", ["Salt 1", "Red Onion 1300g", "White Onions 1700g"]),
        ("salt, half a pound of red and half a pound of white onions", ["Salt 1", "Red Onion 8oz", "White Onions 8oz"]),
        ("salt, 200 g of red and 100 g of white onions", ["Salt 1", "Red Onion 200g", "White Onions 100g"]),
        ("salt, 2.00 lemons", ["Salt 1", "Lemons 2"]),
        ("salt, 1.35 kg onions", ["Salt 1", "Onions 1350g"]),
        ("salt, 1.3 lbs. red onions", ["Salt 1", "Red Onions 21oz"]),
        ("salt, 1.3 ounces lemons", ["Salt 1", "Lemons 1oz"]),
        ("salt, 1.3 kilograms limes", ["Salt 1", "Limes 1300g"]),
    ] as [(String, [String])])
    func aWeightHoweverWrittenKeepsEachFood(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A weight or bunch that isn't clear, or is of another food, lists as before", arguments: [
        "salt, 200g red and white onions", "salt, 1.3 onions",
        "salt, 1.3kg 2 onions", "salt, 1.3-2kg onions", "salt, 1.2.3kg onions", "salt, 1.200 g onions", "salt, 1.000 g onions",
        "salt, 1 cup onions", "salt, grams onions",
    ])
    func anUnclearWeightIsntSplit(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    @Test("An amount in the middle of a typed or imported line stays with its own food", arguments: [
        ("salt, 1.3kg onions", ["Salt 1", "Onions 1300g"]),
        ("salt, 200g onions", ["Salt 1", "Onions 200g"]),
        ("salt, 200 grams onions", ["Salt 1", "Onions 200g"]),
        ("olive oil, 8 ounces onions, salt", ["Olive Oil 1", "Onions 8oz", "Salt 1"]),
        ("salt, 1 bunch spring onions", ["Salt 1", "Spring Onions 1bunch"]),
        ("salt, 200g red and 100g white onion", ["Salt 1", "Red Onion 200g", "White Onion 100g"]),
        ("salt, 300g lemons, 200 grams onions", ["Salt 1", "Lemons 300g", "Onions 200g"]),
        ("salt, 2.0kg onions", ["Salt 1", "Onions 2kg"]),
        ("salt, half a pound of red onions", ["Salt 1", "Red Onions 8oz"]),
        ("200g onions, salt", ["Onions 200g", "Salt 1"]),
        ("onions 200g, salt", ["Onions 200g", "Salt 1"]),
        ("salt 1 tsp, pepper", ["Salt 1", "Black Pepper 1"]),
        ("butter, 60g", ["Butter 60g"]),
    ])
    func anImportedWeightStaysWithItsFood(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    @Test("A weight, cup or bunch before a later sugar, butter, oil, juice or herb stays with it", arguments: [
        ("salt, 1/2 cup sugar", ["Salt 1", "Sugar 1cup"]),
        ("salt, 60 ml lemon juice", ["Salt 1", "Lemon Juice 60ml"]),
        ("salt, 1 bunch parsley", ["Salt 1", "Parsley 1bunch"]),
        ("butter, 100 g sugar, salt", ["Butter 1", "Sugar 100g", "Salt 1"]),
        ("butter, 100g sugar", ["Butter 1", "Sugar 100g"]),
        ("butter, 1 cup sugar, salt", ["Butter 1", "Sugar 1cup", "Salt 1"]),
        ("salt, pepper and 100g sugar", ["Salt 1", "Black Pepper 1", "Sugar 100g"]),
        ("salt, butter 100g", ["Salt 1", "Butter 100g"]),
        ("salt, 1.3kg butter", ["Salt 1", "Butter 1300g"]),
        ("salt, half a pound of butter", ["Salt 1", "Butter 8oz"]),
        ("salt, half a cup of olive oil", ["Salt 1", "Olive Oil 1cup"]),
        ("salt, 0.3 l sunflower oil", ["Salt 1", "Sunflower Oil 300ml"]),
        ("salt, 1 1/2 cups light brown sugar", ["Salt 1", "Light Brown Sugar 2cup"]),
        ("salt, 100 ml extra virgin olive oil", ["Salt 1", "Olive Oil 100ml"]),
        ("salt, 2 sticks unsalted butter, melted", ["Salt 1", "Unsalted Butter 2stick"]),
        ("salt, 1 large bunch fresh basil", ["Salt 1", "Basil 1bunch"]),
        ("salt, half a bunch of basil", ["Salt 1", "Basil 1bunch"]),
        ("salt, a handful of mint", ["Salt 1", "Mint 1bunch"]),
        ("salt, 2 sprigs thyme", ["Salt 1", "Thyme 2sprig"]),
        ("salt, 1 cup/200g sugar", ["Salt 1", "Sugar 1cup"]),
        ("salt, 1-2 cups sugar", ["Salt 1", "Sugar 2cup"]),
        ("salt, 1 tbsp sugar", ["Salt 1", "Sugar 1"]),
        ("200g butter, 100g sugar", ["Butter 200g", "Sugar 100g"]),
        ("butter 200g, sugar 100g", ["Butter 200g", "Sugar 100g"]),
        ("salt, 1 tsp sugar, 100g sugar", ["Salt 1", "Sugar 100g"]),
        ("salt, 2 dl olive oil", ["Salt 1", "Olive Oil 2dl"]),
        ("salt, 5 cl lime juice", ["Salt 1", "Lime Juice 5cl"]),
        ("salt, half a stick of butter", ["Salt 1", "Butter 1stick"]),
        ("salt, 1 bunch coriander", ["Salt 1", "Coriander 1bunch"]),
        ("ground cumin, 1 bunch coriander, salt", ["Ground Cumin 1", "Coriander 1bunch", "Salt 1"]),
        ("butter, 2 cups & 100g sugar, salt", ["Butter 2cup", "Sugar 100g", "Salt 1"]),
        ("butter, 2 cups and 100g sugar, salt", ["Butter 2cup", "Sugar 100g", "Salt 1"]),
        ("olive oil, 60 ml + 100g sugar, salt", ["Olive Oil 60ml", "Sugar 100g", "Salt 1"]),
        ("butter, 2 cups., 100g sugar", ["Butter 2cup", "Sugar 100g"]),
        ("salt, 50 ml or 60 ml olive oil", ["Salt 1", "Olive Oil 60ml"]),
        ("salt, 1.3-2kg onions", ["Salt 1", "Onions 2kg"]),
        ("salt, 200g-300g onions", ["Salt 1", "Onions 300g"]),
        ("salt, 1 quart vegetable oil", ["Salt 1", "Vegetable Oil 1qt"]),
        ("salt, half a pint of olive oil", ["Salt 1", "Olive Oil 1pt"]),
        ("salt, pepper, handful parsley", ["Salt 1", "Black Pepper 1", "Parsley 1bunch"]),
        ("salt, half a handful of parsley", ["Salt 1", "Parsley 1bunch"]),
        ("dried thyme, 1 bunch mint, salt", ["Dried Thyme 1", "Mint 1bunch", "Salt 1"]),
        ("dried thyme, 1 tsp mint, salt", ["Dried Thyme 1", "Dried Mint 1", "Salt 1"]),
    ] as [(String, [String])])
    func aLaterFoodKeepsItsMeasure(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    @Test("A later honey, syrup, sugar, butter or herb keeps its measure however it's described", arguments: [
        ("salt, 1/4 cup honey", ["Salt 1", "Honey 1cup"]),
        ("salt, 100g runny honey", ["Salt 1", "Runny Honey 100g"]),
        ("salt, 100g clear honey", ["Salt 1", "Clear Honey 100g"]),
        ("salt, 60 ml maple syrup", ["Salt 1", "Maple Syrup 60ml"]),
        ("salt, 200g golden syrup", ["Salt 1", "Golden Syrup 200g"]),
        ("salt, pepper and honey", ["Salt 1", "Black Pepper 1", "Honey 1"]),
        ("salt, 1 tbsp honey", ["Salt 1", "Honey 1"]),
        ("salt, 1 cup packed brown sugar", ["Salt 1", "Brown Sugar 1cup"]),
        ("salt, 1 cup firmly packed light brown sugar", ["Salt 1", "Light Brown Sugar 1cup"]),
        ("salt, 1 cup brown sugar, packed", ["Salt 1", "Brown Sugar 1cup"]),
        ("salt, 1 cup brown sugar, lightly packed", ["Salt 1", "Brown Sugar 1cup"]),
        ("salt, 100g golden caster sugar", ["Salt 1", "Golden Caster Sugar 100g"]),
        ("salt, 100g icing sugar", ["Salt 1", "Icing Sugar 100g"]),
        ("salt, 100g demerara sugar", ["Salt 1", "Demerara Sugar 100g"]),
        ("salt, 100g dark muscovado sugar", ["Salt 1", "Dark Muscovado Sugar 100g"]),
        ("salt, 100g softened butter", ["Salt 1", "Butter 100g"]),
        ("salt, 100g softened unsalted butter", ["Salt 1", "Unsalted Butter 100g"]),
        ("salt, 1 cup fresh basil leaves", ["Salt 1", "Basil Leaves 1cup"]),
        ("salt, 1 cup packed mint leaves", ["Salt 1", "Mint Leaves 1cup"]),
        ("ground cumin, 1 bunch coriander leaves, salt", ["Ground Cumin 1", "Coriander 1bunch", "Salt 1"]),
        ("1/4 cup honey, 1 tsp salt", ["Honey 1cup", "Salt 1"]),
        ("100g lightly salted butter, 50g sugar", ["Lightly Salted Butter 100g", "Sugar 50g"]),
        ("salt, 100g lightly softened butter", ["Salt 1", "Butter 100g"]),
        ("dried thyme, basil leaves", ["Dried Thyme 1", "Basil Leaves 1"]),
        ("dried basil leaves, oregano, salt", ["Dried Basil 1", "Oregano 1", "Salt 1"]),
        ("dried thyme, bay leaves, salt", ["Dried Thyme 1", "Bay Leaves 1", "Salt 1"]),
        ("100g butter, softened, 100g sugar, salt", ["Butter 100g", "Sugar 100g", "Salt 1"]),
        ("salt, 1 cup loosely packed basil leaves", ["Salt 1", "Basil Leaves 1cup"]),
        ("salt, 1 cup tightly packed basil leaves", ["Salt 1", "Basil Leaves 1cup"]),
        ("salt, 1 cup brown sugar, firmly packed", ["Salt 1", "Brown Sugar 1cup"]),
        ("salt, 1 cup brown sugar, loosely packed", ["Salt 1", "Brown Sugar 1cup"]),
        ("salt, 1 cup brown sugar, tightly packed", ["Salt 1", "Brown Sugar 1cup"]),
    ] as [(String, [String])])
    func aDescribedLaterFoodKeepsItsMeasure(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    @Test("A food on a line of its own lists without how it fills its cup", arguments: [
        ("1 cup packed brown sugar", "Brown Sugar 1cup"),
        ("1 cup firmly packed light brown sugar", "Light Brown Sugar 1cup"),
        ("1 cup tightly packed dark brown sugar", "Dark Brown Sugar 1cup"),
        ("1 cup well packed brown sugar", "Brown Sugar 1cup"),
        ("1 cup well-packed brown sugar", "Brown Sugar 1cup"),
        ("1 cup (packed) brown sugar", "Brown Sugar 1cup"),
        ("1 cup lightly packed basil leaves", "Basil Leaves 1cup"),
        ("1 cup loosely packed fresh basil leaves", "Basil Leaves 1cup"),
        ("1 cup fresh, lightly packed basil leaves", "Basil Leaves 1cup"),
        ("1 cup packed chopped parsley", "Parsley 1cup"),
        ("100g lightly softened butter", "Butter 100g"),
        ("100g slightly softened unsalted butter", "Unsalted Butter 100g"),
        ("salt, 1 cup well packed brown sugar", "Salt 1, Brown Sugar 1cup"),
        ("100g lightly salted butter", "Lightly Salted Butter 100g"),
        ("100g oil-packed tuna", "Tuna In Oil 100g"),
        ("100g packed in water, tuna", "Tuna In Water 100g"),
        ("1 cup packed dried basil", "Dried Basil 1cup"),
        ("1 cup lightly packed dried mint leaves", "Dried Mint 1cup"),
        ("1 cup packed dried red chillies", "Dried Red Chillies 1cup"),
        ("1 cup packed grated carrots", "Carrots 2"),
        ("1 cup firmly packed chopped onions", "Onions 1"),
        ("salt, garlic, slightly crushed", "Salt 1, Garlic 1"),
    ] as [(String, String)])
    func aPackedFoodListsAsTheFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A cup of a packed food covers a spoonful of it", arguments: [
        "packed brown sugar", "firmly packed brown sugar", "tightly packed brown sugar", "loosely packed brown sugar",
        "well packed brown sugar", "brown sugar, firmly packed",
    ])
    func aPackedFoodCoversASpoonful(name: String) throws {
        let line = try #require(RecipeShoppingList.item(from: ing(name, qty: 1, unit: "cup")))
        #expect(SpoonfulCover.foods(in: [line]) == ["brown sugar"])
    }

    @Test("A cup of a fresh herb covers a spoonful of it however it's packed", arguments: [
        "packed", "firmly packed", "tightly packed", "slightly packed", "well packed", "lightly packed", "loosely packed",
    ])
    func aPackedHerbIsTheOrdinaryKind(packing: String) throws {
        let line = try #require(RecipeShoppingList.item(from: ing("\(packing) fresh coriander", qty: 1, unit: "cup")))
        #expect(line.name == "Coriander")
        #expect(!line.namesItsKind)
    }

    @Test("Minced meat lists as mince, not as the meat it's made from", arguments: [
        ("500g minced beef", "Ground Beef 500g"),
        ("500g minced pork", "Ground Pork 500g"),
        ("1 lb minced chicken", "Ground Chicken 1lbs"),
        ("500g minced turkey", "Ground Turkey 500g"),
        ("500g minced lamb", "Ground Lamb 500g"),
        ("500g fresh minced pork", "Ground Pork 500g"),
        ("500g freshly minced lamb", "Ground Lamb 500g"),
        ("500g lean minced beef", "Ground Beef 500g"),
        ("500g beef, minced", "Ground Beef 500g"),
        ("500g lamb, finely minced, for the filling", "Ground Lamb 500g"),
        ("500g finely-minced lamb", "Ground Lamb 500g"),
        ("500g minced beef, browned", "Ground Beef 500g"),
        ("500g minced beef 5% fat", "Ground Beef 500g"),
        ("500g minced beef or pork", "Ground Beef Or Pork 500g"),
        ("500g minced beef and pork", "Ground Beef And Pork 500g"),
        ("500g minced pork/beef", "Ground Pork/Beef 500g"),
    ] as [(String, String)])
    func mincedMeatListsAsMince(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Every meat shops mince lists as mince", arguments: [
        "beef", "pork", "lamb", "chicken", "turkey", "veal", "venison", "bison", "duck", "goat", "mutton", "meat",
    ])
    func everyMincedMeat(meat: String) {
        for words in ["minced", "raw minced", "extra lean minced"] {
            #expect(listed("\(words) \(meat)", qty: 500, unit: "g") == ["Ground \(meat.capitalized) 500g"])
        }
        #expect(listed("frozen minced \(meat)", qty: 500, unit: "g") == ["Frozen Ground \(meat.capitalized) 500g"])
    }

    @Test("A saved line that says minced in a bracket, or has another bracket, lists as mince", arguments: [
        ("pork (minced)", "Ground Pork"), ("Beef (finely minced)", "Ground Beef"), ("minced lamb (20% fat)", "Ground Lamb"),
        ("minced beef (about 1 lb), browned", "Ground Beef"),
    ] as [(String, String)])
    func aBracketStillListsMince(name: String, food: String) {
        #expect(listed(name, qty: 500, unit: "g") == ["\(food) 500g"])
    }

    @Test("A food the cook minces lists as the food", arguments: [
        ("4 anchovies, minced", "Anchovies 4"),
        ("200g minced prawns", "Prawns 200g"),
        ("2 minced chicken breasts", "Chicken Breasts 2"),
        ("100g bacon, minced", "Bacon 100g"),
        ("300g turkey, cooked and minced", "Turkey 300g"),
        ("500g beef, sliced", "Beef 500g"),
        ("2 cups chicken, cooked, minced", "Chicken 2cup"),
        ("1 chicken, deboned, minced", "Chicken 1"),
        ("200g chicken, frozen", "Frozen Chicken 200g"),
        ("500g beef, lean", "Beef 500g"),
        ("500g chicken and minced pork", "Ground Pork 500g"),
        ("1 minced onion", "Onion 1"),
    ] as [(String, String)])
    func aFoodTheCookMincesKeepsItsName(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A food lists without how finely it's cut", arguments: [
        ("1 finely chopped onion", "Onion 1"),
        ("2 very thinly sliced red onions", "Red Onions 2"),
        ("1 cup coarsely chopped onion", "Onion 1"),
        ("1 cup thickly sliced carrots", "Carrots 2"),
        ("240g thickly sliced red bell pepper", "Red Bell Pepper 2"),
        ("100g roughly chopped walnuts", "Walnuts 100g"),
        ("50g freshly grated parmesan", "Parmesan 50g"),
        ("2 lightly beaten eggs", "Eggs 2"),
        ("1 bunch freshly chopped coriander", "Coriander 1bunch"),
        ("1 cup finely chopped dried rosemary", "Dried Rosemary 1cup"),
        ("1 tbsp chopped dried parsley", "Dried Parsley 1"),
        ("2 thinly sliced dried red chillies", "Dried Red Chillies 2"),
        ("2 finely chopped garlic cloves", "Garlic 2clove"),
        ("salt, thinly sliced onion", "Salt 1, Onion 1"),
        ("salt, 100g coarsely grated butter", "Salt 1, Butter 100g"),
        ("salt, very finely chopped garlic, pepper", "Salt 1, Garlic 1, Black Pepper 1"),
        ("500g finely minced beef", "Ground Beef 500g"),
        ("500g coarsely minced turkey", "Ground Turkey 500g"),
        ("100g finely chopped dried apricots", "Dried Apricots 100g"),
        ("200g roughly chopped frozen spinach", "Frozen Spinach 200g"),
        ("400g roughly chopped canned tomatoes", "Canned Tomatoes 400g"),
        ("100g finely ground almonds", "Finely Ground Almonds 100g"),
        ("100g lightly salted butter", "Lightly Salted Butter 100g"),
    ] as [(String, String)])
    func aDescribedCutListsAsTheFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A cup of a cut food covers a spoonful of it, and a cut herb is the fresh leaf", arguments: [
        "finely", "very finely", "roughly", "coarsely", "thinly", "thickly", "freshly", "lightly",
    ])
    func aDescribedCutIsTheOrdinaryKind(degree: String) throws {
        let butter = try #require(RecipeShoppingList.item(from: ing("\(degree) chopped butter", qty: 1, unit: "cup")))
        #expect(SpoonfulCover.foods(in: [butter]) == ["butter"])
        let herb = try #require(RecipeShoppingList.item(from: ing("\(degree) chopped coriander", qty: 1, unit: "tbsp")))
        #expect(herb.name == "Coriander")
        #expect(!herb.namesItsKind)
    }

    @Test("Frozen food lists as frozen, however the recipe writes it", arguments: [
        ("200g chopped frozen spinach", "Frozen Spinach 200g"),
        ("200g frozen chopped spinach", "Frozen Spinach 200g"),
        ("200g frozen spinach", "Frozen Spinach 200g"),
        ("200g frozen spinach, thawed and squeezed dry", "Frozen Spinach 200g"),
        ("200g spinach, frozen", "Frozen Spinach 200g"),
        ("200g onion masala, frozen or thawed", "Frozen Onion Masala 200g"),
        ("1 cup frozen corn and peas", "Frozen Corn And Peas 1cup"),
        ("300g frozen peeled deveined shrimp, thawed", "Frozen Shrimp 300g"),
        ("500g frozen yogurt", "Frozen Yogurt 500g"),
        ("4 frozen chicken breasts", "Frozen Chicken Breasts 4"),
    ] as [(String, String)])
    func frozenFoodListsAsFrozen(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A saved line that says frozen or dried in a bracket lists so", arguments: [
        ("peas (frozen)", "Frozen Peas"), ("apricots (dried)", "Dried Apricots"),
        ("frozen peas (or fresh)", "Peas"), ("figs (dried or fresh)", "Figs"), ("dried (or fresh) figs", "Figs"),
    ] as [(String, String)])
    func aBracketStillSaysFrozenOrDried(name: String, food: String) {
        #expect(listed(name, qty: 100, unit: "g") == ["\(food) 100g"])
    }

    @Test("An imported line that says how the food is sold in a bracket lists so", arguments: [
        ("1 cup peas (frozen)", "Frozen Peas 1cup"),
        ("200g peas (Frozen, thawed)", "Frozen Peas 200g"),
        ("200g spinach (frozen), chopped", "Frozen Spinach 200g"),
        ("peas (frozen) 200g", "Frozen Peas 200g"),
        ("1 cup (frozen) peas", "Frozen Peas 1cup"),
        ("2 (frozen) bananas", "Frozen Bananas 2"),
        ("50g porcini (dried)", "Dried Porcini 50g"),
        ("100g (dried) apricots", "Dried Apricots 100g"),
        ("1 tbsp thyme (dried)", "Dried Thyme 1"),
        ("400g tomatoes (canned)", "Canned Tomatoes 400g"),
        ("400g tomatoes (tinned, drained)", "Canned Tomatoes 400g"),
        ("500g beef (minced)", "Ground Beef 500g"),
        ("200g onions (pickled)", "Pickled Onions 200g"),
    ] as [(String, String)])
    func anImportedBracketSaysHowItsSold(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An imported bracket that allows fresh, or says nothing of what to buy, lists the plain food", arguments: [
        ("200g frozen peas (or fresh)", "Peas 200g"),
        ("200g frozen peas (fresh or frozen)", "Peas 200g"),
        ("50g dried figs (or fresh)", "Figs 50g"),
        ("200g peas (fresh or frozen)", "Peas 200g"),
        ("200g (fresh or frozen) peas", "Peas 200g"),
        ("200g peas (not frozen)", "Peas 200g"),
        ("200g chicken (frozen) breasts", "Chicken Breasts 200g"),
        ("100g butter (frozen)", "Butter 100g"),
        ("200g raspberries (I used frozen)", "Raspberries 200g"),
        ("1 (14 oz) can chickpeas", "Chickpeas 1can"),
        ("3 garlic cloves (minced)", "Garlic 3clove"),
        ("200g bell pepper (minced)", "Bell Pepper 2"),
        ("1 cup onion (fresh or frozen)", "Onion 1"),
        ("50g garlic (fresh or frozen)", "Garlic 10clove"),
        ("2 handfuls basil (or dried)", "Basil 1bunch"),
        ("salt, thyme (dried), pepper", "Salt 1, Thyme 1, Black Pepper 1"),
        ("basil, oregano and thyme (dried)", "Basil 1, Oregano 1, Thyme 1"),
    ] as [(String, String)])
    func anImportedBracketThatAllowsFreshKeepsThePlainName(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// The pack is how many to buy, not part of the food's name.
    @Test("A line counted in bags, boxes or packs lists the food in that many", arguments: [
        ("1 bag frozen peas", "Frozen Peas 1bag"),
        ("1 bag of frozen peas", "Frozen Peas 1bag"),
        ("2 bags frozen peas", "Frozen Peas 2bag"),
        ("1 (500g) bag frozen peas", "Frozen Peas 1bag"),
        ("1 bag peas, frozen", "Frozen Peas 1bag"),
        ("1/2 bag frozen peas", "Frozen Peas 1bag"),
        ("1 small bag spinach", "Spinach 1bag"),
        ("1 large bag of frozen chips", "Frozen Chips 1bag"),
        ("1 packet dried apricots", "Dried Apricots 1packet"),
        ("1 pack bacon", "Bacon 1pack"),
        ("2 packs of puff pastry", "Puff Pastry 2pack"),
        ("2 boxes shortcrust pastry", "Shortcrust Pastry 2box"),
        ("1 punnet strawberries", "Strawberries 1punnet"),
        ("1 tub cream cheese", "Cream Cheese 1tub"),
        ("1 bottle red wine", "Red Wine 1bottle"),
        ("1 pot double cream", "Double Cream 1pot"),
        ("1 pot full-fat yoghurt", "Full-Fat Yoghurt 1pot"),
        ("1 pot full fat yoghurt", "Full Fat Yoghurt 1pot"),
        ("2 sachets yeast", "Yeast 2sachet"),
        ("1 pack noodles", "Noodles 1pack"),
        ("2 bags of noodles", "Noodles 2bag"),
        ("1 pot of noodles", "Noodles 1pot"),
        ("1 medium bag salad", "Salad 1bag"),
        ("1 big bag of ice", "Ice 1bag"),
        // A pack of eight, not eight packs.
        ("8 pack burger buns", "Burger Buns 8"),
        ("12 pack eggs", "Eggs 12"),
        ("4 pack of naan", "Naan 4"),
        // Too few to be a pack of that many.
        ("2 pack bacon", "Bacon 2pack"),
        ("1.5 pack bacon", "Bacon 2pack"),
        // The weight says how much, so the pack isn't needed.
        ("500g bag frozen peas", "Frozen Peas 500g"),
        ("300ml pot double cream", "Double Cream 300ml"),
        ("2 x 400g bags frozen peas", "Frozen Peas 800g"),
        ("1 400g packet spaghetti", "Spaghetti 400g"),
        ("2kg bag potatoes", "Potatoes 2kg"),
        ("8 oz tub cream cheese", "Cream Cheese 8oz"),
        ("2 lb bag carrots", "Carrots 2lbs"),
        ("1 l bottle lemonade", "Lemonade 1l"),
        // No amount: one is enough.
        ("box of shortcrust pastry", "Shortcrust Pastry 1"),
    ] as [(String, String)])
    func aPackCountsTheFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A saved line's bracket after the pack is its size")
    func aSavedPackKeepsNoSize() {
        #expect(listed("bag (500g) frozen peas", qty: 2) == ["Frozen Peas 2bag"])
    }

    @Test("A saved line's bracket after the pack that says how the food is sold stays with it")
    func aSavedPackKeepsItsKind() {
        #expect(listed("bag (frozen) peas", qty: 1) == ["Frozen Peas 1bag"])
    }

    @Test("A jar, pouch or carton of a food that's sold no other way lists the food in that many", arguments: [
        ("1 jar passata", "Passata 1jar"),
        ("1 jar of tomato passata", "Tomato Passata 1jar"),
        ("2 cartons passata", "Passata 2carton"),
        ("1 small jar pesto", "Pesto 1jar"),
        ("1 jar basil pesto", "Basil Pesto 1jar"),
        ("1 jar basil passata", "Basil Passata 1jar"),
        ("1 jar passata with basil", "Passata With Basil 1jar"),
        ("1 jar tomato and basil passata", "Tomato And Basil Passata 1jar"),
        ("1 jar red pepper pesto", "Red Pepper Pesto 1jar"),
        ("1 jar sun-dried tomato pesto", "Sun-Dried Tomato Pesto 1jar"),
        ("2 jars of pasta sauce", "Pasta Sauce 2jar"),
        ("1 pouch curry paste", "Curry Paste 1pouch"),
        ("2 pouches tomato sauce", "Tomato Sauce 2pouch"),
        ("1 jar honey", "Honey 1jar"),
        ("1 jar coconut oil", "Coconut Oil 1jar"),
        ("1 jar of pickled onions", "Pickled Onions 1jar"),
        ("1 carton coconut milk", "Coconut Milk 1carton"),
        ("1 jar strawberry jam", "Strawberry Jam 1jar"),
        ("1 jar mango chutney", "Mango Chutney 1jar"),
        ("1 jar peanut butter", "Peanut Butter 1jar"), ("1 jar almond butter", "Almond Butter 1jar"), ("1 jar cashew butter", "Cashew Butter 1jar"),
        ("1 jar lemon curd", "Lemon Curd 1jar"),
        ("1 jar gherkins", "Gherkins 1jar"),
        ("1 jar marmalade", "Marmalade 1jar"),
        ("1 jar tahini", "Tahini 1jar"),
        ("1 carton chicken stock", "Chicken Stock 1carton"),
        ("1 carton double cream", "Double Cream 1carton"),
        ("1 jar olive tapenade", "Olive Tapenade 1jar"),
        ("1 jar olive paste", "Olive Paste 1jar"),
        ("1 jar olive oil", "Olive Oil 1jar"),
        ("2 cartons milk", "Milk 2carton"),
        ("450g jar pasta sauce", "Pasta Sauce 450g"),
        ("2 400 grams jars passata", "Passata 800g"),
        ("jar of honey", "Honey 1"),
        ("1 jar Marmite", "Marmite 1jar"), ("1 jar yeast extract", "Yeast Extract 1jar"), ("1 jar golden syrup", "Golden Syrup 1jar"),
        ("1 jar black treacle", "Black Treacle 1jar"), ("1 jar redcurrant jelly", "Redcurrant Jelly 1jar"), ("1 jar mint jelly", "Mint Jelly 1jar"),
        ("1 jar tomato purée", "Tomato Purée 1jar"),
    ] as [(String, String)])
    func aJarCountsWhatOnlyComesInOne(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A jar, pouch or carton stays where the food alone is another thing to buy, or keeps less long", arguments: [
        "Jar Green Olives", "Jar Peppers", "Jar Roasted Red Peppers", "Jar Artichoke Hearts In Oil", "Jar Anchovies", "Jar Cherries",
        "Pouch Salmon", "Pouch Rice", "Pouch Lentils", "Jar Chickpeas", "Jar Butter Beans", "Carton Egg Whites", "Pouch Milk",
        "Carton Egg Yolks", "Carton Strawberries", "Jar Pesto And Olives", "Jar Mustard Greens", "Jar Chicken Stock", "Pouch Vegetable Broth", "Pouch Coconut Milk",
        "Jar Mayo", "Jar Hummus", "Pouch Houmous", "Jar Bean Curd", "Jar Brown Sugar Baked Beans", "Carton Broth", "Carton Stock", "Carton Cream",
        "Jar Artichokes In Olive Oil", "Jar Peppers In Olive Oil", "Jar Peppers With Olive Oil", "Jar Peppers Plus Olive Oil", "Jar Cream", "Carton Shredded Cheese",
        "Jar White Bean Curd", "Jar Soybean Curd", "Jar Beef Stock Cubes", "Jar Peppers & Olive Oil", "Jar Peppers / Olive Oil",
        "Jar Black Olive Slices", "Jar Kalamata", "Jar Duck Fat", "Jar Butter", "Jar Cheddar", "Jar Pesto Or Pasta Sauce",
        "Jar Mayonnaise", "Jar Goat's Curd", "Jar Paneer Curd", "Jar Unsalted Butter",
        "Jar Curd", "Jar Tofu Curd", "Jar Peppers + Olive Oil", "Jar Homemade Tomato Passata",
    ])
    func aJarOfAnotherFoodStays(name: String) {
        #expect(listed(name.lowercased(), qty: 1) == ["\(name) 1"])
    }

    @Test("A carton of something dried isn't the fresh one", arguments: ["carton dried milk", "carton dried egg", "carton of dried buttermilk"])
    func aCartonOfDriedFoodStays(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 1, unit: "")))
        #expect(item.name.hasPrefix("Carton"))
    }

    @Test("Tomatoes that passata can stand in for stay with the vegetables", arguments: [
        "Chopped Tomatoes Or Passata", "2 tomatoes / passata", "plum tomatoes & passata", "tomatoes/passata",
        "tomatoes or tomato passata", "onion and tomato passata", "tomatoes & tomato passata", "tomatoes; passata",
        "tomatoes + passata", "homemade tomato passata", "home-made passata",
    ])
    func tomatoesOrPassataStayInProduce(name: String) {
        #expect(CategoryClassifier.categorize(name) == "Produce")
    }

    @Test("Passata is with the sauces", arguments: ["passata", "tomato passata", "jar passata"])
    func passataIsWithTheSauces(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 1, unit: "")))
        #expect(CategoryClassifier.categorize(item.name) == "Sauces & Condiments")
    }

    @Test("A bottle or pack covers a spoonful of the same food, and a sachet doesn't", arguments: [
        ("bottle", "vegetable oil", true), ("pack", "butter", true), ("bag", "sugar", true), ("sachet", "sugar", false),
        ("jar", "honey", true), ("carton", "milk", true), ("pouch", "tomato paste", true),
    ] as [(String, String, Bool)])
    func aPackCoversASpoonful(pack: String, food: String, isCovered: Bool) {
        let bought = RecipeShoppingList.items(from: ing("\(pack) \(food)", qty: 1, unit: ""))
        let items = bought.map {
            ShoppingListModel(name: $0.name, quantity: $0.quantity, unit: $0.unit, category: CategoryClassifier.categorize($0.name))
        }
        #expect(SpoonfulCover.foods(in: items) == (isCovered ? [IngredientNormalizer.strictFoodKey(food)] : []))
    }

    @Test("A pack word that's part of the food, or stands with no food, stays", arguments: [
        ("2 tea bags", "Tea Bags 2"),
        ("1 pack choi", "Pack Choi 1"),
        ("1 bottle gourd", "Bottle Gourd 1"),
        ("200g pot barley", "Pot Barley 200g"),
        ("2 pot noodles", "Pot Noodles 2"),
        ("1 pot roast", "Pot Roast 1"),
        ("8 pot stickers", "Pot Stickers 8"),
        ("1 pot pie", "Pot Pie 1"),
        ("1 box grater", "Box Grater 1"),
        ("1 pack each of peas and beans", "Pack Each Of Peas And Beans 1"),
        ("1 bag full of spinach", "Bag Full Of Spinach 1"),
        ("1 box of six eggs", "Box Of Six Eggs 1"),
        ("1 pack of four burger buns", "Pack Of Four Burger Buns 1"),
        ("50ml pot still whiskey", "Pot Still Whiskey 50ml"),
        ("1 bottle brush", "Bottle Brush 1"),
        ("1 box cutter", "Box Cutter 1"),
        ("1 tub gurnard", "Tub Gurnard 1"),
        // Tuna and olives alone are the fresh ones, which last days and would hide the packet when at home.
        ("1 packet tuna", "Packet Tuna 1"),
        ("1 pack of tuna", "Pack Of Tuna 1"),
        ("1 pot olives", "Pot Olives 1"),
        ("1 tub of green olives", "Tub Of Green Olives 1"),
        // Nobody measures a pack by the spoon or cup.
        ("2 tbsp bottle masala", "Bottle Masala 1"),
        ("2 cups pot liquor", "Pot Liquor 2cup"),
        ("1 cup tub yoghurt", "Tub Yoghurt 1cup"),
        // These say how it's kept: a jar of olives isn't the fresh ones at home, and lasts a year.
        ("1 jar of olives", "Jar Of Olives 1"),
        ("1 jar salsa", "Jar Salsa 1"), ("1 jar of pickles", "Jar Of Pickles 1"), ("1 jar mincemeat", "Jar Mincemeat 1"),
        ("200g jar garlic", "Jar Garlic 200g"),
        ("450g jar bell peppers", "Jar Bell Peppers 450g"),
        ("1 pouch tuna", "Pouch Tuna 1"),
        ("1 carton orange juice", "Carton Orange Juice 1"),
        ("1 jar", "Jar 1"),
        ("1 bag or 200g spinach", "Bag Or 200G Spinach 1"),
        ("2 bagels", "Bagels 2"),
        ("1 jarred pepper", "Jarred Pepper 1"),
    ] as [(String, String)])
    func aPackWordInTheFoodStays(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Frozen food goes to the freezer aisle", arguments: ["frozen spinach", "chopped frozen berries", "prawns, frozen, peeled"])
    func frozenFoodIsInTheFreezerAisle(name: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing(name, qty: 200, unit: "g")))
        #expect(CategoryClassifier.categorize(item.name) == "Frozen")
    }

    @Test("A food that may be fresh, or that the cook freezes, keeps its plain name", arguments: [
        ("200g fresh or frozen peas", "Peas 200g"),
        ("200g frozen or fresh peas", "Peas 200g"),
        ("200g fresh (or frozen) peas", "Peas 200g"),
        ("200g peas, fresh or frozen", "Peas 200g"),
        ("200g peas (or frozen)", "Peas 200g"),
        ("200g peas, not frozen", "Peas 200g"),
        ("200g frozen peas, or fresh", "Peas 200g"),
        ("200g frozen or canned corn", "Corn 200g"),
        ("200g peas, frozen or canned", "Peas 200g"),
        ("200g fresh salmon, never frozen", "Salmon 200g"),
        ("200g raspberries, don't use frozen", "Raspberries 200g"),
        ("500g beef, partially frozen, thinly sliced", "Beef 500g"),
        ("500g pork, frozen for 30 minutes", "Pork 500g"),
        ("500g prawns, peeled and frozen", "Prawns 500g"),
        ("3 bananas, sliced, frozen", "Bananas 3"),
        ("100g frozen butter, grated", "Butter 100g"),
        ("100g butter, frozen and grated", "Butter 100g"),
        ("200g raspberries, plus frozen ones to serve", "Raspberries 200g"),
        ("500g vanilla ice cream", "Vanilla Ice Cream 500g"),
    ] as [(String, String)])
    func foodNotSoldFrozenKeepsItsName(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Dried fruit and mushrooms list as dried, however the recipe writes them", arguments: [
        ("100g chopped dried apricots", "Dried Apricots 100g"),
        ("100g dried apricots", "Dried Apricots 100g"),
        ("100g dried apricots, chopped", "Dried Apricots 100g"),
        ("100g dried chopped apricots", "Dried Apricots 100g"),
        ("100g apricots, dried", "Dried Apricots 100g"),
        ("50g dried cherries and cranberries", "Dried Cherries And Cranberries 50g"),
        ("200g dried mixed fruit", "Dried Mixed Fruit 200g"),
        ("20g sliced dried porcini mushrooms", "Dried Porcini Mushrooms 20g"),
        ("6 dried shiitake mushrooms, soaked and finely chopped", "Dried Shiitake Mushrooms 6"),
        ("20g dried porcini", "Dried Porcini 20g"),
        ("50g dried apple rings", "Dried Apple Rings 50g"),
        ("50g dried pineapple chunks", "Dried Pineapple Chunks 50g"),
    ] as [(String, String)])
    func driedFruitAndMushroomsListAsDried(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// The dried food's name alone would leave the second one off the list.
    @Test("Each food named beside a dried one is its own line, in its own aisle", arguments: [
        ("2 tsp dried mint, and 2 tbsp fresh", "Dried Mint 1, Mint 1"), ("2 tsp dried mint, plus 1 tbsp fresh to serve", "Dried Mint 1, Mint 1"),
        ("2 tsp dried mint, and two tbsp fresh", "Dried Mint 1, Mint 1"), ("1 tsp dried basil, plus a handful of fresh leaves", "Dried Basil 1, Basil 1bunch"),
        ("1 tsp ground ginger, 1 tbsp fresh", "Ground Ginger 1, Ginger 1"), ("1 tsp ground ginger, 1 tbsp fresh ginger, grated", "Ground Ginger 1, Ginger 1"),
        ("1 tsp ground ginger, 100ml milk", "Ground Ginger 1, Milk 100ml"), ("50 g dried ginger, almonds", "Dried Ginger 50g, Almonds 1"),
        ("100g dried apricots, strawberries", "Dried Apricots 100g, Strawberries 1"), ("100g dried apricots, chopped, almonds", "Dried Apricots 100g, Almonds 1"),
        ("100g dried apricots (soaked), almonds", "Dried Apricots 100g, Almonds 1"), ("100g dried figs, 100g dried apricots", "Dried Figs 100g, Dried Apricots 100g"),
        ("dried ginger, garlic powder", "Dried Ginger 1, Garlic Powder 1"), ("1 tsp thyme, dried, salt", "Dried Thyme 1, Salt 1"),
        ("100g dried figs, 50 g walnuts and honey", "Dried Figs 100g, Walnuts 50g, Honey 1"), ("50g dried ginger, cloves", "Dried Ginger 50g, Cloves 1"),
        ("100g dried figs, 2 eggs", "Dried Figs 100g, Eggs 2"), ("100g dried figs, 2 to 3 tbsp honey", "Dried Figs 100g, Honey 1"),
        ("2 dried red chillies, 2 bay leaves", "Dried Red Chillies 2, Bay Leaves 2"), ("2 dried red chillies, 2 fresh chillies", "Dried Red Chillies 2, Chillies 2"),
        ("100g dried apricots, raisins", "Dried Apricots 100g, Raisins 1"), ("100g dried figs, toasted almonds", "Dried Figs 100g, Toasted Almonds 1"),
        ("2 tsp dried mint, 2 tbsp chopped fresh", "Dried Mint 1, Mint 1"), ("1 tsp ground ginger, plus 1 tbsp grated fresh", "Ground Ginger 1, Ginger 1"),
        ("2 tsp dried mint, plus a small bunch fresh", "Dried Mint 1, Mint 1bunch"), ("1 tsp dried mint, 4 fresh sprigs", "Dried Mint 1, Mint 4"),
        ("100g dried figs, a large handful of walnuts", "Dried Figs 100g, Walnuts 1handful"), ("100g dried figs, 1 egg", "Dried Figs 100g, Egg 1"),
        ("1 tsp dried red chilli, 2 cloves garlic, crushed", "Dried Red Chilli 1, Garlic 2clove"), ("50 g dried ginger, 1 tbsp cumin, ground", "Dried Ginger 50g, Cumin 1"),
        ("100g dried figs, a few walnuts", "Dried Figs 100g, Walnuts 1"), ("100g dried figs, 2 large eggs", "Dried Figs 100g, Large Eggs 2"),
    ] as [(String, String)])
    func foodsBesideADriedOneListApart(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A food joined to a dried one with no comma is its own line", arguments: [
        ("2 tsp dried mint plus 2 tbsp fresh", "Dried Mint 1, Mint 1"), ("2 tsp dried mint; 2 tbsp fresh", "Dried Mint 1, Mint 1"),
        ("2 tsp dried mint & 2 tbsp fresh", "Dried Mint 1, Mint 1"), ("2 tsp dried mint + 2 tbsp fresh", "Dried Mint 1, Mint 1"),
        ("2 tsp dried mint and 2 tbsp fresh", "Dried Mint 1, Mint 1"), ("2 tsp dried mint and about two tbsp fresh", "Dried Mint 1, Mint 1"),
        ("1 tsp dried mint plus ½ cup fresh, chopped", "Dried Mint 1, Mint 1cup"), ("2 tsp dried mint plus fresh to serve", "Dried Mint 1, Mint 1"),
        ("2 tsp dried mint plus a handful of fresh leaves", "Dried Mint 1, Mint 1bunch"), ("2 tsp dried mint, crushed plus 2 tbsp fresh", "Dried Mint 1, Mint 1"),
        ("1 tsp thyme, dried plus 1 tbsp fresh", "Dried Thyme 1, Thyme 1"), ("1 tsp ground ginger plus 1 tbsp fresh", "Ground Ginger 1, Ginger 1"),
        ("1 tsp ground ginger and 1 tsp cinnamon", "Ground Ginger 1, Cinnamon 1"), ("1 tsp dried thyme plus 1 bay leaf", "Dried Thyme 1, Bay Leaf 1"),
        ("100g dried figs plus 50g walnuts and honey", "Dried Figs 100g, Walnuts 50g, Honey 1"), ("100g dried apricots; almonds", "Dried Apricots 100g, Almonds 1"),
        ("2 tsp dried mint plus 2 tbsp fresh plus extra to serve", "Dried Mint 1, Mint 1"),
        ("1 tsp ground ginger plus 1-inch piece fresh", "Ground Ginger 1, Ginger 1"),
        ("2 tsp dried mint plus 2 tbsp fresh; chopped", "Dried Mint 1, Mint 1"), ("2 tsp dried mint and half a cup of fresh", "Dried Mint 1, Mint 1cup"),
        ("100g dried fruit, 50g walnuts plus raisins", "Dried Fruit 100g, Walnuts 50g, Raisins 1"),
        ("2 dried red chillies plus 1 fresh chilli", "Dried Red Chillies 2, Chilli 1"),
    ] as [(String, String)])
    func foodsJoinedToADriedOneListApart(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// "Dried" with an amount and no food is more of the food before it, which listed as "Mint Plus 1 Dried", or as Mint alone after a comma.
    @Test("The dried form of a fresh food named before it is its own line", arguments: [
        ("2 tbsp fresh mint plus 1 tsp dried", "Mint 1, Dried Mint 1"), ("2 tbsp fresh mint, 1 tsp dried", "Mint 1, Dried Mint 1"),
        ("2 tbsp fresh mint and 1 tsp dried", "Mint 1, Dried Mint 1"), ("2 tbsp fresh mint; 1 tsp dried", "Mint 1, Dried Mint 1"),
        ("2 tbsp fresh mint, chopped, plus 1 tsp dried", "Mint 1, Dried Mint 1"), ("2 tbsp chopped fresh mint, plus one tsp dried", "Mint 1, Dried Mint 1"),
        ("1 bunch fresh basil plus 1 tsp dried", "Basil 1bunch, Dried Basil 1"), ("2 tbsp fresh mint plus 1 tsp dried mint", "Mint 1, Dried Mint 1"),
        ("2 tbsp fresh mint plus 1 tsp dried leaves", "Mint 1, Dried Mint 1"), ("2 tbsp fresh mint plus 1 tsp dried to serve", "Mint 1, Dried Mint 1"),
        ("2 tbsp fresh mint plus 1 tsp dried, salt", "Mint 1, Dried Mint 1, Salt 1"), ("1 tbsp fresh ginger plus 1 tsp ground", "Ginger 1, Ground Ginger 1"),
        ("1 tbsp grated ginger, 1 tsp ground ginger", "Ginger 1, Ground Ginger 1"), ("200g fresh figs plus 50g dried", "Figs 200g, Dried Figs 50g"),
        ("2 fresh red chillies plus 1 dried", "Red Chillies 2, Dried Red Chillies 1"), ("250g mushrooms, 20g dried", "Mushrooms 250g, Dried Mushrooms 20g"),
        ("2 tbsp fresh mint plus 1 tsp dried plus extra to serve", "Mint 1, Dried Mint 1"), ("2 tbsp mint, fresh, plus 1 tsp dried", "Mint 1, Dried Mint 1"),
        ("250g chestnut mushrooms plus 20g dried mushrooms", "Chestnut Mushrooms 250g, Dried Mushrooms 20g"),
        ("200g fresh figs plus 50g dried and 50g walnuts", "Figs 200g, Dried Figs 50g, Walnuts 50g"),
        ("2 tbsp peeled ginger plus 1 tsp ground", "Ginger 1, Ground Ginger 1"), ("2 tbsp fresh mint plus 1/2 tsp dried", "Mint 1, Dried Mint 1"),
        ("2 tbsp fresh mint, ½ tsp dried", "Mint 1, Dried Mint 1"), ("2 tbsp fresh mint plus 1 1/2 tsp dried", "Mint 1, Dried Mint 1"),
        ("100g frozen raspberries plus 20g dried", "Frozen Raspberries 100g, Dried Raspberries 20g"),
        ("1 thumb ginger plus 1 tsp ground", "Ginger 1, Ground Ginger 1"),
    ] as [(String, String)])
    func driedFormOfAFreshFoodListsApart(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// The page calls dried oregano "Oregano" and dried Thai chillies "Thai Chillies", so beside the fresh one the dried one says which it is.
    @Test("A food whose dried form lists by its plain name is two lines beside the fresh one", arguments: [
        ("1 tsp dried oregano plus 1 tbsp fresh", "Dried Oregano 1, Oregano 1"), ("1 tsp dried oregano, 1 tbsp fresh", "Dried Oregano 1, Oregano 1"),
        ("1 tsp dried oregano and 1 tbsp fresh oregano", "Dried Oregano 1, Oregano 1"), ("1 tsp oregano, dried, plus 1 tbsp fresh", "Dried Oregano 1, Oregano 1"),
        ("1 tbsp fresh oregano plus 1 tsp dried", "Oregano 1, Dried Oregano 1"), ("1 tbsp fresh oregano, 1 tsp dried", "Oregano 1, Dried Oregano 1"),
        ("2 Thai chillies plus 3 dried", "Thai Chillies 2, Dried Thai Chillies 3"), ("3 dried Thai chillies plus 2 fresh", "Dried Thai Chillies 3, Thai Chillies 2"),
        ("2 bird's eye chillies, sliced, plus 3 dried", "Bird's Eye Chillies 2, Dried Bird's Eye Chillies 3"),
        ("1 dried Kashmiri chilli plus 1 fresh", "Dried Kashmiri Chilli 1, Kashmiri Chilli 1"),
        ("1 bunch fresh coriander plus 1 tsp ground", "Coriander 1bunch, Ground Coriander 1"), ("1 bunch coriander, 1 tsp ground coriander", "Coriander 1bunch, Ground Coriander 1"),
        ("1 tsp ground coriander plus 1 bunch fresh", "Ground Coriander 1, Coriander 1bunch"), ("1 tsp ground coriander, plus a handful of fresh leaves", "Ground Coriander 1, Coriander 1bunch"),
        ("1 bunch fresh coriander plus 1 tsp dried", "Coriander 1bunch, Dried Coriander 1"),
        ("1 tsp ground turmeric plus 1 tbsp fresh", "Ground Turmeric 1, Turmeric 1"), ("1 tbsp grated fresh turmeric plus 1 tsp ground", "Turmeric 1, Ground Turmeric 1"),
        ("1 tsp ground coriander plus 50g walnuts", "Ground Coriander 1, Walnuts 50g"), ("1 tsp ground coriander, 100ml milk", "Ground Coriander 1, Milk 100ml"),
        ("1 tsp ground coriander plus 1 small bunch fresh coriander, chopped", "Ground Coriander 1, Coriander 1bunch"),
        ("1 tsp ground coriander and 1 tsp ginger", "Ground Coriander 1, Ground Ginger 1"), ("1 tsp ground coriander and 1 tsp cumin", "Ground Coriander 1, Ground Cumin 1"),
        ("1 bunch fresh coriander plus 1 tsp dried coriander leaves", "Coriander 1bunch, Coriander Leaves 1"),
        ("1 tbsp fresh oregano leaves plus 1 tsp dried oregano leaves", "Oregano Leaves 1, Dried Oregano 1"),
        ("1 tbsp fresh oregano plus 1 tsp dried leaves", "Oregano 1, Dried Oregano 1"), ("1 tsp dry oregano plus 1 tbsp fresh", "Dried Oregano 1, Oregano 1"),
        ("2 bird's eye chillies plus 3 dried bird's eye chillies", "Bird's Eye Chillies 2, Dried Bird's Eye Chillies 3"),
        ("2 Thai chillies plus 1 dried Thai chilli", "Thai Chillies 2, Dried Thai Chilli 1"), ("1 tsp dried oregano, 1 tbsp fresh optional", "Dried Oregano 1, Oregano 1"),
        ("1 tsp dried oregano plus 1 bunch fresh oregano, washed and dried", "Dried Oregano 1, Oregano 1bunch"),
        ("1 tbsp fresh oregano leaves plus 1 tsp dried", "Oregano Leaves 1, Dried Oregano 1"), ("2 small Thai chillies plus 3 dried", "Small Thai Chillies 2, Dried Thai Chillies 3"),
        ("1 Thai chilli plus 3 dried Thai chillies", "Thai Chilli 1, Dried Thai Chillies 3"), ("1 tsp dried rubbed oregano plus 1 tbsp fresh", "Dried Oregano 1, Oregano 1"),
        ("1 tsp dried oregano, plus 1 tsp dried oregano for the sauce", "Oregano 1, Oregano 1"),
        ("3 dried Thai chillies plus 2 cloves garlic", "Thai Chillies 3, Garlic 2clove"), ("1 tsp dried oregano plus 1 tsp salt", "Oregano 1, Salt 1"),
    ] as [(String, String)])
    func plainNamedDriedFoodListsApart(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// The new name is worth having for its shelf: the jar isn't with the fresh herbs.
    @Test("The dried one of the two is with the dried spices", arguments: [
        "1 tsp dried oregano plus 1 tbsp fresh", "3 dried Thai chillies plus 2 fresh", "1 tsp dry oregano plus 1 tbsp fresh", "1 tsp dried rubbed oregano plus 1 tbsp fresh",
    ])
    func plainNamedDriedFoodHasItsOwnAisle(line: String) {
        let parsed = IngredientLineParser.parse(line)
        let names = RecipeShoppingList.items(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit)).map(\.name)
        #expect(names.map { CategoryClassifier.categorize($0) == "Dried Spices & Seasonings" } == [true, false])
    }

    @Test("A swap or a note on one of these stays one line", arguments: [
        "1 tbsp fresh oregano or 1 tsp dried", "1 tbsp fresh oregano (or 1 tsp dried)", "1 tsp dried oregano, or 1 tbsp fresh", "1 tsp dried oregano plus 1 tbsp fresh to replace",
        "1 tsp dried oregano plus extra to serve", "2 Thai chillies, or 3 dried", "1 tsp dried oregano, 1 tbsp fresh, whichever you have",
        "1 tsp ground coriander, 1 bunch fresh, either is fine", "1 tbsp fresh oregano, 1 tsp dried, your choice", "1 tsp dried thyme, 1 tbsp fresh, whichever you have",
        "1 bunch coriander, washed and dried", "1 tsp ground coriander, toasted",
        "1 tsp ground coriander plus 2 tbsp dukkah", "1 tsp dried oregano",
    ])
    func plainNamedDriedFoodStaysOneLine(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).count == 1)
    }

    @Test("A dried swap for a fresh food, or a note on drying it, stays one line", arguments: [
        "1 tbsp fresh thyme or 1 tsp dried", "1 tbsp fresh thyme, or 1 tsp dried", "1 tbsp fresh thyme (1 tsp dried)", "1 tbsp fresh thyme (or 1 tsp dried)",
        "1 tbsp fresh mint, 1 tsp dried to replace", "1 tbsp fresh mint, 1 tsp dried instead", "1 tbsp fresh mint, 1 tsp if dried",
        "250g mushrooms, dried and sliced", "200g fresh figs, half dried", "20g mint leaves, washed and dried", "1 tbsp fresh ginger, ground",
        "1 tbsp fresh basil, 1 tsp dried, to replace", "1 tbsp fresh basil, 1 tsp dried, if you can't get fresh", "1 tbsp fresh basil, sliced / 1 tsp dried",
        "2 tbsp fresh mint, or if unavailable, 1 tsp dried", "2 tbsp fresh mint, if you can't find it, 1 tsp dried", "2 tbsp fresh mint, alternatively, 1 tsp dried",
        "1 tbsp fresh thyme, 1 tsp dried, as an alternative", "1 tbsp fresh thyme, 1 tsp dried, not both", "1 tbsp fresh thyme, 1 tsp dried, whichever you have", "1 tbsp fresh thyme, 1 tsp dried, or to taste",
        "2 tbsp fresh mint, 2 tbsp fresh parsley, 1 tsp dried",
        "2 tbsp fresh mint plus 50g dukkah plus 1 tsp dried", "200g fresh figs plus 50g dried and dukkah", "200g fresh figs plus 50g dried plus dukkah",
    ])
    func driedSwapForAFreshFoodStaysOneLine(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).count == 1)
    }

    /// With no amount of its own, a food after "and" may be part of the dried one's name; after "or" it stands in for it.
    @Test("A line that joins no second food to buy stays one line", arguments: [
        "1 tsp dried rosemary and thyme", "100g dried fruit and nut mix", "1 tsp dried thyme or 1 tbsp fresh", "2 tsp dried mint plus extra to serve",
        "2 tsp dried mint plus more for sprinkling", "20g dried porcini and 500ml boiling water", "1 tbsp plus 1 tsp dried mint",
        "2 dried figs and a bit of patience", "100g dried figs plus 50g walnuts and 2 tbsp dukkah",
        "100g dried figs plus 50g walnuts plus extra dukkah", "100g dried fruit; 50g walnuts; sultanas", "25g dried mushrooms plus 1 onion plus porcini",
        "1 tsp dried basil plus 1 tbsp fresh to replace",
    ])
    func driedFoodJoinedToNoOtherStaysOneLine(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).count == 1)
    }

    /// Typed by hand or saved by an older import, the bracket is still in the name.
    @Test func driedSwapInASavedBracketStaysOneLine() {
        #expect(listed("fresh thyme (1 tsp dried)", qty: 1, unit: "tbsp").count == 1)
    }

    @Test("Dried food keeps the kind or form its line names, in the same aisle", arguments: [
        ("dried red chilli, crushed", "tsp", "Dried Red Chilli, Crushed"), ("dried chillies, flakes", "tsp", "Dried Chillies, Flakes"),
        ("dried porcini, powdered", "tbsp", "Dried Porcini, Powdered"), ("dried mushrooms, porcini", "g", "Dried Mushrooms, Porcini"),
        ("dried mushrooms such as porcini", "g", "Dried Mushrooms Such As Porcini"), ("dried mushrooms, such as cep", "g", "Dried Mushrooms, Such As Cep"),
        ("dried red chillies such as kashmiri", "", "Dried Red Chillies Such As Kashmiri"), ("dried mushrooms (porcini)", "g", "Dried Mushrooms (Porcini)"),
        ("dried fruit, apricots and figs", "g", "Dried Fruit, Apricots And Figs"), ("dried fruit, raisins and sultanas", "g", "Dried Fruit, Raisins And Sultanas"),
        ("dried fruit, such as apricots, dates and figs", "g", "Dried Fruit, Such As Apricots, Dates And Figs"),
    ] as [(String, String, String)])
    func driedFoodKeepsItsKind(written: String, unit: String, name: String) {
        #expect(RecipeShoppingList.items(from: ing(written, qty: 2, unit: unit)).map(\.name) == [name])
        // Plain "dried fruit" has no aisle; naming the apricots gives it theirs.
        let plain = written.hasPrefix("dried fruit") ? "Dried Apricots" : written.split(separator: ",")[0].split(separator: "(")[0].components(separatedBy: " such")[0]
        #expect(CategoryClassifier.categorize(name) == CategoryClassifier.categorize(plain))
    }

    @Test("A note on how dried food is prepared or used leaves its name alone", arguments: [
        ("dried porcini, soaked in 500 ml boiling water", "g", "Dried Porcini"), ("dried porcini, soaked, water reserved", "g", "Dried Porcini"),
        ("dried red chillies, crushed", "", "Dried Red Chillies"), ("dried red chillies, stalks removed", "", "Dried Red Chillies"),
        ("dried apricots, cut into strips", "g", "Dried Apricots"), ("dried figs, if you like", "g", "Dried Figs"),
        ("dried mint, or 2 tbsp fresh", "tsp", "Dried Mint"), ("dried mint, not fresh", "tsp", "Dried Mint"), ("dried thyme, crushed", "tsp", "Dried Thyme"),
        ("dried porcini, soaked in liquid such as stock", "g", "Dried Porcini"), ("dried figs, if you'd like some", "g", "Dried Figs"),
        ("dried chillies, omit if you don't like spicy food", "", "Dried Chillies"), ("dried chillies, more if you like heat", "", "Dried Chillies"),
        ("dried cranberries, or other dried fruit such as raisins", "g", "Dried Cranberries"), ("dried cherries, cranberries, or raisins", "g", "Dried Cherries"),
        ("dried porcini, ground", "g", "Dried Porcini"), ("dried chillies, whole or flakes", "", "Dried Chillies"),
        ("dried figs, walnuts and a bit of patience", "g", "Dried Figs"), ("dried ginger, ground", "slice", "Dried Ginger"),
        ("dried basil, 1 tbsp fresh to replace", "tsp", "Dried Basil"), ("dried basil, 1 tbsp fresh for each tsp dried", "tsp", "Dried Basil"),
        ("dried chillies, whole", "", "Dried Chillies"), ("dried porcini, 1 cup hot water to soak", "g", "Dried Porcini"),
    ] as [(String, String, String)])
    func notesOnDriedFoodAreLeftOut(written: String, unit: String, name: String) {
        #expect(RecipeShoppingList.items(from: ing(written, qty: 2, unit: unit)).map(\.name) == [name])
    }

    @Test("Every fruit and mushroom sold both ways lists as dried", arguments: [
        "apples", "apricots", "bananas", "blueberries", "cherries", "cranberries", "figs", "fruit", "mango", "peaches", "pears",
        "pineapple", "raspberries", "strawberries", "mushrooms", "porcini", "shiitake",
    ])
    func everyDriedFruit(fruit: String) {
        #expect(listed("dried \(fruit)", qty: 50, unit: "g") == ["Dried \(fruit.capitalized) 50g"])
    }

    @Test("Fruit and mushrooms that may be fresh, or another food made of them, keep their name", arguments: [
        ("100g fresh or dried figs", "Figs 100g"),
        ("100g dried or fresh figs", "Figs 100g"),
        ("100g dried figs, or fresh", "Figs 100g"), ("20g dried mushrooms such as porcini, or fresh", "Mushrooms 20g"),
        ("200g mushrooms, dried well", "Mushrooms 200g"),
        ("250g mushrooms, dried and sliced", "Mushrooms 250g"),
        ("100g dried apricots or almonds", "Apricots Or Almonds 100g"),
        ("200g blueberries, washed and dried", "Blueberries 200g"),
        ("200g mushrooms, wiped, dried and sliced", "Mushrooms 200g"),
        ("1 tsp dried mango powder", "Mango Powder 1"),
        ("200g dried red lentils", "Red Lentils 200g"),
        ("2 apricots", "Apricots 2"),
    ] as [(String, String)])
    func otherFruitKeepsItsName(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("The leaves of any herb are a food of their own", arguments: [
        "oregano", "basil", "thyme", "rosemary", "sage", "parsley", "dill", "tarragon", "marjoram", "mint", "coriander",
    ])
    func herbLeavesKeepTheirMeasure(herb: String) {
        let parsed = IngredientLineParser.parse("salt, 1 cup \(herb) leaves")
        #expect(SeasoningLine.seasonings(in: parsed.name)?.last?.name == "\(herb) leaves")
        #expect(SeasoningLine.seasonings(in: parsed.name)?.last?.unit == "cup")
    }

    @Test("A food that only holds one of these words lists as before", arguments: [
        "salt, 100g honey mustard", "salt, 1 cup honey nut cereal", "salt, 200g honey roast ham", "salt, 1 cup mint leaves tea",
        "salt, 100g packed tuna", "salt, 100g softened cream cheese", "honey and salt", "salt, 100g golden sugar",
        "pepper, softened, onion, salt", "pepper, lightly softened, salt",
    ])
    func aFoodNamedAfterADescribedOneIsntSplit(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    @Test("A cup of sugar later in the line scales with the recipe")
    func aLaterMeasureScales() {
        let lines = RecipeShoppingList.items(from: ing("salt, 1/2 cup sugar", qty: 0, unit: ""), scaleFactor: 4)
        #expect(lines.map(\.quantity) == [1, 2])
        #expect(lines.map(\.unit) == ["", "cup"])
    }

    @Test("A number with no measure, or a food that only holds one of these words, lists as before", arguments: [
        "salt, 2 sugar", "salt, 1 cup sugar snap peas", "salt, 400g butter beans", "salt, 1 cup mint tea", "salt, 100g butter lettuce",
        "salt, cup sugar", "salt, 1 cup 100g sugar",
    ])
    func anUnclearMeasureOfAnotherFoodIsntSplit(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    @Test("The first food keeps an amount written after it, whatever the later foods weigh", arguments: [
        ("olive oil 2 tbsp, 200g onions", 2.0, "tbsp"), ("butter 2 tbsp and 200g onions, salt", 2, "tbsp"), ("onions 200g, lemons 300g", 200, "g"),
        ("garlic 3 cloves, 1 bunch spring onions", 3, "clove"), ("salt 1 tsp, 2 onions", 1, "tsp"), ("onions 200g, salt, 2 lemons", 200, "g"),
        ("garlic 2, 200g onions", 0, ""), ("salt and 200g onions, pepper", 0, ""),
        ("salt 1 tsp, paprika", 1, "tsp"), ("salt, 1 tsp, paprika", 1, "tsp"), ("butter, 60g melted, salt", 60, "g"), ("garlic, 3 cloves crushed, salt", 3, "clove"),
        ("olive oil 2-3 tbsp, 1 tsp salt", 3, "tbsp"), ("parsley, 1 bunch chopped and salt", 1, "bunch"),
        ("olive oil, 2 tbsp to serve, salt", 2, "tbsp"), ("salt, 1 tsp to taste, pepper", 1, "tsp"), ("Salt, 1 tsp Optional, pepper", 1, "tsp"),
        ("garlic, 3 cloves garlic, salt", 3, "clove"), ("olive oil, 1 tbsp extra virgin olive oil, salt", 1, "tbsp"),
        ("salt and pepper - 1 tsp freshly ground, 2 onions, salt", 1, "tsp"),
        ("butter, 2 cups, 100g sugar", 2, "cup"), ("butter 100g, 1 cup sugar, salt", 100, "g"),
        // Not split as written, so moving the amount would lose the later food from Groceries.
        ("salt and 1 cup plain flour", 1, "cup"), ("salt, 1/2 cup plain flour", 0.5, "cup"), ("salt, 1 cup sugar snap peas", 1, "cup"),
    ])
    func theFirstFoodKeepsItsTrailingAmount(line: String, quantity: Double, unit: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(parsed.quantity == quantity)
        #expect(parsed.unit == unit)
    }

    @Test("A spoonful, pinch or clove in the middle of a line stays with the food after it", arguments: [
        ("salt, 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, ½ tsp ground cumin, pepper", ["Salt 1", "Ground Cumin 1", "Black Pepper 1"]),
        ("salt, 1-2 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, 1 to 2 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, 1 or 2 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, 1 tsp garlic salt, pepper", ["Salt 1", "Garlic Salt 1", "Black Pepper 1"]),
        ("salt, 1 tsp. paprika", ["Salt 1", "Paprika 1"]),
        ("salt, 1 tsp paprika, 2 onions", ["Salt 1", "Paprika 1", "Onions 2"]),
        ("salt, pepper and 1 tsp paprika", ["Salt 1", "Black Pepper 1", "Paprika 1"]),
        ("salt, 1 pinch nutmeg", ["Salt 1", "Nutmeg 1"]),
        ("salt, 1 tsp paprika to taste", ["Salt 1", "Paprika 1"]),
        ("salt, 1 tsp pepper", ["Salt 1", "Black Pepper 1"]),
        ("salt, 3 cloves garlic", ["Salt 1", "Garlic 3clove"]),
        ("salt, 3 cloves garlic, crushed", ["Salt 1", "Garlic 3clove"]),
        ("salt, 1 tsp garlic and onion powder", ["Salt 1", "Garlic Powder 1", "Onion Powder 1"]),
    ] as [(String, [String])])
    func aLaterSpoonfulIsntTheFirstFoods(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(parsed.quantity == 0)
        #expect(parsed.unit == "")
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    /// The import gave the paprika's spoonful to the salt, and the list kept the two as one food: "Salt And Paprika".
    @Test("An amount after \"and\" stays with the food after it", arguments: [
        ("salt and 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("cumin and 1 tsp paprika", ["Cumin 1", "Paprika 1"]),
        ("salt & 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt plus 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt and ½ tsp smoked paprika", ["Salt 1", "Smoked Paprika 1"]),
        ("salt and 1-2 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt and about 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt and 1 heaped tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt and 1 tsp/5 ml paprika", ["Salt 1", "Paprika 1"]),
        ("salt and 200g onions", ["Salt 1", "Onions 200g"]),
        ("salt and 1.3-2kg onions", ["Salt 1", "Onions 2kg"]),
        ("salt and 1/2 cup sugar", ["Salt 1", "Sugar 1cup"]),
        ("salt and 3 cloves garlic", ["Salt 1", "Garlic 3clove"]),
        ("salt and 2 onions", ["Salt 1", "Onions 2"]),
        ("olive oil and 50g butter", ["Olive Oil 1", "Butter 50g"]),
        ("dried oregano and 2 tbsp chopped parsley", ["Oregano 1", "Parsley 1"]),
    ] as [(String, [String])])
    func anAmountAfterAndIsntTheFirstFoods(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(parsed.quantity == 0)
        #expect(parsed.unit == "")
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    /// The spoonful hid the number of fruits, so one was bought.
    @Test("A spoonful of the juice of some fruits is that many fruits to buy", arguments: [
        ("butter and 2 tbsp juice of 2 lemons", ["Butter 1", "Lemons 2"]),
        ("butter, 2 tbsp juice of 2 lemons", ["Butter 1", "Lemons 2"]),
        ("salt and 60ml juice from 3 limes", ["Salt 1", "Limes 3"]),
        ("olive oil and 1 tsp zest and juice of 2 lemons", ["Olive Oil 1", "Lemons 2"]),
        ("salt plus 1½ tbsp of fresh juice of 2 lemons", ["Salt 1", "Lemons 2"]),
        ("2 tbsp butter and 2 tbsp juice of 2 lemons", ["Butter 1", "Lemons 2"]),
    ] as [(String, [String])])
    func aSpoonfulOfJuiceKeepsItsFruits(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    @Test("An amount after \"and\" that isn't a second food's leaves the line whole", arguments: [
        "butter and 2 tbsp butter", "oil and 1 tbsp vegetable oil", "salt and 1 tsp paprika or cayenne", "salt and 1 tsp paprika crisps",
        "basil and 1 tsp thyme, dried", "olive oil and 200g pepper",
    ])
    func anAmountAfterAndThatIsntAnotherFoods(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).count == 1)
    }

    @Test("An amount that's about right, or said in two measures, stays with its food", arguments: [
        ("salt, about 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, approx. 1 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, approximately 1 to 2 tsp paprika", ["Salt 1", "Paprika 1"]),
        ("salt, roughly 200g onions", ["Salt 1", "Onions 200g"]),
        ("salt, about 2 onions", ["Salt 1", "Onions 2"]),
        ("salt, about half an onion", ["Salt 1", "Onion 1"]),
        ("salt, about 3 cloves garlic", ["Salt 1", "Garlic 3clove"]),
        ("salt, juice of about 2 lemons", ["Salt 1", "Lemons 2"]),
        ("salt, 1 tsp/5 ml paprika", ["Salt 1", "Paprika 1"]),
        ("salt, 1/2 tsp / 2.5ml paprika, pepper", ["Salt 1", "Paprika 1", "Black Pepper 1"]),
        ("salt, 1-2 tsp/5-10 ml paprika", ["Salt 1", "Paprika 1"]),
        ("salt, about 1 tbsp/15 ml olive oil", ["Salt 1", "Olive Oil 1"]),
        ("salt, 200g/7oz onions", ["Salt 1", "Onions 200g"]),
        ("salt, 1.3kg/3lb onions", ["Salt 1", "Onions 1300g"]),
        ("salt, 1.3kg/2lb 14oz onions", ["Salt 1", "Onions 1300g"]),
        ("salt, 200g/about 7oz onions", ["Salt 1", "Onions 200g"]),
        // The first food's own amount.
        ("butter, about 60g melted, salt", ["Butter 60g", "Salt 1"]),
        ("butter, 60g/2oz melted, salt", ["Butter 60g", "Salt 1"]),
        ("olive oil, 2 tbsp/30 ml, salt", ["Olive Oil 1", "Salt 1"]),
        ("salt, 1 tsp/5 ml to taste, pepper", ["Salt 1", "Black Pepper 1"]),
        // One food.
        ("about 2 onions", ["Onions 2"]),
        ("about 1 tsp paprika", ["Paprika 1"]),
        ("approx 200g flour", ["Flour 200g"]),
        ("paprika 1 tsp/5 ml", ["Paprika 1"]),
        // A slash between foods is still "or".
        ("salt, 1 tbsp olive oil/butter", ["Salt 1"]),
    ] as [(String, [String])])
    func anApproximateOrDoubledAmountStaysWithItsFood(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    /// Recipes saved before the import read "about" keep the whole line as their food's name, with no amount. Typed, or Xcode gives up on
    /// the list's type.
    private static let namesHoldingTheirAmount: [(name: String, foods: [String])] = [
        ("about 2 onions", ["Onions 2"]), ("About 2 Onions", ["Onions 2"]), ("approx. 3 eggs", ["Eggs 3"]), ("~2 carrots", ["Carrots 2"]),
        ("roughly 2-3 tomatoes", ["Tomatoes 3"]), ("about 1/2 cucumber", ["Cucumber 1"]), ("about 1½ cucumbers", ["Cucumbers 2"]),
        ("about 2 onions, salt", ["Onions 2", "Salt 1"]),
        ("about 3 or so onions", ["Onions 3"]), ("about 1 and 1/2 onions", ["Onions 2"]),
        ("about 1 inch ginger", ["Ginger 1inch"]), ("about 2 in-season peaches", ["In-Season Peaches 2"]),
        ("about 15/16 oz tomatoes", ["Tomatoes 1oz"]), ("about 11/16 cup rice", ["Rice 1cup"]),
        // Which food, or what size: not how many.
        ("about 70% dark chocolate", ["About 70% Dark Chocolate 1"]), ("about 93/7 ground beef", ["About 93/7 Ground Beef 1"]),
        ("about 80/20 ground beef", ["About 80/20 Ground Beef 1"]), ("about 12 in baguette", ["About 12 In Baguette 1"]),
        // No food left to list: the line stays as saved.
        ("about 2", ["About 2 1"]), ("about 2 (onions)", ["About 2 1"]),
    ]

    @Test("A saved line that still opens with about lists its food and amount", arguments: namesHoldingTheirAmount)
    func aSavedApproximateAmountIsRead(name: String, foods: [String]) {
        #expect(listed(name) == foods)
    }

    @Test("A saved line that opens with about scales, and keeps an amount it already has")
    func aSavedApproximateAmountScales() {
        let onions = RecipeShoppingList.items(from: ing("about 2 onions", qty: 0, unit: ""), scaleFactor: 3)
        #expect(onions.map(\.name) == ["Onions"])
        #expect(onions.map(\.quantity) == [6])
        #expect(RecipeShoppingList.items(from: ing("about 2 onions", qty: 5, unit: "")).map(\.quantity) == [5])
    }

    /// Typed, or Xcode gives up on the list's type.
    private static let namesKeepingAbout: [(name: String, quantity: Double, unit: String, foods: [String])] = [
        ("about flour", 200, "g", ["Flour 200g"]), ("~ flour", 200, "g", ["Flour 200g"]), ("approx. paprika", 1, "tsp", ["Paprika 1"]),
        ("roughly red onions", 200, "g", ["Red Onions 200g"]), ("about garlic, minced", 3, "clove", ["Garlic 3clove"]),
        ("about 2- chopped tomatoes", 3, "can", ["Tomatoes 3can"]), ("about 2 to flour", 3, "cup", ["Flour 3cup"]),
        ("about onions, salt", 200, "g", ["Onions 200g", "Salt 1"]),
        ("about of flour", 200, "g", ["Flour 200g"]), ("environ de farine", 200, "g", ["Farine 200g"]), ("About of garlic", 3, "clove", ["Garlic 3clove"]),
        ("about 1.5- potatoes", 2, "kg", ["Potatoes 2kg"]), ("about 1/2 or flour", 1, "cup", ["Flour 1cup"]),
        // Which food, or how it's cut: not the amount's "about".
        ("about 70% dark chocolate", 100, "g", ["About 70% Dark Chocolate 100g"]),
        ("about 5-spice powder", 200, "g", ["About 5-Spice Powder 200g"]),
        ("about 5 spice powder", 200, "g", ["About 5 Spice Powder 200g"]),
    ]

    /// The same imports lifted a measured amount and left its "about" at the front of the name.
    @Test("A saved name that kept the about of its amount lists its food", arguments: namesKeepingAbout)
    func aSavedNameDropsTheAboutOfItsAmount(name: String, quantity: Double, unit: String, foods: [String]) {
        #expect(listed(name, qty: quantity, unit: unit) == foods)
    }

    @Test("A cut that opens with roughly isn't an amount", arguments: [
        "roughly chopped parsley", "roughly torn basil", "Roughly cut carrots", "roughly chop parsley", "roughly broken pasta", "bread, about stale", "roughly mashed potatoes",
    ])
    func aRoughCutIsKept(name: String) {
        let saved = ing(name, qty: 200, unit: "g")
        #expect(RecipeShoppingList.readingAbout(saved).writtenName == name)
    }

    @Test("Half a kilo written .5 kg lists as half a kilo", arguments: [
        (".5 kg flour", ["Flour 500g"]), ("about .5 kg flour", ["Flour 500g"]), ("flour .5kg", ["Flour 500g"]),
        ("salt, .5 kg onions", ["Salt 1", "Onions 500g"]), ("salt, .5 tsp paprika", ["Salt 1", "Paprika 1"]),
        (".5 onion", ["Onion 1"]), ("olive oil, .5 tsp salt", ["Olive Oil 1", "Salt 1"]),
    ])
    func anAmountWithNoDigitBeforeItsPoint(line: String, foods: [String]) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == foods)
    }

    @Test("Half a bunch and a decimal weight scale before they round")
    func writtenWeightsScale() {
        let lines = RecipeShoppingList.items(from: ing("salt, half a bunch of spring onions, 1.3kg onions", qty: 0, unit: ""), scaleFactor: 4)
        #expect(lines.map(\.quantity) == [1, 2, 5200])
        #expect(lines.map(\.unit) == ["", "bunch", "g"])
    }

    @Test("An amount before the line's first food stays with the food it measures", arguments: [
        ("juice of 4 lemons, olive oil, salt", 2, "tbsp", ["Lemons 4", "Olive Oil 1", "Salt 1"]),
        ("juice of 2 lemons, salt", 60, "ml", ["Lemons 2", "Salt 1"]),
        ("freshly squeezed juice of 2 lemons, salt", 60, "ml", ["Lemons 2", "Salt 1"]),
        ("finely grated zest of 1 lemon, juice of 2 lemons, salt", 0, "", ["Lemon 2", "Salt 1"]),
        ("red and 1 white onion, salt", 1, "", ["Red Onion 1", "White Onion 1", "Salt 1"]),
        ("olive oil, red and white onion", 2, "tbsp", ["Olive Oil 1", "Red Onion 1", "White Onion 1"]),
        ("large bunch spring onions, salt", 1, "", ["Spring Onions 1bunch", "Salt 1"]),
        ("200g onions, salt", 2, "", ["Onions 400g", "Salt 1"]),
        ("onions, salt", 200, "g", ["Onions 200g", "Salt 1"]),
        ("onion, halved, salt", 3, "", ["Onion 3", "Salt 1"]),
        ("onions (1 pound), salt", 2, "", ["Onions 2", "Salt 1"]),
        ("onions [450g], salt", 2, "", ["Onions 2", "Salt 1"]),
        ("8-ounce onions, salt", 2, "", ["Onions 16oz", "Salt 1"]),
        ("red and 100g white onion, salt", 200, "g", ["Red Onion 200g", "White Onion 100g", "Salt 1"]),
    ] as [(String, Double, String, [String])])
    func theLinesAmountStaysWithItsFood(line: String, qty: Double, unit: String, foods: [String]) {
        #expect(listed(line, qty: qty, unit: unit) == foods)
    }

    @Test("One amount for two colours of onion lists as before", arguments: [
        ("red and white onions, salt", 1, "kg"), ("red and white onions, butter", 2, ""), ("salt, 2 red and white onions", 0, ""),
    ])
    func anAmountSharedByTwoOnionsIsntSplit(line: String, qty: Double, unit: String) {
        #expect(RecipeShoppingList.linesApart(from: ing(line, qty: qty, unit: unit)) == nil)
    }

    @Test("A pepper cut like a vegetable isn't black pepper", arguments: [
        "pepper, sliced, garlic, minced", "pepper, diced, olive oil", "pepper, halved, butter", "paprika, pepper, thinly sliced, butter",
        "pepper, chopped (1 cup), salt", "pepper, roughly chopped, 1 cup, salt", "pepper  (1 cup), salt, garlic", "salt, pepper, chopped (1 cup)",
    ])
    func aCutPepperIsntTheSeasoning(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    @Test("A cut that belongs to the food after the pepper keeps every food", arguments: [
        ("salt, pepper, chopped parsley", ["Salt 1", "Black Pepper 1", "Parsley 1"]),
        ("salt and pepper, chopped parsley", ["Salt 1", "Black Pepper 1", "Parsley 1"]),
        ("salt, pepper, minced garlic", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
        ("salt, pepper, chopped onion", ["Salt 1", "Black Pepper 1", "Onion 1"]),
        ("salt, pepper, peeled garlic cloves", ["Salt 1", "Black Pepper 1", "Garlic 1"]),
        ("salt, garlic, pepper, thinly sliced", ["Salt 1", "Garlic 1", "Black Pepper 1"]),
    ])
    func aCutAfterPepperKeepsEachFood(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A bunch, a weight and a juice's lemons scale with the recipe")
    func measuredProduceScales() {
        let lines = RecipeShoppingList.items(from: ing("salt, 1 bunch spring onions, 200g onions, juice of 1 lemon", qty: 0, unit: ""), scaleFactor: 3)
        #expect(lines.map(\.quantity) == [1, 3, 600, 3])
        #expect(lines.map(\.unit) == ["", "bunch", "g", ""])
    }

    @Test("Weighed onions add up with a line of their own")
    func weighedOnionListsAsItDoesAlone() {
        #expect(listed("salt, 200g onions") == ["Salt 1"] + listed("onions", qty: 200, unit: "g"))
        #expect(listed("salt, 1 bunch spring onions") == ["Salt 1"] + listed("spring onions", qty: 1, unit: "bunch"))
    }

    @Test("An amount, juice or colour that isn't clear lists as before", arguments: [
        "salt, pepper and juice of lemon", "salt, juice of 1 orange", "salt, juice of 2 lemons or limes", "salt, red or white onion", "salt, 1 red, garlic",
        "salt, pepper and 1 whole garlic", "salt, 200g 2 onions", "salt, kg onions", "salt, 1.3 lemons", "lemon, juiced and zested",
        "onion, peeled, sliced", "salt, pepper and lemon juice of 1 kind",
    ])
    func anUnclearMeasureIsntSplit(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    @Test("The juice or zest of a number of lemons or limes, a line of its own, lists the fruit", arguments: [
        ("juice of 1 lemon", ["Lemon 1"]), ("Juice of 2 Limes", ["Limes 2"]), ("juice of a lemon", ["Lemon 1"]),
        ("juice of 1/2 lemon", ["Lemon 1"]), ("juice of half a lime", ["Lime 1"]), ("juice of two lemons", ["Lemons 2"]),
        ("juice of 1-2 lemons", ["Lemons 2"]), ("juice of 1 large lemon", ["Lemon 1"]), ("the juice of 1½ limes", ["Limes 2"]),
        ("zest of 1 lemon", ["Lemon 1"]), ("finely grated zest of 2 lemons", ["Lemons 2"]), ("zest and juice of 1 lime", ["Lime 1"]),
        ("freshly squeezed juice of 1 lemon, to taste", ["Lemon 1"]), ("juice of 1 lemon, optional", ["Lemon 1"]),
        ("juice of 1 lemon, strained", ["Lemon 1"]), ("juice of 2 lemons, freshly squeezed", ["Lemons 2"]),
        ("juice of 1 lemon (about 3 tbsp)", ["Lemon 1"]), ("juice of 1 lemon, about 1/4 cup", ["Lemon 1"]), ("juice of 2 limes (60ml), strained", ["Limes 2"]),
        ("juice of 2 lemons (6 tbsp.)", ["Lemons 2"]), ("juice of 1 lemon, approx. 2 tablespoons", ["Lemon 1"]), ("zest of 1 lime, roughly 1 tsp", ["Lime 1"]),
        ("zest of 1 unwaxed lemon", ["Lemon 1"]), ("juice of 2 large organic lemons", ["Lemons 2"]), ("juice from 1 lemon", ["Lemon 1"]),
        ("fresh juice of 1 lemon", ["Lemon 1"]), ("juice and finely grated zest of 1 lemon", ["Lemon 1"]),
        ("juice and freshly grated zest of 1 lemon", ["Lemon 1"]), ("juice of 1 lemon, approximately 9 teaspoons", ["Lemon 1"]), ("juice of 1 lemon (around 40ml)", ["Lemon 1"]),
        ("zest of 1 lemon, juice of 2 lemons", ["Lemon 2"]), ("zest of 1 lemon and juice of 1 lemon", ["Lemon 1"]),
    ] as [(String, [String])])
    func juiceOfAFruitListsTheFruit(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    @Test("A measure of the juice isn't a number of lemons")
    func aMeasureOfJuiceKeepsTheFruitsNumber() {
        #expect(listed("juice of 2 lemons", qty: 60, unit: "ml") == ["Lemons 2"])
        #expect(listed("juice of 1 lemon", qty: 2, unit: "tbsp") == ["Lemon 1"])
        // What the import leaves of "juice of 1 lemon, about 45ml".
        #expect(listed("juice of 1 lemon, about", qty: 45, unit: "ml") == ["Lemon 1"])
    }

    @Test("The fruit a juice comes from scales before it rounds")
    func juiceOfAFruitScales() {
        #expect(RecipeShoppingList.items(from: ing("juice of half a lemon", qty: 0, unit: ""), scaleFactor: 4).map(\.quantity) == [2])
        #expect(RecipeShoppingList.items(from: ing("juice of 2 lemons", qty: 60, unit: "ml"), scaleFactor: 3).map(\.quantity) == [6])
    }

    @Test("A juice with no number, another fruit or a choice lists as before", arguments: [
        "juice of lemon", "juice of 1 orange", "juice of 1 lemon or lime", "juice of 1 lemon or 2 limes", "juice of 1 lemon and 1 lime",
        "lemon juice", "lemon zest", "juice", "1 lemon", "lemon, juiced", "juice of 1 lemon thyme", "juice of 1 tin pineapple", "juice of 1 preserved lemon",
        "juice of 2 lemons [6 tbsp]", "juice of 2 lemons (2 tbsp) (30 ml)", "juice of a few lemons", "juice of 2 dried limes",
        "juice of 2 limes, plus 1 lime, quartered", "juice of 1 lemon, 1 lemon, sliced",
    ])
    func anUnclearJuiceListsAsBefore(line: String) {
        #expect(RecipeShoppingList.linesApart(from: ing(line, qty: 0, unit: "")) == nil)
    }

    /// "Pepper" beside an onion and no salt may be the vegetable; the rest are other foods, flavours or a part of the fruit.
    @Test("A line where the onion or lemon isn't clearly one to buy lists as before", arguments: [
        "onion, pepper", "onion, pepper and garlic", "onion, pepper, garlic salt", "onions, pepper, garlic", "onion and garlic salt, paprika", "olive oil, red onion, pepper", "salt, pepper and lemon zest", "salt, pepper and lemon wedges",
        "salt, pepper and onion gravy", "salt, pepper and pickled onions", "salt, lemon pepper", "salt, onion salt", "butter, lemon thyme",
        "salt, pepper and 2 lemons or limes", "salt, pepper and .3 onion", "salt, pepper and .3 garlic clove", "onion and garlic", "lemon and lime, optional", "1 onion, finely chopped", "onion, red onion",
        "pepper, 1 tsp, 2 onions",
    ])
    func anUnclearOnionOrLemonIsntSplit(line: String) {
        #expect(SeasoningLine.seasonings(in: line) == nil)
    }

    /// The lines a recipe's own size, percentage or tin used to spoil: "Cm Fresh Ginger", "% Dark Chocolate", "Can Black Beans".
    @Test("Ginger by the piece lists as ginger", arguments: [
        "2cm piece fresh ginger", "5cm piece fresh ginger, peeled and chopped", "2 cm piece of ginger", "2.5cm piece ginger", "2-3cm piece ginger",
        "1-inch piece fresh ginger, peeled and minced", "1 inch piece ginger", "1/2-inch piece ginger, julienned", "thumb of ginger, minced",
        "thumb-sized piece ginger, smashed", "thumb-sized piece of ginger, peeled and finely grated", "thumb-size piece fresh ginger",
        "large knob of ginger", "piece ginger, 1 inch, finely chopped", "small piece of fresh ginger (about 20g)", "20mm piece ginger",
        "½-inch piece ginger", "1\" piece ginger", "2–3cm piece ginger", "2cm piece peeled ginger",
    ])
    func gingerByThePieceListsAsGinger(line: String) {
        #expect(listed(line) == ["Ginger 1"])
    }

    /// The import reads the size as the amount: 5 of "cm piece of ginger".
    @Test("A size at the start of an imported line isn't how many to buy", arguments: [
        ("5cm piece of ginger", "Ginger"), ("20mm piece ginger", "Ginger"), ("2.5 cm piece fresh ginger, grated", "Ginger"), ("5cm/2in piece ginger", "Ginger"),
        ("thumb-sized piece of ginger", "Ginger"), ("20cm tortillas", "Tortillas"), ("5cm piece of pumpkin", "Piece Of Pumpkin"),
        ("2cm slices pumpkin", "Piece Of Pumpkin"), ("2 % milk", "2% Milk"), ("70% dark chocolate", "70% Dark Chocolate"),
        ("1 1/2% milk", "1 1/2% Milk"), ("70 % dark chocolate", "70% Dark Chocolate"), ("8 cm cinnamon stick", "Cinnamon Stick"),
    ] as [(String, String)])
    func importedSizeIsntAnAmount(line: String, food: String) {
        let parsed = IngredientLineParser.parse(line)
        let imported = Ingredient(baseQuantity: parsed.quantity, unit: parsed.unit, name: parsed.name)
        #expect(RecipeShoppingList.items(from: imported).map { "\($0.name) \($0.quantity)\($0.unit)" } == ["\(food) 1"])
    }

    @Test("A very long line lists without a stall", .timeLimit(.minutes(1)))
    func longLineDoesntStall() {
        for filler in [" ", "1", "- ", "cm "] {
            _ = RecipeShoppingList.items(from: ing(String(repeating: filler, count: 20_000) + "x", qty: 1, unit: ""))
        }
    }

    /// The jar on the spice shelf, which listed as the fresh root. A spoonful of it is the ground one, however the recipe says so.
    @Test("Dried and ground ginger list as the jar, not the fresh root", arguments: [
        ("1 tsp dried ginger", "Ground Ginger 1"), ("½ tsp Dried Ginger, optional", "Ground Ginger 1"), ("1 tsp ginger, ground", "Ground Ginger 1"),
        ("1 tsp ginger (ground)", "Ground Ginger 1"), ("1 tsp (ground) ginger", "Ground Ginger 1"), ("1 tsp ginger (powdered)", "Ground Ginger 1"), ("1 tsp ginger (dried)", "Ground Ginger 1"),
        ("1 tsp ginger, dried", "Ground Ginger 1"), ("1 pinch ginger, ground", "Ground Ginger 1"),
        ("ginger, ground", "Ground Ginger 1"), ("1 tsp ground dried ginger", "Ground Ginger 1"), ("1 tsp dried ground ginger", "Ground Ginger 1"),
        ("1 tsp powdered ginger", "Ground Ginger 1"), ("1 tsp ginger, powdered", "Ground Ginger 1"), ("1 tsp ginger, dried and ground", "Ground Ginger 1"),
        ("1 tsp ginger root, ground", "Ground Ginger 1"), ("1 tsp ground ginger root", "Ground Ginger 1"), ("1 tsp finely ground ginger", "Ground Ginger 1"),
        ("1 tsp dried ginger (or 1 tbsp fresh)", "Ground Ginger 1"),
        ("dried ginger", "Dried Ginger 1"), ("10g dried ginger", "Dried Ginger 10g"), ("3 slices dried ginger", "Dried Ginger 3slice"),
        ("1 tbsp dried ginger slices", "Dried Ginger 1"), ("1 tbsp dried ginger, sliced", "Dried Ginger 1"), ("20g dried root ginger", "Dried Ginger 20g"),
        ("2cm piece dried ginger", "Dried Ginger 1"),
        ("1 tsp dry ginger", "Ground Ginger 1"), ("1 tsp ginger, dry", "Ground Ginger 1"), ("1 tsp ginger (dry)", "Ground Ginger 1"), ("dry ginger", "Dried Ginger 1"),
        ("10g dry ginger", "Dried Ginger 10g"), ("2 pieces dry ginger", "Dried Ginger 2piece"), ("1 tsp dry ginger powder", "Ginger Powder 1"),
        ("1 tsp ginger, powder", "Ground Ginger 1"), ("1 tsp ginger (powder)", "Ground Ginger 1"), ("ginger, powder", "Ground Ginger 1"),
        ("1 tsp ginger powder", "Ginger Powder 1"), ("50 g ginger, dried", "Dried Ginger 50g"), ("50g ginger (dried)", "Dried Ginger 50g"),
        ("50 g ginger, dried and ground", "Ground Ginger 50g"), ("50 g ginger, powdered", "Ground Ginger 50g"), ("50 g ginger, powder", "Ground Ginger 50g"),
        ("50 g ginger, dry", "Dried Ginger 50g"), ("dry ginger, ground", "Ground Ginger 1"), ("50 g dried ginger, ground", "Ground Ginger 50g"), ("50 g dried ginger, freshly ground", "Dried Ginger 50g"), ("dry ginger, optional", "Dried Ginger 1"), ("heaped tsp ground ginger", "Ground Ginger 1"), ("1 heaped tsp dried ginger", "Ground Ginger 1"),
    ] as [(String, String)])
    func driedGingerListsAsTheJar(line: String, food: String) throws {
        let parsed = IngredientLineParser.parse(line)
        let item = try #require(RecipeShoppingList.item(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit)))
        #expect("\(item.name) \(item.quantity)\(item.unit)" == food)
        #expect(CategoryClassifier.categorize(item.name) == "Dried Spices & Seasonings")
    }

    /// Fresh ginger the cook grinds or washes, or that will do as well.
    @Test("Ginger that may be fresh lists as ginger", arguments: [
        "1 tbsp fresh ginger, ground", "50g ginger, ground", "1 tbsp ginger, ground to a paste", "1 tbsp ginger, freshly ground",
        "2cm piece ginger, ground", "1 tsp ginger, ground or fresh", "1 tsp fresh or dried ginger", "1 tbsp ginger, washed and dried",
        "1 tbsp fresh ginger (or 1 tsp dried)", "1 tbsp fresh ginger, or 1 tsp ground ginger",
        "1 tbsp ginger, ground, or fresh", "1 tbsp ginger (ground), or fresh", "1 tbsp ginger, dried, fresh", "1 tbsp ginger, ground, to a paste",
        "1 tbsp ginger, ground, from a 2-inch piece", "1 tbsp ginger, ground, peeled", "1 tbsp minced ginger, ground", "1 tbsp grated ginger, ground",
        "50 g ginger, washed and dried", "50 g ginger, dried or fresh", "50 g ginger, dried, peeled", "1 tbsp ginger, washed and dry",
    ])
    func gingerThatMayBeFreshListsAsGinger(line: String) throws {
        let parsed = IngredientLineParser.parse(line)
        #expect(try #require(RecipeShoppingList.item(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit))).name == "Ginger")
    }

    @Test("Ginger beside another food or form isn't taken for the jar", arguments: [
        ("1 tbsp ginger/ground ginger", "Ginger/Ground Ginger"), ("1 tbsp ginger & ground ginger", "Ginger & Ground Ginger"),
        ("1 tsp cumin (ground), 1 tbsp ginger, grated", "Cumin + Ginger"), ("1 tsp ginger and garlic, ground", "Ginger And Garlic"),
        ("1 tsp freshly ground ginger", "Freshly Ground Ginger"),
    ] as [(String, String)])
    func gingerBesideAnotherFoodKeepsTheLine(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        let items = RecipeShoppingList.items(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit))
        #expect(items.map(\.name).joined(separator: " + ") == foods)
    }

    @Test("Ginger that's another product, or shares its line, keeps its words", arguments: [
        ("ground ginger", ["Ground Ginger 1"]), ("ginger paste", ["Ginger Paste 1"]), ("ginger beer", ["Ginger Beer 1"]), ("2cm piece root ginger", ["Root Ginger 1"]), ("2cm piece ginger root", ["Ginger Root 1"]),
        ("thumb-sized piece ginger and garlic", ["Thumb-Sized Ginger And Garlic 1"]), ("piece of pumpkin", ["Piece Of Pumpkin 1"]),
    ] as [(String, [String])])
    func otherGingerKeepsItsWords(line: String, foods: [String]) {
        #expect(listed(line) == foods)
    }

    /// The mixer, sold beside the tonic.
    @Test("Dry ginger poured by the glass isn't the spice", arguments: ["500ml dry ginger", "1 can dry ginger", "200 ml dry ginger ale", "dry ginger, to top up", "dry ginger, to serve", "1 cup dry ginger", "1 pint dry ginger", "50cl dry ginger"])
    func dryGingerTheMixerIsNotTheSpice(line: String) throws {
        let parsed = IngredientLineParser.parse(line)
        let item = try #require(RecipeShoppingList.item(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit)))
        #expect(item.name.hasPrefix("Dry Ginger"))
    }

    /// Imports once kept the spoon in the name, with no unit: 1 of "heaped tsp cumin".
    @Test("A saved heaped spoonful lists as its food", arguments: [
        ("heaped tsp cumin", 1, "Cumin 1"), ("heaped tsp ground ginger", 0, "Ground Ginger 1"), ("Heaping tablespoon sugar", 3, "Sugar 1"),
        ("level tbsp cornflour", 2, "Cornflour 1"), ("scant cup flour, sifted", 2, "Flour 2cup"), ("salt, heaped; for the pan", 1, "Salt; For The Pan 1"), ("jam, heaped (homemade)", 1, "Homemade Jam 1"), ("heaped tsp salt and pepper", 1, "Salt 1, Black Pepper 1"),
        ("salt and pepper, heaped", 1, "Salt 1, Black Pepper 1"), ("salt, heaped, 1 tsp paprika", 1, "Salt 1, Paprika 1"),
        ("salt, level, 200g onions", 1, "Salt 1, Onions 200g"), ("dried basil, heaped, oregano and thyme", 1, "Dried Basil 1, Oregano 1, Dried Thyme 1"),
    ] as [(String, Double, String)])
    func savedHeapedSpoonfulListsAsItsFood(name: String, quantity: Double, foods: String) {
        #expect(listed(name, qty: quantity).joined(separator: ", ") == foods)
    }

    /// "Heaped" between the number and the spoon hid the second food, so the list had the first alone.
    @Test("A heaped spoonful of a second food lists beside the first", arguments: [
        ("1 heaped tsp cumin, 1 heaped tsp paprika", "Cumin 1, Paprika 1"), ("salt, 1 heaped tsp paprika", "Salt 1, Paprika 1"),
        ("1 tsp cumin, 1 level teaspoon turmeric and 1 rounded tsp paprika", "Cumin 1, Turmeric 1, Paprika 1"),
        ("salt, a very heaped tsp of paprika", "Salt 1, Paprika 1"), ("salt, heaped tsp paprika", "Salt 1, Paprika 1"),
        ("salt, 2 Heaping Tbsp. sugar", "Salt 1, Sugar 1"), ("salt, 1 scant cup sugar", "Salt 1, Sugar 1cup"),
        ("salt, 1 heaped tsp cumin, 200g onions", "Salt 1, Cumin 1, Onions 200g"), ("salt, 2 heaped handfuls parsley", "Salt 1, Parsley 1bunch"),
        ("salt and 1 heaped tsp pepper", "Salt 1, Black Pepper 1"), ("1 level tsp salt and 1 level tsp black pepper", "Salt 1, Black Pepper 1"),
        ("1 heaped tsp dried oregano, 1 heaped tsp thyme", "Oregano 1, Dried Thyme 1"),
    ] as [(String, String)])
    func secondHeapedSpoonfulIsListed(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// "And" may join the flavours of one food, so the two were one line, "Cumin And 1 Heaped Paprika"; an amount of its own makes each a food to buy.
    @Test("Two foods with an amount each list apart, whatever joins them", arguments: [
        ("1 heaped tsp cumin and 1 heaped tsp paprika", "Cumin 1, Paprika 1"), ("1 heaped tsp cumin & 1 heaped tsp paprika", "Cumin 1, Paprika 1"),
        ("1 heaped tsp cumin + 1 heaped tsp paprika", "Cumin 1, Paprika 1"), ("1 heaped tsp cumin plus 1 heaped tsp paprika", "Cumin 1, Paprika 1"),
        ("1 tsp cumin and 1 heaped tsp paprika", "Cumin 1, Paprika 1"), ("1 heaped tsp cumin and scant 1/2 tsp paprika", "Cumin 1, Paprika 1"),
        ("1 tsp cumin and a pinch of paprika", "Cumin 1, Paprika 1"), ("2 tbsp olive oil and 1 tbsp butter", "Olive Oil 1, Butter 1"),
        ("50g butter and 2 tbsp sugar", "Butter 50g, Sugar 1"), ("100g butter and 100g sugar, melted", "Butter 100g, Sugar 100g"),
        ("2 lemons and 1 lime", "Lemons 2, Lime 1"), ("a pinch of salt and a pinch of sugar", "Salt 1, Sugar 1"),
        ("1 tsp ground cumin and 1 tsp coriander", "Ground Cumin 1, Ground Coriander 1"), ("1 tbsp olive oil and 1 onion, chopped", "Olive Oil 1, Onion 1"),
        ("2 tbsp fresh mint plus 1 tsp dried thyme", "Mint 1, Dried Thyme 1"), ("1 tsp dried oregano and 2 tbsp chopped parsley", "Oregano 1, Parsley 1"),
        ("1 tsp dried oregano and 1 tbsp basil", "Oregano 1, Basil 1"), ("1 tsp dried thyme and 1 tbsp basil", "Dried Thyme 1, Basil 1"),
        ("1 tsp ground cumin and 2 tbsp chopped coriander", "Ground Cumin 1, Coriander 1"), ("1 tbsp olive oil and 1 tsp pepper", "Olive Oil 1, Black Pepper 1"),
    ] as [(String, String)])
    func twoMeasuredFoodsListApart(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// "Dried" and "ground" go on to the foods after them, but nobody chops or grates what's in a jar.
    @Test("A fresh herb or root after a dried or ground food lists as fresh", arguments: [
        ("1 tsp dried oregano, 2 tbsp chopped parsley", "Oregano 1, Parsley 1"), ("1 tsp dried oregano, 2 tbsp parsley, chopped", "Oregano 1, Parsley 1"),
        ("1 tsp dried oregano, 2 tbsp finely chopped parsley, 1 tsp salt", "Oregano 1, Parsley 1, Salt 1"),
        ("1 tsp dried thyme, 1 tbsp minced rosemary", "Dried Thyme 1, Rosemary 1"), ("1 tsp dried thyme, chopped mint", "Dried Thyme 1, Mint 1"),
        ("1 tsp ground cumin, 2 tbsp chopped coriander", "Ground Cumin 1, Coriander 1"),
        ("1 tsp ground cumin, 2 tbsp coriander, finely chopped", "Ground Cumin 1, Coriander 1"),
        ("1 tsp ground cumin, 1 tbsp grated ginger", "Ground Cumin 1, Ginger 1"), ("1 tsp ground cumin, 1 tbsp ginger, grated", "Ground Cumin 1, Ginger 1"),
        ("1 tsp ground cumin, 1 tbsp minced fresh ginger", "Ground Cumin 1, Ginger 1"), ("1 tsp salt, 1 tbsp grated ginger", "Salt 1, Ginger 1"),
        ("1 tbsp grated ginger, 1 tsp ground cumin, 1 tsp salt", "Ginger 1, Ground Cumin 1, Salt 1"),
        ("1 tsp ground cumin and 1 tbsp grated ginger", "Ground Cumin 1, Ginger 1"), ("1 tsp ground cinnamon, 1/4 tsp grated nutmeg", "Ground Cinnamon 1, Nutmeg 1"),
        ("1 tsp ground cumin, 1 tbsp fresh grated ginger, 1 tsp coriander", "Ground Cumin 1, Ginger 1, Ground Coriander 1"),
        ("1 tbsp ginger, grated, 1 tsp salt", "Ginger 1, Salt 1"), ("1 tsp ground cumin, 1 tbsp fresh ginger", "Ground Cumin 1, Ginger 1"),
        ("1 tsp ground cumin, 1 tbsp crushed ginger", "Ground Cumin 1, Crushed Ginger 1"),
        ("1 tsp dried thyme, 1 tbsp fresh ginger, grated, 2 tbsp parsley", "Dried Thyme 1, Ginger 1, Parsley 1"),
        ("1 tsp dried thyme, 1 tbsp fresh ginger, 2 tbsp parsley", "Dried Thyme 1, Ginger 1, Parsley 1"),
        ("2 tsp dried mint, 1 tbsp fresh chopped ginger, 2 tbsp mint, to serve", "Dried Mint 1, Ginger 1, Mint 1"),
        ("1 tsp dried thyme, 2 tbsp chopped parsley and basil", "Dried Thyme 1, Parsley 1, Basil 1"),
    ] as [(String, String)])
    func freshAfterDriedListsAsFresh(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// Measured as only the root is, ginger lists as it does on a line of its own.
    @Test("Ginger by the inch, piece or gram after another food lists as the fresh root", arguments: [
        ("1 tsp ground cumin, 1 inch ginger, peeled and grated", "Ground Cumin 1, Ginger 1inch"), ("1 tsp paprika, 15g ginger, grated", "Paprika 1, Ginger 15g"),
        ("1 tsp paprika, 15 g fresh ginger", "Paprika 1, Ginger 15g"), ("1 tsp salt, 2 inches ginger", "Salt 1, Ginger 2inch"),
        ("1 tsp ground cumin, 15g ginger", "Ground Cumin 1, Ginger 15g"), ("1 tsp ground cumin, 1 inch ginger, 1 tsp coriander", "Ground Cumin 1, Ginger 1inch, Ground Coriander 1"),
        ("1 tsp salt, 1 1/2 inch ginger, sliced", "Salt 1, Ginger 2inch"), ("1 tsp salt, 1oz ginger, minced", "Salt 1, Ginger 1oz"),
        ("1 tsp ground cumin, 1-inch piece ginger, grated", "Ground Cumin 1, Ginger 1"), ("1 tsp ground cumin, 2cm piece of ginger", "Ground Cumin 1, Ginger 1"),
        ("1 tsp ground cumin, 2.5cm piece fresh ginger, peeled", "Ground Cumin 1, Ginger 1"), ("1 tsp salt, thumb-sized piece of ginger, grated", "Salt 1, Ginger 1"),
        ("1 tsp salt, a thumb of ginger", "Salt 1, Ginger 1"), ("1 tsp salt, 1 small knob ginger, sliced", "Salt 1, Ginger 1"),
        ("1 tsp ground cumin and 1 inch ginger", "Ground Cumin 1, Ginger 1inch"), ("1 tsp paprika and 15g grated ginger", "Paprika 1, Ginger 15g"),
        ("salt, 1 inch ginger, pepper", "Salt 1, Ginger 1inch, Black Pepper 1"), ("2 cloves garlic, 1 inch ginger, 1 onion", "Garlic 2clove, Ginger 1inch, Onion 1"),
        ("1 tsp salt, 1 inch piece of ginger", "Salt 1, Ginger 1inch"), ("1 tsp salt, 1-2 inch piece ginger", "Salt 1, Ginger 2inch"),
        ("1 tsp salt, 5cm/2in piece ginger", "Salt 1, Ginger 1"), ("1 tsp salt, 2 thumbs of ginger", "Salt 1, Ginger 2"),
        ("1 tsp ground cumin, 2cm piece root ginger", "Ground Cumin 1, Root Ginger 1"), ("1 tsp ground cumin, 15g ginger root", "Ground Cumin 1, Ginger Root 15g"),
        ("1 tsp dried thyme, 1 inch ginger, 2 tbsp parsley", "Dried Thyme 1, Ginger 1inch, Parsley 1"),
        ("thumb-sized piece of ginger, peeled and grated, 1 tsp ground cumin", "Ginger 1, Ground Cumin 1"),
        ("1-inch piece ginger, 1 tsp salt", "Ginger 1, Salt 1"), ("2cm piece ginger, 1 tsp salt", "Ginger 1, Salt 1"),
        ("1 inch ginger, 1 tsp salt", "Ginger 1inch, Salt 1"), ("15g ginger, 2 cloves garlic", "Ginger 15g, Garlic 2clove"),
        ("1 tsp salt, 25g piece of ginger", "Salt 1, Ginger 25g"), ("1 tsp salt, a piece of ginger", "Salt 1, Ginger 1piece"),
        ("1 tsp salt, an inch of ginger", "Salt 1, Ginger 1inch"), ("1 tsp salt, 2 chunks ginger", "Salt 1, Ginger 2"),
        ("1 tsp salt, 1.3oz ginger", "Salt 1, Ginger 1oz"), ("1 tsp salt, 1\" ginger, grated", "Salt 1, Ginger 1"),
        ("1 tsp salt, 15g finely grated ginger", "Salt 1, Ginger 15g"), ("1 tsp salt, 3 slices ginger", "Salt 1, Ginger 3slice"),
        ("1 tsp salt, 2 pieces ginger", "Salt 1, Ginger 2piece"), ("1 tsp salt, 2cm ginger", "Salt 1, Ginger 1"), ("1 tsp salt, small piece of ginger", "Salt 1, Ginger 1"),
    ] as [(String, String)])
    func measuredGingerAfterAnotherFoodListsAsTheRoot(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Garlic or a spice by weight beside another food lists too, each with its own amount", arguments: [
        ("15g ginger, 15g garlic", "Ginger 15g, Garlic 3clove"), ("15g garlic, 15g ginger", "Garlic 3clove, Ginger 15g"),
        ("15g ginger and 15g garlic", "Ginger 15g, Garlic 3clove"), ("1 tsp salt, 15 g garlic, crushed", "Salt 1, Garlic 3clove"),
        ("200g onions, 15g garlic", "Onions 200g, Garlic 3clove"), ("1 tsp salt, 1 inch garlic", "Salt 1, Garlic 1clove"),
        ("15g ginger (grated), 15g garlic (crushed)", "Ginger 15g, Garlic 3clove"),
        ("10g ginger, 5g ground cinnamon", "Ginger 10g, Ground Cinnamon 5g"), ("10g ginger and 5g ground cinnamon", "Ginger 10g, Ground Cinnamon 5g"),
        ("5g ground cumin, 5g paprika", "Ground Cumin 5g, Paprika 5g"), ("1 tsp salt, 5g chilli flakes", "Salt 1, Chilli Flakes 5g"),
        ("5g cumin seeds, 5g coriander seeds", "Cumin Seeds 5g, Coriander Seeds 5g"), ("10g garlic powder, 10g onion powder", "Garlic Powder 10g, Onion Powder 10g"),
        ("100g butter, 5g ground cinnamon, 5g nutmeg", "Butter 100g, Ground Cinnamon 5g, Nutmeg 5g"),
        ("5g ground coriander, 5g cumin (whole)", "Ground Coriander 5g, Cumin 5g"),
        ("10g ground cumin and 5g cayenne pepper", "Ground Cumin 10g, Cayenne 5g"), ("5g ground coriander, 5g cumin seeds", "Ground Coriander 5g, Cumin Seeds 5g"),
        ("salt, 100g garlic", "Salt 1, Garlic 20clove"), ("salt, 200 grams garlic", "Salt 1, Garlic 40clove"),
        ("salt, pepper and 100g garlic", "Salt 1, Black Pepper 1, Garlic 20clove"),
    ] as [(String, String)])
    func weighedGarlicOrSpiceBesideAnotherFoodLists(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A weight of another kind of garlic, or of food made with garlic or a spice, isn't listed as the plain one", arguments: [
        ("1 tsp salt, 100g garlic butter", "Salt 1"), ("1 tsp salt, 100g garlic bread", "Salt 1"), ("1 tsp salt, 200g cinnamon rolls", "Salt 1"),
        ("1 tsp salt, 15g garlic or ginger", "Salt 1"), ("1 tsp salt, 2 cinnamon", "Salt 1"),
        ("1 tsp salt, 15g garlic (dried)", "Salt 1, Garlic 15g"), ("15g garlic (dried), 1 tsp salt", "Garlic 15g, Salt 1"),
        ("1 tsp salt, 5g garlic (powder)", "Salt 1, Garlic Powder 5g"), ("1 tsp garlic (granules), 1 tsp salt", "Garlic Granules 1, Salt 1"),
        ("1 tsp salt, 5g garlic (ground)", "Salt 1, Garlic Powder 5g"), ("1 tsp salt, 15g garlic (dried, minced)", "Salt 1, Garlic 15g"),
        ("3 cloves garlic (ground), 1 tsp salt", "Garlic 3clove, Salt 1"), ("1 tsp salt, 3 cloves garlic (ground)", "Salt 1, Garlic 3clove"),
        ("3 cloves garlic (black), 1 tsp salt", "Garlic 3clove, Salt 1"), ("1 tsp salt, 15g garlic (frozen)", "Salt 1, Frozen Garlic 15g"),
        ("20g garlic (frozen), 1 onion", "Frozen Garlic 20g, Onion 1"), ("30g garlic (black), 1 tsp salt", "Black Garlic 30g, Salt 1"),
        ("10g salt and 5g garlic (powder)", "Salt 10g, Garlic Powder 5g"), ("1 onion, 2 cloves garlic (powdered), salt and pepper", "Onion 1, Garlic 2clove, Salt 1, Black Pepper 1"),
        ("1 tsp salt, 15g garlic (black)", "Salt 1, Black Garlic 15g"), ("1 tsp salt, 15g garlic paste", "Salt 1"),
    ] as [(String, String)])
    func weighedFoodOfAnotherKindIsNotThePlainOne(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Ginger whose amount follows its name lists beside another food", arguments: [
        ("garlic 15g, ginger 15g", "Garlic 3clove, Ginger 15g"), ("garlic: 15g, ginger: 15g", "Garlic 3clove, Ginger 15g"),
        ("garlic - 15g, ginger - 15g", "Garlic 3clove, Ginger 15g"), ("garlic 15g and ginger 15g", "Garlic 3clove, Ginger 15g"),
        ("onion 200g, ginger 20g, garlic 10g", "Onion 200g, Ginger 20g, Garlic 2clove"), ("salt, ginger 15g", "Salt 1, Ginger 15g"),
        ("1 tsp ground cinnamon, ginger, 2cm piece", "Ground Cinnamon 1, Ginger 1"), ("1 tsp ground cumin, ginger, 2 cm piece, peeled", "Ground Cumin 1, Ginger 1"),
        ("1 tsp salt, ginger, thumb-sized piece, grated", "Salt 1, Ginger 1"), ("1 tsp salt, ginger, a thumb-sized piece", "Salt 1, Ginger 1"),
        ("1 tsp ground cumin, ginger 1 inch", "Ground Cumin 1, Ginger 1inch"), ("1 tsp salt, root ginger, 2cm piece", "Salt 1, Root Ginger 1"),
        ("1 tsp salt, fresh ginger, 2cm piece", "Salt 1, Ginger 1"), ("1 tsp salt, grated ginger, 2cm piece", "Salt 1, Ginger 1"),
        ("garlic, 15g, ginger, 15g", "Garlic 3clove, Ginger 15g"), ("ginger, 2cm piece, 1 tsp ground cumin", "Ginger 1, Ground Cumin 1"),
        ("1 tsp ground cumin, ginger (15g)", "Ground Cumin 1, Ginger 15g"), ("1 tsp ground cumin, ginger (about 15g), grated", "Ground Cumin 1, Ginger 15g"),
        ("2 cloves garlic, ginger (2cm piece)", "Garlic 2clove, Ginger 1"), ("2 cloves garlic, ginger (1 inch piece), 1 onion", "Garlic 2clove, Ginger 1inch, Onion 1"),
        ("ginger (15g), 2 cloves garlic", "Ginger 15g, Garlic 2clove"),
        ("grated ginger (2cm piece), 2 cloves garlic", "Ginger 1, Garlic 2clove"), ("2cm piece grated ginger, 2 cloves garlic", "Ginger 1, Garlic 2clove"),
        ("fresh ginger (2cm piece); 2 cloves garlic", "Ginger 1, Garlic 2clove"), ("2cm piece ginger & 2 cloves garlic", "Ginger 1, Garlic 2clove"),
        ("grated ginger (2cm piece) & 2 cloves garlic & 1 onion", "Ginger 1, Garlic 2clove, Onion 1"), ("1 tsp salt; ginger 15g; 1 onion", "Salt 1, Ginger 15g, Onion 1"),
        ("1 TSP SALT, GINGER (15G)", "Salt 1, Ginger 15g"), ("1 tsp salt, ginger – 2cm piece", "Salt 1, Ginger 1"), ("1 tsp salt, ginger ½ oz", "Salt 1, Ginger 1oz"),
        ("1 tsp salt, ginger, 3 slices", "Salt 1, Ginger 3slice"), ("1 tsp salt, ginger 2\" piece", "Salt 1, Ginger 1"),
    ] as [(String, String)])
    func gingerMeasuredAfterItsNameLists(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Ginger with more than its measure in a bracket lists beside another food", arguments: [
        ("2 cloves garlic, ginger (2cm piece, peeled)", "Garlic 2clove, Ginger 1"), ("2 cloves garlic, ginger (a 2cm piece)", "Garlic 2clove, Ginger 1"),
        ("1 tsp ground cumin, ginger (15 to 20g)", "Ground Cumin 1, Ginger 20g"), ("1 tsp ground cumin, ginger (15–20g)", "Ground Cumin 1, Ginger 20g"), ("1 tsp salt, ginger (15g, peeled and finely grated)", "Salt 1, Ginger 15g"),
        ("1 tsp salt, ginger (15g peeled), 1 onion", "Salt 1, Ginger 15g, Onion 1"), ("ginger (a thumb-sized piece, grated), 2 cloves garlic", "Ginger 1, Garlic 2clove"),
        ("grated ginger (2cm piece) and 1 onion", "Ginger 1, Onion 1"),
        ("1 tsp ground cinnamon, nutmeg and ginger (3 to 5g)", "Ground Cinnamon 1, Ground Nutmeg 1, Ground Ginger 1"), ("1 tsp salt, ginger (2cm piece, ground)", "Salt 1"), ("1 tsp salt, ginger (15g, or 1 tsp ground)", "Salt 1"),
    ] as [(String, String)])
    func gingerWithAFullerBracketLists(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Garlic whose amount follows its name lists that much beside another food", arguments: [
        ("1 tsp salt, garlic, 2 cloves", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic 2 cloves", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic: 2 cloves", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic – 2 cloves", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic (2 cloves)", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic (about 2 cloves, crushed)", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic (10g)", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic, 10g", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, minced garlic, 2 cloves", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic, 2 large cloves", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic, 2 cloves, crushed, 1 onion", "Salt 1, Garlic 2clove, Onion 1"), ("garlic (3 cloves), 1 onion", "Garlic 3clove, Onion 1"),
        ("garlic, 3 cloves, 1 tsp salt", "Garlic 3clove, Salt 1"), ("salt, garlic, 2 cloves", "Salt 1, Garlic 2clove"), ("salt, garlic 2 cloves, 1 onion", "Salt 1, Garlic 2clove, Onion 1"),
        ("salt, garlic, 10g, 1 onion", "Salt 1, Garlic 2clove, Onion 1"),
        ("1 onion and garlic (2 to 3 cloves)", "Onion 1, Garlic 3clove"), ("1 tsp salt, garlic, two cloves", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic, 1 head", "Salt 1, Garlic 1head"), ("1 TSP SALT, GARLIC (2 CLOVES)", "Salt 1, Garlic 2clove"),
        ("garlic, 2 cloves, ginger, 2cm piece", "Garlic 2clove, Ginger 1"),
        ("garlic (3 cloves) and ginger (1 inch piece, peeled)", "Garlic 3clove, Ginger 1inch"), ("1 onion, sliced garlic (3 cloves) and salt", "Onion 1, Garlic 3clove, Salt 1"),
        ("salt, garlic, 2 cloves and pepper", "Salt 1, Garlic 2clove, Black Pepper 1"), ("1 tbsp butter, garlic (10g) and parsley", "Butter 1, Garlic 2clove, Parsley 1"),
        ("1 tsp salt, garlic (2–3 cloves)", "Salt 1, Garlic 3clove"), ("1 tsp salt, garlic (1.5 to 2 cloves)", "Salt 1, Garlic 2clove"),
        ("1 tsp ground cinnamon, garlic (10g)", "Ground Cinnamon 1, Garlic 2clove"), ("1 tsp ground cinnamon, garlic (2 cloves)", "Ground Cinnamon 1, Garlic 2clove"),
        ("1 tsp salt, garlic, 2 cloves, (crushed)", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic, 2 cloves finely chopped", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic, 2 cloves, 1 onion", "Salt 1, Garlic 2clove, Onion 1"),
        ("1 onion and ginger (2cm piece)", "Onion 1, Ginger 1"),
    ] as [(String, String)])
    func garlicMeasuredAfterItsNameLists(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Garlic and ginger keep their amount beside a cut, a size or a second measure in the bracket", arguments: [
        ("1 tsp salt, garlic (2 cloves, finely chopped or crushed)", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic (2 cloves, 10g)", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic (3 cloves / 15g)", "Salt 1, Garlic 3clove"), ("1 tsp salt, garlic (15g, about 3 cloves)", "Salt 1, Garlic 3clove"),
        ("1 tsp salt, garlic (15g or 3 cloves)", "Salt 1, Garlic 3clove"), ("1 tsp salt, garlic (2 cloves, 10g, crushed)", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic (2 fat cloves, sliced)", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic (2 plump cloves), 1 onion", "Salt 1, Garlic 2clove, Onion 1"),
        ("1 tsp salt, garlic (crushed, 2 cloves)", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic (peeled and finely chopped, about 2 cloves)", "Salt 1, Garlic 2clove"),
        ("garlic (crushed, 2 cloves), 1 onion", "Garlic 2clove, Onion 1"), ("1 TSP SALT, GARLIC (CRUSHED, 2 CLOVES)", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, 2 fat cloves garlic", "Salt 1, Garlic 2clove"), ("1 tsp salt, garlic, 2 fat cloves", "Salt 1, Garlic 2clove"), ("2 fat cloves garlic, 1 onion", "Garlic 2clove, Onion 1"),
        ("1 tsp salt, garlic (10g, 4 cloves)", "Salt 1, Garlic 4clove"), ("1 tsp salt, garlic (30g or about 8 cloves, crushed)", "Salt 1, Garlic 8clove"),
        ("1 tsp salt, garlic (peeled, 10 to 15g, 4 to 5 big cloves)", "Salt 1, Garlic 5clove"), ("1 tsp salt, garlic (1 clove or 2 cloves, crushed)", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, garlic (2 to 3 cloves, 10 to 15g)", "Salt 1, Garlic 3clove"), ("1 tsp salt, garlic (2 cloves, or 10g)", "Salt 1, Garlic 2clove"),
        ("1 tsp salt, ginger (15g, chopped or grated)", "Salt 1, Ginger 15g"), ("1 tsp salt, ginger (peeled, 2cm piece)", "Salt 1, Ginger 1"), ("1 tsp salt, ginger (2cm piece, 10g)", "Salt 1, Ginger 1"),
    ] as [(String, String)])
    func aBracketSayingMoreKeepsTheAmount(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Garlic or ginger with its own amount lists beside any food, and so does each food after it", arguments: [
        ("200g rice, garlic (10g)", "Rice 200g, Garlic 2clove"), ("2 carrots, 1 onion, garlic (2 cloves)", "Carrots 2, Onion 1, Garlic 2clove"),
        ("400g tin tomatoes, garlic, 2 cloves, basil", "Canned Tomatoes 400g, Garlic 2clove, Basil 1"),
        ("200g rice, 2 cloves garlic", "Rice 200g, Garlic 2clove"), ("200g rice and 2 cloves garlic", "Rice 200g, Garlic 2clove"),
        ("garlic (2 cloves), 200g rice", "Garlic 2clove, Rice 200g"), ("2 cloves garlic, 200g rice", "Garlic 2clove, Rice 200g"),
        ("200g rice; 2 cloves garlic; 1 onion", "Rice 200g, Garlic 2clove, Onion 1"), ("200g rice, 2 or 3 cloves garlic", "Rice 200g, Garlic 3clove"),
        ("200g rice, 15g ginger", "Rice 200g, Ginger 15g"), ("ginger (2cm piece), 200g rice", "Ginger 1, Rice 200g"), ("200g rice, a thumb of ginger", "Rice 200g, Ginger 1"),
        ("400g can chickpeas, drained, ginger (2cm piece), 1 lime", "Tinned Chickpeas 400g, Ginger 1, Lime 1"),
        ("200g peas (frozen), garlic (10g)", "Frozen Peas 200g, Garlic 2clove"),
        ("200g chicken thighs, skin on, garlic (2 cloves), salt and pepper", "Chicken Thighs 200g, Garlic 2clove, Salt 1, Black Pepper 1"),
        ("200g rice, juice of 1 lemon, 2 cloves garlic", "Rice 200g, Lemon 1, Garlic 2clove"),
        ("200g rice, 1 garlic clove, a handful of parsley, salt to taste", "Rice 200g, Garlic 1clove, Parsley 1bunch, Salt 1"),
        ("200G RICE, GARLIC (2 CLOVES)", "Rice 200g, Garlic 2clove"),
        ("1 onion, 2 spring onions, 200g rice, 2 cloves garlic", "Onion 1, Spring Onions 2, Rice 200g, Garlic 2clove"),
        ("200g rice, 2 cloves garlic, 1 tbsp extra virgin olive oil", "Rice 200g, Garlic 2clove, Olive Oil 1"),
        ("200g rice, 2 cloves garlic, 1 tin tuna in oil", "Rice 200g, Garlic 2clove, Tuna In Oil 1can"),
        ("200g gnocchi, 1 garlic clove, parmesan", "Gnocchi 200g, Garlic 1clove, Parmesan 1"), ("2 carrots, onion, garlic (2 cloves)", "Carrots 2, Onion 1, Garlic 2clove"),
        ("200g rice, 2 cloves garlic, 200ml coconut water", "Rice 200g, Garlic 2clove, Coconut Water 200ml"),
    ] as [(String, String)])
    func measuredGarlicListsBesideAnyFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A bare number, a spoonful, a hyphened size or an ampersand in the bracket keeps garlic or ginger beside any food", arguments: [
        ("200g rice, garlic (2)", "Rice 200g, Garlic 2clove"), ("1 tsp salt, garlic (2)", "Salt 1, Garlic 2clove"), ("200g rice, garlic (1)", "Rice 200g, Garlic 1clove"),
        ("garlic (2), 200g rice", "Garlic 2clove, Rice 200g"), ("200g rice, garlic (2, crushed), 1 onion", "Rice 200g, Garlic 2clove, Onion 1"),
        ("200g rice, garlic (2-3)", "Rice 200g, Garlic 3clove"), ("200g rice, garlic (2 to 3)", "Rice 200g, Garlic 3clove"),
        ("200g strawberry jam (homemade), garlic (2)", "Homemade Strawberry Jam 200g, Garlic 2clove"),
        ("200g rice, garlic (1 tbsp minced)", "Rice 200g, Garlic 1"), ("200g rice, garlic (1 tbsp, minced), 1 onion", "Rice 200g, Garlic 1, Onion 1"),
        ("garlic (2 tsp, crushed), 200g rice", "Garlic 1, Rice 200g"), ("200g rice, garlic (1 tbsp, about 3 cloves)", "Rice 200g, Garlic 3clove"),
        ("200g rice, garlic (2 cloves, peeled & crushed)", "Rice 200g, Garlic 2clove"), ("1 tsp salt, garlic (peeled & crushed, 2 cloves)", "Salt 1, Garlic 2clove"),
        ("200g rice, ginger (1-inch knob)", "Rice 200g, Ginger 1"), ("ginger (1-inch knob), 200g rice", "Ginger 1, Rice 200g"),
        ("200g rice, 1-inch piece of ginger, grated", "Rice 200g, Ginger 1"), ("200g rice, a 2-inch piece of fresh ginger, 1 lime", "Rice 200g, Ginger 1, Lime 1"),
        ("200g rice, 1 1/2-inch piece ginger", "Rice 200g, Ginger 1"), ("200g rice, ginger (2-cm piece, peeled & grated)", "Rice 200g, Ginger 1"),
        ("200g rice, garlic (2 cloves) and basil", "Rice 200g, Garlic 2clove, Basil 1"), ("200g rice, 2 cloves garlic & parsley, chopped", "Rice 200g, Garlic 2clove, Parsley 1"),
        ("garlic (2 cloves) and basil, 200g rice", "Garlic 2clove, Basil 1, Rice 200g"), ("200g rice, 2 cloves garlic and ginger", "Rice 200g, Garlic 2clove, Ginger 1"),
        ("200g rice, 1.5-inch piece ginger", "Rice 200g, Ginger 1"), ("200g rice, 2 cloves garlic + basil", "Rice 200g, Garlic 2clove, Basil 1"),
        ("200g rice, 15g ginger plus spring onions", "Rice 200g, Ginger 15g, Spring Onions 1"),
    ] as [(String, String)])
    func aShorterBracketKeepsGarlicBesideAnyFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An amount after garlic or ginger with none belongs to the food it names", arguments: [
        ("garlic, 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("GARLIC, 400G SPAGHETTI", "Garlic 1, Spaghetti 400g"), ("garlic; 400g spaghetti", "Garlic 1, Spaghetti 400g"),
        ("garlic, 400g spaghetti, 1 onion", "Garlic 1, Spaghetti 400g, Onion 1"), ("garlic, 1 onion, 400g spaghetti", "Garlic 1, Onion 1, Spaghetti 400g"),
        ("garlic, 400g spaghetti, 2 tbsp olive oil", "Garlic 1, Spaghetti 400g, Olive Oil 1"),
        ("garlic, crushed, 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("crushed garlic, 400g spaghetti", "Garlic 1, Spaghetti 400g"),
        ("garlic (crushed), 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("garlic cloves, 400g spaghetti", "Garlic 1, Spaghetti 400g"),
        ("garlic, to taste, 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("garlic, 400 g (14 oz) spaghetti", "Garlic 1, Spaghetti 400g"),
        ("garlic, about 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("garlic, 400-500g spaghetti", "Garlic 1, Spaghetti 500g"), ("garlic, 1,000g spaghetti", "Garlic 1, Spaghetti 1000g"),
        ("garlic, 1kg mussels", "Garlic 1, Mussels 1kg"), ("garlic, 200ml double cream", "Garlic 1, Double Cream 200ml"), ("garlic, 100g parmesan, grated", "Garlic 1, Parmesan 100g"),
        ("garlic, 400g tin tomatoes", "Garlic 1, Canned Tomatoes 400g"), ("garlic, 2 x 400g tins tomatoes", "Garlic 1, Canned Tomatoes 800g"),
        ("garlic, and 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("garlic, plus 400g spaghetti", "Garlic 1, Spaghetti 400g"), ("garlic, 400g frozen peas", "Garlic 1, Frozen Peas 400g"),
        ("garlic, ginger and chilli, 400g rice", "Garlic 1, Rice 400g"), ("ginger, garlic and chilli, 400g rice", "Ginger 1, Rice 400g"),
        ("garlic, 2 carrots", "Garlic 1, Carrots 2"), ("garlic, 1 tbsp butter, 400g spaghetti", "Garlic 1, Butter 1, Spaghetti 400g"),
        ("ginger, 400g rice", "Ginger 1, Rice 400g"), ("garlic, ginger, 400g rice", "Garlic 1, Ginger 1, Rice 400g"), ("garlic, basil, 400g spaghetti", "Garlic 1, Basil 1, Spaghetti 400g"),
        ("garlic and basil, 400g spaghetti", "Garlic 1, Basil 1, Spaghetti 400g"), ("garlic & ginger, 500g chicken", "Garlic 1, Ginger 1, Chicken 500g"),
        ("garlic and ginger, 500g chicken", "Garlic 1, Ginger 1, Chicken 500g"),
    ] as [(String, String)])
    func anAmountAfterBareGarlicIsTheNextFoods(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An amount after bare garlic goes to its own food, whichever side of the name it is on", arguments: [
        ("garlic, spaghetti 400g", "Garlic 1, Spaghetti 400g"),
        ("GARLIC, SPAGHETTI 400G", "Garlic 1, Spaghetti 400g"),
        ("garlic; spaghetti 400g", "Garlic 1, Spaghetti 400g"),
        ("garlic, crushed, spaghetti 400g", "Garlic 1, Spaghetti 400g"),
        ("garlic, spaghetti 400g, 1 onion", "Garlic 1, Spaghetti 400g, Onion 1"),
        ("garlic, rice, prawns 400g", "Garlic 1, Rice 1, Prawns 400g"),
        ("garlic and basil, spaghetti 400g", "Garlic 1, Basil 1, Spaghetti 400g"),
        ("garlic, butter 50g, 200g pasta", "Garlic 1, Butter 50g, Pasta 200g"),
        ("garlic, basil & 400g mince", "Garlic 1, Basil 1, Mince 400g"),
        ("garlic, 1 onion and 400g mince", "Garlic 1, Onion 1, Mince 400g"),
        ("garlic, one 400g tin tomatoes", "Garlic 1, Canned Tomatoes 400g"),
        ("garlic, an 800g chicken", "Garlic 1, Chicken 800g"),
        ("garlic, up to 400g spaghetti", "Garlic 1, Spaghetti 400g"),
        ("garlic, 1 head, 400g spaghetti", "Garlic 1head, Spaghetti 400g"),
        ("garlic, 400g spaghetti, ginger", "Garlic 1, Spaghetti 400g, Ginger 1"),
        ("garlic and chilli, 400g prawns", "Garlic 1, Chilli 1, Prawns 400g"),
        ("2 cloves garlic and chilli, 400g prawns", "Garlic 2clove, Chilli 1, Prawns 400g"),
        ("2 cloves garlic and chillies, 400g prawns", "Garlic 2clove, Chillies 1, Prawns 400g"), ("garlic, at least 400g spaghetti", "Garlic 1, Spaghetti 400g"),
        ("2 cloves garlic, 400g spaghetti, ginger", "Garlic 2clove, Spaghetti 400g, Ginger 1"), ("garlic, ready to eat apricots 200g", "Garlic 1, Ready To Eat Apricots 200g"),
        ("200g rice, ginger, 2 cloves garlic", "Rice 200g, Ginger 1, Garlic 2clove"),
    ] as [(String, String)])
    func anAmountBesideALaterFoodIsNotBareGarlics(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An amount after a note on garlic stays the garlic's", arguments: [
        ("garlic, crushed 15g, 400g rice", "Garlic 3clove, Rice 400g"),
        ("garlic, minced to 15g", "Garlic 3clove"),
        ("garlic, finely chopped 2 tsp", "Garlic 1"),
        ("garlic, peeled weight 15g", "Garlic 15g"),
        ("garlic, pounded to a paste 15g", "Garlic 15g"), ("garlic, rubbed on bread 5g", "Garlic 5g"), ("garlic, size of a walnut 15g", "Garlic 15g"),
        ("ginger, crushed to a paste 20g, 500g chicken", "Ginger 20g, Chicken 500g"), ("garlic, to stir through pasta 15g", "Garlic 3clove"),
        ("garlic, crushed to a paste 15g", "Garlic 3clove"), ("garlic, minced to 1 tbsp paste", "Garlic 1"), ("garlic, 15g crushed to a paste", "Garlic 3clove"),
        ("ginger, juice of a 20g piece, 400g rice", "Ginger 20g, Rice 400g"),
    ] as [(String, String)])
    func anAmountAfterANoteOnGarlicStaysItsOwn(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("After bare garlic, an amount alone between commas measures the food before it", arguments: [
        ("garlic, spaghetti, 400g", "Garlic 1, Spaghetti 400g"), ("GARLIC, SPAGHETTI, 400G", "Garlic 1, Spaghetti 400g"), ("garlic; spaghetti; 400g", "Garlic 1, Spaghetti 400g"),
        ("garlic, spaghetti, about 400g", "Garlic 1, Spaghetti 400g"), ("garlic, spaghetti, 400g, 1 onion", "Garlic 1, Spaghetti 400g, Onion 1"),
        ("garlic, spaghetti, 400g, prawns, 200g", "Garlic 1, Spaghetti 400g, Prawns 200g"), ("garlic, spaghetti, 2 x 200g packs", "Garlic 1, Spaghetti 400g"),
        ("garlic, tomatoes, 400g tin", "Garlic 1, Canned Tomatoes 400g"), ("garlic, crushed, spaghetti, 400g", "Garlic 1, Spaghetti 400g"),
        ("garlic, prawns, peeled 400g", "Garlic 1, Prawns 400g"), ("garlic, prawns, peeled, 400g", "Garlic 1, Prawns 400g"), ("garlic, prawns, 400g, peeled", "Garlic 1, Prawns 400g"),
        ("garlic, prawns, 400g shelled weight", "Garlic 1, Prawns 400g"), ("garlic, basil, 15g, 400g spaghetti", "Garlic 1, Basil 15g, Spaghetti 400g"),
        ("garlic, peas, frozen, 200g", "Garlic 1, Frozen Peas 200g"), ("garlic, peas, 200g frozen", "Garlic 1, Frozen Peas 200g"),
        ("garlic, chickpeas, 1 x 400g tin, drained", "Garlic 1, Tinned Chickpeas 400g"), ("garlic, coriander, 1 bunch, 400g rice", "Garlic 1, Coriander 1bunch, Rice 400g"),
        ("garlic, butter, 50g", "Garlic 1, Butter 50g"), ("garlic, onion, 2", "Garlic 1, Onion 2"), ("garlic, onion, red, 200g", "Garlic 1, Red Onion 200g"), ("garlic, olive oil, 2 tbsp, 1 onion", "Garlic 1, Olive Oil 1, Onion 1"),
        ("garlic, salt, pepper, 1 tsp", "Garlic 1, Salt 1, Black Pepper 1"), ("garlic, potatoes, 1kg peeled and cubed", "Garlic 1, Potatoes 1kg"),
        ("2 cloves garlic, 1 tin tomatoes, plum, 400g", "Garlic 2clove, Tomatoes 1can"), ("1 tin tomatoes, plum, 400g, 2 cloves garlic", "Tomatoes 1can, Garlic 2clove"),
        ("garlic, 2 large cloves, butter 50g", "Garlic 2clove, Butter 50g"), ("garlic, 400g prawns, and ginger", "Garlic 1, Prawns 400g, Ginger 1"),
        ("garlic, 400g prawns and fresh ginger", "Garlic 1, Prawns 400g, Ginger 1"), ("garlic, 400g rice, fresh ginger to taste", "Garlic 1, Rice 400g, Ginger 1"),
        ("garlic, 2 salmon fillets, 150g", "Garlic 1, Salmon 2"), ("salt, garlic, 2 fat cloves, pepper", "Salt 1, Garlic 2clove, Black Pepper 1"),
        ("ginger, rice, 400g", "Ginger 1, Rice 400g"), ("garlic, eggs, 2", "Garlic 1, Eggs 2"), ("2 cloves garlic, parmesan, 50g", "Garlic 2clove, Parmesan 50g"),
    ] as [(String, String)])
    func anAmountAloneAfterALaterFoodIsThatFoods(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("After bare garlic, a count of rashers, fillets, stalks, heads or knobs measures the food before it", arguments: [
        ("garlic, bacon, 6 rashers", "Garlic 1, Bacon Rashers 6"), ("GARLIC, BACON, 6 RASHERS", "Garlic 1, Bacon Rashers 6"), ("garlic, celery, 2 stalks", "Garlic 1, Celery Stalks 2"),
        ("garlic, broccoli, 1 head", "Garlic 1, Broccoli 1"), ("garlic, cod, 4 fillets", "Garlic 1, Cod 4"), ("garlic, butter, 1 knob", "Garlic 1, Butter 1"),
        ("garlic, beef, 400g lean", "Garlic 1, Lean Beef 400g"), ("garlic, chicken, 4 breasts", "Garlic 1, Chicken Breasts 4"), ("garlic, chicken, 4 skinless thighs", "Garlic 1, Chicken Thighs 4"),
        ("garlic, chicken, 500g thighs", "Garlic 1, Chicken Thighs 500g"), ("garlic, bacon, 6 smoked rashers", "Garlic 1, Smoked Bacon Rashers 6"),
        ("garlic, salmon, 200g smoked", "Garlic 1, Smoked Salmon 200g"), ("garlic, asparagus, 12 spears", "Garlic 1, Asparagus Spears 12"), ("garlic, basil, 6 leaves", "Garlic 1, Basil Leaves 6"),
        ("garlic, sausages, 6 links", "Garlic 1, Sausage Links 6"), ("garlic, salmon, 2 fillets, 400g rice", "Garlic 1, Salmon 2, Rice 400g"),
        ("garlic, bacon, 6 rashers, chopped", "Garlic 1, Bacon Rashers 6"), ("garlic, cod, 4 fillets, 150g each", "Garlic 1, Cod 4"), ("ginger, cod, 4 fillets", "Ginger 1, Cod 4"),
        ("2 cloves garlic, bacon, 6 rashers", "Garlic 2clove, Bacon Rashers 6"), ("garlic, 4 cod fillets, 150g each", "Garlic 1, Cod 4"),
        ("garlic, chicken, boneless, 4 thighs", "Garlic 1, Chicken Thighs 4"), ("garlic, bacon rashers, 6 rashers", "Garlic 1, Bacon Rashers 6"),
        ("garlic, chicken, 4 breast fillets", "Garlic 1, Chicken Breast Fillets 4"), ("garlic, cod, 4 fillets skin on", "Garlic 1, Cod 4"), ("garlic, cod, 4 x 150g fillets", "Garlic 1, Cod 600g"),
        ("garlic, beef, 400g lean minced", "Garlic 1, Ground Beef 400g"), ("garlic, turkey, 500g minced", "Garlic 1, Ground Turkey 500g"), ("garlic, smoked salmon, 200g smoked", "Garlic 1, Smoked Salmon 200g"),
    ] as [(String, String)])
    func aCountOfPiecesAfterALaterFoodIsThatFoods(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("After bare garlic, a food is counted in any piece it comes in", arguments: [
        ("garlic, pork, 4 fillets", "Garlic 1, Pork Fillets 4"), ("garlic, lamb, 8 chops", "Garlic 1, Lamb Chops 8"), ("garlic, veal, 4 cutlets", "Garlic 1, Veal Cutlets 4"),
        ("garlic, lamb, 2 legs", "Garlic 1, Lamb Legs 2"), ("garlic, lamb, 4 shanks", "Garlic 1, Lamb Shanks 4"), ("garlic, lamb, 2 racks", "Garlic 1, Lamb Racks 2"),
        ("garlic, duck, 2 legs", "Garlic 1, Duck Legs 2"), ("garlic, chicken, 8 drumsticks", "Garlic 1, Chicken Drumsticks 8"), ("garlic, chicken, 12 wings", "Garlic 1, Chicken Wings 12"),
        ("garlic, turkey, 4 fillets", "Garlic 1, Turkey Fillets 4"), ("garlic, monkfish, 2 tails", "Garlic 1, Monkfish Tails 2"), ("garlic, squid, 4 tubes", "Garlic 1, Squid Tubes 4"),
        ("garlic, kale, 6 leaves", "Garlic 1, Kale Leaves 6"), ("garlic, corn, 2 cobs", "Garlic 1, Corn Cobs 2"), ("garlic, corn, 2 ears", "Garlic 1, Corn Ears 2"),
        ("garlic, lemongrass, 2 stalks", "Garlic 1, Lemongrass Stalks 2"), ("garlic, noodles, 4 nests", "Garlic 1, Noodle Nests 4"), ("garlic, cauliflower, 1 head", "Garlic 1, Cauliflower 1"),
        ("garlic, cabbage, 2 heads", "Garlic 1, Cabbage 2"), ("garlic, steak, 400g lean", "Garlic 1, Lean Steak 400g"), ("garlic, lettuce, 1 head", "Garlic 1, Lettuce 1"),
        ("garlic, celery, 1 head", "Garlic 1, Celery 1"), ("garlic, pak choi, 2 heads", "Garlic 1, Pak Choi 2"), ("garlic, bok choy, 2 heads", "Garlic 1, Bok Choy 2"),
        ("garlic, fennel, 2 heads", "Garlic 1, Fennel 2"), ("garlic, bacon, 6 unsmoked rashers", "Garlic 1, Unsmoked Bacon Rashers 6"), ("garlic, bacon, 6 streaky rashers", "Garlic 1, Streaky Bacon Rashers 6"),
        ("garlic, bacon, 6 thick rashers", "Garlic 1, Bacon Rashers 6"), ("garlic, bacon, 6 thin rashers", "Garlic 1, Bacon Rashers 6"), ("garlic, chicken, 4 boneless thighs", "Garlic 1, Chicken Thighs 4"),
        ("garlic, chicken, 4 thighs bone in", "Garlic 1, Chicken Thighs 4"),
    ] as [(String, String)])
    func aFoodIsCountedInThePiecesItComesIn(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A count of pieces the food before it doesn't come in moves nowhere", arguments: [
        ("garlic and basil, 2 heads, 400g rice", "Garlic 1, Basil 1, Rice 400g"),
        ("2 cloves garlic, rice, 4 fillets", "Garlic 2clove, Rice 1"), ("2 cloves garlic, onion, 1 head", "Garlic 2clove, Onion 1"),
        ("2 cloves garlic, 200g salmon, 2 fillets", "Garlic 2clove, Salmon 200g"), ("garlic, beef mince, 400g steak", "Garlic 1, Ground Beef 1, Steak 400g"),
        ("garlic, 1 lemon, parsley and mint, 10g each", "Garlic 2clove, Lemon 1, Parsley 1, Mint 1"), ("garlic, 4 cod fillets, skinless, 150g each", "Garlic 1, Cod 4"),
        ("2 cloves garlic, onion and celery, 2 stalks", "Garlic 2clove, Onion And Celery 1"), ("2 cloves garlic, leek and bacon, 200g smoked", "Garlic 2clove, Leek And Bacon 1"),
        ("2 cloves garlic, chicken thighs, 4 drumsticks", "Garlic 2clove, Chicken Thighs 1, Drumsticks 4"), ("ginger, sesame oil, 1 knob", "Ginger 1"),
    ] as [(String, String)])
    func aCountOfOtherPiecesMovesNowhere(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, a food and its amount after one with an amount of its own is another food", arguments: [
        ("garlic, 3 eggs, rice, 400g", "Garlic 1, Eggs 3, Rice 400g"), ("GARLIC, 3 EGGS, RICE, 400G", "Garlic 1, Eggs 3, Rice 400g"),
        ("2 cloves garlic, 1 onion, rice, 400g", "Garlic 2clove, Onion 1, Rice 400g"), ("garlic, 1 onion, bacon, 6 rashers", "Garlic 1, Onion 1, Bacon Rashers 6"),
        ("1 onion, rice, 400g, 2 cloves garlic", "Onion 1, Rice 400g, Garlic 2clove"), ("garlic, 1 onion, chopped, rice, 400g", "Garlic 1, Onion 1, Rice 400g"),
        ("garlic, 1 onion, carrots, 200g", "Garlic 1, Onion 1, Carrots 200g"), ("garlic, 500g beef, bacon, 6 rashers", "Garlic 1, Beef 500g, Bacon Rashers 6"),
        ("garlic, 200g pasta, prawns, 200g", "Garlic 1, Pasta 200g, Prawns 200g"), ("garlic, 4 chicken thighs, rice, 300g", "Garlic 1, Chicken Thighs 4, Rice 300g"),
        ("garlic, 1 onion, rice, 400g, prawns, 200g", "Garlic 1, Onion 1, Rice 400g, Prawns 200g"), ("garlic, 1 onion, butter, 50g, 200g peas", "Garlic 1, Onion 1, Butter 50g, Peas 200g"),
        ("ginger, 1 onion, rice, 400g", "Ginger 1, Onion 1, Rice 400g"), ("garlic, 1 onion, steak, 400g", "Garlic 1, Onion 1, Steak 400g"),
        ("garlic, 500ml stock, rice, 400g", "Garlic 1, Stock 500ml, Rice 400g"), ("garlic, 1 tin tomatoes, spaghetti, 400g", "Garlic 1, Tomatoes 1can, Spaghetti 400g"),
        ("garlic, 2 cod fillets, carrots, 200g", "Garlic 1, Cod 2, Carrots 200g"), ("garlic, 1 red pepper, peas, 100g", "Garlic 1, Red Pepper 1, Peas 100g"),
        ("garlic, 500ml stock, bacon, 6 rashers", "Garlic 1, Stock 500ml, Bacon Rashers 6"), ("garlic, 200g cheddar cheese, parmesan, 50g", "Garlic 1, Cheddar Cheese 200g, Parmesan 50g"),
        ("garlic, 1 onion, brisket, 1kg", "Garlic 1, Onion 1, Brisket 1kg"), ("garlic, 1 red onion, red pepper, 100g", "Garlic 1, Red Onion 1, Red Pepper 100g"),
        ("garlic, 500g chicken, chicken stock, 500ml", "Garlic 1, Chicken 500g, Chicken Stock 500ml"), ("garlic, 200g pasta, rice, 200g", "Garlic 1, Pasta 200g, Rice 200g"),
        ("garlic, 200g cheese, eggs, 6", "Garlic 1, Cheese 200g, Eggs 6"), ("garlic, 200g fish, prawns, 200g", "Garlic 1, Fish 200g, Prawns 200g"),
    ] as [(String, String)])
    func aFoodWithItsAmountAfterAMeasuredFoodIsAnother(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, a food said with its kind after one with an amount is another food", arguments: [
        ("garlic, 1 onion, lamb mince, 400g", "Garlic 1, Onion 1, Lamb Mince 400g"), ("garlic, 1 onion, king prawns, 200g", "Garlic 1, Onion 1, King Prawns 200g"),
        ("garlic, 1 onion, streaky bacon, 6 rashers", "Garlic 1, Onion 1, Streaky Bacon Rashers 6"), ("garlic, 1 onion, tinned tomatoes, 400g", "Garlic 1, Onion 1, Tinned Tomatoes 400g"),
        ("garlic, 1 onion, creme fraiche, 200ml", "Garlic 1, Onion 1, Creme Fraiche 200ml"), ("garlic, 1 onion, crème fraîche, 200ml", "Garlic 1, Onion 1, Crème Fraîche 200ml"),
        ("garlic, 1 onion, tomato purée, 2 tbsp", "Garlic 1, Onion 1, Tomato Purée 1"),
        ("garlic, 1 onion, cod fillets, 300g", "Garlic 1, Onion 1, Cod 300g"), ("garlic, 1 onion, butter beans, 400g", "Garlic 1, Onion 1, Butter Beans 400g"),
        ("garlic, 500ml stock, lamb mince, 400g", "Garlic 1, Stock 500ml, Lamb Mince 400g"), ("garlic, 1 onion, baby spinach, 200g", "Garlic 1, Onion 1, Baby Spinach 200g"),
        ("garlic, 1 onion, smoked haddock, 300g", "Garlic 1, Onion 1, Smoked Haddock 300g"), ("garlic, 1 onion, stewing beef, 500g", "Garlic 1, Onion 1, Stewing Beef 500g"),
        ("garlic, 1 onion, goat's cheese, 100g", "Garlic 1, Onion 1, Goat's Cheese 100g"),
        ("garlic, 1 onion, broad beans, 200g", "Garlic 1, Onion 1, Broad Beans 200g"), ("garlic, 1 onion, runner beans, 200g", "Garlic 1, Onion 1, Runner Beans 200g"),
        ("garlic, 1 onion, chestnut mushrooms, 200g", "Garlic 1, Onion 1, Chestnut Mushrooms 200g"), ("garlic, 1 onion, red cabbage, 200g", "Garlic 1, Onion 1, Red Cabbage 200g"),
        ("garlic, 1 onion, savoy cabbage, 200g", "Garlic 1, Onion 1, Savoy Cabbage 200g"), ("garlic, 1 onion, goat cheese, 200g", "Garlic 1, Onion 1, Goat Cheese 200g"),
        ("garlic, 1 onion, gruyère, 200g", "Garlic 1, Onion 1, Gruyère 200g"), ("garlic, 1 onion, gruyere, 200g", "Garlic 1, Onion 1, Gruyere 200g"),
        ("garlic, 1 onion, puff pastry, 200g", "Garlic 1, Onion 1, Puff Pastry 200g"), ("garlic, 1 onion, filo pastry, 200g", "Garlic 1, Onion 1, Filo Pastry 200g"),
        ("garlic, 1 onion, shortcrust pastry, 200g", "Garlic 1, Onion 1, Shortcrust Pastry 200g"), ("garlic, 1 onion, self raising flour, 200g", "Garlic 1, Onion 1, Self Raising Flour 200g"),
        ("garlic, 1 onion, long grain rice, 200g", "Garlic 1, Onion 1, Long Grain Rice 200g"), ("garlic, 1 onion, risotto rice, 200g", "Garlic 1, Onion 1, Risotto Rice 200g"),
        ("garlic, 1 onion, tomato ketchup, 200g", "Garlic 1, Onion 1, Tomato Ketchup 200g"), ("garlic, 1 onion, baked beans, 200g", "Garlic 1, Onion 1, Baked Beans 200g"),
        ("garlic, 1 onion, tiger prawns, 200g", "Garlic 1, Onion 1, Tiger Prawns 200g"), ("garlic, 1 onion, raw prawns, 200g", "Garlic 1, Onion 1, Raw Prawns 200g"),
        ("garlic, 1 onion, new potatoes, 200g", "Garlic 1, Onion 1, New Potatoes 200g"), ("garlic, 1 onion, braising steak, 200g", "Garlic 1, Onion 1, Braising Steak 200g"),
        ("garlic, 1 onion, baby back ribs, 200g", "Garlic 1, Onion 1, Baby Back Ribs 200g"), ("garlic, 1 onion, chickpeas, soaked, 200g", "Garlic 1, Onion 1, Chickpeas 200g"), ("garlic, 1 onion, mushrooms, porcini, 200g", "Garlic 1, Onion 1, Porcini 200g"),
    ] as [(String, String)])
    func aFoodSaidWithItsKindAfterAMeasuredFoodIsAnother(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, how a food is prepared may come before its amount, after one with an amount", arguments: [
        ("garlic, 1 onion, rice, rinsed, 400g", "Garlic 1, Onion 1, Rice 400g"), ("garlic, 1 onion, potatoes, peeled and diced, 400g", "Garlic 1, Onion 1, Potatoes 400g"),
        ("garlic, 1 onion, rice, rinsed, drained, 400g", "Garlic 1, Onion 1, Rice 400g"),
        ("garlic, 1 tin tomatoes, plum, peeled, 400g", "Garlic 1, Tomatoes 1can"), ("garlic, 1 onion, rice, rinsed, 2 tbsp butter", "Garlic 1, Onion 1, Butter 1"),
        ("garlic, onion, carrots, grated, 400g", "Garlic 1, Onion 1, Carrots 400g"), ("garlic, rice, rinsed, 400g", "Garlic 1, Rice 400g"),
        ("garlic, cheese, cheddar, grated, 200g", "Garlic 1, Cheddar Cheese 200g"), ("garlic, tomatoes, plum, chopped, 200g", "Garlic 1, Plum Tomatoes 200g"),
        ("garlic, beans, kidney, drained, 200g", "Garlic 1, Kidney Beans 200g"), ("garlic, prawns, king prawns, peeled, 200g", "Garlic 1, Prawns 200g"),
    ] as [(String, String)])
    func preparationBeforeTheAmountKeepsTheFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, a food with no amount is listed by the kind said after it", arguments: [
        ("garlic, 1 onion, beans, kidney, 400g", "Garlic 1, Onion 1, Kidney Beans 400g"), ("garlic, beans, kidney, 400g", "Garlic 1, Kidney Beans 400g"),
        ("garlic, 1 onion, tomatoes, plum, 400g", "Garlic 1, Onion 1, Plum Tomatoes 400g"), ("garlic, tomatoes, plum, 400g", "Garlic 1, Plum Tomatoes 400g"),
        ("garlic, 1 onion, cheese, cheddar, 200g", "Garlic 1, Onion 1, Cheddar Cheese 200g"), ("garlic, 1 onion, cheese, cheddar, grated, 200g", "Garlic 1, Onion 1, Cheddar Cheese 200g"),
        ("garlic, 1 onion, rice, basmati, rinsed, 400g", "Garlic 1, Onion 1, Basmati Rice 400g"), ("garlic, 1 onion, pasta, penne, 500g", "Garlic 1, Onion 1, Penne 500g"),
        ("garlic, 1 onion, fish, cod, 300g", "Garlic 1, Onion 1, Cod 300g"), ("garlic, 1 onion, milk, coconut, 400ml", "Garlic 1, Onion 1, Coconut Milk 400ml"),
        ("garlic, 1 onion, beef, mince, 500g", "Garlic 1, Onion 1, Ground Beef 500g"), ("garlic, 1 onion, chicken, breasts, 500g", "Garlic 1, Onion 1, Chicken Breasts 500g"),
        ("2 cloves garlic, 1 onion, beans, kidney, 400g", "Garlic 2clove, Onion 1, Kidney Beans 400g"), ("garlic, 1 onion, beans, kidney, 400g, rice, 200g", "Garlic 1, Onion 1, Kidney Beans 400g, Rice 200g"),
        ("2 cloves garlic, onions, red, sliced", "Garlic 2clove, Red Onions 1"), ("2 cloves garlic, beans, kidney", "Garlic 2clove, Kidney Beans 1"),
        ("2 cloves garlic, cheese, goat's, 100g", "Garlic 2clove, Goat's Cheese 100g"), ("2 cloves garlic, chicken, boneless thighs, 400g", "Garlic 2clove, Chicken Thighs 400g"),
    ] as [(String, String)])
    func aFoodWithNoAmountIsListedByItsKind(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, what may be a food of its own is no kind of the food before", arguments: [
        ("garlic, tomatoes, beef, 500g", "Garlic 1, Tomatoes 1, Beef 500g"), ("garlic, beans, butter, 50g", "Garlic 1, Beans 1, Butter 50g"),
        ("garlic, onions, shallots, 2", "Garlic 1, Onions 1, Shallots 2"), ("garlic, noodles, rice, 400g", "Garlic 1, Noodles 1, Rice 400g"),
        ("garlic, cheese, cream, 200ml", "Garlic 1, Cheese 1, Cream 200ml"), ("garlic, 1 onion, fish, prawns, 200g", "Garlic 1, Onion 1, Prawns 200g"),
        ("garlic, beans, lentils, 200g", "Garlic 1, Beans 1, Lentils 200g"), ("garlic, sausages, chorizo, 200g", "Garlic 1, Sausages 1, Chorizo 200g"),
        ("garlic, salt, pepper, cayenne, 400g prawns", "Garlic 1, Salt 1, Black Pepper 1, Cayenne 1, Prawns 400g"), ("garlic, 1 lime, oil, avocado, 1", "Garlic 1, Lime 1, Oil 1, Avocado 1"),
        ("garlic, tomatoes, cherries, 200g", "Garlic 1, Tomatoes 1, Cherries 200g"), ("garlic, chicken, steaks, 4", "Garlic 1, Chicken 1, Steaks 4"),
        ("garlic, stock, fish, 400g", "Garlic 1, Stock 1, Fish 400g"), ("garlic, flour, coconut, 50g", "Garlic 1, Flour 1, Coconut 50g"),
        ("garlic, fish, prawns, 200g", "Garlic 1, Fish 1, Prawns 200g"), ("garlic, brown rice, basmati, 200g", "Garlic 1, Brown Rice 1, Basmati 200g"),
        ("garlic, cream, creme fraiche, 200ml", "Garlic 1, Cream 1, Creme Fraiche 200ml"), ("garlic, beans, chickpeas, 200g", "Garlic 1, Beans 1, Chickpeas 200g"),
        ("garlic, flour, polenta, 200g", "Garlic 1, Flour 1, Polenta 200g"), ("garlic, cabbage, bok choy, 2", "Garlic 1, Cabbage 1, Bok Choy 2"),
        ("garlic, chilli, jalapeño, 2", "Garlic 1, Chilli 1, Jalapeño 2"), ("garlic, ginger, ground, 1 tsp", "Garlic 1"),
    ] as [(String, String)])
    func aFoodOfItsOwnIsNoKindOfTheOneBefore(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, a kind said with how it's sold stays a note on the food before it", arguments: [
        ("garlic, 1 tin tomatoes, tinned plum, 400g", "Garlic 1, Tomatoes 1can"), ("garlic, 200g prawns, king, 200g", "Garlic 1, Prawns 200g"),
        ("garlic, 200g prawns, king prawns, 200g", "Garlic 1, Prawns 200g"), ("garlic, 200g bacon, smoked streaky, 200g", "Garlic 1, Bacon 200g"),
        ("garlic, 500g mince, lamb mince, 500g", "Garlic 1, Mince 500g"), ("garlic, 500g lamb, lamb mince, 500g", "Garlic 1, Lamb 500g"),
        ("garlic, 200g seafood, king prawns, 200g", "Garlic 1, Seafood 200g"), ("garlic, 500g pasta, dried penne, 500g", "Garlic 1, Pasta 500g"),
        ("garlic, 2 fish fillets, smoked haddock, 300g", "Garlic 1, Fish Fillets 2"), ("garlic, 1 tin fish, tinned tuna, 145g", "Garlic 1, Fish 1can"),
        ("garlic, 200g cheese, smoked cheddar, 200g", "Garlic 1, Cheese 200g"), ("garlic, 4 sausages, smoked pork, 400g", "Garlic 1, Sausages 4"),
        ("garlic, 4 steaks, beef sirloin, 400g", "Garlic 1, Steaks 4"), ("garlic, 4 burgers, lamb mince, 400g", "Garlic 1, Burgers 4"), ("garlic, 12 meatballs, beef mince, 400g", "Garlic 1, Meatballs 12"), ("garlic, 1 side salmon, salmon fillet, 400g", "Garlic 1, Side Salmon 1"),
        ("garlic, 200g cream, crème fraîche, 200ml", "Garlic 1, Cream 200g"), ("garlic, 200g cheese, gruyère, 200g", "Garlic 1, Cheese 200g"),
        ("garlic, 200g sauce, tomato ketchup, 200g", "Garlic 1, Sauce 200g"),
    ] as [(String, String)])
    func aKindSaidWithHowItsSoldIsNoOtherFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Beside garlic, the kind or part of a food with an amount, and a second amount, stay a note on it", arguments: [
        ("garlic, 1 tin tomatoes, plum, 400g", "Garlic 1, Tomatoes 1can"), ("garlic, 500g pasta, penne, 500g", "Garlic 1, Pasta 500g"),
        ("garlic, 200g cheese, cheddar, 200g", "Garlic 1, Cheese 200g"), ("garlic, 4 sausages, pork, 400g", "Garlic 1, Sausages 4"),
        ("garlic, 500ml stock, chicken, 500ml", "Garlic 1, Stock 500ml"), ("garlic, 1 tin milk, coconut, 400ml", "Garlic 1, Milk 1can"),
        ("garlic, 200g noodles, egg, 200g", "Garlic 1, Noodles 200g"), ("garlic, 500g beef, brisket, 500g", "Garlic 1, Beef 500g"),
        ("garlic, 4 chicken thighs, chicken, 600g", "Garlic 1, Chicken Thighs 4"), ("garlic, 1 pomegranate, seeds, 50g", "Garlic 1, Pomegranate 1"),
        ("garlic, 1 tin beans, kidney, 400g", "Garlic 1, Beans 1can"), ("garlic, 200g fish, cod, 200g", "Garlic 1, Fish 200g"),
        ("garlic, 2 steaks, tuna, 300g", "Garlic 1, Steaks 2"), ("garlic, 200g chocolate, milk, 200g", "Garlic 1, Chocolate 200g"), ("garlic, 500g beef, mince, 500g", "Garlic 1, Beef 500g"),
        ("garlic, 1 stock cube, chicken, 10g", "Garlic 1, Stock Cube 1"), ("garlic, 1 pack ravioli, spinach and ricotta, 300g", "Garlic 1, Ravioli 1pack"),
        ("garlic, 200g ice cream, vanilla, 200g", "Garlic 1, Ice Cream 200g"), ("garlic, 1 lemon, zest and juice, 30ml", "Garlic 1, Lemon 1"),
        ("garlic, 2 fish fillets, cod, 400g", "Garlic 1, Fish Fillets 2"),
        ("garlic, 1 tin tomatoes, chopped plum, 400g", "Garlic 1, Tomatoes 1can"),
        ("garlic, 1 tin tomatoes, peeled plum, 400g", "Garlic 1, Tomatoes 1can"),
        ("garlic, 500ml stock, chicken or vegetable, 500ml", "Garlic 1, Stock 500ml"),
        ("garlic, 4 sausages, pork and apple, 400g", "Garlic 1, Sausages 4"),
        ("garlic, 500g beef, braising steak, 500g", "Garlic 1, Beef 500g"),
        ("garlic, 500g beef, sirloin steak, 500g", "Garlic 1, Beef 500g"),
        ("garlic, 1 onion, size of an egg, 60g", "Garlic 1, Onion 1"),
        ("garlic, 400g prawns, shells removed, 300g", "Garlic 1, Prawns 400g"),
        ("garlic, 200g mushrooms, such as oyster, 200g", "Garlic 1, Mushrooms 200g"),
        ("garlic, 2 courgettes, zucchini, 300g", "Garlic 1, Courgettes 2"),
        ("garlic, 500g pasta (dried), penne, 500g", "Garlic 1, Pasta 500g"),
        ("garlic, 1 bag seafood, squid, 200g", "Garlic 1, Seafood 1bag"),
        ("garlic, 500g chicken, drumsticks, 500g", "Garlic 1, Chicken 500g"),
        ("garlic, 1 tbsp oil, chilli, 15ml", "Garlic 1, Oil 1"),
        ("garlic, 200g ravioli, beef, 200g", "Garlic 1, Ravioli 200g"),
        ("garlic, 200g yogurt, raspberry, 200g", "Garlic 1, Yogurt 200g"),
        ("garlic, 1 tin tomatoes in juice, plum, 400g", "Garlic 1, Tomatoes In Juice 1can"),
        ("garlic, 1 tin coconut, milk, 400ml", "Garlic 1, Coconut 1can"), ("garlic, 1 bag prawns, shrimp, 200g", "Garlic 1, Prawns 1bag"), ("garlic, 4 kebabs, chicken, 300g", "Garlic 1, Kebabs 4"),
        ("garlic, 500ml stock, ham, 500ml", "Garlic 1, Stock 500ml"), ("garlic, 4 flatbreads, naan, 400g", "Garlic 1, Flatbreads 4"), ("garlic, 200g flour, chickpea, 200g", "Garlic 1, Flour 200g"),
    ] as [(String, String)])
    func aKindOfAMeasuredFoodIsNoOtherFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Garlic keeps its own count, and garlic or ginger joined to a measured food lists apart", arguments: [
        ("garlic, one head, 400g spaghetti", "Garlic 1head, Spaghetti 400g"), ("garlic, a head, 400g spaghetti", "Garlic 1head, Spaghetti 400g"),
        ("garlic, two cloves, 400g spaghetti", "Garlic 2clove, Spaghetti 400g"), ("garlic, 2 fat cloves, butter 50g", "Garlic 2clove, Butter 50g"),
        ("garlic, 400g prawns and ginger", "Garlic 1, Prawns 400g, Ginger 1"), ("garlic, 400g prawns & ginger", "Garlic 1, Prawns 400g, Ginger 1"),
        ("ginger, 400g prawns and garlic", "Ginger 1, Prawns 400g, Garlic 1"), ("200g rice, 400g prawns and ginger, 2 cloves garlic", "Rice 200g, Prawns 400g, Ginger 1, Garlic 2clove"),
        ("garlic, 400g rice, ginger to taste", "Garlic 1, Rice 400g, Ginger 1"),
    ] as [(String, String)])
    func garlicKeepsItsCountBesideAMeasuredFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An amount alone stays the garlic's, or nobody's, when it can't be the food's before it", arguments: [
        ("garlic, crushed, 15g", "Garlic 3clove"), ("garlic, crushed, 15g, 400g rice", "Garlic 3clove, Rice 400g"), ("garlic and basil, 2 cloves, 400g rice", "Garlic 2clove, Basil 1, Rice 400g"),
        ("2 cloves garlic, 200g salmon, 150g", "Garlic 2clove, Salmon 200g"), ("2 cloves garlic, steak, 1 inch thick", "Garlic 2clove, Steak 1"),
        ("2 cloves garlic, steak, 2cm thick", "Garlic 2clove, Steak 1"),
    ] as [(String, String)])
    func anAmountAloneThatIsNotTheFoodsMovesNowhere(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An amount after garlic that names no other food stays the garlic's", arguments: [
        ("garlic, 15g", "Garlic 3clove"), ("garlic, 15g minced", "Garlic 3clove"), ("garlic, 15g, 400g spaghetti", "Garlic 3clove, Spaghetti 400g"),
        ("garlic, 20g, crushed, 400g spaghetti", "Garlic 4clove, Spaghetti 400g"), ("garlic, 2 cloves, 400g spaghetti", "Garlic 2clove, Spaghetti 400g"),
        ("garlic, 20g or 4 cloves", "Garlic 4clove"), ("garlic, 20g about 4 cloves", "Garlic 4clove"), ("garlic, 10g / 2 cloves", "Garlic 2clove"),
        ("garlic, 20g ~4 cloves, 400g spaghetti", "Garlic 4clove, Spaghetti 400g"), ("garlic, 2 tiny cloves", "Garlic 1"), ("garlic, 2 frozen cubes", "Garlic 1"),
        ("garlic, 15g garlic, 400g spaghetti", "Garlic 3clove, Spaghetti 400g"), ("garlic, minced, 2 cloves garlic, 400g spaghetti", "Garlic 2clove, Spaghetti 400g"),
        ("garlic and basil, 2 cloves, 400g rice", "Garlic 2clove, Basil 1, Rice 400g"), ("ginger, 1 inch, 400g rice", "Ginger 1inch, Rice 400g"),
        ("garlic, 20g/0.7oz, 400g rice", "Garlic 4clove, Rice 400g"), ("garlic, 00 flour", "Garlic 1"),
        ("garlic, 1 tbsp minced", "Garlic 1"), ("garlic, 100g peeled weight", "Garlic 100g"), ("garlic, 20g (about 4 cloves)", "Garlic 4clove"),
        ("garlic bread, 400g spaghetti", "Garlic Bread 400g"), ("garlic or ginger, 400g spaghetti", "Garlic Or Ginger 400g"),
    ] as [(String, String)])
    func anAmountAfterGarlicAloneStaysItsOwn(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A recipe page shows garlic without the next food's weight")
    func bareGarlicIsSavedWithNoAmount() {
        let parsed = IngredientLineParser.parse("garlic, 400g spaghetti")
        #expect(parsed.quantity == 0)
        #expect(parsed.unit.isEmpty)
        #expect(parsed.name == "garlic, 400g spaghetti")
    }

    @Test("Garlic said of another food, or a bracket that isn't how much, splits nothing off", arguments: [
        ("200g rice, 100g garlic and herb butter, 2 cloves garlic", "Rice 200g, Garlic And Herb Butter 100g, Garlic 2clove"),
        ("1 garlic and coriander naan, 2 cloves garlic", "Garlic And Coriander Naan 1"),
        ("200g rice, 1 tbsp garlic and ginger paste", "Rice 200g"), ("200g rice, 1 tsp garlic and onion powder", "Rice 200g"),
        ("200g rice, garlic (1 tsp powder)", "Rice 200g"), ("200g rice, garlic (1 tbsp paste)", "Rice 200g"), ("200g rice, garlic (1 tbsp minced or 1 tsp powder)", "Rice 200g"),
        ("200g rice, garlic (note 2)", "Rice 200g"), ("200g rice, garlic (2 tins)", "Rice 200g"), ("garlic (2)", "Garlic 1"),
        ("200g rice, garlic bread (2)", "Rice 200g"), ("200g rice, garlic (2 each)", "Rice 200g"),
        // The weight may be the next food's, so it isn't given to the garlic.
        ("garlic and butter 50g, 200g pasta", "Garlic And Butter 50g"),
        ("1-inch slice ginger, 500g chicken, 1 onion", "Ginger 500g, Chicken 1, Onion 1"),
        ("300g flour, 1/2 tsp ginger & cloves, 2 cloves garlic", "Flour 300g, Ginger & Cloves 1, Garlic 2clove"),
        ("1-inch piece ginger, ground", "Ground Ginger 1"), ("1-inch piece ginger 15g", "Ginger 15g"), ("200g rice, garlic (99)", "Rice 200g"),
    ] as [(String, String)])
    func garlicOfAnotherFoodIsNotSplitOff(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A recipe saved with the chicken's weight on garlic and ginger gives it to neither alone")
    func aWeightSavedOnGarlicAndGingerStaysOnBoth() {
        #expect(listed("garlic and ginger, chicken", qty: 500, unit: "g") == ["Garlic And Ginger 500g"])
    }

    @Test("A piece of ginger on a line of its own doesn't scale, and beside other food it does", arguments: [
        ("1-inch piece ginger", "Ginger 1"), ("medium ginger, garlic, soy sauce", "Ginger 1, Garlic 1, Soy Sauce 1"), ("1-inch piece ginger, 200g rice", "Ginger 4, Rice 800g"),
    ] as [(String, String)])
    func aPieceOfGingerScalesBesideOtherFood(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        let lines = RecipeShoppingList.items(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit), scaleFactor: 4)
        #expect(lines.map { "\($0.name) \($0.quantity)\($0.unit)" }.joined(separator: ", ") == foods)
    }

    @Test("One clove in a bracket is saved as one clove")
    func oneBareCloveIsSavedInTheSingular() {
        #expect(IngredientLineParser.parse("200g rice, garlic (1)").name == "rice, 1 clove garlic")
        #expect(IngredientLineParser.parse("200g rice, garlic (2)").name == "rice, 2 cloves garlic")
    }

    @Test("Garlic's or ginger's amount in a bracket lists beside food the cook makes", arguments: [
        ("200g strawberry jam (homemade), garlic (2 cloves)", "Homemade Strawberry Jam 200g, Garlic 2clove"),
        ("200g (homemade) strawberry jam, garlic (2 cloves)", "Homemade Strawberry Jam 200g, Garlic 2clove"),
        ("garlic (2 cloves), 200g strawberry jam (homemade)", "Garlic 2clove, Homemade Strawberry Jam 200g"),
        ("2 tbsp pesto (homemade), garlic (10g)", "Homemade Pesto 1, Garlic 2clove"),
        ("200g tomato passata (homemade), garlic (crushed, 2 cloves)", "Homemade Tomato Passata 200g, Garlic 2clove"),
        ("200g mango chutney (see recipe), ginger (2cm piece)", "Homemade Mango Chutney 200g, Ginger 1"),
        ("200g strawberry jam (homemade), 200g peas (rinsed), garlic (2 cloves)", "Homemade Strawberry Jam 200g, Peas 200g, Garlic 2clove"),
        ("strawberry jam (homemade), garlic (2 cloves)", "Homemade Strawberry Jam 1, Garlic 2clove"),
        ("200g strawberry jam (homemade), garlic (crushed)", "Homemade Strawberry Jam 200g"),
        ("200g strawberry jam (homemade), garlic (2 cloves or 1 tsp powder)", "Homemade Strawberry Jam 200g"),
    ] as [(String, String)])
    func measuredGarlicListsBesideFoodTheCookMakes(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Food beside homemade jam keeps the bracket that says how it's sold", arguments: [
        ("200g strawberry jam (homemade), 200g peas (frozen), garlic (2 cloves)", "Homemade Strawberry Jam 200g, Frozen Peas 200g, Garlic 2clove"),
        ("200g strawberry jam (homemade), 200g tuna (canned), 2 cloves garlic", "Homemade Strawberry Jam 200g, Canned Tuna 200g, Garlic 2clove"),
        ("200g peas (frozen), 200g strawberry jam (homemade), garlic (2 cloves)", "Frozen Peas 200g, Homemade Strawberry Jam 200g, Garlic 2clove"),
        ("200g strawberry jam (homemade), garlic (2 cloves), 1 tsp thyme (dried)", "Homemade Strawberry Jam 200g, Garlic 2clove, Dried Thyme 1"),
        ("200g strawberry jam (homemade), garlic (2 cloves), 200g beef (minced)", "Homemade Strawberry Jam 200g, Garlic 2clove, Ground Beef 200g"),
        ("200g strawberry jam (homemade), 200g peas (rinsed), 2 cloves garlic", "Homemade Strawberry Jam 200g, Peas 200g, Garlic 2clove"),
        ("200g strawberry jam (homemade), 200g tuna (canned)", "Homemade Strawberry Jam 200g"),
        ("mango chutney (see recipe), 2 cloves garlic, ginger (pickled)", "Homemade Mango Chutney 1, Garlic 2clove, Pickled Ginger 1"),
        // Opens with a bracket, so a saved "peas" stays "peas".
        ("200g (frozen) peas, 200g strawberry jam (homemade), 200g tuna (canned), 2 cloves garlic", "Peas 200g, Homemade Strawberry Jam 200g, Canned Tuna 200g, Garlic 2clove"),
        // The list parses a name that opens with "about" again, which once went round for good.
        ("about 70% dark chocolate, strawberry jam (homemade), tuna (canned), 2 cloves garlic", "About 70% Dark Chocolate 1, Garlic 2clove"),
        ("200g strawberry jam ((homemade))", "Homemade Strawberry Jam 200g"), ("200g \u{E000} strawberry jam (homemade)", "\u{E000} Strawberry Jam 200g"),
        // Kept, these brackets would give the chutney the garlic's 5 g, and the ginger 20 g.
        ("mango chutney (homemade), butter, 5g garlic (dried), 2 cloves garlic", "Homemade Mango Chutney 1, Butter 1, Garlic 1clove"),
        ("strawberry jam (homemade), butter, 1 tsp ginger (dried), 20g ginger", "Homemade Strawberry Jam 1, Butter 1, Ginger 1"),
        ("200g pesto (homemade), 100g fresh pasta (dried), garlic (2 cloves)", "Homemade Pesto 200g, Fresh Pasta 100g, Garlic 2clove"),
        // Kept, these brackets would take the jam or the thyme off the list.
        ("200g strawberry jam (homemade), 200g peas (frozen), 2 cloves garlic (frozen)", "Homemade Strawberry Jam 200g, Peas 200g, Garlic 2clove"),
        ("1 tsp ginger (ground), 15g ginger, 200g strawberry jam (homemade)", "Ginger 1, Homemade Strawberry Jam 200g"),
        ("200g strawberry jam (homemade), thyme (dried), 2 cloves garlic", "Homemade Strawberry Jam 200g, Thyme 1, Garlic 2clove"),
    ] as [(String, String)])
    func foodBesideHomemadeJamKeepsItsKind(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Garlic that keeps its amount after a comma is saved in the recipe's own words, so a web refresh sees no change")
    func garlicsAmountAfterACommaIsSavedAsWritten() {
        #expect(IngredientLineParser.parse("200g strawberry jam (homemade), garlic, 2 cloves").name == "strawberry jam (homemade), garlic, 2 cloves")
    }

    @Test("Garlic's amount isn't the unmeasured food's before it", arguments: [
        ("basmati rice, 2 cloves garlic", "Basmati Rice 1, Garlic 2clove"), ("rice, garlic (10g)", "Rice 1, Garlic 2clove"),
        ("rice and 2 cloves garlic", "Rice 1, Garlic 2clove"), ("tomatoes, garlic, 2 cloves, basil", "Tomatoes 1, Garlic 2clove, Basil 1"),
        ("mango chutney, garlic (2 cloves) and ginger (10g)", "Mango Chutney 1, Garlic 2clove, Ginger 10g"),
        ("rice, 10g ginger plus 2 cloves garlic", "Rice 1, Ginger 10g, Garlic 2clove"),
        ("mango chutney (homemade), garlic (2 cloves) and ginger (10g)", "Homemade Mango Chutney 1, Garlic 2clove, Ginger 10g"),
        ("pesto (homemade), 1 onion, ginger (10g) and garlic (2 cloves)", "Homemade Pesto 1, Onion 1, Ginger 10g, Garlic 2clove"),
    ] as [(String, String)])
    func garlicsAmountIsNotTheFoodsBeforeIt(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(parsed.quantity == 0)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A note beside garlic is no food to buy, and garlic that may be a flavour or a choice isn't split off", arguments: [
        ("200g rice, rinsed until the water runs clear, 2 cloves garlic", "Rice 200g, Garlic 2clove"), ("1 chicken, 1.5kg, 2 cloves garlic", "Chicken 1, Garlic 2clove"),
        ("400g chickpeas, 240g drained weight, 2 cloves garlic", "Chickpeas 400g, Garlic 2clove"), ("200g mushrooms, shiitake, 2 cloves garlic", "Mushrooms 200g, Garlic 2clove"),
        ("1 cup rice, 2 cups water, 1 clove garlic", "Rice 1cup, Garlic 1clove"), ("200g flour, plus 1 tbsp for dusting, 2 cloves garlic", "Flour 200g, Garlic 2clove"),
        ("2 garlic cloves, crushed with 1/2 tsp salt", "Garlic Cloves 2"), ("2 cloves garlic, 1 minced and 1 for rubbing the bread", "Garlic 2clove"),
        ("200g rice, garlic (10g) or ginger", "Rice 200g"), ("200g rice, 15g ginger biscuits", "Rice 200g"), ("200g garlic bread, 1 tbsp oil", "Garlic Bread 200g"),
        ("1 pack naan, garlic and coriander, 200g", "Naan 1pack"), ("1 cup rice, garlic, 2 cloves, 1 cinnamon stick", "Rice 1cup"),
        ("1 chicken, 1.5kg chicken, 2 cloves garlic", "Chicken 1, Garlic 2clove"), ("800g potatoes, 4 medium potatoes, 2 cloves garlic", "Potatoes 800g, Garlic 2clove"),
        ("200g rice, 200ml boiling water, 2 cloves garlic", "Rice 200g, Garlic 2clove"),
        ("200g prawns, 20g garlic, about 4 cloves", "Prawns 200g, Garlic 4clove"), ("500g pasta, penne, 2 cloves garlic", "Pasta 500g, Garlic 2clove"),
        ("250g noodles, egg, 2 cloves garlic", "Noodles 250g, Garlic 2clove"), ("500g carrots, about 4 carrots, 20g ginger", "Carrots 500g, Ginger 20g"),
        ("200g salmon, 2 salmon fillets, 2 cloves garlic", "Salmon 200g, Garlic 2clove"), ("1 lemon, 2 tbsp juice, 2 cloves garlic", "Lemon 1, Garlic 2clove"),
        ("500g chicken, tossed in 2 tbsp flour and 1 tsp paprika, 2 garlic cloves", "Chicken 500g, Garlic 2clove"),
        ("250g butter, 50g oil if vegan, 1 garlic clove", "Butter 250g, Garlic 1clove"), ("200g rice, 2 cloves garlic, not butter", "Rice 200g, Garlic 2clove"),
        ("200g rice, 1 tsp garlic, dried", "Rice 200g"), ("200g rice, 15g ginger, ground", "Rice 200g"),
    ] as [(String, String)])
    func aNoteOrAFlavourIsNotSplitOff(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A size for each piece, or a choice in a note or beside another food, doesn't keep garlic off the list", arguments: [
        ("2 salmon fillets, 150g each, 1 garlic clove", "Salmon 2, Garlic 1clove"), ("2 salmon fillets, each about 150g, 1 garlic clove", "Salmon 2, Garlic 1clove"),
        ("4 chicken thighs, about 100g/3½oz each, 15g ginger, 1 lime", "Chicken Thighs 4, Ginger 15g, Lime 1"), ("2 carrots, each cut into 4, 2 cloves garlic", "Carrots 2, Garlic 2clove"),
        ("4 chicken breasts, about 200g each, skin on, 3 cloves garlic, 1 onion", "Chicken Breasts 4, Garlic 3clove, Onion 1"),
        ("200g rice, cooked or raw, 2 cloves garlic", "Rice 200g, Garlic 2clove"), ("200g rice, 2 cloves garlic, crushed or grated, 1 onion", "Rice 200g, Garlic 2clove, Onion 1"),
        ("1 onion, finely or roughly chopped, 15g ginger", "Onion 1, Ginger 15g"), ("1 onion, or 2 shallots, 2 cloves garlic", "Onion 1, Garlic 2clove"),
        ("200g rice, 1 tbsp butter or oil, 2 cloves garlic", "Rice 200g, Butter Or Oil 1, Garlic 2clove"),
        ("1 onion, leek or shallot, 2 cloves garlic", "Onion 1, Garlic 2clove"), ("200g rice, 2 cloves garlic, or more to taste, 1 onion", "Rice 200g, Garlic 2clove, Onion 1"),
        ("200g rice, 100ml hot or cold water, 2 cloves garlic", "Rice 200g, Garlic 2clove"), ("1 chicken, 1.5kg or 3lb, 2 cloves garlic", "Chicken 1, Garlic 2clove"),
        ("2 salmon fillets 150g each, 1 garlic clove", "Salmon 2, Garlic 1clove"),
        ("2 steaks, each 2cm thick, 2 cloves garlic", "Steaks 2, Garlic 2clove"), ("4 chicken thighs, 6 fl oz each, 2 cloves garlic", "Chicken Thighs 4, Garlic 2clove"),
        ("2 salmon fillets, ~150g each, 1 garlic clove", "Salmon 2, Garlic 1clove"), ("2 carrots, each peeled and chopped, 2 cloves garlic", "Carrots 2, Garlic 2clove"),
        ("800g potatoes, 4 medium or large potatoes, 2 cloves garlic", "Potatoes 800g, Garlic 2clove"),
        ("rice or quinoa, 2 cloves garlic", "Rice Or Quinoa 1, Garlic 2clove"), ("200g rice, 2 cloves garlic, 1 lemon, or lime", "Rice 200g, Garlic 2clove, Lemon 1"),
    ] as [(String, String)])
    func aSizeOrAChoiceElsewhereKeepsGarlic(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A choice of garlic or another food, or one amount for several foods, keeps the line whole", arguments: [
        "200g rice, 2 cloves garlic or 1 tsp garlic powder", "200g rice, 2 cloves garlic, or 1 tsp garlic powder", "200g rice, 1 tsp garlic powder or 2 cloves garlic",
        "200g rice, garlic, ginger, 15g each", "200g rice, 15g each garlic and ginger", "200g rice, 1 tsp each cumin and coriander, 2 cloves garlic",
        "200g rice, 15g ginger, 1 tsp garlic, powder or granules, 1 onion", "200g rice, 2 cloves garlic, 1 tsp ginger, ground or powdered",
        "200g rice, 15g ginger, or galangal", "200g rice, 2 cloves garlic, cumin, coriander, 1 tsp each", "200g rice, 2 cloves garlic, 1 tsp powder or 1 tbsp paste",
        "200g rice, 200g tofu, or 200g prawns, 2 cloves garlic, 1 lime", "200g rice, 2 cloves garlic, parsley, basil, or coriander, 1 lemon",
        "200g rice, 2 cloves garlic, 500ml chicken, beef or vegetable stock", "200g rice, 2 cloves garlic, 1 tbsp fish, soy or oyster sauce",
    ])
    func aChoiceOfGarlicKeepsTheLineWhole(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit) == ["Rice 200g"])
    }

    @Test("A bracket that names a jar, or gives an amount to each food, keeps the line as it was", arguments: [
        ("1 tsp salt, garlic (2 cloves, or 1 tsp powder)", "Salt 1, Garlic 1"), ("1 tsp salt, garlic (2 cloves, 10g each)", "Salt 1, Garlic 1"),
        ("1 tsp salt, garlic (crushed)", "Salt 1, Garlic 1"), ("1 tsp salt, ginger (15g, chopped or ground)", "Salt 1"), ("1 tsp salt, ginger (ground, 5g)", "Salt 1"),
        ("1 tsp ground cinnamon, nutmeg and ginger (5g / 0.2oz)", "Ground Cinnamon 1, Ground Nutmeg 1, Ground Ginger 1"),
    ] as [(String, String)])
    func aBracketSayingAnotherFoodKeepsTheLine(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Cloves after garlic that may be the spice, or an amount that is another food's, aren't the garlic's", arguments: [
        ("1 cinnamon stick, garlic, 2 cloves, 3 cardamom pods", "Cinnamon Stick 1"), ("1 tsp salt, garlic, cloves", "Salt 1"),
        ("1 tsp salt, garlic, 10g butter", "Salt 1, Garlic 1, Butter 10g"),
        ("1 tsp salt, garlic, 10g chopped parsley", "Salt 1, Garlic 1, Parsley 10g"), ("1 tsp salt, garlic, 200g chopped onion", "Salt 1, Garlic 1, Onion 200g"),
        ("1 tsp salt, garlic, 15g grated ginger", "Salt 1, Garlic 1, Ginger 15g"), ("1 tsp salt, garlic powder, 5g", "Salt 1"),
        ("1 tsp salt, 1 tbsp garlic (3 cloves)", "Salt 1, Garlic 1"), ("garlic, onion, 2 cloves each", "Garlic 2clove, Onion 1"),
    ] as [(String, String)])
    func anAmountAfterGarlicThatIsntItsKeepsTheLine(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("An amount after ginger that is another food's, or of another ginger, isn't the root's", arguments: [
        ("1 tsp salt, ginger, 200g butter", "Salt 1"), ("1 tsp salt, ginger, 15g garlic", "Salt 1"), ("1 tsp salt, ginger biscuits 100g", "Salt 1"),
        ("1 tsp salt, dried ginger 15g", "Salt 1"), ("garlic 15g, ginger paste 15g", "Garlic 15g"), ("garlic 15g, ginger powder 5g", "Garlic 15g"),
        ("ground cumin 5g, ginger 5g, ground", "Ground Cumin 5g"), ("ground cumin 5g, ground ginger 5g", "Ground Cumin 5g, Ground Ginger 5g"),
        ("1 tsp salt, 1 tbsp grated ginger (15g)", "Salt 1, Ginger 1"), ("1 tsp salt, garlic or ginger, 2cm piece", "Salt 1"),
        ("1 tsp ground cinnamon, nutmeg and ginger (5g)", "Ground Cinnamon 1, Ground Nutmeg 1, Ground Ginger 1"),
        ("ground cumin, coriander, ginger 5g each", "Ground Cumin 5g, Ground Coriander 1, Ground Ginger 1"), ("garlic, ginger, 15g each", "Garlic 15g"),
        ("ground cumin, coriander and ginger 5g", "Ground Cumin 5g, Ground Coriander 1, Ground Ginger 1"),
        ("1 tsp salt, ginger 15g (ground)", "Salt 1, Ground Ginger 15g"), ("1 tsp salt, ginger 15g (paste)", "Salt 1"), ("1 tsp salt, ginger (paste) 15g", "Salt 1"),
        ("1 tsp salt, ginger 15g (from a jar)", "Salt 1"), ("ginger 15g (paste), 2 cloves garlic", "Ginger 15g, Garlic 2clove"),
    ] as [(String, String)])
    func anAmountAfterGingerThatIsntTheRootsKeepsTheLine(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("Measured ginger that isn't the root, or may not be, isn't listed as it", arguments: [
        ("1 tsp salt, 15g ginger paste", "Salt 1"), ("1 tsp salt, 100g ginger biscuits", "Salt 1"), ("1 tsp salt, 200ml ginger beer", "Salt 1"),
        ("1 tsp salt, 15g ginger or garlic", "Salt 1"), ("1 tsp salt, 15g ginger, ground", "Salt 1"), ("1 tsp salt, 15g ginger powder", "Salt 1"),
        ("5g ginger (dried), 1 tsp salt", "Dried Ginger 5g, Salt 1"), ("5g ginger (powdered), 3 garlic cloves", "Ground Ginger 5g, Garlic 3clove"),
        ("5g ginger (ground), 1 tsp salt", "Ground Ginger 5g, Salt 1"), ("1 inch ginger (dried), 1 tsp salt", "Dried Ginger 1inch, Salt 1"),
        ("1 tsp salt, 15g ginger (ground)", "Salt 1, Ground Ginger 15g"), ("1 tsp salt, 15g ginger (dried)", "Salt 1"),
        ("1 tsp ground cumin, 1 tsp ginger (dried)", "Ground Cumin 1, Ground Ginger 1"), ("5g ginger (finely ground), 1 tsp salt", "Ground Ginger 5g, Salt 1"),
        ("15g ginger paste, 1 tsp salt", "Ginger Paste 15g"), ("2cm piece dried ginger, 1 tsp salt", "Dried Ginger 1, Salt 1"),
    ] as [(String, String)])
    func otherMeasuredGingerIsNotTheRoot(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    @Test("A herb or spice that may come from the jar keeps the dried or ground before it", arguments: [
        ("1 tsp dried oregano, 1 tsp thyme", "Oregano 1, Dried Thyme 1"), ("1 tsp dried oregano, 1 tsp crushed rosemary", "Oregano 1, Dried Rosemary 1"),
        ("1 tsp dried basil, oregano and thyme, chopped", "Dried Basil 1, Oregano 1, Dried Thyme 1"),
        ("1 tbsp olive oil, 2 tsp dried mint, chopped", "Olive Oil 1, Dried Mint 1"), ("1 onion, 1 tsp dried rosemary, chopped", "Onion 1, Dried Rosemary 1"),
        ("1 onion, 1 tsp ground coriander, chopped", "Onion 1, Ground Coriander 1"), ("1 lemon, a handful of fresh mint, chopped", "Lemon 1, Mint 1bunch"),
        ("1 lemon, a handful of mint, chopped", "Lemon 1, Mint 1bunch"), ("1 tsp salt, 1 tsp crushed coriander, chopped", "Salt 1, Crushed Coriander 1"),
        ("1 tsp ground cumin, 1 tbsp grated ginger or 1 tsp ground ginger", "Ground Cumin 1"),
        ("1 tsp ground cumin, 1 tsp ginger", "Ground Cumin 1, Ground Ginger 1"), ("1 tsp ground cumin, 1 tsp coriander", "Ground Cumin 1, Ground Coriander 1"),
    ] as [(String, String)])
    func maybeDriedKeepsTheWord(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// Without an amount of the second's own they may be one jar, a choice, or one food measured twice.
    @Test("Two foods stay one line when the second has no amount of its own, or may be the first", arguments: [
        "1 heaped tsp cumin and paprika", "cumin or 1 tsp paprika", "50g garlic and basil", "2 tbsp oil and 1 tbsp vegetable oil",
        "1 tbsp sugar and 1 tsp sugar", "1 tsp cumin or 1 tsp paprika", "1 tsp basil and 1 tsp thyme, dried",
        "1 tsp cumin and 1 tsp paprika or chilli powder", "1 tbsp butter and 1 onion and 100g butter", "100g sugar and 1 tsp salt and 50g sugar",
        "1 tbsp olive oil and 200g pepper", "1 tbsp olive oil and 1 cup pepper",
        "chopped, sliced", "1 chopped and sliced",
    ])
    func twoFoodsSharingAnAmountStayOneLine(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).count == 1)
    }

    /// "Scant" before the number hid the second food and gave its cup to the first: "Salt 1 cup".
    @Test("A scant half cup of a second food lists beside the first", arguments: [
        ("salt, scant 1/2 cup sugar", "Salt 1, Sugar 1cup"), ("salt, 1 scant 1/2 cup sugar", "Salt 1, Sugar 1cup"),
        ("salt, a scant ½ cup of sugar", "Salt 1, Sugar 1cup"), ("salt, scant half a cup of sugar", "Salt 1, Sugar 1cup"),
        ("salt, scant 1 1/2 cups sugar", "Salt 1, Sugar 2cup"), ("salt, one very scant 1½ cups sugar", "Salt 1, Sugar 2cup"),
        ("1 tsp cumin, scant 1/2 tsp paprika", "Cumin 1, Paprika 1"), ("1 tsp cumin, Heaped 1/4 tsp. paprika, salt", "Cumin 1, Paprika 1, Salt 1"),
        ("scant 1/2 tsp cumin, scant 1/2 tsp paprika", "Cumin 1, Paprika 1"), ("salt and scant 1/2 tsp pepper", "Salt 1, Black Pepper 1"),
        ("200g onions, 1 scant 1/2 cup sugar", "Onions 200g, Sugar 1cup"), ("2 onions, scant 1/2 tsp salt", "Onions 2, Salt 1"),
        ("100g dried figs, scant 1/2 cup walnuts", "Dried Figs 100g, Walnuts 1cup"),
        ("100g dried figs plus 1 scant 1/2 cup walnuts", "Dried Figs 100g, Walnuts 1cup"), ("salt, scant 1 to 2 tsp paprika", "Salt 1, Paprika 1"),
        ("sugar, scant 1/2 cup", "Sugar 1cup"), ("butter, scant 1/2 cup melted, salt", "Butter 1cup, Salt 1"),
    ] as [(String, String)])
    func scantHalfCupOfASecondFoodIsListed(line: String, foods: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).joined(separator: ", ") == foods)
    }

    /// Imports once kept "scant 1/2 cup" in the name, with the 1 before it as the amount.
    @Test("A saved scant half cup lists as that much of its food", arguments: [
        ("scant 1/2 cup sugar", 1, "Sugar 1cup"), ("scant 1 1/2 cups flour, sifted", 1, "Flour 2cup"), ("scant 1/2 cups flour", 4, "Flour 2cup"),
        ("scant 2 cups flour", 0, "Flour 2cup"), ("heaped ½ tsp cumin", 1, "Cumin 1"),
    ] as [(String, Double, String)])
    func savedScantHalfCupListsAsItsFood(name: String, quantity: Double, foods: String) {
        #expect(listed(name, qty: quantity).joined(separator: ", ") == foods)
    }

    /// Only a spoon, cup or handful is heaped: the words say something else of any other food, and a choice is still one line.
    @Test("A heap word that isn't a spoon's leaves the line whole", arguments: [
        "salt, 1 heaped plate paprika", "salt, 1 level paprika", "1 heaped tsp cumin or 1 heaped tsp paprika",
        "1 heaped tsp cumin and 1 heaped tsp plain flour", "salt, 2 scant 1/2 cups sugar", "salt, two scant 1/2 cups sugar", "salt, eight scant 1/4 cups sugar",
        "1 tsp cumin or scant 1/2 tsp paprika",
    ])
    func otherHeapWordsKeepTheLineWhole(line: String) {
        let parsed = IngredientLineParser.parse(line)
        #expect(listed(parsed.name, qty: parsed.quantity, unit: parsed.unit).count == 1)
    }

    @Test("A size in centimetres is dropped, as one in inches is", arguments: [
        ("5cm cinnamon stick", "Cinnamon Stick"), ("20cm tortillas", "Tortillas"), ("20 cm tortillas", "Tortillas"), ("6-inch tortillas", "Tortillas"),
        ("5mm rice noodles", "Rice Noodles"), ("5cm piece of parmesan", "Piece Of Parmesan"),
        ("2cm pieces of pumpkin", "Piece Of Pumpkin"), ("2cm thick slices cheddar", "Piece Of Cheddar"), ("2-inch piece of pumpkin", "Piece Of Pumpkin"), ("10cm piece cucumber", "Piece Of Cucumber"),
    ] as [(String, String)])
    func centimetresAreDropped(line: String, food: String) {
        #expect(listed(line) == ["\(food) 1"])
    }

    @Test("A percentage says which kind to buy, so it stays whole", arguments: [
        ("70% dark chocolate", "70% Dark Chocolate"), ("50% chocolate chips", "50% Chocolate Chips"), ("2% milk, warmed", "2% Milk"),
        ("60% bittersweet chocolate chips", "60% Bittersweet Chocolate Chips"), ("0% Greek yogurt", "0% Greek Yogurt"),
        ("2 % milk", "2% Milk"), ("70-75% dark chocolate", "70-75% Dark Chocolate"), ("1.5% milk", "1.5% Milk"), ("70 percent dark chocolate", "70% Dark Chocolate"),
        ("70 per cent dark chocolate", "70% Dark Chocolate"), ("whole or 2% milk", "Whole Or 2% Milk"), ("2 2% milk", "2% Milk"),
        ("dark chocolate (70%), melted", "Dark Chocolate"), ("percentage", "Percentage"),
    ] as [(String, String)])
    func percentageStaysWhole(line: String, food: String) {
        #expect(listed(line) == ["\(food) 1"])
    }

    @Test("Food at home covers a recipe's percentage of it as before")
    func percentageMatchesAsBefore() {
        #expect(IngredientNormalizer.sameFoodKey("2% milk") == IngredientNormalizer.sameFoodKey("% Milk"))
        #expect(IngredientNormalizer.sameFoodKey("2% milk") == IngredientNormalizer.sameFoodKey("1% milk"))
    }

    @Test("A line that opens with its tin lists as the canned food", arguments: [
        ("can black beans, drained and rinsed", "Tinned Black Beans", "Canned & Jarred"), ("can condensed milk", "Tinned Condensed Milk", "Canned & Jarred"),
        ("can sweetened condensed milk, chilled", "Tinned Sweetened Condensed Milk", "Canned & Jarred"), ("tin chopped tomatoes", "Canned Tomatoes", "Canned & Jarred"),
        ("tin of chopped tomatoes", "Canned Tomatoes", "Canned & Jarred"), ("cans (400g) chickpeas", "Tinned Chickpeas", "Canned & Jarred"),
        ("tin lentils", "Tinned Lentils", "Canned & Jarred"), ("can tuna in brine", "Canned Tuna In Brine", "Canned & Jarred"),
        ("tin cherry pie filling", "Tinned Cherry Pie Filling", "Canned & Jarred"),
        ("tin green young jackfruit", "Canned Green Young Jackfruit", "Canned & Jarred"), ("large tin pineapple", "Canned Pineapple", "Canned & Jarred"),
        ("can coconut milk", "Tinned Coconut Milk", "Canned & Jarred"), ("can chicken broth", "Canned Chicken Broth", "Canned & Jarred"),
        ("tin golden syrup", "Tinned Golden Syrup", "Canned & Jarred"), ("tin evaporated milk", "Tinned Evaporated Milk", "Canned & Jarred"),
    ] as [(String, String, String)])
    func openingTinListsAsCanned(line: String, food: String, aisle: String) {
        let items = RecipeShoppingList.items(from: ing(line, qty: 400, unit: "g"))
        #expect(items.map(\.name) == [food])
        #expect(items.map(\.quantity) == [400])
        #expect(items.map { CategoryClassifier.normalizedCategory(nil, for: $0.name) } == [aisle])
    }

    @Test("Words that only open like a tin stay", arguments: [
        ("tin foil", "Tin Foil"), ("tin liners", "Tin Liners"), ("can refrigerated biscuits", "Can Refrigerated Biscuits"), ("can crescent rolls", "Can Crescent Rolls"), ("can opener", "Can Opener"), ("candied ginger", "Candied Ginger"), ("tinned tomatoes", "Tinned Tomatoes"),
        ("cannellini beans", "White Beans"), ("can whipped cream", "Can Whipped Cream"), ("tin cream", "Tin Cream"), ("can beer", "Can Beer"), ("can cooking spray", "Can Cooking Spray"),
        ("can swap for butter", "Can Swap For Butter"), ("tin or jar of chickpeas", "Tin Or Jar Of Chickpeas"), ("can fresh or frozen corn", "Can Fresh Or Frozen Corn"),
    ] as [(String, String)])
    func wordsThatOnlyOpenLikeATinStay(line: String, food: String) {
        #expect(listed(line) == ["\(food) 1"])
    }

    /// The chilled pack, which listed as the dry one and was put away with its months.
    @Test("Fresh pasta and noodles list as fresh, with the pasta", arguments: [
        ("200g fresh egg noodles", "Fresh Egg Noodles"), ("fresh lo mein noodles", "Fresh Lo Mein Noodles"), ("400g fresh rice noodles", "Fresh Rice Noodles"),
        ("fresh wide rice noodles", "Fresh Wide Rice Noodles"), ("egg noodles, fresh", "Fresh Egg Noodles"), ("300g egg noodles (fresh)", "Fresh Egg Noodles"),
        ("300g (fresh) egg noodles", "Fresh Egg Noodles"), ("500g fresh pasta", "Fresh Pasta"), ("fresh penne pasta", "Fresh Penne"), ("400g fresh tagliatelle", "Fresh Tagliatelle"),
        ("fresh pappardelle, cooked", "Fresh Pappardelle"), ("6 fresh lasagne sheets", "Fresh Lasagne Sheets"), ("500g fresh gnocchi", "Fresh Gnocchi"),
        ("300g good-quality fresh spaghetti", "Good-Quality Fresh Spaghetti"), ("finely sliced fresh ramen noodles", "Fresh Ramen Noodles"),
        ("200g fresh egg pasta", "Fresh Egg Pasta"), ("250g fresh egg tagliatelle", "Fresh Egg Tagliatelle"), ("250g fresh cheese ravioli", "Fresh Cheese Ravioli"),
        ("250g fresh beef ravioli", "Fresh Beef Ravioli"), ("500g fresh potato gnocchi", "Fresh Potato Gnocchi"), ("250g fresh spinach pasta", "Fresh Spinach Pasta"),
        ("fresh pasta shells", "Fresh Pasta Shells"), ("fresh farfalle", "Fresh Farfalle"), ("fresh orzo", "Fresh Orzo"), ("fresh rice vermicelli", "Fresh Rice Vermicelli"),
        ("250g fresh tortelloni", "Fresh Tortelloni"), ("fresh cannelloni tubes", "Fresh Cannelloni Tubes"),
        ("fresh egg noodles, cooked or blanched", "Fresh Egg Noodles"), ("fresh rice noodles, separated or cut", "Fresh Rice Noodles"),
        ("fresh pasta, such as tagliatelle or linguine", "Fresh Pasta"), ("fresh yellow noodles, rinsed and patted dry", "Fresh Yellow Noodles"),
        ("fresh egg noodles, not dried", "Fresh Egg Noodles"), ("egg noodles, thin, fresh", "Fresh Egg Noodles"), ("fresh raw noodles", "Fresh Raw Noodles"),
        ("fresh penne rigate", "Fresh Penne Rigate"), ("fresh pasta shapes", "Fresh Pasta Shapes"), ("fresh tagliatelle nests", "Fresh Tagliatelle Nests"), ("fresh noodles for the soup", "Fresh Noodles For The Soup"),
        ("300g egg noodles (fresh, not dried)", "Fresh Egg Noodles"), ("egg noodles (fresh not dry)", "Fresh Egg Noodles"), ("tagliatelle (not dried, fresh)", "Fresh Tagliatelle"),
        ("fresh egg noodles (not dried)", "Fresh Egg Noodles"), ("fresh egg noodles or udon noodles", "Fresh Egg Noodles Or Udon Noodles"),
        ("400g fresh tagliatelle or pappardelle", "Fresh Tagliatelle Or Pappardelle"), ("fresh udon noodles or fresh ramen", "Fresh Udon Noodles Or Fresh Ramen"),
        ("300g fresh packet noodles", "Fresh Packet Noodles"), ("fresh stir-fry noodles packet", "Fresh Stir-Fry Noodles Packet"),
        ("fresh ravioli pouch", "Fresh Ravioli Pouch"), ("fresh tortellini, not from a packet", "Fresh Tortellini"), ("fresh packet noodles or ramen", "Fresh Packet Noodles Or Ramen"),
        ("egg noodles (fresh, not dried or frozen)", "Fresh Egg Noodles"), ("egg noodles (fresh, not frozen)", "Fresh Egg Noodles"), ("egg noodles (not dried but fresh)", "Fresh Egg Noodles"),
        ("egg noodles (fresh, never dried)", "Fresh Egg Noodles"), ("egg noodles (fresh — not dried)", "Fresh Egg Noodles"), ("egg noodles (fresh/not dried)", "Fresh Egg Noodles"),
        ("linguine, fresh not dried", "Fresh Linguine"), ("fresh pasta, not frozen or dried", "Fresh Pasta"), ("linguine, fresh, not dried or frozen", "Fresh Linguine"),
    ] as [(String, String)])
    func freshPastaListsAsFresh(line: String, food: String) throws {
        let parsed = IngredientLineParser.parse(line)
        let item = try #require(RecipeShoppingList.item(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit)))
        #expect(item.name == food)
        #expect(CategoryClassifier.categorize(item.name) == "Grains & Pasta")
        #expect(NoLongerDry.daysAtMost(name: item.name, category: CategoryClassifier.categorize(item.name)) == 3)
    }

    @Test("Pasta that may be dry, or that only stands beside something fresh, isn't called fresh", arguments: [
        ("400g fresh or dried white noodles, medium thickness", "White Noodles"), ("fresh rice noodles, or dried rice noodles", "Rice Noodles"),
        ("fresh/dried egg noodles", "Egg Noodles"), ("egg noodles, fresh or dried", "Egg Noodles"), ("egg noodles (fresh or dried)", "Egg Noodles"),
        ("fresh egg noodles (or dry)", "Egg Noodles"), ("dry noodles, not fresh", "Dry Noodles"), ("egg noodles", "Egg Noodles"),
        ("fresh spinach and pasta", "Spinach And Pasta"), ("fresh basil & pasta", "Basil & Pasta"), ("fresh egg noodles, frozen", "Egg Noodles"), ("pasta, fresh basil", "Pasta"), ("fresh spaghetti squash", "Spaghetti Squash"),
        ("200g fresh egg noodles (or 100g dried)", "Egg Noodles"), ("fresh egg noodles, or spaghetti", "Egg Noodles"), ("fresh egg noodles, or 100g dried", "Egg Noodles"),
        ("fresh courgette noodles", "Courgette Noodles"),
        ("fresh noodles, dried", "Noodles"), ("fresh noodles, dry", "Noodles"), ("fresh noodles, instant", "Noodles"), ("fresh basil + pasta", "Basil + Pasta"), ("fresh basil with pasta", "Basil With Pasta"), ("200g (dry) pasta", "Pasta"), ("200g pasta (dry)", "Pasta"),
        ("fresh egg noodles or dried udon noodles", "Egg Noodles Or Dried Udon Noodles"), ("egg noodles or fresh udon noodles", "Egg Noodles Or Fresh Udon Noodles"),
        ("fresh basil or pasta", "Basil Or Pasta"), ("egg noodles (not fresh)", "Egg Noodles"), ("egg noodles, not fresh or dried", "Egg Noodles"), ("fresh egg noodles or packet noodles", "Egg Noodles Or Packet Noodles"), ("fresh ramen or ramen packets", "Ramen Or Ramen Packets"), ("egg noodles (dried, not fresh)", "Egg Noodles"),
        ("fresh pasta sauce", "Fresh Pasta Sauce"), ("fresh green beans", "Green Beans"), ("fresh breadcrumbs", "Breadcrumbs"),
    ] as [(String, String)])
    func pastaThatMayBeDryKeepsItsName(line: String, food: String) throws {
        let parsed = IngredientLineParser.parse(line)
        #expect(try #require(RecipeShoppingList.item(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit))).name == food)
    }

    @Test("Every shape sold fresh lists as fresh, with the pasta", arguments: [
        "bucatini", "cannelloni", "conchiglie", "farfalle", "fettuccine", "fettuccini", "fettucine", "fusilli", "gnocchi", "lasagna", "lasagne", "linguine", "linguini", "macaroni",
        "orecchiette", "orzo", "pappardelle", "penne", "ramen", "ravioli", "rigatoni", "soba", "spaghetti", "tagliatelle", "tagliolini", "tortellini", "tortelloni", "trofie", "udon",
    ])
    func everyFreshShapeListsAsFresh(shape: String) throws {
        let item = try #require(RecipeShoppingList.item(from: ing("fresh " + shape, qty: 200, unit: "g")))
        #expect(item.name == "Fresh " + shape.capitalized)
        #expect(CategoryClassifier.categorize(item.name) == "Grains & Pasta")
    }

    /// Filed with the pasta, they would keep for 3 days and not 1.
    @Test("Fish or chicken that goes with pasta, or fills it, keeps its aisle", arguments: [
        ("200g fresh prawns for the noodles", "Seafood"), ("500g fresh chicken for the ramen", "Poultry"), ("fresh salmon to serve on pasta", "Seafood"),
        ("250g fresh lobster ravioli", "Seafood"), ("250g fresh chicken tortellini", "Poultry"), ("fresh tomatoes for the pasta", "Produce"),
    ] as [(String, String)])
    func foodThatGoesWithPastaKeepsItsAisle(line: String, aisle: String) throws {
        let parsed = IngredientLineParser.parse(line)
        let item = try #require(RecipeShoppingList.item(from: ing(parsed.name, qty: parsed.quantity, unit: parsed.unit)))
        #expect(CategoryClassifier.categorize(item.name) == aisle)
    }

    @Test("A bracket that only says the pasta is dry isn't imported", arguments: [("200g (dry) pasta", "pasta"), ("200g pasta (dry)", "pasta"), ("200g pasta (dry weight)", "pasta")] as [(String, String)])
    func dryBracketIsDropped(line: String, name: String) {
        #expect(IngredientLineParser.parse(line).name == name)
    }

    @Test func aLineWithNoNameListsNothing() {
        #expect(RecipeShoppingList.items(from: ing(" ", qty: 1, unit: "")).isEmpty)
    }
}
