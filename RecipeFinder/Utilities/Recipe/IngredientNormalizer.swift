
import Foundation

struct IngredientNormalizer {

    // Memoize: normalize runs several regex passes + a ~140-entry map scan per ingredient across filtering/meal-planning; dropping this cache once caused a serious rendering slowdown.
    private static let cache = MemoCache<String, String>(maxSize: 200)

    private static let normalizationMap: [String: String] = [
        "beef slices": "Beef Steak",
        "beef strips": "Beef Steak",
        "sliced beef": "Beef Steak",
        "beef steak slices": "Beef Steak",
        "beef sirloin slices": "Sirloin Steak",
        "beef tenderloin slices": "Beef Tenderloin",
        "ground beef meat": "Ground Beef",
        "minced beef": "Ground Beef",
        "beef mince": "Ground Beef",
        
        "chicken breast slices": "Chicken Breast",
        "sliced chicken breast": "Chicken Breast",
        "chicken breast strips": "Chicken Breast",
        "boneless skinless chicken breast": "Boneless Chicken Breast",
        "boneless chicken breast halves": "Boneless Chicken Breast",
        "chicken thigh fillets": "Chicken Thigh",
        "skinless chicken thighs": "Boneless Chicken Thigh",
        "ground chicken meat": "Ground Chicken",
        "minced chicken": "Ground Chicken",
        
        "pork chop slices": "Pork Chop",
        "sliced pork chop": "Pork Chop",
        "pork tenderloin slices": "Pork Tenderloin",
        "pork loin slices": "Pork Loin",
        "ground pork meat": "Ground Pork",
        "minced pork": "Ground Pork",
        "pork mince": "Ground Pork",
        
        "turkey breast slices": "Turkey Breast",
        "sliced turkey breast": "Turkey Breast",
        "ground turkey meat": "Ground Turkey",
        "minced turkey": "Ground Turkey",
        
        "salmon fillet": "Salmon",
        "salmon filet": "Salmon",
        "tuna fillet": "Tuna",
        "cod fillet": "Cod",
        "tilapia fillet": "Tilapia",
        "halibut fillet": "Halibut",
        "mahi mahi fillet": "Mahi Mahi",
        "shrimp peeled": "Shrimp",
        "deveined shrimp": "Shrimp",
        "peeled and deveined shrimp": "Shrimp",
        "jumbo shrimp": "Shrimp",
        "large shrimp": "Shrimp",
        "medium shrimp": "Shrimp",
        
        "cherry tomatoes halved": "Cherry Tomatoes",
        "grape tomatoes halved": "Cherry Tomatoes",
        "roma tomatoes diced": "Tomato",
        "beefsteak tomato sliced": "Tomato",
        "yellow onion diced": "Onion",
        "white onion diced": "Onion",
        "red onion sliced": "Red Onion",
        "green bell pepper diced": "Bell Pepper",
        "red bell pepper diced": "Bell Pepper",
        "yellow bell pepper diced": "Bell Pepper",
        "minced garlic": "Garlic",
        "garlic cloves minced": "Garlic",
        "fresh ginger grated": "Ginger",
        "ginger root grated": "Ginger",
        
        "shredded cheddar cheese": "Cheddar Cheese",
        "grated cheddar cheese": "Cheddar Cheese",
        "shredded mozzarella cheese": "Mozzarella Cheese",
        "grated mozzarella cheese": "Mozzarella Cheese",
        "shredded parmesan cheese": "Parmesan Cheese",
        "grated parmesan cheese": "Parmesan Cheese",
        "freshly grated parmesan": "Parmesan Cheese",
        "shredded mexican cheese blend": "Mexican Cheese Blend",
        "shredded monterey jack": "Monterey Jack",
        
        "fresh basil leaves": "Fresh Basil",
        "fresh cilantro leaves": "Fresh Cilantro",
        "fresh parsley leaves": "Fresh Parsley",
        "fresh thyme leaves": "Fresh Thyme",
        "fresh rosemary leaves": "Fresh Rosemary",
        "fresh oregano leaves": "Fresh Oregano",
        "fresh mint leaves": "Fresh Mint",
        "fresh dill leaves": "Fresh Dill",
        
        "heavy whipping cream": "Heavy Cream",
        "sour cream full fat": "Sour Cream",
        "plain greek yogurt": "Greek Yogurt",
        "unsweetened almond milk": "Almond Milk",
        "unsweetened coconut milk": "Coconut Milk",
        "full fat coconut milk": "Coconut Milk",
        
        "black beans drained": "Black Beans",
        "kidney beans drained": "Kidney Beans",
        "chickpeas drained": "Chickpeas",
        "canned chickpeas": "Chickpeas",
        "garbanzo beans": "Chickpeas",
        "white beans drained": "White Beans",
        "cannellini beans": "White Beans",
        
        "long grain white rice": "White Rice",
        "jasmine rice uncooked": "Jasmine Rice",
        "basmati rice uncooked": "Basmati Rice",
        "brown rice uncooked": "Brown Rice",
        "quinoa uncooked": "Quinoa",
        "couscous uncooked": "Couscous",
        
        "spaghetti noodles": "Spaghetti",
        "penne pasta": "Penne",
        "fettuccine noodles": "Fettuccine",
        "linguine noodles": "Linguine",
        "rigatoni pasta": "Rigatoni",
        
        "extra virgin olive oil": "Olive Oil",
        "evoo": "Olive Oil",
        "vegetable oil": "Vegetable Oil",
        "canola oil": "Canola Oil",
        "coconut oil": "Coconut Oil",
        "avocado oil": "Avocado Oil",
        
        "low sodium soy sauce": "Soy Sauce",
        "light soy sauce": "Soy Sauce",
        // Its own bottle: recipes use both. A line naming both keeps both, and either will do for "or".
        "dark soy sauce": "Dark Soy Sauce",
        "light and dark soy sauce": "Light And Dark Soy Sauce",
        "dark and light soy sauce": "Light And Dark Soy Sauce",
        "light dark soy sauce": "Light And Dark Soy Sauce", // "light & dark", "light/dark": the matcher drops the sign
        "dark light soy sauce": "Light And Dark Soy Sauce",
        "soy sauce and dark soy sauce": "Light And Dark Soy Sauce", // also "light soy sauce and dark soy sauce"
        "dark soy sauce and soy sauce": "Light And Dark Soy Sauce",
        "dark soy sauce and light soy sauce": "Light And Dark Soy Sauce",
        "light or dark soy sauce": "Soy Sauce",
        "soy sauce or dark soy sauce": "Soy Sauce",
        "dark soy sauce or soy sauce": "Soy Sauce",
        "dark soy sauce or light soy sauce": "Soy Sauce",
        "worcestershire sauce": "Worcestershire Sauce",
        "hot sauce": "Hot Sauce",
        "sriracha sauce": "Sriracha",
        "fish sauce": "Fish Sauce",
        
        "ground black pepper": "Black Pepper",
        "freshly ground black pepper": "Black Pepper",
        "kosher salt": "Salt",
        "sea salt": "Salt",
        "table salt": "Salt",
        "garlic powder": "Garlic Powder",
        "onion powder": "Onion Powder",
        "chili powder": "Chili Powder",
        "cayenne pepper": "Cayenne",
        "red pepper flakes": "Red Pepper Flakes",
        "crushed red pepper": "Red Pepper Flakes",
        
        "canned diced tomatoes": "Diced Tomatoes",
        "canned crushed tomatoes": "Crushed Tomatoes",
        "tomato sauce canned": "Tomato Sauce",
        "tomato paste canned": "Tomato Paste",
        "canned coconut milk": "Coconut Milk"
    ]

    // Longest key first, then alphabetical: Dictionary iteration order is undefined, so sort once to make the whole-word scan winner deterministic across launches.
    private static let sortedNormalizationEntries: [(key: String, value: String)] =
        normalizationMap
            .map { (key: $0.key, value: $0.value) }
            .sorted { lhs, rhs in
                let lWords = lhs.key.split(separator: " ").count
                let rWords = rhs.key.split(separator: " ").count
                return lWords != rWords ? lWords > rWords : lhs.key < rhs.key
            }

    static func normalize(_ ingredient: String) -> String {
        cache.value(for: ingredient) { computeNormalized($0) }
    }

    private static func computeNormalized(_ ingredient: String) -> String {
        let normalized = cleaned(ingredient)
        if let standardName = normalizationMap[normalized] {
            return standardName
        }

        // Whole-word fallback: match a key only as a run of whole words, so "hot saucepan" isn't conflated with "hot sauce".
        let normalizedWords = withoutPacking(IngredientWordMatcher.words(in: normalized))
        for entry in sortedNormalizationEntries
        where IngredientWordMatcher.matches(textWords: normalizedWords, keyword: entry.key) {
            return entry.value
        }

        return withPercentage(of: ingredient, normalized).capitalized
    }

    /// "70% dark chocolate" for the "% dark chocolate" that `cleaned` leaves; any other name as it is. For the name a cook reads:
    /// `sameFoodKey` goes without the number, so 1% milk at home still covers a recipe's 2%.
    private static func withPercentage(of written: String, _ cleaned: String) -> String {
        guard let whole = written.trimmed.range(of: IngredientNameFormatter.leadingPercentage, options: [.regularExpression, .caseInsensitive]) else { return cleaned }
        let number = written.trimmed[whole].prefix { !"%pP".contains($0) }.trimmingCharacters(in: .whitespaces)
        let food = cleaned.replacingOccurrences(of: #"^(?:%|per\s?cent\b)\s*"#, with: "", options: .regularExpression)
        return food.isEmpty ? cleaned : "\(number)% \(food)"
    }

    /// What food is packed or cooked in, so the "in" of "bone in chicken thigh fillets" isn't read as packing.
    private static let packings: [String] = normalizationMap.keys.filter { key in
        ["oil", "sauce", "salt", "milk"].contains { key.hasSuffix(" " + $0) }
    } + ["olive oil"] // Plain, it needs no mapping, but "in olive oil and sea salt" would list the salt.

    /// "white anchovy fillets" for "white anchovy fillets in vegetable oil": the oil after "in" isn't what's bought.
    /// `words` as they are when no packing follows an "in", or no food comes before it.
    private static func withoutPacking(_ words: [String]) -> [String] {
        // The last such "in", so "bone in chicken in vegetable oil" keeps its chicken.
        let opener = words.indices.last { index in
            guard index > 0, words[index] == "in" else { return false }
            let rest = Array(words[index...])
            return packings.contains { IngredientWordMatcher.matches(textWords: rest, keyword: "in " + $0) }
        }
        return opener.map { Array(words[..<$0]) } ?? words
    }

    /// Unit spellings that are also words inside food names ("cinnamon stick", "small tin evaporated milk", "Greek fetta
    /// cheese"): dropped only straight after a leading amount ("2 tins chickpeas"), never from the middle of a name.
    private static let foodNameUnitWords: Set<String> = ["stick", "sticks", "tin", "tins", "bunch", "bunches",
                                                         "fetta", "fette"]

    /// Every unit spelling (`UnitConversion.unitSynonyms`, the one home) plus amount words that aren't units. Most
    /// words first, then longest: "fluid ounces" must go before "ounces" leaves "fluid" behind; sorted so the order is
    /// the same on every launch.
    private static let allMeasurementWords: [String] =
        Set(UnitConversion.unitSynonyms.keys)
            .union(["bag", "bags", "box", "boxes", "about", "approximately", "roughly", "around",
                    "to taste", "as needed", "optional"])
            .sorted { lhs, rhs in
                let lWords = lhs.split(separator: " ").count
                let rWords = rhs.split(separator: " ").count
                if lWords != rWords { return lWords > rWords }
                return lhs.count != rhs.count ? lhs.count > rhs.count : lhs < rhs
            }

    /// Stripped wherever they stand between words.
    private static let measurementWords: [String] = allMeasurementWords.filter { !foodNameUnitWords.contains($0) }

    /// Lowercased, measurement words, leading amounts and (notes) dropped, spacing collapsed.
    private static func cleaned(_ ingredient: String) -> String {
        let cleaned = ingredient
            .trimmed
            .lowercased()
        
        var normalized = cleaned
        for word in measurementWords {
            normalized = normalized.replacingOccurrences(of: " \(word) ", with: " ")
            normalized = normalized.replacingOccurrences(of: " \(word)s ", with: " ")
        }
        
        let afterAmount = normalized.replacingOccurrences(of: "^[0-9\\/\\-.,\\s]+", with: "", options: .regularExpression)
        if afterAmount != normalized,
           let unit = (allMeasurementWords + ["cm", "mm"]).first(where: { afterAmount.hasPrefix("\($0) ") }) {
            normalized = String(afterAmount.dropFirst(unit.count + 1))
        } else {
            normalized = afterAmount
        }
        
        normalized = normalized.replacingOccurrences(of: "\\([^)]*\\)", with: "", options: .regularExpression)
        
        return normalized.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmed
    }
    
    /// One key for "is this the same food?" between the plan and what's at home: the normalised name with a UK/US
    /// name folded to the catalogue's (`FoodsList.synonyms`, singular or plural), so "Courgettes" in a recipe and
    /// "Zucchini" in the kitchen are one food. A key only — names shown to the cook stay as written. Other plurals
    /// but "leaves", onions and `soldByThePiece` aren't folded ("Peppers" ≠ black "Pepper"), and bare "mince" isn't beef here: it may be lamb or turkey.
    /// Only a whole mapped name folds ("Sea salt" → Salt), never `normalize`'s word fallback: "Sea salt and vinegar
    /// crisps" at home would otherwise count as the salt the plan needs, and nobody would buy it. A plural last word
    /// still finds its entry ("Salmon fillets" → Salmon), as `normalize`'s fallback already does on the plan side.
    static func sameFoodKey(_ name: String) -> String {
        sameFoodCache.value(for: name) { name in
            let name = cleaned(name)
            let mapped = normalizationMap[name] ?? normalizationMap[lastWordSingular(name)]
            return foodKey((mapped ?? name).nameKey, unfolded: unfoldedForMatching)
        }
    }

    /// `cleaned` costs ~375 replacements; the plan and Still got? key every kitchen and plan line on each refresh.
    private static let sameFoodCache = MemoCache<String, String>(maxSize: 200)

    /// `sameFoodKey` without `normalize`: the name as typed, with only a UK/US name (singular or plural), a
    /// catalogue name in either number, leaves, `soldByThePiece` and the size of a `soldInAnySize` food folded. For adding to Groceries, where a ✓ on a different food blocks adding
    /// it — `normalize`'s whole-word fallback would fold "Smoked salmon fillet" into "Salmon" and "Sea salt and vinegar crisps" into
    /// "Salt". Other plurals stay apart ("Peppers" ≠ "pepper"), as the shopping list's merge always kept them.
    static func strictFoodKey(_ name: String) -> String {
        foodKey(name.nameKey, unfolded: unfoldedForAdding)
    }

    private static func foodKey(_ base: String, unfolded: Set<String>) -> String {
        guard !unfolded.contains(base) else { return base }
        // "Pickled onion" and "Pickled onions" are one jar, and never the fresh onion; so is a frozen bag.
        for kind in ["pickled ", "frozen "] where base.hasPrefix(kind) {
            return kind + foodKey(String(base.dropFirst(kind.count)), unfolded: unfolded)
        }
        let singular = lastWordSingular(base)
        if let folded = FoodsList.synonyms[base] ?? FoodsList.synonyms[singular] { return folded.nameKey }
        let unsized = withoutLeadingSize(singular)
        // "Small onions" kept their size because there are many of them (`withoutSize`), so they aren't plain onions.
        if soldInAnySize.contains(unsized), !isSmall(base) || unsized.hasSuffix(" leaf") {
            // "Tomatoes" at home may be the tins put away, which a recipe's fresh "tomato" isn't.
            return unsized == "tomato" ? withoutLeadingSize(base) : unsized
        }
        // One leaf or several is one food ("Curry leaf", "Curry leaves"); a bare "leaves" names none.
        return catalogueNamesBySingular[singular] ?? (singular.hasSuffix(" leaf") || isSoldByThePiece(singular) ? singular : base)
    }

    /// Foods where one or several is one thing to buy, singular, whatever comes before the name ("large egg", "sweet potato").
    /// Closed on purpose: "Peppers" isn't black "Pepper", "Tomatoes", "Green Chilies" and "Jalapeños"
    /// may be tins or jars, and "Chilli" or "Red Chilli" may be the powder.
    private static let soldByThePiece: Set<String> = [
        "egg", "egg yolk", "egg white", "chicken breast", "chicken thigh",
        "carrot", "potato", "leek", "shallot", "scallion", "cucumber", "avocado", "green chilli",
        "bell pepper", "serrano pepper", "celery stalk", "celery stick",
        "lemon", "lime", "orange", "apple", "banana", "kiwi",
        "cardamom pod", "cinnamon stick",
    ]

    /// Whether the last word or two of `singular` name one of them.
    private static func isSoldByThePiece(_ singular: String) -> Bool {
        let words = singular.split(separator: " ")
        return (1...2).contains { soldByThePiece.contains(words.suffix($0).joined(separator: " ")) }
    }

    /// Foods whose size in a recipe isn't another thing to buy, singular. Closed on purpose: eggs are sold by size, and a
    /// small potato or pepper may be another kind. "Dried" bay stays, because a recipe's "fresh bay leaves" is listed
    /// without its "fresh": a dried leaf at home would hide it from the plan.
    private static let soldInAnySize: Set<String> = [
        "bay leaf", "dried bay leaf", "onion", "red onion", "white onion", "yellow onion", "brown onion", "tomato",
        "carrot",
    ]
    /// "to" as in "small to medium".
    private static let sizeWords: Set<String> = ["small", "medium", "large", "to"]

    /// "Onions" for "Medium Onions": `name` as written but for the size of a food sold in any size. From 10 up, small ones
    /// are another thing to buy: a recipe's 40 small red onions are 3 medium.
    static func withoutSize(_ name: String, count: Double) -> String {
        if count >= 10, isSmall(name.nameKey) { return name }
        let unsized = withoutLeadingSize(name)
        return soldInAnySize.contains(lastWordSingular(unsized.nameKey)) ? unsized : name
    }

    /// "small onions", not "small to medium onions".
    private static func isSmall(_ key: String) -> Bool {
        key.hasPrefix("small ") && !key.hasPrefix("small to ")
    }

    private static func withoutLeadingSize(_ name: String) -> String {
        name.split(separator: " ").drop { sizeWords.contains($0.lowercased()) }.joined(separator: " ")
    }

    /// The names synonyms fold to, keyed by their singular, so either number of a catalogue name lands on it:
    /// "Eggplants" → eggplant, and "Chickpea" → chickpeas (the catalogue's own name is plural there, as "Snow Peas").
    private static let catalogueNamesBySingular: [String: String] = Dictionary(
        FoodsList.synonyms.values.map { (lastWordSingular($0.nameKey), $0.nameKey) }, uniquingKeysWith: { min($0, $1) }
    )

    /// Synonyms fine for autocomplete but too loose to decide something is already at home.
    private static let unfoldedForMatching: Set<String> = ["mince", "minces"]

    /// Also bought as their own product, so adding one must not top up (or be blocked by) the catalogue name:
    /// caster sugar isn't granulated, streaky isn't any bacon, chuck and sirloin differ in fat.
    private static let unfoldedForAdding = unfoldedForMatching.union([
        "caster sugar", "castor sugar", "streaky bacon", "ground chuck", "ground sirloin",
    ])

    private static func lastWordSingular(_ key: String) -> String {
        var words = key.split(separator: " ").map(String.init)
        guard let last = words.popLast() else { return key }
        return (words + [EnglishPlural.singular(last)]).joined(separator: " ")
    }

    static func normalize(_ ingredients: [String]) -> [String] {
        return ingredients.map { normalize($0) }
    }
}
