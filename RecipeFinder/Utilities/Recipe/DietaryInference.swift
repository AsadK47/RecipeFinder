import Foundation

/// Works out Vegetarian / Vegan from a recipe's ingredient names (and its title), so the bundled recipes answer the
/// dietary filters. Conservative by design: any word that might be meat, fish or an animal product rules the tag out,
/// so a miss leaves a recipe untagged rather than wrongly tagged. Allergen and diet flags (gluten, dairy, nuts,
/// low-carb, keto) are never guessed — a wrong "Nut-Free" could hurt someone. (Food preferences instead leave recipes
/// out of Discover when unsure: `FoodPreferenceMatcher`.)
/// Applied to the bundled recipes by the `BundledRecipeCatalogTests` generator (drift test).
enum DietaryInference {

    /// Meat, fish and their by-products (gelatin, lard, fish sauces, pastes made with shrimp or fish, marshmallows;
    /// parmigiano / grana padano are made with animal rennet).
    static let meatWords: Set<String> = [
        "anchovy", "anchovies", "bacon", "basa", "beef", "belacan", "bonito", "bone", "bones", "brisket", "calamari",
        "caviar", "chicken", "chorizo", "clam", "clams", "cod", "crab", "dashi", "dripping", "drippings", "duck", "fish",
        "gammon", "gelatin", "gelatine", "goat", "grana", "guanciale", "haddock", "halibut", "ham", "hen", "herring",
        "herrings", "katsuobushi", "kimchi", "laksa", "lamb", "lard", "lardons", "liver", "livers", "lobster", "mackerel",
        "marshmallow", "marshmallows", "meat", "meatballs", "mince", "monkfish", "mussels", "mutton", "nduja", "nuoc",
        "octopus", "oyster", "oysters", "pancetta", "parmesan", "parmigiano", "pecorino", "pepperoni", "pork", "prawn",
        "prawns", "prosciutto", "quail", "roe", "salami", "salmon", "sardine", "sardines", "sausage", "sausages",
        "scallops", "seafood", "shrimp", "sirloin", "speck", "squid", "steak", "suet", "tallow", "tilapia", "trout",
        "tuna", "turkey", "veal", "venison", "worcestershire"
    ]

    /// Animal products a vegetarian eats but a vegan doesn't (dairy, eggs, honey, and foods usually made with them —
    /// "mein" because chow mein / lo mein noodles are usually egg noodles).
    static let animalProductWords: Set<String> = [
        "brie", "butter", "buttercream", "buttermilk", "cheddar", "cheese", "chocolate", "condensed", "cream", "creme",
        "crème", "curd", "custard", "dairy", "egg", "eggs", "fat", "feta", "frosting", "ganache",
        "ghee", "gouda", "gruyere", "gruyère", "halloumi", "honey", "kaya", "kefir", "labneh", "lactose", "ladyfingers",
        "margarine", "mascarpone", "mayo", "mayonnaise", "mein", "meringue", "milk", "mozzarella", "nutella", "paneer",
        "raita", "ricotta", "shortcrust", "streusel", "whey", "yoghurt", "yogurt", "yolk", "yolks"
    ]

    /// A word right before an animal-product word that makes it a plant one ("coconut milk", "peanut butter",
    /// "plant-based milk").
    static let plantQualifiers: Set<String> = [
        "almond", "based", "bean", "cacao", "cashew", "cocoa", "coconut", "nut", "oat", "peanut", "plant", "soy", "soya",
        "vegan"
    ]

    /// Stock, broth and the like are made from meat unless the line says otherwise.
    static let stockWords: Set<String> = ["bouillon", "broth", "gravy", "stock"]
    static let vegetableStockWords: Set<String> = [
        "kombu", "mushroom", "mushrooms", "veg", "vegan", "vegetable", "vegetables", "vegetarian"
    ]

    /// Only vegetarian and vegan are set; every other flag stays off.
    static func infer(_ recipe: RecipeModel) -> DietaryInfo {
        let lines = recipe.ingredients.map { words(in: $0.name) }
        guard !lines.isEmpty, lines != [["see", "recipe"]] else { return DietaryInfo() }
        let meatLines = recipe.ingredients.map { words(in: withoutAnimalsNamingProducts($0.name)) }
        let title = withoutQuotedStandIns(withoutAnimalsNamingProducts(recipe.name))
        let vegetarian = !containsMeat(words(in: title))
            && !meatLines.contains(where: containsMeat)
        // A title that says "Vegan" is the author's own claim ("vegan butter", "dark chocolate" in their list).
        let titledVegan = words(in: recipe.name).contains("vegan")
        let vegan = vegetarian && (titledVegan || !lines.contains(where: containsAnimalProduct))
        return DietaryInfo(isVegetarian: vegetarian, isVegan: vegan)
    }

    static func words(in text: String) -> [String] {
        text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
    }

    /// Whether `word` is in `list` in either number, so "whole chickens", "soft cheeses" and "1 mussel" rule the tag
    /// out although the list spells each the other way.
    private static func listed(_ word: String, in list: Set<String>, folded: Set<String>) -> Bool {
        list.contains(word) || folded.contains(EnglishPlural.singular(word))
    }

    // Folded once: the lists name some foods only in the plural ("mussels", "lardons", "ladyfingers").
    private static let meatSingulars = Set(meatWords.map(EnglishPlural.singular))
    private static let animalProductSingulars = Set(animalProductWords.map(EnglishPlural.singular))
    private static let stockSingulars = Set(stockWords.map(EnglishPlural.singular))
    private static let vegetableStockSingulars = Set(vegetableStockWords.map(EnglishPlural.singular))

    /// "quails eggs", "goat's cheese": what the animal gives, not the animal. The animal word is dropped only when it
    /// touches the product (a space, hyphen or "'s"), so "goat, yoghurt-marinated" and "4 quail, eggs reserved" stay
    /// meat; the product word stays, so the line is still not vegan.
    private static let productsNamedAfterAnimals = [
        #"\b(?:quails?)(?:['’]s|s['’]|['’])?[\s-]+(?=eggs?\b)"#,
        #"\b(?:goats?)(?:['’]s|s['’]|['’])?[\s-]+(?=(?:cheeses?|milk|butter|yoghurts?|yogurts?|curds?|kefir)\b)"#
    ]

    static func withoutAnimalsNamingProducts(_ text: String) -> String {
        // Most lines name neither animal: skip the regexes (compiled per call), which ran per line per feed rebuild.
        let lowered = text.lowercased()
        guard lowered.contains("quail") || lowered.contains("goat") else { return text }
        return productsNamedAfterAnimals.reduce(text) { result, pattern in
            result.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
    }

    /// A quoted title word names a plant stand-in ("Jackfruit 'Lamb'", “Pulled Pork” Jackfruit Buns) when the title
    /// also names what stands in; the ingredient list still decides. Only a pair of quotes that opens after a space (or
    /// at the start) and closes before one counts, so "Shepherd's Pie" and "'Nduja Pasta" keep every word, and
    /// "“Beef” Wellington" (no stand-in named) keeps its beef.
    static func withoutQuotedStandIns(_ title: String) -> String {
        // Most titles have no quote: skip the regex (it ran per recipe per feed rebuild).
        guard title.contains(where: { "'‘\"“".contains($0) }),
              words(in: title).contains(where: standInWords.contains) else { return title }
        return title.replacingOccurrences(
            of: #"(^|\s)['‘"“][^'‘’"“”]+['’"”](?=$|[\s,.;:!?)])"#, with: "$1", options: .regularExpression)
    }

    /// Plant foods a title names when a quoted meat word is their stand-in.
    private static let standInWords: Set<String> = [
        "aubergine", "cauliflower", "jackfruit", "mushroom", "mushrooms", "plant", "quorn", "seitan", "tempeh", "tofu",
        "vegan"
    ]

    static func containsMeat(_ words: [String]) -> Bool {
        if words.contains(where: { listed($0, in: stockWords, folded: stockSingulars) }),
           !words.contains(where: { listed($0, in: vegetableStockWords, folded: vegetableStockSingulars) }) {
            return true
        }
        return words.indices.contains { index in
            guard listed(words[index], in: meatWords, folded: meatSingulars) else { return false }
            // "vegan kimchi" is a plant; "non-vegan sausages" isn't. Only "vegan": "vegetarian parmesan" or "vegetarian
            // sausages" can still hold egg or milk the meat word stands for here (challenger 2026-12-16).
            if index > 0, words[index - 1] == "vegan",
               index < 2 || !["non", "not"].contains(words[index - 2]) { return false }
            let next = words.indices.contains(index + 1) ? words[index + 1] : ""
            // "oyster mushrooms", "seafood mushrooms"
            if ["mushroom", "mushrooms"].contains(next) { return false }
            return true
        }
    }

    static func containsAnimalProduct(_ words: [String]) -> Bool {
        words.indices.contains { index in
            guard listed(words[index], in: animalProductWords, folded: animalProductSingulars) else { return false }
            if index > 0, plantQualifiers.contains(words[index - 1]) { return false }
            // "full-fat coconut milk": the fat is described, the next word decides.
            if EnglishPlural.singular(words[index]) == "fat", index > 0,
               ["full", "half", "low", "reduced"].contains(words[index - 1]) {
                return false
            }
            // "cream of tartar"
            if words[index] == "cream", Array(words.dropFirst(index + 1).prefix(2)) == ["of", "tartar"] { return false }
            return true
        }
    }
}
