import Foundation

/// What the plan still needs from the shop: the week's shopping summary minus what's at home and what's already on
/// the list (a line already on it counts toward the amount, so adding twice never doubles it), plus the copy for
/// Groceries' "From your plan" card. Pure.
struct WeekGroceryPlan: Equatable {
    /// Items still to buy, in the summary's order; `quantity` is what's missing after what's on the list.
    let candidates: [WeekShoppingSummary.Item]
    let mealsCovered: Int
    /// Foods the plan needs that are at home, each `sameFoodKey` once, however many lines the recipes make of it.
    let skippedInKitchen: Int
    /// Things to buy (name + unit) the list already covers in full.
    let skippedOnList: Int

    static let empty = WeekGroceryPlan(
        summary: WeekShoppingSummary(items: [], mealsCovered: 0, missingRecipeNames: []), kitchenNames: [])

    /// `kitchenNames` are the names of everything at home (kitchen + inventory); matched after normalising.
    /// `listItems` is the shopping list, ticked or not (ticked means bought). Lines are matched by normalised name +
    /// canonical unit, so "200 g", "100 grams" and "1 kg" count together, and a spoonful is covered by an amount of the same food
    /// (`SpoonfulCover`) this plan adds or the list has; a line asks for at most
    /// `ShoppingListModel.maxQuantity(unit:)`, what `ShoppingListManager.addItem` can hold, so a big week can't leave a line the list can never cover.
    init(summary: WeekShoppingSummary, kitchenNames: [String], listItems: [ShoppingListModel] = []) {
        // A "Salt And Pepper" row from before the two were listed apart still counts as both, here and on the list.
        let atHome = kitchenNames.flatMap { SaltAndPepper.names(in: $0) ?? [$0] }
        let inKitchen = GarlicClove.withGarlic(Set(atHome.map { IngredientNormalizer.sameFoodKey($0) }))
        let toBuy = summary.items.filter { !inKitchen.contains(IngredientNormalizer.sameFoodKey($0.name)) }
        // Each food in the smaller unit of a pair (kg and g), beside the larger one if a recipe uses it.
        var needed: [String: (item: WeekShoppingSummary.Item, unit: String, factor: Int)] = [:]
        var order: [String] = []
        for item in toBuy {
            let key = Self.key(name: item.name, unit: item.unit)
            let small = RecipeShoppingList.inSmallerUnit(item.quantity, unit: item.unit)
            let smallItem = WeekShoppingSummary.Item(name: item.name, quantity: small.quantity, unit: small.unit,
                                                     isCupboardMeasure: item.isCupboardMeasure, namesItsKind: item.namesItsKind)
            if let first = needed[key] {
                let larger = first.factor >= small.factor ? (first.unit, first.factor) : (item.unit, small.factor)
                needed[key] = (first.item.combined(with: smallItem), larger.0, larger.1)
            } else {
                needed[key] = (smallItem, item.unit, small.factor)
                order.append(key)
            }
        }
        var onList: [String: Int] = [:]
        for item in listItems {
            for name in SaltAndPepper.names(in: item.name) ?? [item.name] {
                onList[Self.key(name: name, unit: item.unit), default: 0] += RecipeShoppingList.inSmallerUnit(item.quantity, unit: item.unit).quantity
            }
        }
        let missing: [WeekShoppingSummary.Item] = order.compactMap { key in
            guard let (item, unit, factor) = needed[key] else { return nil }
            let missing = min(item.quantity, ShoppingListModel.maxQuantity(unit: unit) * factor) - (onList[key] ?? 0)
            guard missing > 0 else { return nil }
            // "3 kg" while whole kilos are missing, "1500 g" when they aren't, whole kilos again past what a line of grams holds.
            let isInUnit = missing % factor == 0 || item.quantity > ShoppingListModel.maxQuantity(unit: item.unit)
            let quantity = isInUnit ? (missing + factor - 1) / factor : missing
            return WeekShoppingSummary.Item(name: item.name, quantity: quantity, unit: isInUnit ? unit : item.unit,
                                            isCupboardMeasure: item.isCupboardMeasure, namesItsKind: item.namesItsKind)
        }
        // Only what ends up listed covers: the plan's white sugar may itself be covered by listed caster sugar.
        let listed = SpoonfulCover.foods(in: listItems)
        let notListed = missing.filter { !$0.isSpoonful(ofAny: listed) }
        let covering = SpoonfulCover.foods(in: missing)
        candidates = notListed.filter { !$0.isSpoonful(ofAny: covering) }
            .map { WeekShoppingSummary.Item(name: $0.name, quantity: $0.quantity, unit: $0.unit) }
        mealsCovered = summary.mealsCovered
        skippedInKitchen = inKitchen.intersection(summary.items.map { IngredientNormalizer.sameFoodKey($0.name) }).count
        skippedOnList = order.count - notListed.count
        missingKeys = Set(missing.map { Self.key(name: $0.name, unit: $0.unit) })
    }

    /// One key per thing not listed yet, whatever the spelling or unit synonym. Covered spoonfuls count, so one that
    /// loses its cover after "Not now" isn't news.
    private let missingKeys: Set<String>

    private static func key(name: String, unit: String) -> String {
        "\(IngredientNormalizer.sameFoodKey(name))|\(UnitConversion.canonicalUnit(RecipeShoppingList.inSmallerUnit(1, unit: unit).unit))"
    }

    /// Whether the card should show again after the cook said "Not now" to `dismissed`: only when the plan needs
    /// something it didn't then, so a deleted item doesn't bring the card straight back.
    func needsMore(than dismissed: WeekGroceryPlan?) -> Bool {
        guard let dismissed else { return !candidates.isEmpty }
        return candidates.contains { !dismissed.missingKeys.contains(Self.key(name: $0.name, unit: $0.unit)) }
    }

    var addButtonTitle: String {
        "Add \(Self.items(candidates.count))"
    }

    /// The line under Groceries' "From your plan" card title.
    var cardDetail: String {
        var detail = "\(Self.items(candidates.count)) for \(mealsCovered) planned meal\(mealsCovered == 1 ? "" : "s")"
        if skippedInKitchen > 0 {
            detail += " · \(skippedInKitchen) at home"
        }
        return detail
    }

    /// Adds every candidate; `topUp` merges each into a same name + unit line still to buy, topping it up to what's
    /// needed (with only ticked lines, those stay bought and what's missing gets its own line). A line under the other UK/US
    /// name ("Zucchini" for "Courgette") counts toward the amount and takes the top-up; one `strictFoodKey` keeps
    /// apart ("White Sugar" for "Caster Sugar") counts too, but the top-up gets its own line.
    /// `store` is the one the list shows (nil: all): what's missing goes on a line on screen, never a hidden one.
    /// False when the list is unchanged.
    @MainActor @discardableResult
    func add(to shopping: any ShoppingListManaging, at store: String?) -> Bool {
        var changed = false
        for item in candidates {
            if shopping.topUp(name: item.name, quantity: item.quantity, unit: item.unit, at: store) { changed = true }
        }
        return changed
    }

    private static func items(_ count: Int) -> String {
        "\(count) item\(count == 1 ? "" : "s")"
    }
}
