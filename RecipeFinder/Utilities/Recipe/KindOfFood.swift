import Foundation

/// Tells "1 tin tomatoes, plum, 400g", one food and its kind, from "1 onion, rice, 400g", two foods: their commas are the same. Closed lists on
/// purpose, as an aisle alone would make the peas in "1 red pepper, peas, 100g" a kind of pepper.
enum KindOfFood {
    /// Cuts and parts of whatever they follow: "500g beef, brisket", "1 pomegranate, seeds". Without steak and mince, which are foods alone.
    private static let partWords: Set<String> = IngredientDescriptors.cuts.union([
        "juice", "zest", "peel", "rind", "yolk", "white", "leaf", "stalk", "stem", "seed", "kernel", "flesh", "skin", "bone", "floret", "heart", "tip",
        "crumb", "paste", "puree", "powder", "granule", "flake", "clove", "root", "bulb", "spear", "cob", "ear", "head",
        "breast", "thigh", "leg", "drumstick", "wing", "fillet", "chop", "cutlet", "shank", "rack", "rasher", "link", "tail", "tube", "loin", "tenderloin",
        "shoulder", "belly", "brisket", "rump", "sirloin", "ribeye", "rib", "shin", "neck", "cheek", "joint", "mixed", "assorted",
    ])
    private static let meats: Set<String> = ["beef", "pork", "lamb", "veal", "venison", "chicken", "turkey", "duck", "goat", "mutton", "meat"]
    /// Steak and mince are cuts after one of `meats`, and foods after any other: "500g beef, mince, 500g".
    private static let cutsOfMeat: Set<String> = ["steak", "mince"]
    /// Made or cut from the meat after them: "4 sausages, pork", "500ml stock, chicken".
    private static let madeOfMeat: Set<String> = [
        "sausage", "burger", "mince", "meatball", "steak", "stock", "stock cube", "broth", "soup", "pie", "pate", "fillet", "breast", "thigh", "leg", "wing", "chop", "rib", "joint",
    ]
    /// The aisle of what these are cut or made from: "2 fillets, salmon", "50ml juice, lemon".
    private static let aisleOfSource = ["fillet": "Seafood", "steak": "Seafood", "juice": "Produce", "jam": "Produce", "puree": "Produce", "paste": "Produce"]
    /// Only names of a group, so a food of the group's aisle after one is the kind: "500g pasta, penne", "200g fish, cod".
    private static let groups: Set<String> = [
        "pasta", "grain", "bread", "cheese", "fish", "seafood", "shellfish", "nut", "seed", "lentil", "pulse", "herb", "spice", "berry", "fruit",
        "vegetable", "veg", "green", "leaf", "salad", "meat",
    ]
    private static let twoWordHeads: Set<String> = ["ice cream", "stock cube"]
    private static let fillings: Set<String> = ["mushroom", "pumpkin", "spinach ricotta", "ricotta spinach"]
    private static let flavours: Set<String> = ["vanilla", "chocolate", "strawberry", "lemon", "coconut"]
    /// Kinds that are foods of their own elsewhere, where the catalogue hasn't the two together as it has "coconut milk".
    private static let namedKinds: [String: Set<String>] = [
        "tomato": ["plum", "cherry", "beef", "grape"], "potato": ["sweet", "salad"], "onion": ["shallot", "spring"], "squash": ["butternut", "acorn", "pumpkin"],
        "mushroom": ["shiitake", "porcini", "portobello", "chestnut", "oyster"], "pepper": ["bell", "jalapeno", "jalapeño", "cayenne", "chilli"],
        "chilli": ["jalapeno", "jalapeño", "serrano", "habanero", "cayenne"], "bean": ["kidney", "black", "butter", "broad", "cannellini", "borlotti", "haricot", "pinto"],
        "noodle": ["egg", "rice", "udon", "soba", "ramen", "vermicelli"], "pasta": ["egg", "spinach"], "rice": ["basmati", "arborio", "risotto", "jasmine"],
        "flour": ["corn", "rice", "almond", "coconut", "chickpea", "oat", "rye", "spelt", "buckwheat"], "sugar": ["coconut", "palm", "caster", "icing"],
        "butter": ["peanut", "almond", "cashew"], "cream": ["coconut"], "cheese": ["cream", "goat", "cottage"], "chocolate": ["milk"],
        "vinegar": ["cider", "apple cider", "wine", "red wine", "white wine", "rice", "malt"], "oil": ["rapeseed", "chilli", "garlic"],
        "stock": ["fish", "vegetable", "veg"], "broth": ["fish", "vegetable"], "soup": ["tomato", "mushroom", "vegetable"], "sauce": ["tomato", "fish", "oyster", "chilli"],
        "pie": ["fish", "apple"], "sausage": ["chorizo"], "bread": ["garlic"], "cabbage": ["pak choi", "bok choy"],
        "lettuce": ["romaine", "cos", "iceberg", "little gem"], "gnocchi": ["potato"], "tortellini": fillings, "ravioli": fillings, "pesto": ["tomato", "red pepper", "basil"],
        "hummus": ["red pepper", "beetroot"], "yogurt": flavours, "yoghurt": flavours, "cake": flavours.union(["carrot"]), "ice cream": flavours,
    ]

    /// Whether `part`, said after `food` and before an amount, may be the kind, a cut or a part of it, so no food of its own.
    static func mayBeKind(_ part: [String], of food: [String]) -> Bool {
        let named = part.map { EnglishPlural.singular($0.lowercased()) }.filter { $0 != "and" }, before = food.map { EnglishPlural.singular($0.lowercased()) }
        guard let last = before.last, !named.isEmpty else { return true }
        // "4 chicken thighs, chicken, 600g", "1 pomegranate, seeds, 50g".
        if !Set(named).isDisjoint(with: before) || partWords.isSuperset(of: named) { return true }
        if !meats.isDisjoint(with: before), cutsOfMeat.isSuperset(of: named) { return true }
        let lastTwo = before.suffix(2).joined(separator: " "), head = twoWordHeads.contains(lastTwo) ? lastTwo : last
        // "2 cod fillets" and "200g cheddar cheese" have said which, so what follows is another food.
        let sayingWhich = food.dropLast(head == last ? 1 : 2).joined(separator: " ")
        guard sayingWhich.isEmpty || CategoryClassifier.categorize(sayingWhich) == "Other" else { return false }
        if namedKinds[head]?.contains(named.joined(separator: " ")) == true || SoldDried.isKnownFood(named + [head]) { return true }
        if madeOfMeat.contains(head), meats.isSuperset(of: named) { return true }
        let aisle = CategoryClassifier.categorize(part.joined(separator: " "))
        return aisleOfSource[head] == aisle || (groups.contains(head) && aisle == CategoryClassifier.categorize(food.joined(separator: " ")))
    }
}
