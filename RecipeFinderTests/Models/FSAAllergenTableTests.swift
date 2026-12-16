import Testing
import Foundation
@testable import RecipeFinder

/// The ingredient→allergen table checked against the Food Standards Agency's list of the 14 allergens and the foods
/// it says each is found in (food.gov.uk, "Allergen guidance for food businesses"), plus our conservative additions
/// (pesto as tree nuts, kimchi as crustaceans, gravy as celery). Every line here must count as its allergen — a line
/// missed is a recipe shown to someone who avoids it. `FoodPreferenceMatcherTests` holds the
/// look-alikes that must not count.
@Suite("FSA allergen table")
struct FSAAllergenTableTests {

    typealias Allergen = FoodPreferences.Allergen

    /// Lines a home cook writes, grouped by the allergen the FSA says they hold.
    static let table: [Allergen: [String]] = [
        // wheat (spelt, khorasan), rye, barley, oats; flour, batter, breadcrumbs, bread, cakes, couscous, pasta,
        // pastry, sauces
        .cerealsWithGluten: [
            "plain flour", "self-raising flour", "strong white bread flour", "wholemeal flour", "spelt flour",
            "rye bread", "pearl barley", "rolled oats", "porridge oats", "khorasan wheat", "kamut",
            "durum wheat semolina", "bulgur wheat", "couscous", "dried spaghetti", "fresh egg pasta", "egg noodles",
            "udon noodles", "panko breadcrumbs", "ready-rolled puff pastry", "filo pastry", "shortcrust pastry",
            "flour tortillas", "naan bread", "pitta breads", "sourdough", "plain croutons", "malt vinegar",
            "beer batter", "soy sauce", "hoisin sauce", "Worcestershire sauce", "digestive biscuits",
            "sponge fingers", "seitan", "pork sausages",
            "sausagemeat", "8 chipolatas", "beef suet", "wheat germ", "bran flakes", "gnocchi",
            "pizza dough", "teriyaki sauce", "stout"
        ],
        // prawns, crab, lobster, scampi; shrimp paste in Thai and South-east Asian curries
        .crustaceans: [
            "raw king prawns", "cooked tiger prawns", "brown shrimp", "crab meat", "dressed crab", "lobster tails",
            "langoustines", "scampi", "crayfish tails", "shrimp paste", "belacan", "Thai green curry paste",
            "dried shrimp", "mixed seafood", "shellfish stock", "laksa paste", "kimchi"
        ],
        // cakes, mayonnaise, mousses, pasta, quiche, sauces, foods glazed with egg
        .eggs: [
            "3 large eggs", "free-range egg yolks", "egg whites", "beaten egg, to glaze", "mayonnaise",
            "garlic aioli", "hollandaise sauce", "meringue nests", "ready-made custard", "fresh egg pasta",
            "lemon curd", "egg noodles", "brioche buns", "sponge cake", "chocolate brownies", "Yorkshire puddings",
            "savoiardi biscuits", "choux pastry", "quiche", "pancakes", "dried egg powder", "duck eggs", "quail eggs"
        ],
        // fish sauces, relishes, salad dressings, stock, Worcestershire sauce
        .fish: [
            "salmon fillets", "smoked salmon", "tinned tuna", "cod loin", "smoked haddock", "anchovy fillets",
            "fish sauce", "Worcestershire sauce", "Thai fish sauce (nam pla)", "fish stock", "sardines in olive oil",
            "mackerel", "kippers", "trout", "sea bass fillets", "dashi", "bonito flakes", "Caesar dressing",
            "fish pie mix", "salmon roe", "furikake", "tom yum paste"
        ],
        // groundnuts; satay, groundnut oil, peanut flour
        .peanuts: [
            "salted peanuts", "smooth peanut butter", "crunchy peanut butter", "groundnut oil", "satay sauce",
            "peanut oil", "roasted peanuts", "peanut flour", "mixed nuts", "arachis oil", "dry-roasted peanuts",
            "peanut brittle"
        ],
        // tofu, bean curd, edamame, miso, textured soya protein, soya flour
        .soya: [
            "firm tofu", "silken tofu", "soy sauce", "light soy sauce", "dark soya sauce", "tamari",
            "white miso paste", "edamame beans", "tempeh", "soya milk", "soy yoghurt", "textured vegetable protein",
            "soya flour", "hoisin sauce", "teriyaki marinade", "gochujang", "natto", "soybeans", "bean curd sheets",
            "kecap manis", "ponzu", "soya lecithin", "doenjang"
        ],
        // butter, cheese, cream, milk powders, yoghurt; sauces and foods glazed with milk
        .milk: [
            "whole milk", "semi-skimmed milk", "unsalted butter", "salted butter", "double cream", "single cream",
            "soured cream", "crème fraîche", "mature cheddar", "grated parmesan", "mozzarella ball", "feta",
            "halloumi", "ricotta", "mascarpone", "paneer", "natural yoghurt", "Greek yogurt", "buttermilk", "ghee",
            "milk powder", "condensed milk", "evaporated milk", "whey protein", "milk chocolate", "white chocolate",
            "custard", "basil pesto", "béchamel sauce", "kefir", "clotted cream", "cream cheese", "goat's cheese",
            "ewe's milk"
        ],
        // almonds, hazelnuts, walnuts, Brazil nuts, cashews, pecans, pistachios, macadamias; marzipan, nut oils, sauces
        .treeNuts: [
            "ground almonds", "flaked almonds", "hazelnuts", "walnut halves", "Brazil nuts", "cashews", "pecans",
            "pistachios", "macadamia nuts", "mixed nuts", "marzipan", "frangipane", "praline", "amaretti biscuits",
            "Nutella", "basil pesto", "walnut oil", "almond extract", "nougat", "baklava", "romesco sauce", "dukkah",
            "almond butter", "hazelnut milk"
        ],
        // celery stalks, leaves, seeds and celeriac; stock cubes and soups
        .celery: [
            "2 celery sticks", "celery leaves", "celery seeds", "celery salt", "1 celeriac, peeled",
            "celeriac remoulade", "chicken stock", "vegetable stock cube", "beef bouillon", "bone broth",
            "onion gravy", "a soffritto of onion, carrot and celery", "mirepoix", "500ml hot stock", "stock pot"
        ],
        // liquid mustard, mustard powder, mustard seeds; dressings, marinades, sauces
        .mustard: [
            "Dijon mustard", "English mustard", "wholegrain mustard", "mustard powder", "yellow mustard seeds",
            "black mustard seeds", "mustard oil", "French dressing", "vinaigrette", "piccalilli", "mayonnaise",
            "celeriac remoulade", "panch phoron", "honey mustard dressing"
        ],
        // sesame seeds and oil, tahini, houmous, breadsticks
        .sesame: [
            "sesame seeds", "toasted sesame oil", "tahini", "houmous", "hummus", "halva", "za'atar", "gomasio",
            "furikake", "dukkah", "black sesame seeds", "sesame bagels", "tahina sauce", "benne wafers"
        ],
        // dried fruit, wine, beer, pickles, meat products such as sausages
        .sulphites: [
            "dry white wine", "red wine", "dry sherry", "sweet vermouth", "dry cider", "Marsala", "Madeira",
            "prosecco", "pork sausages", "pickled red cabbage", "white wine vinegar", "balsamic vinegar",
            "cider vinegar", "raisins", "sultanas", "currants", "dried apricots", "mixed dried fruit", "mixed peel",
            "glacé cherries", "capers", "gherkins", "cornichons", "pickled onions", "beer", "pale ale", "dried figs",
            "prunes", "dried mango", "dried cranberries", "dried cherries", "dried apple rings", "dried pears",
            "dried peaches", "dried pineapple", "dried banana chips", "dried blueberries",
            "dried mixed fruit", "pork sausagemeat", "chipolatas"
        ],
        // lupin flour and seeds
        .lupin: [
            "lupin flour", "lupini beans", "lupin seeds", "lupine flour", "lupin protein", "sweet lupin flakes"
        ],
        // mussels, land snails, squid, whelks; oyster sauce
        .molluscs: [
            "mussels", "live clams", "fresh oysters", "oyster sauce", "king scallops", "squid rings", "calamari",
            "baby octopus", "cuttlefish ink", "snails", "escargots", "whelks", "cockles", "winkles", "abalone",
            "spaghetti alle vongole", "mixed seafood"
        ],
    ]

    static let cases: [(String, Allergen)] = Allergen.allCases.flatMap { allergen in
        (table[allergen] ?? []).map { ($0, allergen) }
    }

    @Test("every FSA example line counts as its allergen", arguments: cases)
    func lineCountsAsItsAllergen(line: String, allergen: Allergen) {
        #expect(
            FoodPreferenceMatcher.allergens(in: line).contains(allergen),
            "\"\(line)\" should count as \(allergen)"
        )
    }

    @Test("the table covers all 14 allergens with at least 200 lines")
    func tableCoversEveryAllergen() {
        let missing = Allergen.allCases.filter { (Self.table[$0] ?? []).count < 5 }
        #expect(missing.isEmpty, "fewer than 5 lines: \(missing)")
        #expect(Self.cases.count >= 200)
    }

    @Test("fresh fruit and herbs aren't counted as sulphites the way dried fruit is", arguments: [
        "fresh figs", "ripe mango", "fresh cranberries", "plums", "red grapes", "dried oregano", "dried chilli flakes",
        "fresh dates"
    ])
    func freshIsNotSulphites(line: String) {
        #expect(!FoodPreferenceMatcher.allergens(in: line).contains(.sulphites), "\"\(line)\"")
    }
}
