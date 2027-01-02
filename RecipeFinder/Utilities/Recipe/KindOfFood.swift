import Foundation

/// Tells "1 tin tomatoes, plum, 400g", one food and its kind, from "1 onion, rice, 400g", two foods: their commas are the same. Another food is
/// one the catalogue or `everydayFoods` has in full, and no kind of the food before. Words neither knows ("peeled plum", "shells removed",
/// "size of an egg") stay a note, as a note lost costs less than a food nobody asked for.
enum KindOfFood {
    /// Foods the catalogue lacks under the plain name a cook writes. Singular.
    private static let everydayFoods: Set<String> = meats.union(stocks).union([
        "rice", "noodle", "bread", "flour", "sugar", "gnocchi", "steak", "mince", "sausage", "white fish", "smoked salmon",
        "pea", "bean", "red pepper", "green pepper", "yellow pepper", "chilli", "red chilli", "green chilli", "plum tomato", "cherry tomato",
        "parmesan", "cheddar", "feta", "mozzarella", "halloumi", "ricotta", "cream", "yogurt", "yoghurt",
        "stock", "tomato puree", "passata", "lemon juice", "lime juice", "oil", "olive", "caper", "chocolate",
        "creme fraiche", "baked bean", "butter bean", "broad bean", "runner bean", "chestnut mushroom", "red cabbage", "savoy cabbage", "goat cheese", "goat s cheese", "gruyere",
        "puff pastry", "filo pastry", "shortcrust pastry", "self raising flour", "long grain rice", "risotto rice", "tomato ketchup",
    ])
    private static let stocks: Set<String> = ["chicken stock", "beef stock", "vegetable stock", "veg stock", "fish stock", "lamb stock"]
    private static let meats: Set<String> = ["beef", "pork", "lamb", "veal", "venison", "chicken", "turkey", "duck"]
    /// Said with a food, these leave it the same one: "1 onion, large carrots, 2".
    private static let plainWords: Set<String> = IngredientDescriptors.cuts.union(IngredientDescriptors.degrees)
        .union(["fresh", "frozen", "large", "medium", "small", "boneless", "skinless"])
    /// Said before a food, how it's sold: "king prawns" and "tinned tomatoes" are foods where "peeled plum" is a note.
    private static let soldAs: Set<String> = FoodsBesideGarlic.soldAs.union(FoodsBesideGarlic.kindsBeforeFood)
        .union(["king", "tiger", "cooked", "raw", "baby", "new", "stewing", "braising"])
    /// Cuts of the meat before them, and of no other food: "500g beef, brisket", but not "1 onion, brisket".
    private static let meatCuts: Set<String> = [
        "steak", "mince", "ground", "breast", "thigh", "leg", "drumstick", "wing", "tender", "fillet", "chop", "cutlet", "shank", "rack", "loin", "tenderloin",
        "shoulder", "belly", "brisket", "rib", "roast", "sirloin", "oxtail", "stew",
    ]
    /// Made or cut from the meat after them: "4 sausages, pork", "500ml stock, chicken".
    private static let madeOfMeat: Set<String> = [
        "sausage", "burger", "mince", "meatball", "steak", "stock", "stock cube", "broth", "soup", "pie", "pate", "fillet", "breast", "thigh", "leg", "wing",
        "chop", "rib", "joint", "drumstick", "brisket", "liver", "kidney", "kebab", "stock pot", "ravioli", "tortellini",
    ]
    private static let shellfish: Set<String> = ["prawn", "shrimp", "mussel", "clam", "squid", "crab", "lobster", "scallop", "oyster", "octopus", "calamari", "cuttlefish"]
    /// The aisle these come from, or are made from: "200g fish, cod", "50ml juice, lemon".
    private static let aisleOfKinds = [
        "fish": "Seafood", "seafood": "Seafood", "shellfish": "Seafood", "fillet": "Seafood", "steak": "Seafood", "fruit": "Produce", "vegetable": "Produce",
        "veg": "Produce", "green": "Produce", "leaf": "Produce", "salad": "Produce", "juice": "Produce", "jam": "Produce", "puree": "Produce", "purée": "Produce",
        "paste": "Produce", "herb": "Herbs & Fresh Spices",
    ]
    private static let flavours: Set<String> = ["vanilla", "chocolate", "strawberry", "raspberry", "blueberry", "cherry", "mango", "lemon", "coconut", "peach"]
    /// Kinds by the food they follow. "Coconut milk" needs no entry, as the catalogue has the two together; some here are in it too, listed with the rest of their food.
    private static let namedKinds: [String: Set<String>] = {
        let fillings: Set<String> = ["mushroom", "pumpkin", "crab", "lobster", "cheese", "ricotta"], chillies: Set<String> = ["jalapeño", "jalapeno", "habanero"]
        let minces = Set(meats.map { "\($0) mince" })
        return [
            "pasta": ["spaghetti", "penne", "fettuccine", "linguine", "rigatoni", "farfalle", "fusilli", "macaroni", "orzo", "egg"],
            "cheese": ["cheddar", "parmesan", "feta", "mozzarella", "halloumi", "ricotta", "mascarpone", "pecorino romano", "monterey jack", "pepper jack", "cream", "gruyere", "gruyère"],
            "nut": ["almond", "cashew", "walnut", "pecan", "pistachio", "hazelnut", "peanut"], "grain": ["quinoa", "couscous", "barley", "pearl barley", "farro", "rice", "oat"],
            "pulse": ["lentil", "chickpea", "red lentil", "green lentil"], "bread": ["ciabatta", "focaccia", "baguette", "brioche", "naan", "garlic"],
            "berry": ["strawberry", "raspberry", "blueberry", "blackberry", "cranberry"], "tomato": ["plum", "cherry", "beef"], "onion": ["shallot"],
            "mushroom": ["oyster"], "cream": ["creme fraiche", "crème fraîche"], "burger": minces, "meatball": minces, "kebab": minces, "steak": ["beef sirloin", "beef fillet", "beef loin", "venison loin", "venison fillet"], "pepper": chillies, "chilli": chillies, "chili": chillies, "chile": chillies, "bean": ["butter", "edamame", "chickpea", "lentil"],
            "noodle": ["egg", "rice", "chicken", "mung bean"], "flour": ["chickpea", "rice", "coconut", "oat", "potato", "polenta"], "sugar": ["coconut"], "milk": ["rice"], "melon": ["cantaloupe", "watermelon"],
            "vinegar": ["wine", "red wine", "white wine", "rice"], "oil": ["chilli", "garlic"], "chocolate": ["milk"], "ham": ["prosciutto"], "sausage": ["chorizo", "bratwurst"],
            "sauce": ["sriracha", "tamari", "tomato", "oyster", "chilli", "apple", "cranberry", "bread", "cheese", "tomato ketchup"], "chutney": ["mango", "tomato", "apple"], "gnocchi": ["potato", "sweet potato", "pumpkin"],
            "stock": ["ham", "vegetable", "mushroom", "prawn", "bone broth"], "stock cube": ["vegetable"], "soup": ["tomato", "mushroom", "lentil"], "pie": ["steak", "apple"], "cabbage": ["bok choy"],
            "ravioli": fillings, "tortellini": fillings, "pesto": ["tomato", "red pepper", "basil", "rocket", "arugula"], "salsa": ["tomato", "mango"], "hummus": ["red pepper", "beet"],
            "yogurt": flavours, "yoghurt": flavours, "ice cream": flavours.union(["pistachio"]), "sorbet": flavours, "cake": flavours.union(["carrot"]), "tortilla": ["corn"], "wrap": ["corn"],
            "flatbread": ["naan", "tortilla"], "cornflour": ["cornstarch"], "hot dog": ["beef", "pork"], "coconut": ["milk", "cream"], "prawn": ["shrimp"], "shrimp": ["prawn"], "squid": ["calamari"], "coriander": ["cilantro"], "choi": ["bok choy"],
        ]
    }()
    private static let twoWordHeads: Set<String> = ["ice cream", "stock cube", "stock pot", "hot dog"]

    /// Whether `part`, said after `food` and before an amount, may be its kind, a cut of it or a note on it, so no food of its own.
    static func mayBeKind(_ part: [String], of food: [String]) -> Bool {
        let named = withoutSoldAs(singular(part).filter { !plainWords.contains($0) })
        // "Tomatoes in juice" are tomatoes.
        let before = singular(food).prefix { !["in", "with"].contains($0) }.filter { !plainWords.contains($0) }
        guard isFood(named) else { return true }
        guard let last = before.last else { return false }
        // "4 chicken thighs, chicken, 600g", "1 onion, red onion, 200g", "2 courgettes, zucchini, 300g", "1 side of salmon, salmon fillet, 400g".
        if named.last == last || Set(named).isSubset(of: before) || (named.count == 2 && named[1] == "fillet" && before.contains(named[0])) || key(named) == key(before) { return true }
        if !meats.isDisjoint(with: before), !meatCuts.isDisjoint(with: named), meats.intersection(named).isSubset(of: before) { return true }
        let lastTwo = before.suffix(2).joined(separator: " "), head = twoWordHeads.contains(lastTwo) ? lastTwo : last
        // "2 cod fillets" and "200g cheddar cheese" have said which, so what follows is another food. "2 fish fillets" haven't.
        let sayingWhich = before.dropLast(head == last ? 1 : 2).filter { !["fish", "white", "meat"].contains($0) }.joined(separator: " ")
        guard sayingWhich.isEmpty || CategoryClassifier.categorize(sayingWhich) == "Other" else { return false }
        if namedKinds[head]?.contains(named.joined(separator: " ")) == true || SoldDried.isKnownFood(named + [head]) { return true }
        if (madeOfMeat.contains(head) && meats.isSuperset(of: named)) || (head == "meat" && !meats.isDisjoint(with: named)) { return true }
        if head == "fish", shellfish.isSuperset(of: named) { return false }
        return aisleOfKinds[head] == CategoryClassifier.categorize(named.joined(separator: " "))
    }

    /// Bought alone as often as with the food they're a kind of: "onions, shallots, 2" and "cheese, cream, 200ml" may be two foods.
    private static let boughtAlone: Set<String> = [
        "rice", "cream", "creme fraiche", "crème fraîche", "shallot", "fish", "vanilla", "lentil", "chickpea", "polenta", "chorizo", "bok choy", "jalapeño", "jalapeno", "habanero",
    ]
    /// Beef's unless another meat is named with them: "chicken, steaks" are two things to buy.
    private static let beefCuts: Set<String> = ["steak", "sirloin", "oxtail", "brisket", "rib", "stew"]

    /// `food`, said with no amount, by the kind `part` says next: "kidney beans" for "beans, kidney", "beef mince" for "beef, mince" and "cheddar" for
    /// "cheese, cheddar". nil when `part` may be another food, as in "tomatoes, beef", or says no kind of it.
    static func named(_ food: String, as part: String) -> String? {
        // "Salt, pepper, cayenne" are three seasonings.
        guard !SeasoningLine.isSeasoning(part) else { return nil }
        let kind = singular(IngredientWordMatcher.words(in: part)).filter { !plainWords.contains($0) }
        let before = singular(IngredientWordMatcher.words(in: food)).filter { !plainWords.contains($0) }, name = kind.joined(separator: " ")
        guard !kind.isEmpty, before.count == 1, let head = before.first, !boughtAlone.contains(name) else { return nil }
        // "Tomatoes, cherries" and "stock, vegetables" are two foods, and so may "oil, avocado" and "flour, coconut" be.
        let isPlural = IngredientWordMatcher.words(in: part).last != kind.last
        if !isFood(kind), isFood(kind + [head]) {
            return !isPlural && name != "avocado" && (name != "coconut" || head == "milk") ? "\(part) \(food)" : nil
        }
        if meats.contains(head) {
            guard meatCuts.isSuperset(of: kind), head == "beef" || beefCuts.isDisjoint(with: kind) else { return nil }
            // Without "boneless", as "chicken thighs" list with another recipe's.
            return "\(food) " + part.split(separator: " ").filter { !plainWords.contains($0.lowercased()) }.joined(separator: " ")
        }
        let aisle = CategoryClassifier.categorize(name)
        let isKind = head == "fish" ? aisle == "Seafood" && shellfish.isDisjoint(with: kind)
            : namedKinds[head]?.contains(name) == true && aisle == CategoryClassifier.categorize(head)
        guard isKind, isFood(kind) else { return nil }
        return !isFood(kind + [head]) ? part : isPlural ? nil : "\(part) \(food)"
    }

    /// "Prawn" for "king prawn", and "king crab" whole, as the catalogue has it.
    private static func withoutSoldAs(_ words: [String]) -> [String] {
        isFood(words) ? words : Array(words.drop(while: soldAs.contains))
    }

    static func isFood(_ words: [String]) -> Bool {
        guard let last = words.last else { return false }
        let name = words.joined(separator: " ").folding(options: .diacriticInsensitive, locale: nil)
        if everydayFoods.contains(name) || SoldDried.isKnownFood(words) { return true }
        // "Lamb mince" and "cod fillet", which the catalogue has as "Ground Lamb" and "Cod".
        guard words.count == 2, let first = words.first else { return false }
        return (meats.contains(first) && meatCuts.contains(last)) || (last == "fillet" && SoldDried.isKnownFood([first]) && CategoryClassifier.categorize(first) == "Seafood")
    }

    private static func key(_ words: [String]) -> String { IngredientNormalizer.strictFoodKey(words.joined(separator: " ")) }

    private static func singular(_ words: [String]) -> [String] { words.map { EnglishPlural.singular($0.lowercased()) } }
}
