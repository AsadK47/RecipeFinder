import Foundation

enum CategoryClassifier {

    // Memoize categorize(): runs per-item during shopping-list rendering and checks many rules. MemoCache is Swift 6 concurrency-safe.
    private static let categoryCache = MemoCache<String, String>(maxSize: 500)

    static let categoryOrder = [
        "Produce", "Meat", "Poultry", "Seafood", "Dairy & Eggs",
        "Bakery", "Grains & Pasta", "Legumes & Pulses", "Nuts & Seeds",
        "Herbs & Fresh Spices", "Dried Spices & Seasonings",
        "Oils & Fats", "Sauces & Condiments", "Canned & Jarred",
        "Frozen", "Beverages", "Sweeteners", "Baking Supplies", "Snacks", "Other"
    ]
    
    static let kitchenCategories = [
        "Meat", "Poultry", "Seafood", "Vegetables", "Fruits",
        "Grains & Pasta", "Legumes & Pulses", "Nuts & Seeds",
        "Dairy & Eggs", "Herbs & Fresh Spices", "Dried Spices & Seasonings",
        "Oils & Fats", "Sauces & Condiments", "Sweeteners"
    ]
    
    /// Every category name an item may be stored under (shopping list uses `categoryOrder`, kitchen `kitchenCategories`).
    static let knownCategories = Set(categoryOrder + kitchenCategories)

    /// The food catalog's browse-group names (`FoodsList.categories`) and older stored names → the names above.
    /// nil = ambiguous ("Meat & Poultry"): decided from the item name instead.
    private static let categoryAliases: [String: String?] = [
        "Meat & Poultry": nil, "Herbs & Spices": nil,
        "Grains & Bread": "Grains & Pasta", "Legumes & Beans": "Legumes & Pulses",
        "Condiments & Sauces": "Sauces & Condiments", "Baking": "Baking Supplies",
        "Frozen Foods": "Frozen", "Canned Goods": "Canned & Jarred",
    ]

    /// The one category name to store for `itemName`: known names pass through, catalog/legacy names are mapped, and
    /// anything else is classified from the name and how it's counted, so the same food bought the same way
    /// never lands in two parallel groups (a tin of tomatoes and fresh ones do).
    static func normalizedCategory(_ category: String?, for itemName: String, unit: String = "") -> String {
        guard let category = category?.trimmed, !category.isEmpty else { return categorize(itemName, unit: unit) }
        if knownCategories.contains(category) { return category }
        if let alias = categoryAliases[category] {
            if let mapped = alias { return mapped }
            let classified = categorize(itemName, unit: unit)
            return classified == "Other" ? (category == "Meat & Poultry" ? "Meat" : "Dried Spices & Seasonings") : classified
        }
        return categorize(itemName, unit: unit)
    }

    static let kitchenIngredientKeywords: [String: [String]] = [
        
        "Meat": [
            "beef", "steak", "sirloin", "ribeye", "t-bone", "filet mignon",
            "tenderloin", "ground beef", "chuck", "brisket", "short rib", "oxtail",
            "flank", "skirt steak", "rump", "topside", "mince", "minced beef",
            "pork", "bacon", "ham", "pork chop", "pork belly", "pancetta", "prosciutto",
            "sausage", "chipolata", "meatball", "meat ball", "liver", "chorizo", "salami", "pepperoni", "guanciale",
            "pork loin", "pork shoulder", "ground pork", "italian sausage",
            "gammon", "pork mince",
            "lamb", "mutton", "lamb chop", "lamb shank", "rack of lamb",
            "goat", "lamb leg", "ground lamb", "lamb mince",
            "veal", "venison", "bison", "rabbit", "wild boar"
        ],
        
        "Poultry": [
            "chicken", "chicken breast", "chicken thigh", "chicken wing", "drumstick",
            "whole chicken", "ground chicken", "chicken tender",
            "turkey", "turkey breast", "ground turkey",
            "duck", "duck breast", "duck leg", "duck confit", "goose", "quail"
        ],
        
        "Seafood": [
            "herring", "fish", "salmon", "tuna", "cod", "halibut", "tilapia", "mahi mahi",
            "sea bass", "seabass", "branzino", "striped bass",
            "haddock", "pollock", "sole", "flounder", "trout", "mackerel",
            "sardine", "anchovy", "snapper", "catfish", "monkfish",
            "shrimp", "prawn", "lobster", "crab", "crayfish", "crawfish",
            "scallop", "mussel", "clam", "oyster", "squid", "octopus", "calamari",
            "caviar", "roe", "fish eggs", "fishcake", "fish cake", "seafood",
            "basa", "bream", "coley", "gravadlax", "gravlax", "hake", "kipper", "langoustine", "plaice",
            "scampi", "skate", "sprat", "swordfish", "turbot", "whitebait", "whiting"
        ],
        
        "Vegetables": [
            "onion", "onions", "red onion", "white onion", "yellow onion", "sweet onion",
            "shallot", "shallots", "scallion", "scallions", "green onion", "spring onion", "leek", "leeks", "ramp",
            "garlic", "garlic clove", "clove of garlic", "chive", "chives",
            "tomato", "cherry tomato", "grape tomato", "roma tomato",
            "bell pepper", "red pepper", "green pepper", "yellow pepper",
            "capsicum", "chili", "chile", "jalapeño", "serrano", "habanero",
            "poblano", "bonnet",
            "potato", "russet potato", "sweet potato", "yam", "carrot", "parsnip",
            "turnip", "beetroot", "beet", "radish", "daikon", "horseradish",
            "ginger root", "turmeric root", "galangal", "cassava", "yucca", "taro",
            "jicama", "celeriac", "lotus root",
            "broccoli", "cauliflower", "cabbage", "red cabbage", "napa cabbage",
            "brussels sprout", "kale", "collard green", "bok choy", "pak choi",
            "gai lan", "chinese broccoli", "kohlrabi",
            "spinach", "lettuce", "romaine", "arugula", "rocket", "swiss chard",
            "watercress", "endive", "radicchio",
            "zucchini", "courgette", "yellow squash", "butternut squash",
            "acorn squash", "spaghetti squash", "pumpkin", "eggplant", "aubergine",
            "celery", "asparagus", "artichoke", "fennel", "bamboo shoot",
            "green bean", "snap pea", "snow pea", "pea", "okra", "corn", "sweet corn",
            "mushroom", "button mushroom", "cremini", "portobello", "shiitake",
            "oyster mushroom", "enoki", "maitake", "chanterelle", "porcini",
            "water chestnut", "bean sprout", "seaweed", "nori", "wakame", "kombu",
            "cucumber", "pickle"
        ],
        
        "Fruits": [
            "apple", "pear", "peach", "nectarine", "plum", "apricot", "cherry",
            "lemon", "lime", "orange", "blood orange", "mandarin", "tangerine",
            "grapefruit", "yuzu", "kumquat",
            "strawberry", "blueberry", "raspberry", "blackberry", "cranberry",
            "mango", "pineapple", "papaya", "passion fruit", "dragon fruit",
            "lychee", "longan", "guava", "star fruit", "persimmon", "pomegranate",
            "fig", "kiwi", "tamarind",
            "watermelon", "cantaloupe", "honeydew", "melon",
            "banana", "plantain", "coconut", "avocado", "grape", "raisin", "date"
        ],
        
        "Grains & Pasta": [
            "rice", "white rice", "brown rice", "basmati", "jasmine", "arborio",
            "sushi rice", "sticky rice", "wild rice", "black rice", "long grain", "short grain",
            "rice noodle", "rice noodles", "rice paper", "rice flour",
            "bread", "white bread", "whole wheat bread", "sourdough", "baguette",
            "ciabatta", "focaccia", "pita", "naan", "roti", "chapati", "paratha",
            "tortilla", "flatbread", "lavash",
            "flour", "all-purpose flour", "bread flour", "cake flour",
            "whole wheat flour", "00 flour", "semolina", "rye flour",
            "pasta", "spaghetti", "linguine", "fettuccine", "penne", "rigatoni",
            "fusilli", "farfalle", "macaroni", "shells", "ziti", "orecchiette",
            "lasagna", "ravioli", "tortellini", "gnocchi", "orzo",
            "noodle", "ramen", "udon", "soba", "lo mein", "chow mein",
            "egg noodle", "glass noodle",
            "quinoa", "couscous", "bulgur", "farro", "barley", "millet",
            "polenta", "cornmeal", "grits", "oats", "oatmeal", "cereal", "granola"
        ],
        
        "Legumes & Pulses": [
            "bean", "black bean", "kidney bean", "pinto bean", "white bean",
            "cannellini", "navy bean", "lima bean", "fava bean", "chickpea",
            "garbanzo", "lentil", "red lentil", "green lentil", "split pea",
            "tofu", "tempeh", "edamame", "soybean", "mung bean",
            "peanut", "peanut butter"
        ],
        
        "Nuts & Seeds": [
            "almond", "walnut", "pecan", "cashew", "pistachio", "hazelnut",
            "macadamia", "chestnut", "pine nut", "brazil nut",
            "almond butter", "cashew butter", "nutella",
            "sesame", "tahini", "sunflower seed", "pumpkin seed", "chia seed",
            "flax seed", "poppy seed", "hemp seed"
        ],
        
        "Dairy & Eggs": [
            "milk", "whole milk", "skim milk", "buttermilk", "evaporated milk",
            "condensed milk", "powdered milk",
            "almond milk", "soy milk", "oat milk", "rice milk",
            "cream", "heavy cream", "whipping cream", "half and half",
            "sour cream", "crème fraîche", "whipped cream",
            "cheese", "ricotta", "cottage cheese", "cream cheese", "mascarpone",
            "mozzarella", "burrata", "paneer", "queso fresco",
            "brie", "camembert", "fontina", "havarti",
            "cheddar", "colby", "gouda", "gruyère", "swiss", "provolone",
            "parmesan", "parmigiano reggiano", "pecorino", "grana padano",
            "blue cheese", "gorgonzola", "roquefort", "stilton",
            "goat cheese", "chèvre", "feta", "halloumi",
            "yogurt", "greek yogurt", "kefir", "labneh", "skyr", "quark", "fromage frais",
            "egg", "eggs", "egg white", "egg yolk"
        ],
        
        "Herbs & Fresh Spices": [
            "basil", "thai basil", "parsley", "cilantro", "oregano", "thyme",
            "rosemary", "sage", "bay leaf", "tarragon", "mint", "dill",
            "lemongrass", "kaffir lime", "curry leaf", "shiso",
            "fresh ginger", "fresh turmeric", "galangal", "horseradish", "wasabi"
        ],
        
        "Dried Spices & Seasonings": [
            "cumin", "coriander", "turmeric", "paprika", "smoked paprika",
            "cayenne", "chili powder", "ginger powder", "garlic powder",
            "onion powder", "mustard powder", "celery seed",
            "cinnamon", "nutmeg", "mace", "clove", "allspice", "cardamom",
            "peppercorn", "black pepper", "white pepper", "szechuan pepper",
            "star anise", "fennel seed", "caraway", "anise seed", "mustard seed",
            "fenugreek", "nigella", "saffron", "vanilla bean", "cinnamon stick",
            "dried chili", "ancho", "chipotle", "guajillo", "chile de arbol",
            "garam masala", "curry powder", "tikka masala", "tandoori masala",
            "za'atar", "ras el hanout", "baharat", "berbere", "dukkah", "sumac",
            "chinese five spice", "shichimi togarashi", "furikake",
            "jerk seasoning", "cajun seasoning", "old bay", "italian seasoning",
            "herbes de provence",
            "salt", "sea salt", "kosher salt", "himalayan salt", "black salt",
            "pepper", "red pepper flake", "chile flake", "aleppo pepper"
        ],
        
        "Oils & Fats": [
            "olive oil", "extra virgin olive oil",
            "vegetable oil", "canola oil", "sunflower oil", "corn oil",
            "peanut oil", "sesame oil", "toasted sesame oil", "walnut oil",
            "coconut oil", "avocado oil", "truffle oil", "chili oil",
            "butter", "unsalted butter", "salted butter",
            "lard", "duck fat", "chicken fat", "schmaltz", "tallow",
            "shortening", "ghee", "clarified butter", "margarine", "cooking spray"
        ],
        
        "Sauces & Condiments": [
            "soy sauce", "tamari", "fish sauce", "oyster sauce", "hoisin sauce",
            "teriyaki", "ponzu", "sambal", "sriracha", "sweet chili sauce",
            "gochujang", "doenjang", "miso", "xo sauce",
            "ketchup", "mustard", "dijon mustard", "mayo", "mayonnaise",
            "worcestershire", "hot sauce", "tabasco", "bbq sauce",
            "pesto", "marinara", "tomato sauce", "alfredo", "passata", "tomato passata",
            "tahini", "hummus", "harissa", "pomegranate molasses", "tamarind",
            "curry paste", "chutney", "pickle", "raita",
            "vinegar", "white vinegar", "red wine vinegar", "balsamic vinegar",
            "rice vinegar", "apple cider vinegar", "sherry vinegar",
            "tomato paste", "tomato puree", "curry paste", "ginger paste",
            "stock", "broth", "chicken stock", "beef stock", "vegetable stock",
            "dashi", "bouillon",
            "olive", "kalamata", "green olive", "black olive",
            "relish", "capers", "kimchi", "sauerkraut", "pickled ginger",
            "wasabi", "horseradish",
            "marmite", "vegemite", "yeast extract",
            "coconut milk", "coconut cream"
        ],
        
        "Sweeteners": [
            "sugar", "white sugar", "brown sugar", "raw sugar", "powdered sugar",
            "honey", "maple syrup", "agave", "corn syrup", "molasses",
            "stevia", "monk fruit"
        ]
    ]

    /// Catalog/legacy names resolve to their current name first, so they share its icon and colour.
    private static func displayCategory(_ category: String) -> String {
        switch category {
        case "Meat & Poultry": return "Meat"
        case "Herbs & Spices": return "Herbs & Fresh Spices"
        default: return (categoryAliases[category] ?? nil) ?? category
        }
    }

    static func categoryIcon(for category: String) -> String {
        switch displayCategory(category) {
        case "Produce": return "carrot.fill"
        case "Meat": return "fork.knife.circle.fill"
        case "Poultry": return "bird.fill"
        case "Seafood": return "fish.fill"
        case "Dairy & Eggs": return "drop.fill"
        case "Bakery": return "birthday.cake.fill"
        case "Grains & Pasta": return "takeoutbag.and.cup.and.straw.fill"
        case "Legumes & Pulses": return "circle.grid.cross.fill"
        case "Nuts & Seeds": return "leaf.circle.fill"
        case "Herbs & Fresh Spices": return "leaf.fill"
        case "Dried Spices & Seasonings": return "sparkles"
        case "Oils & Fats": return "drop.circle.fill"
        case "Sauces & Condiments": return "flask.fill"
        case "Canned & Jarred": return "cylinder.fill"
        case "Frozen": return "snowflake"
        case "Beverages": return "cup.and.saucer.fill"
        case "Sweeteners": return "star.fill"
        case "Baking Supplies": return "scalemass.fill"
        case "Snacks": return "camera.macro"
        case "Vegetables": return "carrot.fill"
        case "Fruits": return "basket.fill"
        case "Meat & Seafood": return "fish.fill"
        case "Proteins": return "fork.knife"
        case "Kitchen": return "cabinet.fill"
        case "Grains & Noodles": return "takeoutbag.and.cup.and.straw.fill"
        case "Spices & Herbs": return "leaf.fill"
        default: return "shippingbox.fill"
        }
    }
    
    /// How an item is sold decides its aisle before what it is: "frozen peas" are Frozen, "canned tuna" Canned & Jarred.
    private static let storageFormRules: [(String, [String])] = [
        ("Frozen",                    ["frozen", "ice cream"]),
        ("Canned & Jarred",           ["canned", "jarred", "tinned", "tin"]),
    ]

    /// One-word forms only: a part that says just "cream" isn't a sold-as note.
    private static let storageFormWords = Set(storageFormRules.flatMap { $0.1 }.filter { !$0.contains(" ") })

    /// Kitchen equipment that names a tin or foil ("cake tin, greased") is no food to shop for.
    private static let equipmentPhrases = ["cake tin", "baking tin", "loaf tin", "roasting tin", "muffin tin",
                                           "tart tin", "pie tin", "bread tin", "swiss roll tin", "tin foil", "baking tray", "baking paper"]

    /// UK and plain-keyboard spellings folded to the keyword spelling before matching.
    private static let spellingVariants = [("chilli", "chili"), ("chillies", "chilies"), ("yoghurts?", "yogurt"),
                                           ("jalapeno", "jalapeño"), ("jalapenos", "jalapeños"), ("gruyere", "gruyère"),
                                           (#"cr[eèêé]me[\s-]+(?:fraiche|fraîche)"#, "crème fraîche"),
                                           // Two foods, which would read as "tomato passata" once split into words.
                                           (#"(tomato(?:es)?)\s*[&/+;]\s*passata"#, "$1 or passata"),
                                           // Made at home it keeps for days, as the tomatoes do.
                                           (#"home[\s-]?made\s+(?:tomato\s+)?passata"#, "homemade tomato"),
                                           // Beside another food, its two words would outrank that food's one.
                                           (#"(or|and|in)\s+tomato\s+passata"#, "$1 passata"),
                                           (#"(\w+)\s*[&/+;]\s*tomato\s+passata"#, "$1 or passata")]

    /// "Firm tofu" for "firm bean curd". Not red or stinky bean curd, which is fermented, nor the sheets, sticks,
    /// skins, knots and rolls, which are dried.
    static func namingBeanCurdTofu(_ line: String) -> String {
        line.replacingOccurrences(of: #"(?<!\b(red|stinky)[\s-]{1,2})\b(soy)?bean[\s-]*curds?\b(?![\s-]+(sheet|stick|skin|knot|roll)s?\b)"#, with: "tofu", options: [.regularExpression, .caseInsensitive])
    }

    /// The last word names the food, whatever comes before it: "peanut butter cookies" are a bake, "red pepper paste" a paste.
    private static let lastWordRules: [(String, [String])] = [
        ("Bakery",                    ["bread", "cake", "cookie", "bun", "muffin"]),
        ("Sauces & Condiments",       ["paste", "sauce"]),
    ]

    /// Chillies sold dried. Each counts as one word against other keywords, because it only says which chilli: enough to
    /// beat the fresh "chili", not the food it flavours ("crushed chilli oil", "chicken with chilli flakes").
    private static let driedChillies: Set<String> = [
        "chili flake", "chili thread", "crushed chili", "crushed chile", "crushed red chili", "ground chili", "ground red chili",
        "dry chili", "dry red chili", "dried red chili", "kashmiri chili", "kashmiri red chili", "gochugaru", "pul biber",
    ]

    /// Chillies that are fresh by name, unless a word says they're dried. "Pepper" after one is still the chilli, not the spice.
    private static let freshChillies: Set<String> = [
        "chili", "chile", "jalapeño", "serrano", "habanero", "poblano", "bonnet",
    ]
    /// What a pepper sold fresh may be called before the word "pepper", which alone is the spice. Not "hot", which may be either.
    private static let freshPepperKinds: Set<String> = [
        "anaheim", "assorted", "baby", "banana", "bullhorn", "cherry", "coloured", "cowhorn", "cubanelle", "eye", "fresno", "friggitelli",
        "friggitello", "frying", "ghost", "hatch", "horn", "italian", "mini", "mixed", "naga", "orange", "padron", "padrón", "palermo",
        "pimento", "pimiento", "pointed", "purple", "rainbow", "ramiro", "reaper", "romano", "scorpion", "shishito", "snack", "snacking",
        "stuffed", "sweet", "thai", "thin", "toro", "tricolour", "wax",
    ]
    /// Fresh by the plural alone: "long pepper" and "Turkish pepper" are spices too.
    private static let freshInThePlural: Set<String> = ["long", "turkish"]
    /// Peppers named without the word "pepper": "corno di toro", "pimientos", and "Peppadew" or "piquillo", sold in a jar.
    private static let peppersByNameAlone = ["corno di toro", "peppadew", "pimiento", "piquillo"]
    /// Sold in a jar.
    private static let jarredPepperKinds: Set<String> = ["peppadew", "piquante", "piquanté", "piquillo"]
    /// Sold in a jar when the line says so, and fresh otherwise.
    private static let peppersJarredOrFresh: Set<String> = ["pimento", "pimiento"]
    /// What else the name of that jar may say. Closed, as a jar keeps a year: "stuffed", "grilled" and "salad" don't.
    private static let wordsOfAPepperJar: Set<String> = ["hot", "jar", "mild", "of", "pepper", "roasted", "spicy"]
    private static let chilliPeppers = freshChillies.map { $0 + " pepper" }
    private static let freshPeppers = chilliPeppers + freshPepperKinds.union(jarredPepperKinds).map { $0 + " pepper" }
    /// Words in a chilli's name that say it's dried: how it's sold, or a chilli known only that way.
    private static let driedWords: Set<String> = [
        "dried", "dry", "dehydrated", "ground", "powder", "powdered", "flake", "flaked", "granule", "thread", "seasoning",
        "smoked", "aleppo", "arbol", "pasilla",
        // Peppercorns from a grinder, and blends: "mixed pepper grinder", "orange pepper rub".
        "blend", "cracked", "grinder", "mill", "milled", "rub", "spice",
    ]
    /// What a note after the name may say of a dried chilli ("dried and crushed"). "Washed and dried" is a fresh one.
    private static let driedNoteOpeners: Set<String> = ["dried", "ground", "cracked", "milled"]
    private static let driedNoteWords: Set<String> = driedNoteOpeners.union(["and", "crushed", "whole"])

    /// Herbs sold dried, one word like `driedChillies`: the jar isn't with the fresh leaf, "chicken with dried thyme" is chicken.
    private static let driedHerbs: Set<String> = [
        "dried basil", "dried dill", "dried mint", "dried oregano", "dried parsley", "dried rosemary", "dried sage",
        "dried tarragon", "dried thyme",
    ]

    // Built once — avoids rebuilding on every categorize() call. The longest matching keyword wins; on a tie in
    // length the earlier rule wins, so the order still settles single words ("bread" is Bakery, not Grains & Pasta).
    private static let categorizationRules: [(String, [String])] = [
        // "white bread" and "whole wheat bread" are also Grains & Pasta keywords (kitchen); listed here to tie and stay Bakery.
        ("Bakery",                    ["bread", "white bread", "whole wheat bread", "baguette", "croissant", "bagel",
                                       "muffin", "donut", "pastry", "cake", "cookie", "pie", "tart", "scone", "crumpet"]),
        // Sold in tins (UK shoppers find them by the tinned tomatoes); ties with the kitchen's Sauces keyword and wins.
        ("Canned & Jarred",           ["coconut milk", "coconut cream"]),
        ("Sweeteners",                kitchenIngredientKeywords["Sweeteners"]               ?? []),
        ("Poultry",                   kitchenIngredientKeywords["Poultry"]                  ?? []),
        ("Seafood",                   kitchenIngredientKeywords["Seafood"]                  ?? []),
        ("Meat",                      kitchenIngredientKeywords["Meat"]                     ?? []),
        // Just ahead of the fresh herbs, behind the meat and fish they flavour.
        ("Dried Spices & Seasonings", driedHerbs.sorted()),
        ("Herbs & Fresh Spices",      kitchenIngredientKeywords["Herbs & Fresh Spices"]     ?? []),
        ("Dried Spices & Seasonings", kitchenIngredientKeywords["Dried Spices & Seasonings"] ?? []),
        ("Nuts & Seeds",              kitchenIngredientKeywords["Nuts & Seeds"]             ?? []),
        ("Legumes & Pulses",          kitchenIngredientKeywords["Legumes & Pulses"]         ?? []),
        // Cooking citrus juice is bought as fruit, not as a drink — longer than the generic "juice" keyword.
        ("Produce",                   ["lemon juice", "lime juice"]),
        ("Beverages",                 ["juice", "water", "soda", "coffee", "tea", "beer", "wine",
                                       "vodka", "whiskey", "rum", "lemonade", "smoothie"]),
        // Just ahead of the fresh "chili", behind the foods it flavours.
        ("Dried Spices & Seasonings", driedChillies.sorted()),
        ("Produce",                   (kitchenIngredientKeywords["Fruits"]     ?? []) +
                                      (kitchenIngredientKeywords["Vegetables"] ?? [])),
        ("Oils & Fats",               kitchenIngredientKeywords["Oils & Fats"]              ?? []),
        ("Dairy & Eggs",              kitchenIngredientKeywords["Dairy & Eggs"]             ?? []),
        ("Sauces & Condiments",       kitchenIngredientKeywords["Sauces & Condiments"]      ?? []),
        ("Grains & Pasta",            kitchenIngredientKeywords["Grains & Pasta"]           ?? []),
        ("Baking Supplies",           ["baking powder", "baking soda", "yeast", "cornstarch", "corn starch",
                                       "gelatin", "cocoa powder", "vanilla extract", "vanilla bean paste",
                                       "almond paste", "agar"]),
        // A bare "oil" is cooking oil; the named oils above are longer and keep their own match.
        ("Oils & Fats",               ["oil"]),
        // Last, because they flavour fresh food more often than honey does: "treacle cured salmon", "golden syrup and milk".
        ("Sweeteners",                ["golden syrup", "treacle"]),
        // Behind every food they're served with or in.
        ("Produce",                   peppersByNameAlone),
    ]

    static func categorize(_ itemName: String) -> String {
        let lowercased = itemName.lowercased().trimmed

        return categoryCache.value(for: lowercased) { raw in
            let normalized = AnimalNamedFood.withoutAnimal(foldingSpellings(namingBeanCurdTofu(raw)))
            let aisle = firstAisle(of: normalized)
            // "Peppers" alone are filed as the spice, and nobody stuffs one.
            if ["Produce", "Dried Spices & Seasonings"].contains(aisle) {
                if let meat = meatStuffed(in: normalized) { return meat }
                if namesPeppersToStuff(normalized) { return "Produce" }
            }
            // Cooked rice beside the pickles has a day there already, less than theirs.
            let keepsForMonths = !aislesKeptForDays.contains(aisle) && NoLongerDry.daysAtMost(name: normalized, category: aisle) == nil
            return keepsForMonths && isPickleKeptForDays(normalized) ? meatBeside(normalized) ?? "Produce" : aisle
        }
    }

    /// "Chilies" for "chillies": the keyword's spelling, in a lowercased line.
    static func foldingSpellings(_ line: String) -> String {
        spellingVariants.reduce(line) { text, pair in
            text.replacingOccurrences(of: "\\b\(pair.0)\\b", with: pair.1, options: .regularExpression)
        }
    }

    private static func firstAisle(of normalized: String) -> String {
        // Whole-word match so "graham" isn't Meat via "ham"
        let lineWords = IngredientWordMatcher.words(in: withoutNotes(normalized))
        let foodWords = IngredientWordMatcher.words(in: foodClause(of: normalized))
        func matches(_ keywords: [String], in words: [String]) -> Bool {
            keywords.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
        }

        if matches(equipmentPhrases, in: lineWords) || endsInTin(foodWords) { return "Other" }
        // How it's sold decides first: in the food's name or a part that says only that ("prawns, frozen, peeled").
        let soldAs = soldAsWords(of: normalized)
        if let form = storageFormRules.first(where: { matches($0.1, in: soldAs) }) { return form.0 }
        if !JarredPreserve.named(in: normalized).isEmpty || DryStock.isNamed(in: normalized) || LiquidStock.isNamed(in: normalized) { return "Sauces & Condiments" }
        if (isPickledJarWithItsNotes(normalized) || isPickledInItsNote(normalized)) && !saysHomemade(normalized) || isTinnedFish(normalized) { return "Canned & Jarred" }
        // Opened or the cook's own, it's a vegetable with days to go, even gherkins and peppers, whose own aisles say none or a spice's year.
        // Meat or fish in the note, unless it's what they're served with, keeps less long still: onions file below, and those with no vegetable aisle of their own go with the meat.
        if let vegetable = pickledVegetable(in: normalized) {
            let meat = meatBeside(normalized)
            if meat == nil || pickledFoods.contains(EnglishPlural.singular(vegetable)) { return meat ?? "Produce" }
        }
        if let fresh = freshFoodInPacking(normalized) { return fresh.aisle }
        if saysWhatSweetenerIsFor(foodWords) { return "Sweeteners" }
        if namesPigsInBlankets(foodWords) { return "Meat" }
        // Its milk would file it with the dairy.
        if PlainFoodAisle.namesChocolate(in: normalized) { return "Baking Supplies" }
        // So would its egg or filling: "fresh egg pasta", "fresh cheese ravioli". Fish and poultry keep a day, less than the pasta.
        if NoLongerDry.namesFreshPasta(normalized), !foodWords.contains(where: { ["Seafood", "Poultry"].contains(mostSpecificCategory(in: [$0])) }) { return "Grains & Pasta" }
        if namesFlavouredDairy(normalized) { return "Dairy & Eggs" }
        // "Romano peppers with olive oil, with cod" keep a day, as cod does. Asked of the notes alone, because "potatoes with duck fat" are no duck.
        if produceFlavoured(in: foodClause(of: normalized)) != nil, !matches(longLifePacks, in: lineWords) {
            return meatBeside(String(normalized.drop { !",(".contains($0) })) ?? "Produce"
        }
        // The oil would file the chicken of "carrots with olive oil and chicken", and give it a year.
        if let meat = keepsLeast(meatsBesideFlavour(in: normalized)) { return meat }
        // A compound keyword ending in the food's last word ("vanilla bean paste") beats the last-word rule.
        let best = mostSpecificMatch(in: foodWords)
        if best?.category == "Sweeteners", let flavoured = freshFoodSweetened(normalized) ?? aisleOfFoodBeforeSweetener(normalized) { return flavoured }
        if let lastWord = foodWords.last, let best, best.length > 1,
           IngredientWordMatcher.matches(textWords: [lastWord], keyword: Self.lastWord(of: best.keyword)) {
            return best.category
        }
        if let lastWord = foodWords.last,
           let last = lastWordRules.first(where: { matches($0.1, in: [lastWord]) }) {
            return last.0
        }
        if let best, namesChilli(best.keyword, in: foodWords) {
            if let flavoured = flavouredFoodCategory(foodWords) { return flavoured }
            // "Piquillos, stuffed with cod" keep a day, as cod does, and a "Peppadew burger" is meat.
            if peppersByNameAlone.contains(best.keyword), let meat = meatNamedLastAisle(foodWords, in: lineWords)
                ?? meatBeside(normalized) { return meat }
            if saysDriedChilli(foodWords, in: normalized) { return "Dried Spices & Seasonings" }
            return isJarOfPeppers(foodWords, in: normalized) ? "Canned & Jarred" : "Produce"
        }
        // The food's own words, then the rest of the line ("besan (gram flour)", "skinless, boneless chicken").
        if let best { return best.category }
        let lineCategory = mostSpecificCategory(in: lineWords)
        if lineCategory == "Sweeteners", let food = aisleOfDishBeforeSweetener(withoutNotes(normalized)) { return food }
        return lineCategory ?? meatNamedLastAisle(foodWords, in: lineWords) ?? plainFoodAisle(foodWords, in: normalized) ?? "Other"
    }

    /// The aisle of the fresh food a sweetener only flavours: "honey glazed ham", "carrots with honey", "milk or maple syrup". nil when
    /// the sweetener is what's bought ("orange blossom honey", "honey to glaze the ham"), or the food isn't fresh ("honey nut corn flakes").
    private static func freshFoodSweetened(_ line: String) -> String? {
        let words = IngredientWordMatcher.words(in: foodClause(of: line).replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression))
        // What comes after "with" or "to" goes with the food, or is what it's used on.
        let named = words.prefix { !sweetenerUseWords.contains($0) }
        let head = withoutSweeteningWords(withoutPack(named))
        guard let last = head.last, !words.contains("pickled"), !namedForMeat.contains(EnglishPlural.singular(last)),
              !longLifePacks.contains(where: { IngredientWordMatcher.matches(text: line, keyword: $0) }),
              !lastWordRules.contains(where: { rule in
                  rule.1.contains { IngredientWordMatcher.matches(textWords: [last], keyword: $0) }
              }) else { return nil }
        let parts = head.split { ["and", "or"].contains($0) }.map(Array.init)
        let unsweetened = parts.map(withoutSweeteners)
        let endsInSweetener = unsweetened.last?.last != last
        // "Ham cure sugar" is what cures the ham.
        if endsInSweetener, words.contains("cure") || words.contains("brine") { return nil }
        // No honey is named for a meat, so one anywhere is the food.
        let food = unsweetened.flatMap { $0 }
        // Its last word is asked too, because "black pepper sausages" are filed by their two-word pepper.
        let aisles = [mostSpecificCategory(in: food) ?? meatNamedLastAisle(food, in: food), mostSpecificCategory(in: Array(food.suffix(1)))]
        if let aisle = aisles.compactMap({ $0 }).first(where: freshMeatAndFishAisles.contains) { return aisle }
        let isSugarFree = sugarFreeWords.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
        // Filed with its vegetables, as plain "carrot soup" is. "Sugar free tomato soup" is as likely the tin.
        let dish = EnglishPlural.singular(last)
        if dish == "coleslaw" || (dish == "soup" && !isSugarFree && drySoupWords.isDisjoint(with: words)) { return "Produce" }
        // "Lemon and honey dressing" and "honey, lemon and ginger tea" are the last word's food.
        guard endsInSweetener || matchNamedLast(in: food).map({ sweetenedAisles.contains($0.category) }) == true else { return nil }
        return zip(parts, unsweetened).lazy.compactMap { part, rest -> String? in
            // "Orange blossom honey" and "date molasses" end in the sweetener they name, and "date or maple syrup" is two syrups.
            guard let end = rest.last, end == part.last, !(endsInSweetener && rest.count == 1 && namedForSyrup.contains(end)),
                  let match = matchNamedLast(in: rest), sweetenedAisles.contains(match.category),
                  // "Sugar free orange" and "honey and lemon 500 ml" are drinks.
                  match.category != "Produce" || !(isSugarFree || isSoldByVolume(named)) else { return nil }
            return match.category
        }.first
    }

    /// The aisle of the "bread" of "bread with brown sugar", "bread and honey" or "bread - honey", as the food alone has it.
    private static func aisleOfFoodBeforeSweetener(_ line: String) -> String? {
        guard !longLifePacks.contains(where: { IngredientWordMatcher.matches(text: line, keyword: $0) }) else { return nil }
        let clause = withSignsAsAnd(foodClause(of: line))
        let words = IngredientWordMatcher.words(in: clause)
        if let with = words.firstIndex(where: { ["with", "w"].contains($0) }) { return aisleOfFoodBeforeWith(words[..<with]) }
        let parts = partsAroundSweeteners(clause)
        guard let first = parts.first, let last = parts.last, endsInSweetener(last),
              let food = foodSweetened(first), let named = food.last else { return nil }
        guard let aisle = aisleNamedLast(in: food) else { return aisleOfDishBeforeSweetener(foodClause(of: line)) }
        // "Thyme - honey" is a honey, but "apples - honey" is apples. "Cinnamon and sugar" is mostly the sugar.
        let mayNameTheHoney = EnglishPlural.singular(named) == named && ["Produce", "Herbs & Fresh Spices", "Nuts & Seeds"].contains(aisle)
        return mayNameTheHoney && !food.contains("pickled") || aisle == "Dried Spices & Seasonings" ? nil : aisle
    }

    /// Food with no aisle, like pancakes, gets none, because what's "with" a sweetener isn't one. nil when it's fresh only by a word that
    /// isn't the food ("corn flakes with honey"), or is mints, which are sweets.
    private static func aisleOfFoodBeforeWith(_ words: ArraySlice<String>) -> String? {
        // "Apple crumble - made with brown sugar" has its dash read as "and". Dropped first, so "coconut sugar made with coconut" is a sugar.
        var named = words
        while let end = named.last, ["and", "made"].contains(end) { named = named.dropLast() }
        guard let food = foodSweetened(named) else { return nil }
        let aisle = categorize(food.joined(separator: " "))
        guard freshFoodInPackingAisles.contains(aisle) else { return aisle }
        // "Apple crumble" is filed by its fruit, and is food all the same.
        if food.last.map(namesFoodBeforeWith) == true { return aisle }
        let lastAisle = aisleNamedLast(in: food)
        return lastAisle == "Herbs & Fresh Spices" ? nil : lastAisle
    }

    /// The "yogurt" of "honey yogurt 500g topped"; nil when it's a sweetener too ("caster"), or no food ("light").
    private static func foodSweetened(_ words: ArraySlice<String>) -> [String]? {
        guard !endsInSweetener(words) else { return nil }
        let food = withoutSweeteners(Array(withoutSweeteningWords(withoutPack(words))))
        guard let named = food.last, !otherSweeteners.contains(EnglishPlural.singular(named)), !sweetenerNotes.isSuperset(of: food) else { return nil }
        return food
    }

    /// The aisle "pancakes, maple syrup" or "pancakes, bacon and maple syrup" has without its syrup. nil when it doesn't start with food
    /// known to have no aisle, because "acacia" of "acacia - honey" has none either, or the sweetener is named for more food, as in
    /// "rhubarb & ginger honey", or the line is a recipe's heading: "for the crumble: demerara sugar".
    private static func aisleOfDishBeforeSweetener(_ line: String) -> String? {
        let parts = partsAroundSweeteners(line)
        guard !line.contains(":"), !line.hasPrefix("for "), let first = parts.first, let named = foodSweetened(first)?.last else { return nil }
        let sweeteners = parts.filter(endsInSweetener)
        guard hasNoAisle(named), !sweeteners.isEmpty, sweeteners.allSatisfy(isPlainSweetener) else { return nil }
        // "Honey waffles" would be a sweetener by itself.
        return withoutSweetenerParts(line).map { categorize(withoutSweeteners(IngredientWordMatcher.words(in: $0)).joined(separator: " ")) }
    }

    /// Whether a food's last word is known to have no aisle: "pancakes" or "gooseberries".
    private static func hasNoAisle(_ named: String) -> Bool {
        let single = EnglishPlural.singular(named)
        return dishesWithNoAisle.contains(single) || (single != named && fruitWithNoAisle.contains(single))
    }

    /// What's before "with" isn't a honey's name, so "apple and quince" is the fruit. "Apple crisps" are a packet.
    private static func namesFoodBeforeWith(_ named: String) -> Bool {
        hasNoAisle(named) || dishesBeforeWith.contains(named) || fruitWithNoAisle.contains(named)
    }

    /// "2 tbsp dark brown sugar", but not "ginger honey".
    private static func isPlainSweetener(_ part: ArraySlice<String>) -> Bool {
        withoutSweeteners(Array(part)).allSatisfy {
            let word = EnglishPlural.singular($0)
            return word.first?.isNumber == true || ["tbsp", "tsp"].contains(word)
                || sweetenerNotes.contains(word) || otherSweeteners.contains(word) || soldByWords.contains(word)
        }
    }

    private static func aisleNamedLast(in food: [String]) -> String? {
        if isPickledJar(food.joined(separator: " ")) { return "Canned & Jarred" }
        let last = Array(food.suffix(1))
        return lastWordRules.first { rule in rule.1.contains { IngredientWordMatcher.matches(textWords: last, keyword: $0) } }?.0
            ?? matchNamedLast(in: food)?.category
    }

    /// "Honey to go on crumpets" and "maple syrup on salmon": what comes after is what it's used on, not what's bought.
    private static func saysWhatSweetenerIsFor(_ words: [String]) -> Bool {
        guard let use = words.firstIndex(where: { ["to", "on", "over"].contains($0) }) else { return false }
        let bought = Array(words[..<use]), unsweetened = withoutSweeteners(bought)
        // "Honey glazed ribs to share" is the ribs, and "ham and honey on toast" the ham.
        return bought.last != unsweetened.last && mostSpecificMatch(in: unsweetened) == nil
    }

    /// Asked of the whole name, because "pigs in blankets crisps" and "pigs in blankets mayo" are the last word's food.
    private static func namesPigsInBlankets(_ words: [String]) -> Bool {
        withoutPack(words.prefix { $0 != "with" }).suffix(3).map(EnglishPlural.singular) == ["pig", "in", "blanket"]
    }

    /// "Strawberry yogurt", "apple and cinnamon yogurt" or "hazelnut milk", which the flavour would file. Not coconut milk, which is a
    /// tin, "chicken yogurt", or two foods: "strawberries and yogurt", "cucumber and mint yogurt".
    static func namesFlavouredDairy(_ line: String) -> Bool {
        let clause = IngredientWordMatcher.words(in: withSignsAsAnd(foodClause(of: line)))
        let named = withoutPack(clause.prefix { !sweetenerUseWords.contains($0) })
        guard let last = named.last, namesDairy(last),
              last != "milk" || named.dropLast().last != "coconut" else { return false }
        let parts = named.dropLast().split(omittingEmptySubsequences: false) { ["and", "or"].contains($0) }
        // Word by word, because the honey would answer for "salmon honey yogurt". "Curried goat yogurt" is a meat, "goat's milk yogurt" isn't.
        let flavours = named.dropLast(), goatMilkWords: Set<String> = ["goat", "goats", "s", "milk", "organic", "whole", "skimmed", "semi", "natural"]
        let isOtherFood = !goatMilkWords.isSuperset(of: flavours) && flavours.contains { word in
            guard let aisle = mostSpecificCategory(in: [word]) else { return false }
            // "Strawberries milk" is a list with no comma.
            return freshMeatAndFishAisles.contains(aisle) || EnglishPlural.singular(word) != word
        }
        guard !isOtherFood, let flavour = parts.last?.last else { return false }
        guard parts.count > 1 else { return true }
        return namesFlavour(flavour) && parts.dropLast().allSatisfy { $0.last.map(namesFlavourBeforeAnother) == true }
    }

    /// Whether `aisle` is the cinnamon's, for "apple and cinnamon yogurt" filed there before. "Oat milk" the cook keeps with the drinks isn't.
    static func isFlavouredDairy(_ name: String, filedByItsFlavourIn aisle: String) -> Bool {
        namesFlavouredDairy(name) && mostSpecificCategory(in: IngredientWordMatcher.words(in: name).filter { !namesDairy($0) }) == aisle
    }

    private static func namesDairy(_ word: String) -> Bool {
        flavouredDairy.contains(word) || flavouredDairy.contains(EnglishPlural.singular(word))
    }

    /// Not the "plain" of "cucumber and plain yogurt".
    private static func namesFlavour(_ word: String) -> Bool {
        flavoursWithNoAisle.contains(word) || hasNoAisle(word) || fruitWithNoAisle.contains(word) || mostSpecificCategory(in: [word]) != nil
    }

    /// The "apple" of "apple and cinnamon yogurt". Bought as food fruit is plural, and bread, rice, hummus, an avocado, a
    /// vegetable or herb may be food too.
    private static func namesFlavourBeforeAnother(_ word: String) -> Bool {
        guard EnglishPlural.singular(word) == word, namesFlavour(word), word != "avocado" else { return false }
        guard let aisle = mostSpecificCategory(in: [word]) else { return word == "rhubarb" || !hasNoAisle(word) }
        return ["Beverages", "Dried Spices & Seasonings", "Nuts & Seeds"].contains(aisle) || kitchenIngredientKeywords["Fruits"]?.contains(word) == true
    }

    /// "Honey yogurt" for "honey yogurt 4 x 100g".
    private static func withoutPack(_ words: ArraySlice<String>) -> ArraySlice<String> {
        var food = words
        while let end = food.last, end.first?.isNumber == true || soldByWords.contains(EnglishPlural.singular(end)) { food = food.dropLast() }
        return food
    }

    /// "500 ml" or "4 x 330ml", as a drink is sold and fruit isn't.
    private static func isSoldByVolume(_ words: ArraySlice<String>) -> Bool {
        guard let end = words.last else { return false }
        return volumeUnits.contains(EnglishPlural.singular(String(end.drop(while: \.isNumber))))
    }

    /// The food the last word names: the "yogurt" of "strawberry yogurt", whose fruit wins the whole name, or "fromage frais".
    private static func matchNamedLast(in words: [String]) -> (category: String, keyword: String, length: Int)? {
        let last = Array(words.suffix(1))
        let match = [words, last].lazy.compactMap { mostSpecificMatch(in: $0) }
            .first { IngredientWordMatcher.matches(textWords: last, keyword: lastWord(of: $0.keyword)) }
        // The "romano peppers" of "romano peppers with honey" are no spice, whatever their last word is alone.
        guard let match, match.keyword == "pepper", namesChilli("pepper", in: words),
              !saysDriedChilli(words, in: words.joined(separator: " ")) else { return match }
        return ("Produce", match.keyword, match.length)
    }

    /// The aisle of the food a sweetener in `name` only flavours, so a row put away under Sweeteners isn't one.
    static func sweetenedFoodAisle(_ name: String) -> String? {
        let words = IngredientWordMatcher.words(in: name)
        let aisle = categorize(name)
        guard aisle != "Sweeteners", withoutSweeteners(words) != words else { return nil }
        return freshFoodInPackingAisles.contains(aisle) || withoutSweetenerParts(name.nameKey) != nil ? aisle : nil
    }

    /// The "carrots" of "carrots with brown sugar" or "carrots - dark brown sugar"; nil when no part is a sweetener, or nothing else is food.
    static func withoutSweetenerParts(_ line: String) -> String? {
        // "Potatoes roasted" and "apples topped" stay whole, because they keep less long than potatoes and apples.
        let parts = partsAroundSweeteners(line).flatMap { $0.split(separator: "or") }
        let unsweetened = parts.filter { !endsInSweetener($0) }
        // The "organic" of "brown sugar, organic" and the "light" of "light and dark brown sugar" are no food.
        let food = unsweetened.filter { !sweetenerNotes.isSuperset(of: withoutPack($0)) }
        return food.isEmpty || unsweetened.count == parts.count ? nil : food.map { $0.joined(separator: " ") }.joined(separator: " and ")
    }

    /// "Yogurt topped" and "brown sugar" for "yogurt topped with brown sugar", split at each comma, sign and joining word but "or".
    private static func partsAroundSweeteners(_ line: String) -> [ArraySlice<String>] {
        IngredientWordMatcher.words(in: withSignsAsAnd(line)).split { ["and", "w"].contains($0) || sweetenerUseWords.contains($0) }
    }

    private static func withSignsAsAnd(_ line: String) -> String {
        line.replacingOccurrences(of: SoldInTins.andSigns + #"|[,;:()]|\s[-–—]\s"#, with: " and ", options: .regularExpression)
    }

    /// The "yogurt" of "yogurt topped", as it's left before "with honey".
    private static func withoutSweeteningWords(_ words: ArraySlice<String>) -> ArraySlice<String> {
        words.last.map(sweeteningWords.contains) == true ? words.dropLast() : words
    }

    /// "Dark brown sugar 500g" and "brown sugars", but not "honey yogurt".
    private static func endsInSweetener(_ part: ArraySlice<String>) -> Bool {
        let named = Array(withoutPack(part))
        return [named, named.map(EnglishPlural.singular)].contains { withoutSweeteners($0).last != $0.last }
    }

    /// Words that only say which sugar, honey or syrup.
    private static let sweetenerNotes: Set<String> = [
        "brown", "clear", "dark", "extra", "golden", "large", "light", "natural", "organic", "plain", "pure", "raw", "runny", "set", "small", "soft", "white",
    ]

    /// How a sweetener goes on food.
    private static let sweeteningWords: Set<String> = [
        "baked", "caramelised", "caramelized", "coated", "covered", "drizzled", "dusted", "flavored", "flavoured", "glazed", "layered", "mixed", "poached",
        "roasted", "served", "sprinkled", "sweetened", "swirled", "tossed", "topped",
    ]

    /// Singular. Sweeteners with no keyword of their own, words that say one ("sugar substitute"), and the comb honey is sold in.
    private static let otherSweeteners: Set<String> = [
        "allulose", "alternative", "blend", "canderel", "caster", "comb", "demerara", "dextrose", "erythritol", "fructose", "glucose", "granulated", "honeycomb",
        "icing", "jaggery", "muscovado", "nectar", "splenda", "substitute", "sucralose", "sweetener", "syrup", "truvia", "xylitol",
    ]

    /// Singular. Food filed under Other that no honey, syrup or sugar is named for.
    private static let dishesWithNoAisle: Set<String> = [
        "biscuit", "blondie", "brioche", "brownie", "challah", "cheesecake", "churro", "clafoutis", "cobbler", "cracker", "crepe", "crumble", "custard",
        "doughnut", "dumpling", "flapjack", "fool", "fraiche", "fritter", "galette", "loaf", "macaroon", "meringue", "mousse", "muesli", "pancake", "panettone",
        "parfait", "pavlova", "pikelet", "pitta", "popcorn", "porridge", "posset", "pudding", "rhubarb", "roulade", "shortbread", "shortcake", "stalk",
        "strudel", "syllabub", "teacake", "tiramisu", "toast", "trifle", "turnover", "waffle", "wrap",
    ]
    /// As written. Food only before "with", because "drizzle - honey" and "topping, brown sugar" say what the sweetener is for.
    private static let dishesBeforeWith: Set<String> = ["crisp", "drizzle", "topping", "toppings"]
    /// Singular. Fruit filed under Other that a honey may be named for, so only its plural is the fruit.
    private static let fruitWithNoAisle: Set<String> = [
        "blackcurrant", "clementine", "damson", "gooseberry", "passionfruit", "quince", "redcurrant", "satsuma",
    ]

    /// Singular. Dairy sold in flavours; "frais" is fromage frais.
    private static let flavouredDairy: Set<String> = ["buttermilk", "frais", "kefir", "labneh", "milk", "quark", "skyr", "yoghurt", "yogurt"]
    private static let flavoursWithNoAisle: Set<String> = ["caramel", "chocolate", "fruit", "ginger", "toffee", "vanilla"]
    /// Not the herbs: "sugar free mints" are sweets.
    private static let sweetenedAisles = freshMeatAndFishAisles.union(["Bakery", "Dairy & Eggs", "Produce"])
    private static let sweetenerUseWords: Set<String> = ["with", "in", "to", "over"]
    /// Singular. What may stand after the food: "honey yogurt 500 g pot", "honey yogurt 4 x 100g", "honey mango chunks".
    private static let soldByWords = weightUnits.union(volumeUnits).union([
        "bag", "bunch", "multipack", "pack", "pot", "punnet", "tub", "x", "chunk", "cube", "piece", "slice", "wedge",
    ])
    private static let volumeUnits: Set<String> = ["l", "liter", "litre", "ml", "pint"]
    private static let sugarFreeWords = ["sugar free", "no added sugar", "zero sugar", "low sugar", "reduced sugar", "less sugar"]
    /// Soup that keeps for months: "honey cup a soup".
    private static let drySoupWords: Set<String> = ["condensed", "cup", "dried", "instant"]
    /// Cupboard food that has a meat's name before it: "honey roast ham crisps".
    private static let namedForMeat: Set<String> = ["crisp", "glaze", "gravy", "jerky", "marinade", "rub", "seasoning"]
    /// Foods that syrup or sugar is made from.
    private static let namedForSyrup: Set<String> = ["beet", "coconut", "date", "pomegranate"]
    private static let sweeteners = categorizationRules.filter { $0.0 == "Sweeteners" }.flatMap { $0.1 }.map { IngredientWordMatcher.words(in: $0) }

    private static func withoutSweeteners(_ words: [String]) -> [String] {
        var kept: [String] = []
        var rest = words[...]
        while let word = rest.first {
            if let sweetener = sweeteners.first(where: { rest.starts(with: $0) }) {
                rest = rest.dropFirst(sweetener.count)
            } else {
                kept.append(word)
                rest = rest.dropFirst()
            }
        }
        return kept
    }

    /// "Burgers" and "spare ribs" are meat when nothing else in the name has an aisle. Read only as the last word, because
    /// "burger relish", "kebab skewers" and "kidney beans" aren't.
    private static func meatNamedLastAisle(_ food: [String], in line: [String]) -> String? {
        guard let last = food.last, meatNamedLast.contains(EnglishPlural.singular(last)),
              !notMeatWords.contains(where: { IngredientWordMatcher.matches(textWords: line, keyword: $0) }) else { return nil }
        return "Meat"
    }

    /// The aisle of a food no keyword names, unless a note says it's another: "ground meat, vegan", "ginger, crystallised".
    private static func plainFoodAisle(_ food: [String], in line: String) -> String? {
        guard let aisle = PlainFoodAisle.aisle(of: food) else { return nil }
        let words = IngredientWordMatcher.words(in: withoutNotes(line))
        if aisle == "Meat", notMeatWords.contains(where: { IngredientWordMatcher.matches(textWords: words, keyword: $0) }) { return nil }
        guard aisle == "Herbs & Fresh Spices" else { return aisle }
        if !crystallisedWords.isDisjoint(with: words) { return nil }
        return saysDriedChilli(food, in: line) ? "Dried Spices & Seasonings" : aisle
    }

    private static let crystallisedWords: Set<String> = ["candied", "crystallised", "crystallized"]

    /// The "burger" of "burger and sandwich sauce" or the "kidney" of "kidney and black beans": bought as food they'd be plural.
    private static func isHalfAName(_ food: [String]) -> Bool {
        guard let last = food.last, last != "haggis" else { return false }
        return EnglishPlural.singular(last) == last
    }

    private static let meatNamedLast: Set<String> = ["beefburger", "burger", "haggis", "hamburger", "kebab", "kidney", "rib"]
    private static let notMeatWords = ["vegan", "vegetarian", "veggie", "meatless", "meat free", "plant based", "quorn",
                                       "vegetable", "falafel", "fruit", "chard", "red kidney"]

    /// Whether the keyword that won names a chilli: "serrano" does, and so does the "pepper" of "serrano pepper" or "padron pepper".
    private static func namesChilli(_ keyword: String, in words: [String], peppers: [String] = freshPeppers) -> Bool {
        guard keyword == "pepper" else { return freshChillies.contains(keyword) || peppersByNameAlone.contains(keyword) }
        // "Mixed sliced peppers" are mixed peppers.
        let uncut = words.filter { !IngredientDescriptors.cuts.contains($0) }
        return peppers.contains { IngredientWordMatcher.matches(textWords: uncut, keyword: $0) }
            || peppers.count > chilliPeppers.count && zip(uncut, uncut.dropFirst()).contains { freshInThePlural.contains($0) && $1 == "peppers" }
    }

    /// "Piquillo peppers, drained", but not "stuffed Peppadew peppers", "Peppadew peppers, opened" or "romano or piquillo peppers", which
    /// keep for days.
    private static func isJarOfPeppers(_ words: [String], in line: String) -> Bool {
        let singular = words.map(EnglishPlural.singular)
        // Not "6 pimientos, to fill 2 jars".
        let isInAJar = IngredientWordMatcher.words(in: line).prefix { !["for", "into", "to"].contains($0) }.contains { EnglishPlural.singular($0) == "jar" }
        let kinds = isInAJar ? jarredPepperKinds.union(peppersJarredOrFresh) : jarredPepperKinds
        let isNamed = singular.contains(where: kinds.contains)
        let describing = zip(words, singular).filter { !kinds.contains($1) && !wordsOfAPepperJar.contains($1) }.map(\.0)
        guard isNamed, !line.contains(where: { "&+/".contains($0) }),
              describing.allSatisfy({ !["and", "or", "with", "plus"].contains($0) }), leavesItAJar(describing),
              !saysItWontKeep(IngredientWordMatcher.words(in: line)), !saysHomemade(line) else { return false }
        return line.split { ",;()".contains($0) }.dropFirst().map { IngredientWordMatcher.words(in: String($0)) }.allSatisfy { $0 == ["jar"] || leavesItAJar($0) }
    }

    /// The aisle of the food a chilli only flavours, named last: "jalapeño cheddar" is a cheese.
    private static func flavouredFoodCategory(_ words: [String]) -> String? {
        guard let last = words.last, let food = mostSpecificMatch(in: [last]),
              food.keyword != "pepper", !freshChillies.contains(food.keyword), !peppersByNameAlone.contains(food.keyword) else { return nil }
        return food.category
    }

    private static func saysDriedChilli(_ words: [String], in line: String) -> Bool {
        let notes = line.split { ",()".contains($0) }.dropFirst().map { IngredientWordMatcher.words(in: String($0)) }
        return words.contains { driedWords.contains(EnglishPlural.singular($0)) }
            || driedChillies.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
            || notes.contains { note in
                // "Freshly ground" is, but "freshly crushed" may be a fresh one.
                let said = note.drop { ["coarsely", "finely", "freshly"].contains($0) }
                return said.first.map(driedNoteOpeners.contains) == true && driedNoteWords.isSuperset(of: said)
            }
    }

    /// "Pickled onions" and "pickled gherkins" are a jar. Both lists are closed, because a jar keeps a year: "chicken & pickled
    /// onion", "pickled cockles", a "pickled onion sandwich" and "fridge pickled onions" don't, and keep their own aisle.
    private static func isPickledJar(_ food: String) -> Bool {
        let words = IngredientWordMatcher.words(in: food)
        guard let pickled = words.firstIndex(of: "pickled"), let last = words.last,
              !food.contains(where: { "&+/".contains($0) }),
              wordsBeforePickled.isSuperset(of: words[..<pickled]),
              joinsOnlyVegetables(words[(pickled + 1)...]), !isPepperByNameBesideFreshFood(words[(pickled + 1)...]) else { return false }
        if pickledFoods.contains(EnglishPlural.singular(last)) { return true }
        // "Pickled peppers and onions" would answer with the pepper's spice, which keeps a year too. "Red peppers" and "chilli peppers" have days, so they stay in.
        let named = answersWithTheSpice(words) ? words.filter { !pickledFoods.contains(EnglishPlural.singular($0)) } : words
        guard let best = mostSpecificMatch(in: named),
              best.category == "Produce" || namesChilli(best.keyword, in: named) else { return false }
        return IngredientWordMatcher.matches(textWords: [last], keyword: lastWord(of: best.keyword))
    }

    /// "Pickled Peppadew and spinach" and "pickled stuffed Peppadew" keep for days, where "pickled sliced Peppadew and onions" are the jar.
    private static func isPepperByNameBesideFreshFood(_ words: ArraySlice<String>) -> Bool {
        let singular = words.map(EnglishPlural.singular)
        guard peppersByNameAlone.contains(where: { IngredientWordMatcher.matches(textWords: singular, keyword: $0) }) else { return false }
        let ofTheJar = pickledFoods.union(foodJoiners).union(wordsBeforePickled).union(wordsOfAPepperJar).union(IngredientDescriptors.cuts)
            .union(peppersByNameAlone.flatMap(IngredientWordMatcher.words)).union(["onion"])
        return !ofTheJar.isSuperset(of: singular)
    }

    /// "Peppers and onions" and "banana peppers and feta", but not "chilli peppers and onions".
    private static func answersWithTheSpice(_ words: [String]) -> Bool {
        guard let best = mostSpecificMatch(in: words) else { return false }
        return best.category == "Dried Spices & Seasonings" && !namesChilli(best.keyword, in: words, peppers: chilliPeppers)
    }

    /// "Pickled onions, sliced" are the jar. "Pickled onions, leftover" and "pickled onions, cockles" aren't, so every note must be one
    /// that leaves it a jar: a word nobody listed costs a glance at a date that's too short, and a year may cost a stomach.
    private static func isPickledJarWithItsNotes(_ line: String) -> Bool {
        // All of the line, as the food clause leaves out "for 30 minutes" with no comma before it.
        guard isPickledJar(foodClause(of: line)), !saysItWontKeep(IngredientWordMatcher.words(in: line)) else { return false }
        return line.replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression)
            .split(omittingEmptySubsequences: false) { ",;()".contains($0) }.dropFirst()
            .map { IngredientWordMatcher.words(in: String($0)) }.allSatisfy(leavesItAJar)
    }

    /// "Cut into wedges", "plus 2 tbsp brine", "or cornichons" and "sliced for the burgers".
    private static func leavesItAJar(_ note: [String]) -> Bool {
        if note.starts(with: ["such", "as"]) {
            let foods = note.dropFirst(2)
            return joinsOnlyVegetables(foods) && foods.split(whereSeparator: foodJoiners.contains).allSatisfy(isSoldPickled)
        }
        // "Not homemade" is the shop's; "not shop-bought" isn't.
        if let not = note.firstIndex(of: "not"), note[(not + 1)...].first != "homemade" { return false }
        // "Brine reserved", but onions reserved are the cook's own.
        let mayBeReserved = !note.filter(["brine", "juice", "liquid"].contains).isEmpty
        return note.prefix { !["to", "for", "if"].contains($0) }.allSatisfy {
            SoldPickled.noteWords.contains($0) || isAmount($0) || wordsBeforePickled.contains($0) || jarNoteWords.contains(EnglishPlural.singular($0))
                || IngredientDescriptors.degrees.contains($0) || IngredientDescriptors.cuts.contains($0) || ($0 == "reserved" && mayBeReserved)
        }
    }

    /// A time it pickles or keeps for, glued to its number or not ("30min"), or a word for food opened, chilled or made by the cook.
    private static func saysItWontKeep(_ words: [String]) -> Bool {
        words.contains {
            let word = EnglishPlural.singular(String($0.drop { $0.isNumber || $0 == "." }))
            return pickleTimes.contains(word) || wordsEndingAJar.contains(word)
        }
    }

    /// "Onions, pickled" is the jar "pickled onions" is. What may stand before the onions and after the "pickled" is closed too:
    /// "raw onions, pickled", "onions, pickled, leftover" and "onions, pickled, cockles" don't keep a year.
    private static func isPickledInItsNote(_ line: String) -> Bool {
        guard let (food, notes) = SoldPickled.foodAndLaterNotes(in: line), notes.allSatisfy(keepsItAJar) else { return false }
        let vegetable = Array(food.drop { wordsBeforePickled.contains($0) || isAmount($0) })
        guard vegetable.count == 1 || mostSpecificMatch(in: vegetable)?.length == vegetable.count else { return false }
        return isPickledJar((["pickled"] + vegetable).joined(separator: " "))
    }

    /// The last word of the vegetable in "homemade pickled peppers", "pickled peppers opened" and "peppers, pickled, leftover", jar or not,
    /// and whatever meat, fish, eggs or cheese is joined to it. Nil for those alone and a dish. What may stand before it is closed, as it
    /// is for the jar.
    private static func pickledVegetable(in line: String) -> String? {
        let line = line.replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression)
        let food = IngredientWordMatcher.words(in: foodClause(of: line))
        // Said of a shop's jar, these would cut its year to days.
        let isTheCooks = saysHomemade(line) || saysItWontKeep(IngredientWordMatcher.words(in: line))
        func describesIt(_ word: String) -> Bool {
            wordsBeforePickled.contains(word) || isAmount(word) || saysItsTheCooks(word) || isTheCooks && wordsBeforeTheCooks.contains(EnglishPlural.singular(word))
        }
        let vegetable: [String]
        if let pickled = food.firstIndex(of: "pickled") {
            guard food[..<pickled].allSatisfy(describesIt) else { return nil }
            vegetable = Array(food[(pickled + 1)...].drop(while: describesIt).reversed().drop { saysItsTheCooks($0) || ["at", "over"].contains($0) }.reversed())
        } else {
            let parts = line.split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
            // "Pepper, pickled onions" is two foods.
            guard parts.count > 1, parts[1].first == "pickled", !parts[1].dropFirst().prefix(1).contains(where: namesFood) else { return nil }
            vegetable = Array(parts[0].drop(while: describesIt))
            guard vegetable.count == 1 || mostSpecificMatch(in: vegetable)?.length == vegetable.count else { return nil }
        }
        let pickles = vegetable.split(whereSeparator: foodJoiners.contains).map(Array.init)
            .filter { !namesFoodKeptForDays($0, besideTheSpice: answersWithTheSpice(vegetable)) }
        guard isPickledJar("pickled " + pickles.map { $0.joined(separator: " ") }.joined(separator: " and ")) else { return nil }
        let lastWords = pickles.compactMap(\.last)
        return lastWords.first { pickledFoods.contains(EnglishPlural.singular($0)) } ?? lastWords.last
    }

    /// A line that calls a pickled vegetable homemade or opened. Words nobody listed don't matter, because one would leave "crunchy homemade
    /// pickled peppers" a spice's year. Other food first ("rice with homemade pickled peppers") and "pickled pepper crisps" keep their own aisle.
    private static func isPickleKeptForDays(_ line: String) -> Bool {
        let line = line.replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression)
        let parts = line.split { ",;()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard let part = parts.firstIndex(where: { $0.contains("pickled") }), let pickled = parts[part].firstIndex(of: "pickled") else { return false }
        let after = parts[part][(pickled + 1)...], before = parts[..<part].flatMap(\.self) + parts[part][..<pickled]
        guard before.allSatisfy({ !wordsBeforeAnotherFood.contains($0) }), saysItsKeptForDays(line, beforePickled: before) else { return false }
        // "A few peppers, pickled", but not "pepper, pickled onions".
        if pickled == 0, part == 1, let last = before.last, isPicklingVegetable(last), !after.prefix(1).contains(where: namesFood) {
            return !before.dropLast().contains(where: namesOtherFood)
        }
        return !before.contains(where: namesOtherFood) && after.indices.contains { endsAName(at: $0, in: after) && isPicklingVegetable(after[$0]) }
    }

    private static func saysItsKeptForDays(_ line: String, beforePickled before: [String]) -> Bool {
        // What it's for says nothing of the pickle, unless it's how long it pickles: "for homemade sushi", but "for 2 days".
        let notes = line.replacingOccurrences(of: shopPhrases, with: " ", options: [.regularExpression, .caseInsensitive])
            .split { ",;()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
            .filter { !($0.first == "for" || $0.starts(with: ["to", "serve"])) || $0.contains { pickleTimes.contains(EnglishPlural.singular($0)) } }
        return saysHomemade(notes.joined().joined(separator: " ")) || !notes.joined().contains("unopened") && notes.contains(where: saysItWontKeep)
            || before.last == "home" || before.contains { ["my", "our", "quick"].contains($0) || familyCooks.contains(EnglishPlural.singular($0)) }
    }

    /// What a shop's jar says with the words of an opened or homemade one: "own brand", "Sainsbury's own", "made in Italy", "never been opened", "refrigerate after opening".
    private static let shopPhrases = #"\bown[\s-](?:brand|label)\b|['’]s own\b|\bmade (?:in|by)\b|(?:\b(?:not|never)|n['’]t|\byet to)(?: yet| been| be)* \w+|\b(?:keep |refrigerated? )?(?:refrigerated|after opening)\b"#

    /// "Pickled peppers already opened" and "pickled pepper in oil", but not "pickled onion crisps".
    private static func endsAName(at index: Int, in words: ArraySlice<String>) -> Bool {
        guard index + 1 < words.endIndex else { return true }
        let next = words[index + 1]
        return EnglishPlural.singular(words[index]) != words[index] || foodJoiners.contains(next) || saysItsTheCooks(next)
            || next == "already" || SoldPickled.noteWords.contains(next) || isAmount(next)
            || ["for", "from", "to", "slice", "strip", "ring", "chunk", "piece"].contains(EnglishPlural.singular(next))
    }

    private static func isPicklingVegetable(_ word: String) -> Bool {
        // No keyword knows plain ginger.
        word == "ginger" || pickledFoods.contains(EnglishPlural.singular(word)) || ["Produce", "Herbs & Fresh Spices"].contains(mostSpecificCategory(in: [word]))
    }

    private static func namesOtherFood(_ word: String) -> Bool {
        pickledFoods.contains(EnglishPlural.singular(word)) || namesFood(word) && !isPicklingVegetable(word)
    }

    /// "Cockles", "sea bass", "eggs" and "goat's cheese", but not "cheese sandwich".
    /// Eggs and cheese beside any pickle but peppers have an aisle already.
    private static func namesFoodKeptForDays(_ food: [String], besideTheSpice: Bool) -> Bool {
        guard let last = food.last else { return false }
        return [aisleOfMeat(last), matchNamedLast(in: food)?.category].compactMap(\.self)
            .contains { freshMeatAndFishAisles.contains($0) || besideTheSpice && $0 == "Dairy & Eggs" }
    }

    private static func saysItsTheCooks(_ word: String) -> Bool { wordsEndingAJar.contains(word) || wordsOfTheCook.contains(word) }

    private static func namesFood(_ word: String) -> Bool {
        let singular = EnglishPlural.singular(word)
        return mostSpecificCategory(in: [word]) != nil || pickledFoods.contains(singular) || fishWithNoAisle.contains(singular)
    }

    /// The aisle of meat or fish named on a pickle's line, but not in what it's served with: "to serve with chicken", "for the beef burgers".
    private static func meatBeside(_ line: String) -> String? {
        line.split { ",;()".contains($0) }.lazy.map { IngredientWordMatcher.words(in: String($0)) }
            .filter { !$0.starts(with: ["to", "serve"]) && $0.first != "for" }
            // Word by word finds the chicken of "chicken in oyster sauce", and the whole note "sea bass".
            .flatMap { note in [mostSpecificCategory(in: note)] + note.map(aisleOfMeat) }
            .compactMap(\.self).first(where: freshMeatAndFishAisles.contains)
    }

    /// The aisle of the cod in "piquillo peppers, stuffed with cod", which keeps less long than the peppers. nil when they're still to be
    /// stuffed ("to be stuffed with cod"), or the stuffing has no meat or fish.
    private static func meatStuffed(in line: String) -> String? {
        keepsLeast(foodsStuffed(in: line))
    }

    private static func keepsLeast(_ foods: [(food: String, aisle: String)]) -> String? {
        let aisles = Set(foods.map(\.aisle))
        return ["Seafood", "Poultry", "Meat"].first(where: aisles.contains)
    }

    /// The meat and fish beside oil, honey, salt or a sauce, and any food before them, each with its aisle: the "chicken" of "carrots with olive
    /// oil and chicken" and "olive oil and chicken". Empty for a jar, and for what it's served with: "carrots with olive oil to serve with chicken".
    static func meatsBesideFlavour(in line: String) -> [(food: String, aisle: String)] {
        let parts = DietaryInference.withoutAnimalsNamingProducts(withoutNotes(line)).split { ",;()".contains($0) }
            .map { IngredientWordMatcher.words(in: withSignsAsAnd(String($0))) }
        // "Carrots, sliced, with olive oil and chicken" goes on after its commas; "garlic, 1 onion, chicken" is a list.
        let joined = parts.dropFirst().filter { !$0.allSatisfy { keptAsSoldWords.contains($0) || isHowItsPrepared($0) } }.prefix { $0.first.map(flavourJoins.contains) == true }
        guard !longLifePacks.contains(where: { IngredientWordMatcher.matches(text: line, keyword: $0) }) else { return [] }
        return meatsBesideFlavour(in: (parts.prefix(1) + joined).flatMap(\.self)) + meatsListed(in: line)
    }

    private static func meatsListed(in line: String) -> [(food: String, aisle: String)] {
        let foods = foodsListed(in: line)
        let besideFlavour = meatsBesideFlavour(in: Array(foods.joined(separator: ["and"])), isList: true)
        return besideFlavour.isEmpty ? meatsAmongFoods(foods) : besideFlavour
    }

    /// The prawns of "rice, prawns and peas", which has no flavour. Empty for fewer than three foods, as "rice, cooked, prawns" may be one, for meat
    /// alone, as "ground beef, or pork/chicken" is a choice, and for a packet.
    private static func meatsAmongFoods(_ foods: [ArraySlice<String>]) -> [(food: String, aisle: String)] {
        // "Peas, to serve with chicken" ends the list, and "such as oyster" says which mushrooms.
        let listed = foods.prefix { !$0.contains("serve") && !$0.starts(with: ["to", "go"]) }.filter { $0.first != "such" }
            .reduce(into: [ArraySlice<String>]()) { kept, food in
                if kept.last.map({ isKind(of: $0, food) }) != true { kept.append(food) }
            }
        guard let first = listed.first, !isPacketSayingItsFoods(first), !isDish(first) else { return [] }
        let aisles = listed.map { categorize($0.joined(separator: " ")) }.filter { $0 != "Other" }
        guard aisles.count > 2, !aisles.allSatisfy(freshMeatAndFishAisles.contains) else { return [] }
        return listed.filter { !isPacketSayingItsFoods($0) && !isDish($0) }.compactMap(rawMeat)
    }

    /// The foods of "olive oil, garlic and prawns". Empty for fewer than three foods, as "salt, beef" may
    /// be one, and for what flavours a packet: "noodles, chicken and soy sauce flavour".
    private static func foodsListed(in line: String) -> [ArraySlice<String>] {
        // A bracket says what one food is: "olive oil (good with garlic and prawns)".
        let withoutBrackets = line.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: shortForStockOrSauce, with: "", options: .regularExpression)
        let parts = DietaryInference.withoutAnimalsNamingProducts(withoutNotes(withoutBrackets)).split { ",;".contains($0) }
            .map { IngredientWordMatcher.words(in: withSignsAsAnd(String($0))) }
        guard parts.count > 1 else { return [] }
        let foods = (parts.prefix(1) + parts.dropFirst().prefix { !isNoteInAList($0) })
            .flatMap { $0.split { flavourJoins.contains($0) || $0 == "or" } }
        guard foods.count > 2, foods.last?.last.map(["flavor", "flavored", "flavour", "flavoured"].contains) == false else { return [] }
        return foods
    }

    /// The "chicken, beef or" of "chicken, beef or vegetable stock", and the "fish or" of "fish or soy sauce", which are no meat.
    private static let shortForStockOrSauce = {
        let animal = "(?:beef|chicken|fish|lamb|pork|turkey|veg|vegetable)", sauce = "(?:fish|oyster|soy)"
        return #"\b(?:\#(animal),\s*)*\#(animal),?\s+or\s+(?=\w+\s+(?:bouillon|broth|stock)\b)|\b(?:\#(sauce),\s*)*\#(sauce),?\s+or\s+(?=\w+\s+sauce\b)"#
    }()

    /// Whether meat's name says which `food` this is, and is none itself: the "kidney" of "beans, kidney" and "chicken" of "stock, chicken".
    private static func isKind(of food: ArraySlice<String>, _ kind: ArraySlice<String>) -> Bool {
        let unmeasured = food.filter { $0.first?.isNumber != true }, said = unmeasured.joined(separator: " ")
        // "Noodles, chicken" and "tomatoes, beef" are as likely two foods.
        guard let last = unmeasured.last.map(EnglishPlural.singular), !["noodle", "tomato"].contains(last), rawMeat(kind) != nil,
              !freshMeatAndFishAisles.union(["Other"]).contains(categorize(said)) else { return false }
        // So is "stock, chicken", but "500ml stock, chicken" says which.
        return KindOfFood.named(said, as: kind.joined(separator: " ")) != nil
            || unmeasured.count < food.count && KindOfFood.isFood(kind.map(EnglishPlural.singular)) && KindOfFood.mayBeKind(Array(kind), of: unmeasured)
    }

    /// Where a list ends: "great with prawns, chicken and lamb", "served on rice" and "in chicken broth". "Mixed veg and prawns" goes on with it.
    private static func isNoteInAList(_ part: [String]) -> Bool {
        if let first = part.first, ["contains", "in", "on", "served"].contains(first) { return true }
        guard let with = part.firstIndex(where: flavourJoins.contains), ["w", "with"].contains(part[with]) else { return false }
        return categorize(part[..<with].joined(separator: " ")) == "Other"
    }

    private static func meatsBesideFlavour(in words: [String], isList: Bool = false) -> [(food: String, aisle: String)] {
        guard let join = words.firstIndex(where: flavourJoins.contains) else {
            // "Olive oil chicken" and "sea salt or salmon", but not "olive oil to fry chicken" or "honey on salmon", which say what it goes on.
            // Fewer words than the line has, or asking their aisle would ask this again without end.
            guard let food = foodAfterFlavour(words[...]), food.count < words.count, !words.contains(where: ["on", "over", "to"].contains),
                  let last = food.last, !namedForMeat.contains(EnglishPlural.singular(last)) else { return [] }
            return rawMeat(food).map { [$0] } ?? []
        }
        // "Ready to cook prawns" and "olive oil to taste and chicken" go on after their "to".
        let served = words.indices.first { $0 > join && (words[$0] == "serve" || words[$0] == "to" && ["go", "serve"].contains(words.dropFirst($0 + 1).first)) }
        let beside = words[join..<(served ?? words.endIndex)].split(whereSeparator: flavourJoins.contains)
        let afterFlavours = beside.map(foodAfterFlavour)
        guard afterFlavours.contains(where: { $0 != nil }) || isFlavourOfMeat(words[..<join]) else { return [] }
        let meats = zip(beside, afterFlavours).compactMap { rawMeat($1 ?? $0) }
        // "Prawns with soy sauce and lamb chops" keep as long as the prawns, as "prawns, garlic, olive oil" do. "Sardines with tomato sauce" are a tin.
        let first = isList || !meats.isEmpty ? rawMeat(words[..<join]) : nil
        guard !meats.isEmpty || first != nil,
              !(isList ? isPacketSayingItsFoods(words[..<join]) : isSoldWithItsFlavour(Array(words[..<join]), joinedBy: words[join])) else { return [] }
        return [first].compactMap(\.self) + meats
    }

    /// Whether a list says what's in the packet or jar it begins with: "tomato sauce, basil and beef", but not
    /// "ketchup, onions and beef burgers".
    private static func isPacketSayingItsFoods(_ food: ArraySlice<String>) -> Bool {
        guard let last = food.last.map(EnglishPlural.singular) else { return false }
        return soldReady.contains(last) || food.contains("instant") || isSauceSoldWithMeat(food)
    }

    private static func isDish(_ food: ArraySlice<String>) -> Bool {
        food.last.map { dishesSoldReady.contains(EnglishPlural.singular($0)) } == true || food.suffix(2) == ["pot", "noodle"]
    }

    private static func isSauceSoldWithMeat(_ food: ArraySlice<String>) -> Bool {
        food.last == "sauce" && food.dropLast().last.map(saucesSoldWithMeat.contains) == true
    }

    /// Singular. What a shop sells made, with the meat named before or after it: "chicken soup" and "ravioli, beef, tomato".
    private static let dishesSoldReady: Set<String> = ["bake", "bouillon", "cannelloni", "lasagna", "lasagne", "pasty", "pie", "pizza", "ramen", "ravioli", "soup", "stew", "tortellini"]

    private static func rawMeat(_ food: ArraySlice<String>) -> (food: String, aisle: String)? {
        // "Goose fat" is no goose, "beef mince 5% fat" is beef.
        let beforeFat = food.last == "fat" ? food.dropLast().last : nil
        // `ShelfLife` asks without the "5%".
        let saysHowLean = beforeFat == "mince" || beforeFat?.first?.isNumber == true
        guard let last = food.last, saysHowLean || !madeFromMeat.contains(last) else { return nil }
        return foodWithAisle(food).flatMap { freshMeatAndFishAisles.contains($0.aisle) ? $0 : nil }
    }

    /// The "cod fillets" of "olive oil cod fillets", "soy sauce on cod fillets" and "sea salt or cod fillets", empty for a flavour alone. nil when
    /// `part` begins with no flavour.
    private static func foodAfterFlavour(_ part: ArraySlice<String>) -> ArraySlice<String>? {
        let oil = part.lastIndex(of: "oil").map { $0 + 1 }
        // Few flavours' names are longer, and each length asks its aisle: a pasted page would take seconds.
        guard let end = oil ?? part.indices.prefix(6).map({ $0 + 1 }).last(where: { isFlavourOfMeat(part[..<$0]) }) else { return nil }
        // "Chicken paprika thighs" begins with its meat, where "duck fat" is no duck and "fish sauce" no fish.
        let flavour = part[..<end], food = part[end...].drop { ["on", "or"].contains($0) }
        let isItsSauce = saucesByName.contains(flavour.last ?? "") && (food.first == "for" || rawMeat(food) != nil)
        if oil == nil, end < part.endIndex, !isItsSauce, madeFromMeat.isDisjoint(with: flavour), namesMeat(flavour) { return part }
        // "Soy sauce for chicken" says what it goes on.
        return food.first == "for" ? [] : food
    }

    /// `isCupboardFlavour`, and any sauce or paste: the "fish sauce" of "noodles with fish sauce and prawns". Not the meat in one: "chicken in oyster sauce".
    private static func isFlavourOfMeat(_ words: ArraySlice<String>) -> Bool {
        if words.count > 1, let last = words.last, saucesByName.contains(last),
           words.firstIndex(of: "in").map({ !namesMeat(words[..<$0]) }) ?? true { return true }
        return isCupboardFlavour(Array(words))
    }

    private static func namesMeat(_ words: ArraySlice<String>) -> Bool {
        words.compactMap(aisleOfMeat).contains(where: freshMeatAndFishAisles.contains)
    }

    private static let saucesByName: Set<String> = ["paste", "pastes", "sauce", "sauces"]
    /// What comes before "sauce" in a jar that may have its meat in it: "tomato sauce and beef".
    private static let saucesSoldWithMeat: Set<String> = ["bolognese", "curry", "pasta", "pizza", "tomato"]

    /// Whether the food before the join is bought ready with its oil or sauce, and any meat in it: a jar of "tomato sauce with olive oil and beef".
    private static func isSoldWithItsFlavour(_ named: [String], joinedBy join: String) -> Bool {
        let food = Array(named.reversed().drop(while: isHowItsPrepared).reversed())
        guard let last = food.last.map(EnglishPlural.singular) else { return false }
        // Their own aisles are the spice's and the jar's.
        if ["olive", "pepper"].contains(last) { return false }
        let aisle = categorize(food.joined(separator: " "))
        // A "mushroom mix" is vegetables.
        if ["Herbs & Fresh Spices", "Produce"].contains(aisle) { return false }
        // "Soy sauce with salmon" are two foods, "chilli oil with crispy prawns" one.
        if ["Canned & Jarred", "Oils & Fats", "Sauces & Condiments"].contains(aisle) {
            return !isFlavourOfMeat(food[...]) || isSauceSoldWithMeat(food[...])
                || last == "oil" && food.contains("chili") && ["w", "with"].contains(join)
        }
        return soldReady.contains(last) || food.contains("instant")
    }

    /// Singular. What ends the name of a food that comes in a jar or packet, and has no aisle that says so.
    private static let soldReady: Set<String> = ["cracker", "crisp", "dip", "dressing", "granule", "gravy", "marinade", "pretzel", "salsa", "vinaigrette"]

    /// What ends the name of a food that keeps, though a meat or fish begins it: "goose fat", "chicken rub", "prawn crackers".
    private static let madeFromMeat: Set<String> = ["crackers", "crisps", "dripping", "drippings", "extract", "fat", "flavor", "flavour", "floss", "granules", "grease", "jam", "jerky", "rub", "scratchings", "spice", "suet"]

    /// The meat and fish a vegetable is stuffed with, each with its aisle: the "beef mince" of "romano peppers, stuffed with beef mince and rice".
    static func meatsStuffed(in line: String) -> [(food: String, aisle: String)] {
        foodsStuffed(in: line).filter { freshMeatAndFishAisles.contains($0.aisle) }
    }

    private static func foodsStuffed(in line: String) -> [(food: String, aisle: String)] {
        let parts = withSignsAsNotes(DietaryInference.withoutAnimalsNamingProducts(line)).split { ",;()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard let stuffed = parts.firstIndex(where: { !stuffedWords.isDisjoint(with: $0) }),
              let word = parts[stuffed].firstIndex(where: stuffedWords.contains),
              wordsBeforeStuffingLater.isDisjoint(with: parts[stuffed][..<word]) else { return [] }
        // "Chicken-stuffed" says it before, where the first part names the vegetable.
        let before = stuffed == 0 ? [] : Array(parts[stuffed][..<word])
        let notes = [before, Array(parts[stuffed][(word + 1)...])] + parts[(stuffed + 1)...].filter { !["for", "serve", "served", "to"].contains($0.first) }
        // Food by food, because "oyster mushrooms" and "fish sauce" are no meat or fish.
        return notes.flatMap { $0.split { ["and", "in", "or", "plus", "with"].contains($0) } }.compactMap(foodWithAisle)
    }

    /// nil for food that says it isn't meat. Asked of each food, because "chicken and vegetables" is chicken where "vegetable mince" isn't meat.
    private static func foodWithAisle(_ food: ArraySlice<String>) -> (food: String, aisle: String)? {
        guard !(notMeatWords + ["lentil", "no", "soya", "tofu", "without"]).contains(where: { IngredientWordMatcher.matches(textWords: Array(food), keyword: $0) }) else { return nil }
        let named = food.joined(separator: " "), aisle = categorize(named)
        return (named, aisle == "Other" ? food.last.flatMap(aisleOfMeat) ?? aisle : aisle)
    }

    /// "Peppers, stuffed with rice", "peppers, to be stuffed" and "peppers, for stuffing" are the vegetable, where "peppers" alone are the spice.
    private static func namesPeppersToStuff(_ line: String) -> Bool {
        let words = IngredientWordMatcher.words(in: line)
        guard let peppers = words.firstIndex(of: "peppers"), wordsBeforePeppersNotStuffed.isDisjoint(with: words[..<peppers]),
              !longLifePacks.contains(where: { IngredientWordMatcher.matches(textWords: words, keyword: $0) }),
              !saysDriedChilli(Array(words[...peppers]), in: line) else { return false }
        let after = words[(peppers + 1)...].filter { $0 != "the" }
        // "Peppers, to serve with stuffed chicken" doesn't say they are.
        return stuffedWords.contains(after.first ?? "") || zip(after, after.dropFirst()).contains {
            $0 != "with" && stuffedWords.contains($1)
                || $0 == "to" && ["fill", "stuff"].contains($1) || $0 == "for" && ["filling", "stuffing"].contains($1)
        }
    }

    /// Peppercorns and ground spices, and another food the peppers are with: "salt and peppers, for the stuffing".
    private static let wordsBeforePeppersNotStuffed: Set<String> = [
        "black", "cayenne", "crushed", "pink", "sichuan", "szechuan", "white", "and", "or", "with",
    ]

    /// The "carrots" of "carrots with honey and olive oil", which the honey's or oil's months aren't for, and any produce beside them. nil when they're with more than
    /// produce and what flavours it ("with chicken"), in a jar, or the line is another food's name ("sweet pepper and honey sauce").
    static func produceFlavoured(in line: String) -> (foods: [String], isPepper: Bool)? {
        let words = IngredientWordMatcher.words(in: withSignsAsAnd(line))
        guard let join = words.firstIndex(where: flavourJoins.contains) else { return nil }
        // "Tomatoes, halved, with olive oil" and "romano peppers brushed with oil".
        let produce = Array(words[..<join].reversed().drop(while: isHowItsPrepared).reversed())
        // "Romano peppers, sliced, drizzled with olive oil" names one.
        let flavours = words[join...].split(whereSeparator: flavourJoins.contains).map(Array.init).filter { !$0.allSatisfy(isHowItsPrepared) }
        guard let last = produce.last, flavours.contains(where: isCupboardFlavour),
              // "Chilli and salt" names a seasoning, "chillies and salt" two foods. A comma reads as "and": "aubergine, with olive oil".
              words[join] != "and" || EnglishPlural.singular(last) != last || ["w", "with"].contains(words.dropFirst(join + 1).first),
              let named = mostSpecificMatch(in: produce), lastWord(of: named.keyword) == EnglishPlural.singular(last),
              !longLifePacks.contains(where: { IngredientWordMatcher.matches(textWords: words, keyword: $0) }),
              flavours.allSatisfy({ isCupboardFlavour($0) || ["Herbs & Fresh Spices", "Produce"].contains(matchNamedLast(in: $0)?.category) }) else { return nil }
        let food = produce.joined(separator: " "), aisle = categorize(food)
        // Piquillos alone are the jar, and with honey they're a dish.
        let isPepper = lastWord(of: named.keyword) == "pepper" || freshChillies.contains(named.keyword) || peppersByNameAlone.contains(named.keyword)
        guard aisle == "Produce" && Set(["dried", "sundried"]).isDisjoint(with: produce) || aisle == "Canned & Jarred" && isPepper && !produce.contains("pickled") else { return nil }
        return ([food] + flavours.filter { !isCupboardFlavour($0) }.map { $0.joined(separator: " ") }, isPepper)
    }

    private static let flavourJoins: Set<String> = ["and", "plus", "w", "with"]

    private static func isHowItsPrepared(_ word: String) -> Bool {
        sweeteningWords.contains(word) || IngredientDescriptors.cuts.contains(word) || ["brushed", "halved", "peeled", "quartered", "trimmed"].contains(word)
    }

    /// Asked of the last word, because "olive oil dressing" and "honey sauce" are more than the oil or honey.
    private static func isCupboardFlavour(_ words: [String]) -> Bool {
        guard let last = words.last else { return false }
        // "Sea salt flakes" are salt.
        let named = last == "flakes" && words.count > 1 ? [words, words.dropLast()] : [words]
        return otherSweeteners.contains(last) || last == "vinegar" || words.suffix(2) == ["soy", "sauce"] || named.contains {
            matchNamedLast(in: $0).map { ["Dried Spices & Seasonings", "Oils & Fats", "Sweeteners"].contains($0.category) } == true
        }
    }

    private static let stuffedWords: Set<String> = ["filled", "stuffed"]
    /// "To be stuffed", "not stuffed" and "with stuffed chicken".
    private static let wordsBeforeStuffingLater: Set<String> = ["be", "can", "for", "not", "to", "will", "with"]

    private static func withSignsAsNotes(_ line: String) -> String {
        line.replacingOccurrences(of: SoldInTins.andSigns + #"|\s[-–—]\s"#, with: ", ", options: .regularExpression)
    }

    private static func aisleOfMeat(_ word: String) -> String? {
        let singular = EnglishPlural.singular(word)
        guard fishWithNoAisle.contains(singular) else { return mostSpecificCategory(in: [word]) }
        return ["meat", "tongue"].contains(singular) ? "Meat" : "Seafood"
    }

    /// "To serve with chicken", "drained" and "1 jar", but not "for 1 hour", which is the cook pickling it.
    private static func keepsItAJar(_ note: [String]) -> Bool {
        guard !saysItWontKeep(note) else { return false }
        return ["to", "for"].contains(note.first) || note.allSatisfy { SoldPickled.noteWords.contains($0) || isAmount($0) }
    }

    /// Singular. Anywhere on the line: "drained, if leftover", "if you make your own", "to keep chilled".
    private static let wordsEndingAJar: Set<String> = [
        "ahead", "chilled", "fresh", "freshly", "fridge", "left", "leftover", "made", "open", "opened", "own", "refrigerate", "refrigerated", "yesterday",
    ]
    /// Beside "pickled", with `wordsEndingAJar`: "homemade", "home-made", "my own", "mum's" and "quick".
    private static let wordsOfTheCook: Set<String> = ["home", "homemade", "mum", "my", "our", "quick", "s"]
    /// Singular. "Mom's", "nans". Only these, as "Sainsbury's pickled peppers" are the shop's.
    private static let familyCooks: Set<String> = [
        "auntie", "dad", "gran", "grandad", "grandma", "grandpa", "granny", "mom", "mother", "mum", "mummy", "nan", "nana", "nanna", "nonna",
    ]
    /// What comes after is for the food before: "rice with homemade pickled peppers".
    private static let wordsBeforeAnotherFood: Set<String> = ["for", "in", "on", "over", "to", "with"]
    /// Aisles whose food has days to go already, or is frozen.
    private static let aislesKeptForDays = freshFoodInPackingAisles.subtracting(["Legumes & Pulses"]).union(["Frozen"])
    /// Singular. Before "pickled" too, once the line says it's the cook's.
    private static let wordsBeforeTheCooks: Set<String> = ["cup", "spicy", "tablespoon", "tbsp", "teaspoon", "tsp"]
    private static let pickleTimes: Set<String> = ["minute", "min", "mins", "hour", "h", "hr", "hrs", "day", "night", "overnight", "week", "month"]

    private static func isAmount(_ word: String) -> Bool {
        let unit = EnglishPlural.singular(word)
        return word.first?.isNumber == true || soldByWords.contains(unit) || ["jar", "of"].contains(unit)
    }

    /// "Pickled herring on samphire" and "pickled cockles with onions" spoil as the fish does, so no word may name meat or fish,
    /// and each food joined must be one sold pickled. "Pickled red and green peppers" joins two colours.
    private static func joinsOnlyVegetables(_ words: ArraySlice<String>) -> Bool {
        guard !words.contains(where: {
            freshMeatAndFishAisles.contains(mostSpecificCategory(in: [$0]) ?? "") || fishWithNoAisle.contains(EnglishPlural.singular($0))
        }) else { return false }
        return words.split(whereSeparator: foodJoiners.contains).dropLast().allSatisfy(isSoldPickled)
    }

    private static func isSoldPickled(_ food: ArraySlice<String>) -> Bool {
        guard let last = food.last else { return true }
        return wordsBeforePickled.contains(last) || wordsJoinedInAJar.contains(EnglishPlural.singular(last))
            || pickledFoods.contains(EnglishPlural.singular(last))
            || ["Produce", "Herbs & Fresh Spices", "Dried Spices & Seasonings"].contains(mostSpecificCategory(in: Array(food)))
    }

    private static let foodJoiners: Set<String> = ["and", "in", "on", "or", "over", "plus", "with"]

    /// "Pickled onions, homemade" are the cook's own, which keep for days.
    private static func saysHomemade(_ line: String) -> Bool {
        line.range(of: #"(?<!\bnot )\bhome[\s-]?made\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func lastWord(of keyword: String) -> String {
        IngredientWordMatcher.words(in: keyword).last ?? keyword
    }

    private static let wordsBeforePickled: Set<String> = [
        "arabic", "red", "white", "green", "yellow", "small", "large", "baby", "whole", "sliced", "chopped", "diced",
        "drained", "japanese", "korean", "mixed", "sweet", "chinese", "indian", "polish", "turkish",
    ]
    /// Singular. What a note after "pickled onions" may say of the jar: how it's cut, what it comes in, where it's from. "Homemade" is
    /// here for "not homemade"; `saysHomemade` reads the rest.
    private static let jarNoteWords: Set<String> = [
        "cut", "into", "ring", "round", "strip", "half", "halved", "quartered", "shredded", "julienned", "thin", "lengthway", "lengthwise",
        "peeled", "deseeded", "drained", "undrained", "divided", "patted", "dry", "about", "as", "needed", "garnish", "extra", "more",
        "or", "plus", "with", "in", "from", "a", "the", "their", "brine", "vinegar", "liquid", "juice", "cup", "tbsp", "tsp", "tablespoon", "teaspoon",
        "caper", "gherkin", "cornichon", "jarred", "unopened", "shop", "store", "bought", "not", "homemade",
    ]
    /// Singular. What else may stand before "and" in a jar: "olives and onions", "hot and sour cucumbers".
    private static let wordsJoinedInAJar: Set<String> = ["caper", "hot", "olive", "purple", "silverskin", "sour", "spicy"]
    /// Singular. Fish and meat no keyword knows.
    private static let fishWithNoAisle: Set<String> = ["cockle", "eel", "meat", "rollmop", "tongue", "whelk", "winkle"]
    /// Vegetables sold pickled that no fresh keyword knows, and peppers, whose plain name is the spice.
    private static let pickledFoods: Set<String> = ["gherkin", "cornichon", "samphire", "vegetable", "pepper"]

    /// "Tuna in spring water" and "anchovy fillets in olive oil" are a tin or a jar without saying so. Every list is closed,
    /// because a tin keeps a year: "tuna steaks", "smoked mackerel", "salmon in olive oil" and "sardines in water, fresh" don't.
    static func isTinnedFish(_ line: String) -> Bool { tinnedFish(in: line) != nil }

    /// Aisles of fresh meat and fish, which keep for days whatever they're sold in.
    static let freshMeatAndFishAisles: Set<String> = ["Meat", "Poultry", "Seafood"]

    /// Aisles `freshFoodInPacking` can answer: the meat and fish, and those of eggs, soft cheese, tofu and the vegetables or bread before them.
    static let freshFoodInPackingAisles = freshMeatAndFishAisles.union(["Bakery", "Dairy & Eggs", "Legumes & Pulses", "Produce", "Vegetables", "Fruits", "Herbs & Fresh Spices"])

    /// The "cod" of "cod in hot sauce" or "cod with hot sauce" and its aisle: what fresh meat or fish comes in or with isn't
    /// what's bought, and a sauce's year isn't how long it keeps. nil for a bake ("steak in ale pie"), and for a line that says
    /// it's a jar, or names a dish sold in tins.
    static func freshFoodInPacking(_ line: String) -> (food: [String], aisle: String, isJoined: Bool)? {
        func words(_ text: String) -> [String] {
            IngredientWordMatcher.words(in: text.replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression))
        }
        let lineWords = words(line), foodWords = words(foodClause(of: line))
        func says(_ keywords: [String], in words: [String]) -> Bool {
            keywords.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
        }
        guard let last = foodWords.last, !namesBake(last), !isTinnedBeans(foodWords),
              // A jar in oil is still the fish or meat, never one of the oils.
              last == "oil" || !says(longLifePacks, in: lineWords) else { return nil }
        // The last "in", so "bone in chicken in hot sauce" keeps its chicken; then the first "with" or "and" that has fresh
        // food before it, so "salt and pepper chicken with hot sauce" does.
        let joins = foodWords.indices.filter { ["with", "and"].contains(foodWords[$0]) }
        for end in [foodWords.lastIndex(of: "in")].compactMap({ $0 }) + joins {
            let food = Array(foodWords[..<end])
            guard let aisle = mostSpecificCategory(in: food)
                    ?? (foodWords[end] == "and" && isHalfAName(food) ? nil : meatNamedLastAisle(food, in: food)),
                  freshMeatAndFishAisles.contains(aisle) else { continue }
            // "Sardines with tomato sauce" is as likely the tin.
            if foodWords[end] == "with", namesTinnedFish((food, Array(foodWords[(end + 1)...]))) { return nil }
            guard foodWords[end] != "in" else { return (food, aisle, false) }
            // "Ham and chicken with hot sauce" is chicken too, which keeps less long than ham.
            let together = ([foodWords.count] + joins.reversed()).lazy
                .compactMap { mostSpecificCategory(in: Array(foodWords[..<$0])) }
                .first { freshMeatAndFishAisles.contains($0) }
            return (food, together ?? aisle, true)
        }
        // Asked before the aisles are searched, because that's slow and few names have one.
        guard foodWords.indices.contains(where: { endsChilledFood($0, in: foodWords) }) else { return nil }
        return chilledFoodInPacking(foodWords) ?? foodBeforeChilled(foodWords) ?? flavouredChilledFood(foodWords)
    }

    /// The "spinach" of "spinach and paneer in curry sauce", in its own aisle, as "spinach and paneer" is. Both foods are
    /// returned, because either may keep less long. A grain ("rice", "pasta", "flour") goes with the cheese or eggs, as "rice and paneer" does.
    private static func foodBeforeChilled(_ words: [String]) -> (food: [String], aisle: String, isJoined: Bool)? {
        guard let and = words.indices.first(where: { isAndAfterFood($0, in: words) }), !isSoldToKeep(Array(words[..<and])), let last = words[..<and].last,
              let first = mostSpecificMatch(in: Array(words[..<and])),
              freshAisles.contains(first.category) || first.category == "Grains & Pasta",
              // "Tomato ketchup" and "garlic granules" aren't the vegetable.
              last == "leaves" || IngredientWordMatcher.matches(textWords: [last], keyword: lastWord(of: first.keyword)),
              let chilled = chilledFoodInPacking(Array(words[(and + 1)...])) else { return nil }
        guard freshAisles.contains(first.category) else { return chilled }
        return ([first.keyword] + chilled.food, first.category, true)
    }

    /// The "halloumi" of "honey halloumi", "salt and pepper halloumi with chilli sauce" or "Honey & Co halloumi with walnuts": what's
    /// before the cheese or eggs is a flavour or a brand, unless a joining word says it's a food of its own ("tomato ketchup and eggs",
    /// "noodles without egg").
    private static func flavouredChilledFood(_ words: [String]) -> (food: [String], aisle: String, isJoined: Bool)? {
        // Each in turn, because a cheese may be the flavour too: "honey cheddar and scrambled eggs".
        words.indices.lazy.filter { endsChilledFood($0, in: words) }
            .compactMap { flavouredChilledFood(words, at: words[$0] == "cheese" ? $0 - 1 : $0) }.first
    }

    private static func flavouredChilledFood(_ words: [String], at chilled: Int) -> (food: [String], aisle: String, isJoined: Bool)? {
        let before = Array(words[..<chilled])
        // Only as the last word: "honey or black pepper halloumi" and "made without wheat scotch eggs" are still the cheese and eggs.
        guard let last = before.last, last != "and", before.contains("and") || !["or", "without"].contains(last),
              !before.contains("in"), !before.contains("with"), !isSoldToKeep(before) else { return nil }
        // "Tomato and basil brie with walnuts" files as fresh food anyway, with a date as short.
        if words.last != "sauce", words.last != "paste",
           let aisle = mostSpecificCategory(in: words), freshAisles.contains(aisle) { return nil }
        let named = Array(words[chilled...])
        guard named.contains(where: ["in", "with", "and"].contains) else {
            // Tofu is dated by `foodsBesideChilledTofu` in any aisle.
            guard let match = chilledFoodNamed(named), match.keyword != "tofu" else { return nil }
            // "Grated" and "vegan" are no flavour, and the whole name has the better date.
            if keepingCheeses.contains(match.keyword), mostSpecificMatch(in: before) == nil { return nil }
            return ([match.keyword], match.category, true)
        }
        return chilledFoodInPacking(named)
    }

    /// The "egg" of "egg whites" or "mozzarella" of "mozzarella cheese balls"; nil for "egg noodles" and "dried egg".
    private static func chilledFoodNamed(_ words: [String]) -> (keyword: String, category: String, words: [String])? {
        // "Mozzarella cheese" is mozzarella, though "cheese" would win, and "halloumi steaks" aren't meat. The "x" is that of "2 x 200g".
        let food = words.indices.filter { index in
            let word = words[index]
            return !word.contains(where: \.isNumber) && !["steak", "steaks", "x"].contains(word)
                && (word != "cheese" || endsChilledFood(index, in: words))
        }.map { words[$0] }
        guard !isSoldToKeep(food), let match = mostSpecificMatch(in: food), chilledFoods.contains(match.keyword),
              let named = food.indices.last(where: { endsChilledFood($0, in: food) }),
              // A cut or a cooking word last says the rest is a flavour: "halloumi popcorn bites", "mozzarella pesto marinated".
              food.last.map(isCookedOrCut) == true || !food[(named + 1)...].contains(where: {
                  namesCupboardFood($0) || (keepingCheeses.contains(match.keyword) && cheeseSnackWords.contains(EnglishPlural.singular($0)))
              }) else { return nil }
        return (match.keyword, match.category, food)
    }

    /// Whether the word at `index` ends a chilled food's name: "halloumi", "eggs", or the "cheese" of "cream cheese".
    private static func endsChilledFood(_ index: Int, in words: [String]) -> Bool {
        chilledFoods.contains(words[index])
            || (words[index] == "cheese" && index > 0 && chilledFoods.contains("\(EnglishPlural.singular(words[index - 1])) cheese"))
    }

    /// The "rice" of "egg fried rice" or the "dressing" of "feta dressing". What isn't one is read as a cut, a size or a pack
    /// ("kebabs", "family size"), so a word on no list gives the cheese's or eggs' short date.
    private static func namesCupboardFood(_ word: String) -> Bool {
        if !namedAfterChilledWords.isDisjoint(with: [word, EnglishPlural.singular(word)]) { return true }
        guard let aisle = mostSpecificCategory(in: [word]) else { return false }
        return cupboardAisles.contains(aisle) || dryFoodAisles.contains(aisle)
    }

    /// Whether the "and" at `index` joins a food to another. In "M&S brie" or "free range & organic eggs" no
    /// food comes before it, so the cheese or eggs after it are read. A word no keyword knows ("crackers") only makes the date shorter.
    private static func isAndAfterFood(_ index: Int, in words: [String]) -> Bool {
        words[index] == "and" && mostSpecificMatch(in: Array(words[..<index])) != nil
    }

    /// The "tofu" of "tofu in black bean sauce": eggs, soft cheese and tofu keep for days or weeks, so a cupboard food they come
    /// in or with never answers for them. nil when the line files as fresh food anyway ("tofu with garlic sauce and prawns").
    private static func chilledFoodInPacking(_ words: [String]) -> (food: [String], aisle: String, isJoined: Bool)? {
        guard let end = words.indices.first(where: { ["in", "with"].contains(words[$0]) || isAndAfterFood($0, in: words) }) else { return nil }
        guard let match = chilledFoodNamed(Array(words[..<end])), let last = match.words.last else { return nil }
        var packing = Array(words[(end + 1)...])
        // Plain "feta in olive oil" files with the oils, where it already gets three days.
        if words[end] == "in", packing.last == "oil", match.words == ["feta"] { return nil }
        // "Ricotta & tomato sauce" is as likely the jar, but "ricotta and spinach in tomato sauce" isn't.
        if words[end] == "and", packing.last == "sauce", !packing.contains("in"), !packing.contains("with"),
           pastaSauceCheeses.contains(match.keyword) { return nil }
        let aisles = match.keyword == "tofu" ? cupboardAisles : cupboardAisles.union(dryFoodAisles)
        // "Eggs and black bean sauce" is both: a sauce named after them would say "egg".
        let isEggsAndSauce = ["eggs", "yolks", "whites"].contains(last) && (packing.contains("sauce") || packing.contains("paste"))
        if words[end] == "and", !isEggsAndSauce, !isPlainFood(packing, from: aisles) {
            // "Mozzarella & tomato pasta sauce" is the sauce, but "tofu and mushrooms in black bean sauce" isn't.
            guard let opener = packing.firstIndex(where: { ["in", "with"].contains($0) }) else { return nil }
            packing.removeFirst(opener + 1)
        }
        // The "egg" of "egg & tomato sauce" is half a name.
        guard words[end] != "and" || last != "egg", isCupboardFood(packing, from: aisles) else { return nil }
        if packing.last != "sauce", packing.last != "paste",
           let aisle = mostSpecificCategory(in: words), freshAisles.contains(aisle) { return nil }
        return ([match.keyword], match.category, true)
    }

    /// The "spinach" of "smoked tofu with spinach"; empty for tofu alone. nil without tofu, or when the tofu is sold to keep
    /// ("dried tofu", "smoked tofu (jar)") or the line is a mix made for it ("tofu seasoning").
    static func foodsBesideChilledTofu(_ line: String) -> [String]? {
        let signs = line.replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression)
        let words = IngredientWordMatcher.words(in: signs).filter { !$0.contains(where: \.isNumber) }
        let parts = words.split { ["in", "with", "and", "or"].contains($0) }.map(Array.init)
        guard let tofu = parts.firstIndex(where: { $0.contains("tofu") }) else { return nil }
        func saysPack(_ words: [String]) -> Bool {
            longLifePacks.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
        }
        let named = parts[tofu]
        // A pack named last is the tofu's ("smoked tofu in soy sauce (jar)"); one before that is another food's ("and a can of beans").
        let endsWithPack = saysPack(words.suffix(1)) || words.suffix(2) == ["long", "life"]
        guard !isSoldToKeep(named), !saysTinnedTofu(signs), !saysPack(named), !endsWithPack,
              !mixWords.contains(named.last ?? "") else { return nil }
        // The "cubes" of "tofu in cubes" is no food, and would get fresh food's three days.
        return parts.indices.filter { $0 != tofu && mostSpecificMatch(in: parts[$0]) != nil }.map { parts[$0].joined(separator: " ") }
    }

    /// "Tinned smoked tofu" and "tofu, tinned", but not "tofu, tinned chickpeas" or "tinned beans and tofu", where the tin is
    /// another food's.
    private static func saysTinnedTofu(_ line: String) -> Bool {
        line.split { ",()".contains($0) }
            .flatMap { IngredientWordMatcher.words(in: String($0)).split { ["in", "with", "and"].contains($0) } }
            .contains { phrase in
                // "Canned or jarred" is the tofu's pack, but the "canned" of "canned or cooked chickpeas" is the chickpeas'.
                let choices = phrase.split(separator: "or")
                return (!choices.isEmpty && choices.allSatisfy(tinnedWords.isSuperset))
                    || choices.contains { $0.contains("tofu") && !tinnedWords.isDisjoint(with: $0) }
            }
    }

    /// Whether tofu is the food, whatever aisle its flavour picks: "sesame tofu strips" and "rice noodles and tofu", but not "tofu
    /// sauce", "stir fry sauce for tofu" or "tofu & sesame dressing". The words listed are the cupboard foods, not tofu's cuts, so
    /// one nobody thought of gives a date that's too short, never too long.
    static func namesTofu(_ line: String) -> Bool {
        guard line.contains("tofu") else { return false }
        let signs = foodClause(of: line).replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression)
        let words = IngredientWordMatcher.words(in: signs).filter { !$0.contains(where: \.isNumber) }
        guard let tofu = words.firstIndex(of: "tofu") else { return false }
        let named = words[(tofu + 1)...].prefix { !["in", "with"].contains($0) }
        return !named.prefix { !["and", "or"].contains($0) }.contains { !namedAfterTofuWords.isDisjoint(with: [$0, EnglishPlural.singular($0)]) }
            && !mixWords.contains(named.last ?? "") && named.last != "dressing"
    }

    /// The "bites" of "halloumi bites" or the "poached" of "eggs poached in tomato sauce". `isSoldToKeep` is asked first, for "dried".
    private static func isCookedOrCut(_ word: String) -> Bool {
        word.hasSuffix("ed") || word == "torn" || chilledFoodCuts.contains(EnglishPlural.singular(word))
    }

    private static func isSoldToKeep(_ food: [String]) -> Bool {
        !soldToKeepWords.isDisjoint(with: food) || food.joined(separator: " ").contains("shelf stable")
    }

    private static let tinnedWords: Set<String> = ["canned", "jarred", "tinned"]
    private static let mixWords: Set<String> = ["marinade", "mix", "seasoning"]
    /// Cupboard foods flavoured with tofu, or made for it. "Crisps" and "chips" only, since "honey tofu, extra crisp" is tofu.
    private static let namedAfterTofuWords = mixWords.union([
        "broth", "chips", "coating", "cracker", "crisps", "dressing", "glaze", "paste", "rub", "sauce", "soup", "stock",
    ])

    /// "Soy sauce", "pesto" or "walnuts" with nothing more to its name.
    private static func isPlainFood(_ words: [String], from aisles: Set<String>) -> Bool {
        guard let match = mostSpecificMatch(in: words) else { return false }
        guard aisles.contains(match.category) else { return false }
        // "Smoked almonds" and "cashew nuts" are still the nuts and seeds; "lentil soup" isn't lentils.
        let namesDryFood = dryFoodAisles.contains(match.category)
            && (dryFoodForms.contains(words.last ?? "") || IngredientWordMatcher.matches(textWords: words.suffix(1), keyword: lastWord(of: match.keyword)))
        return match.length == words.count || namesDryFood
    }

    /// "Black bean sauce" is a sauce, though its beans would win.
    private static func isCupboardFood(_ words: [String], from aisles: Set<String>) -> Bool {
        guard !words.contains("sauce"), !words.contains("paste"), let aisle = mostSpecificCategory(in: words) else { return true }
        return aisles.contains(aisle)
    }

    private static let chilledFoods: Set<String> = keepingCheeses.union([
        "brie", "burrata", "camembert", "egg", "eggs", "egg white", "egg yolk", "feta", "halloumi", "mascarpone", "mozzarella", "paneer",
        "ricotta", "tofu",
    ])
    /// Cheeses that flavour snacks and sauces, and whose plain name ("grated parmesan", "vegan cheddar") already has a date.
    private static let keepingCheeses: Set<String> = [
        "cheddar", "cottage cheese", "cream cheese", "fontina", "goat cheese", "gorgonzola", "gouda", "gruyère", "havarti", "labneh",
        "parmesan", "pecorino", "provolone", "roquefort", "stilton",
    ]
    private static let pastaSauceCheeses = keepingCheeses.union(["mascarpone", "ricotta"])
    /// After a `keepingCheeses` cheese alone: "cheddar twists" are a snack, but "halloumi straws" are the cheese.
    private static let cheeseSnackWords: Set<String> = ["breadcrumb", "chip", "crostini", "curl", "nacho", "risotto", "savoury", "shortbread", "straw", "toast", "twist"]
    /// Not sizes or packs, which say nothing of the food: "egg noodles medium", "egg pasta 2 pack".
    private static let chilledFoodCuts: Set<String> = [
        "ball", "bite", "block", "burger", "chunk", "crumble", "cube", "fry", "pearl", "piece", "puff", "round", "skewer", "slice", "stick",
        "strip", "wedge", "wheel",
    ]
    /// Cupboard foods named after eggs or cheese that no keyword knows by themselves: "egg tagliatelle", "feta wafers". Not "chips",
    /// since "halloumi chips" are the cheese.
    private static let namedAfterChilledWords = namedAfterTofuWords.subtracting(["chips"]).union([
        "biscuit", "breadstick", "cannelloni", "crispbread", "crouton", "fettucine", "gravy", "kit", "lasagne", "masala", "nest", "oatcake",
        "pappardelle", "passata", "popcorn", "pretzel", "replacer", "spaetzle", "tagliatelle", "tagliolini", "vermicelli",
        "vinaigrette", "wafer",
    ])
    private static let soldToKeepWords: Set<String> = ["dried", "fermented", "pickled", "powder", "powdered", "preserved", "uht"]
    /// Aisles whose food keeps for days, so a line filed there already has a short date.
    private static let freshAisles = freshMeatAndFishAisles.union(["Bakery", "Herbs & Fresh Spices", "Produce"])
    /// Aisles of what a food comes in or with, whose dates run to months.
    private static let cupboardAisles: Set<String> = [
        "Beverages", "Canned & Jarred", "Dried Spices & Seasonings", "Oils & Fats", "Sauces & Condiments", "Sweeteners",
    ]
    /// The "walnuts" of "brie with walnuts" too. Not beside tofu, whose date `foodsBesideChilledTofu` already keeps short in any aisle.
    private static let dryFoodAisles: Set<String> = ["Baking Supplies", "Grains & Pasta", "Legumes & Pulses", "Nuts & Seeds"]
    private static let dryFoodForms: Set<String> = ["flakes", "halves", "nuts", "pieces", "seeds"]

    private static let longLifePacks = ["can", "tin", "jar", "pouch", "long life"]

    /// "Pork and beans in tomato sauce" is a tin; "cod in tomato sauce with baked beans" and "sausages with beans in white wine" aren't.
    private static func isTinnedBeans(_ words: [String]) -> Bool {
        guard let opener = words.lastIndex(of: "in") else { return false }
        let dish = Array(words[..<opener])
        return tinnedBeanDishes.contains { IngredientWordMatcher.matches(textWords: dish, keyword: $0) }
            || (words[opener...].contains("tomato") && sausageAndBeans.isSuperset(of: dish.map(EnglishPlural.singular)) && dish.count > 1)
    }

    private static let tinnedBeanDishes = ["baked bean", "beans and sausage", "pork and bean"]
    private static let sausageAndBeans: Set<String> = ["sausage", "bean", "and", "with"]

    private static func namesBake(_ word: String) -> Bool {
        (lastWordRules + categorizationRules).contains { aisle, keywords in
            aisle == "Bakery" && keywords.contains { IngredientWordMatcher.matches(textWords: [word], keyword: $0) }
        }
    }

    /// "Anchovy Fillets In Oil" for "anchovy fillets, packed in oil" or "oil-packed anchovy fillets"; nil for anything else.
    static func tinnedFishName(in line: String) -> String? {
        guard let tin = tinnedFish(in: line) else { return nil }
        let packing = tin.packing.filter { !["drained", "undrained", "rinsed"].contains($0) }
        // A buy name drops these, so "skinless sardines (in oil)" adds up with "skinless sardines in oil".
        let fish = tin.fish.filter { !["skinless", "boneless", "and"].contains($0) }
        return (fish + ["in"] + packing).joined(separator: " ").capitalized
    }

    /// "Tuna" for a buy name of "Tuna In Oil" whose line says the fish is fresh or cooked ("tuna in oil, chilled"); else nil.
    static func freshFishName(for buyName: String, in line: String) -> String? {
        guard let tin = tinnedFish(in: buyName), saysFreshOrCooked(line) else { return nil }
        return tin.fish.joined(separator: " ").capitalized
    }

    private static func saysFreshOrCooked(_ line: String) -> Bool {
        !freshOrCookedWords.isDisjoint(with: IngredientWordMatcher.words(in: line))
    }

    /// Read from the whole line, because its notes ("for frying", "if fresh") are cut before the fish is looked for.
    private static let freshOrCookedWords: Set<String> = [
        "fresh", "freshly", "raw", "chilled", "sushi", "sashimi", "smoked", "marinated", "cooked", "cooking", "fried", "frying",
        "seared", "searing", "grilled", "grilling", "roasted", "roasting", "baked", "baking", "poached", "poaching", "barbecued",
        "skin", "gutted", "steak", "steaks",
    ]

    private typealias FishTin = (fish: [String], packing: [String])

    private static func tinnedFish(in line: String) -> FishTin? {
        guard !saysFreshOrCooked(line) else { return nil }
        let written = line.lowercased().trimmed, unnoted = withoutNotes(written)
        var parts = unnoted.split { ",()".contains($0) }
            .map { withoutSize(IngredientWordMatcher.words(in: String($0))) }
        let tin: FishTin
        if let whole = parts.firstIndex(where: { splitAtPacking($0).map(namesTinnedFish) == true }),
           let split = splitAtPacking(parts[whole]) {
            tin = split
            parts.remove(at: whole)
        } else if unnoted == written, // "In olive oil for brushing" is the cook's oil.
                  let fish = parts.firstIndex(where: namesFishSoldInTins),
                  let note = parts.firstIndex(where: { splitAtPacking($0).map { $0.fish.isEmpty && namesPacking($0.packing) } == true }),
                  let split = splitAtPacking(parts[note]) {
            tin = (parts[fish], split.packing)
            for index in [fish, note].sorted(by: >) { parts.remove(at: index) }
        } else {
            return nil
        }
        let saysNothingElse = parts.joined().allSatisfy { word in
            tinnedFishNotes.contains(EnglishPlural.singular(word)) || word.contains(where: \.isNumber)
        }
        return saysNothingElse ? tin : nil
    }

    /// The fish and what it's packed in, for "tuna packed in oil" and "oil-packed tuna"; no fish for a note's "packed in oil".
    private static func splitAtPacking(_ words: [String]) -> FishTin? {
        if let opener = words.firstIndex(of: "in") {
            let named = words[..<opener]
            return (Array(named.last == "packed" ? named.dropLast() : named), Array(words[(opener + 1)...]))
        }
        guard let packed = words.firstIndex(of: "packed"), packed > 0, ["oil", "water", "brine"].contains(words[packed - 1]) else { return nil }
        let packing = words[..<packed].reversed().prefix(while: SoldInTins.packingWords.contains).reversed()
        return (Array(words[..<(packed - packing.count)] + words[(packed + 1)...]), Array(packing))
    }

    private static func namesTinnedFish(_ tin: FishTin) -> Bool {
        namesFishSoldInTins(tin.fish) && namesPacking(tin.packing)
    }

    private static func namesFishSoldInTins(_ words: [String]) -> Bool {
        let named = words.map(EnglishPlural.singular)
        guard let fish = named.firstIndex(where: tinnedFish.contains) else { return false }
        return wordsBeforeTinnedFish.isSuperset(of: named[..<fish]) && tinnedFishCuts.isSuperset(of: named[(fish + 1)...])
    }

    private static func namesPacking(_ words: [String]) -> Bool {
        // "Hot tomato sauce" is still the tin's own; "hot oil" is the cook's pan.
        let known = words.contains("tomato") && words.contains("sauce") ? SoldInTins.packingWords.union(tomatoSauceWords) : SoldInTins.packingWords
        return known.isSuperset(of: words)
            && fishPacking.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
    }

    /// "tuna" for "145g tuna" and "5.3 oz tuna". A length stays, because "2cm tuna chunks" are cut from fresh fish.
    private static func withoutSize(_ words: [String]) -> [String] {
        let unsized = words.drop { $0.allSatisfy(\.isNumber) }
        guard let first = unsized.first else { return words }
        let unit = String(first.drop(while: \.isNumber))
        let hasNumber = unsized.count < words.count || unit != first
        return hasNumber && weightUnits.contains(EnglishPlural.singular(unit)) ? Array(unsized.dropFirst()) : words
    }

    private static let weightUnits: Set<String> = ["g", "gram", "kg", "oz", "ounce", "lb"]

    /// Not herring, which is as often sold chilled in brine.
    private static let tinnedFish: Set<String> = ["anchovy", "kipper", "mackerel", "pilchard", "sardine", "sprat", "tuna"]
    /// Not "white": white anchovies are sold chilled.
    private static let wordsBeforeTinnedFish: Set<String> = [
        "albacore", "skipjack", "yellowfin", "light", "solid", "chunk", "skinless", "boneless", "and",
    ]
    /// Not "steak": tuna steaks are as often fresh.
    private static let tinnedFishCuts: Set<String> = ["chunk", "fillet", "flake", "piece"]
    /// One of these has to be there: "in sauce" or "in extra light" names no packing.
    private static let fishPacking = ["oil", "water", "brine", "juice", "tomato sauce"]
    private static let tomatoSauceWords: Set<String> = ["a", "hot", "spicy", "rich", "chilli", "chili", "basil", "with"]
    /// All a line may say beside the fish, with its size: "(135g cans), drained".
    private static let tinnedFishNotes: Set<String> = [
        "can", "tin", "jar", "g", "oz", "drained", "undrained", "rinsed", "flaked", "finely", "roughly", "chopped", "minced", "mashed", "and", "about",
    ]

    /// `categorize`, but food counted in tins is Canned & Jarred: a recipe line keeps "can" in its unit, not its name.
    static func categorize(_ itemName: String, unit: String) -> String {
        guard RecipeShoppingList.canonicalUnitKey(unit) == "can" else { return categorize(itemName) }
        // Read before the cut below, which would drop it: "raspberries in syrup, frozen".
        if categorize(itemName) == "Frozen" { return "Frozen" }
        let food = foodInTin(itemName.lowercased())
        if namesCannedDrink(food) { return "Beverages" }
        if namesTinnedDish(IngredientWordMatcher.words(in: food)) { return "Canned & Jarred" }
        let aisle = categorize(food.isEmpty ? itemName : food)
        return aislesKeptInTins.contains(aisle) ? aisle : "Canned & Jarred"
    }

    /// The food without its size or what it's packed in, neither of which is the food: "(400g) tuna in olive oil" → "tuna",
    /// "tomatoes and their juice" → "tomatoes", "water-packed artichokes" → "artichokes".
    static func foodInTin(_ line: String) -> String {
        let unsized = line.replacingOccurrences(of: #"^\s*(\([^)]*\)\s*)+"#, with: "", options: .regularExpression)
        var food = foodClause(of: unsized)
        for marker in [" in ", " with ", " and their ", " & their ", " and its ", " & its "] {
            if let range = food.range(of: marker) { food = String(food[..<range.lowerBound]) }
        }
        return food.replacingOccurrences(of: #"\b(water|oil|juice)[- ]packed\b"#, with: "", options: .regularExpression).trimmed
    }

    /// "Goose Island ale", "Coke Zero" and "gin and tonic", but not "stewed steak and ale" or "Pepsi baked beans".
    private static func namesCannedDrink(_ food: String) -> Bool {
        let words = IngredientWordMatcher.words(in: food)
        let aisle = mostSpecificCategory(in: words)
        if let last = words.last, cannedDrinkWords.contains(EnglishPlural.singular(last)) {
            // A meat beside the drink makes it a dish; a meat word inside the drink's name is its brand.
            let isJoined = food.contains(" and ") || food.contains("&")
            return !(isJoined && ["Meat", "Poultry", "Seafood"].contains(aisle))
        }
        return cannedDrinkNames.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
            && [nil, "Beverages", "Produce"].contains(aisle) && !namesTinnedDish(words)
    }

    private static func namesTinnedDish(_ words: [String]) -> Bool {
        tinnedDishWords.contains { IngredientWordMatcher.matches(textWords: words, keyword: $0) }
    }

    /// Aisles whose food stays when it comes in a tin: a can of beer, condensed milk, cooking spray, baking powder.
    /// Not Sweeteners: in a tin they flavour the food ("brown sugar baked beans").
    private static let aislesKeptInTins: Set<String> = [
        "Beverages", "Dairy & Eggs", "Oils & Fats", "Baking Supplies",
    ]

    /// Dishes that stay with the tins whatever they're made of: "cheddar cheese soup", "macaroni and cheese".
    private static let tinnedDishWords = ["soup", "stew", "chowder", "bisque", "gravy", "macaroni", "mac"]

    /// Drinks sold in cans that the name's keywords miss, when the name ends in one: "pear cider".
    private static let cannedDrinkWords: Set<String> = ["ale", "cider", "coke", "cola", "guinness", "lager", "stout"]

    /// Drinks sold in cans that name the drink wherever they stand: "Coke Zero", "Guinness Draught".
    private static let cannedDrinkNames = ["coke", "guinness", "pepsi", "red bull", "sprite", "tonic"]

    /// An ingredient line without a " for " / " if " note: "salt, if using unsalted butter" → "salt,".
    static func withoutNotes(_ text: String) -> String {
        var clause = Substring(text)
        for marker in [" for ", " if "] {
            if let range = clause.range(of: marker) { clause = clause[..<range.lowerBound] }
        }
        return String(clause).trimmed
    }

    /// The words that name the food: the note-free line up to its first comma or bracket.
    static func foodClause(of text: String) -> String {
        let line = withoutNotes(text)
        let clause = line.firstIndex(where: { $0 == "," || $0 == "(" }).map { line[..<$0] } ?? Substring(line)
        return String(clause).trimmed
    }

    /// "20cm springform tin", "square tin": a food clause ending in a tin with no food before it names the tin, so
    /// it's equipment — a tin of food names the food ("tin of chickpeas", "chopped tomatoes 400g tin").
    private static func endsInTin(_ foodWords: [String]) -> Bool {
        guard let last = foodWords.last, EnglishPlural.singular(last) == "tin" else { return false }
        return mostSpecificMatch(in: Array(foodWords.dropLast())) == nil
    }

    /// The words that can say how a food is sold: its food clause, plus any later comma or bracket part that ends in a
    /// sold-as form ("prawns, peeled and frozen", "chickpeas (1 large tin)") or opens with one the cook only drains,
    /// thaws or finds packed in something ("sweetcorn, tinned and drained", "tuna, tinned in olive oil"). A prep note
    /// that mentions one ("butter, frozen and grated", "raspberries, plus frozen ones to serve") is about the cooking.
    private static func soldAsWords(of text: String) -> [String] {
        let line = withoutNotes(text)
        let food = IngredientWordMatcher.words(in: foodClause(of: text))
        // "(400g) tin chopped tomatoes" has an empty food clause: the whole line names the food, as in `categorize`.
        guard !food.isEmpty else { return IngredientWordMatcher.words(in: line) }
        let laterParts = line.split(omittingEmptySubsequences: false) { $0 == "," || $0 == "(" || $0 == ")" }.dropFirst()
        return food + laterParts.map { IngredientWordMatcher.words(in: String($0)) }.filter(saysHowItsSold).flatMap { $0 }
    }

    private static func saysHowItsSold(_ part: [String]) -> Bool {
        func isForm(_ word: String) -> Bool { storageFormWords.contains(EnglishPlural.singular(word)) }
        guard let first = part.first, let last = part.last else { return false }
        if isForm(last) { return true }
        let rest = part.dropFirst()
        return isForm(first) && (rest.first == "in" || rest.allSatisfy(keptAsSoldWords.contains))
    }

    /// What a cook does to a tin or a frozen bag before using it, which leaves it bought that way.
    private static let keptAsSoldWords: Set<String> = ["and", "drained", "rinsed", "defrosted", "thawed"]

    /// Most specific keyword wins: "baking soda" is Baking Supplies, not Beverages via "soda". A keyword listed
    /// under two rules goes to the earlier one, so keep each in the rule for its aisle. nil when nothing matches.
    private static func mostSpecificCategory(in itemWords: [String]) -> String? {
        mostSpecificMatch(in: itemWords)?.category
    }

    private static func countsAsOneWord(_ keyword: String) -> Bool {
        driedChillies.contains(keyword) || driedHerbs.contains(keyword)
            // "Turkey meat balls" are turkey, as "turkey meatballs" are.
            || keyword == "meat ball"
            || ["corno di toro", "golden syrup", "yeast extract"].contains(keyword)
    }

    private struct RuleKeyword {
        let category: String
        let keyword: String
        let singulars: [String]
        let length: Int
        /// Its place in `categorizationRules`: of two as long, the earlier one names the aisle.
        let order: Int
    }

    /// Every rule's keywords by the singular of their first word, so a food is checked against the few that start with one of its words.
    private static let ruleKeywordsByFirstWord: [String: [RuleKeyword]] = {
        let all = categorizationRules.flatMap { category, keywords in keywords.map { (category: category, keyword: $0) } }
        let keywords = all.enumerated().map { order, rule in
            let singulars = IngredientWordMatcher.words(in: rule.keyword).map(EnglishPlural.singular)
            return RuleKeyword(category: rule.category, keyword: rule.keyword, singulars: singulars,
                               length: countsAsOneWord(rule.keyword) ? 1 : singulars.count, order: order)
        }
        return Dictionary(grouping: keywords.filter { !$0.singulars.isEmpty }) { $0.singulars[0] }
    }()

    private static func mostSpecificMatch(in itemWords: [String]) -> (category: String, keyword: String, length: Int)? {
        let singulars = itemWords.map(EnglishPlural.singular)
        var best: RuleKeyword?
        for start in singulars.indices {
            for rule in ruleKeywordsByFirstWord[singulars[start]] ?? [] where singulars[start...].starts(with: rule.singulars) {
                guard let current = best else { best = rule; continue }
                if (rule.length, current.order) > (current.length, rule.order) { best = rule }
            }
        }
        return best.map { ($0.category, $0.keyword, $0.length) }
    }

    static func suggestCategory(for partialInput: String) -> String {
        if partialInput.count < 3 {
            return "Other"
        }
        return categorize(partialInput)
    }
}
