import Foundation

/// The two sides of the Groceries tab: *To buy* (the shopping list) and *At home* (the kitchen that powers "Fits your
/// kitchen" and use-it-up). Same pattern as Recipes' Discover | My recipes; the choice is remembered.
/// Pure so the switch is tested, not just eyeballed.
enum GroceriesMode: String, CaseIterable, Identifiable {
    /// Raw values are stored, so don't rename them.
    case toBuy, atHome

    var id: String { rawValue }

    var title: String {
        switch self {
        case .toBuy: "To buy"
        case .atHome: "At home"
        }
    }

    /// The header field adds to whichever side is showing.
    var searchPlaceholder: String {
        switch self {
        case .toBuy: "Add or search groceries…"
        case .atHome: "Add to your kitchen…"
        }
    }

    /// Spoken in the add buttons' labels ("Add to kitchen").
    var listName: String {
        switch self {
        case .toBuy: "groceries"
        case .atHome: "kitchen"
        }
    }

    static let modeKey = PreferenceKey.groceriesMode.rawValue
    /// Groceries' job is the shopping list (PRODUCT.md); At home is one tap away and remembered once chosen.
    static let defaultMode = GroceriesMode.toBuy

    /// Same as Recipes' toggle: suggestions replace the list while typing and already say where they add.
    static func showsModePicker(isSearching: Bool) -> Bool {
        !isSearching
    }

    /// Stores are where you buy, so their filter only shows on To buy, and not over search suggestions.
    static func showsStoreFilter(mode: GroceriesMode, hasStores: Bool, isSearching: Bool) -> Bool {
        mode == .toBuy && hasStores && !isSearching
    }

    /// What Return in the header field (or a suggestion's Add) does on this side.
    enum AddAction: Equatable {
        case shopping(String)
        case kitchen(String)
        /// Kitchen adds toggle, so an existing name is kept and the cook is told instead.
        case alreadyInKitchen
        case nothing
    }

    /// The shopping list merges duplicates itself; the kitchen would remove an existing name, so it's checked here.
    func add(_ text: String, kitchenNames: [String]) -> AddAction {
        let name = text.trimmed
        guard !name.isEmpty else { return .nothing }
        switch self {
        case .toBuy: return .shopping(name)
        case .atHome:
            return Self.contains(name, in: kitchenNames) ? .alreadyInKitchen : .kitchen(name)
        }
    }

    /// Reminders and badges that open Groceries land on the side they're about: an expiry reminder on At home,
    /// everything else (groceries reminder, shopping badge) on To buy. `type` is the notification's `userInfo["type"]`.
    /// A `type` that names a side gets that side.
    static func side(openedBy type: String?) -> GroceriesMode {
        if type == NotificationKind.expiry.rawValue { return .atHome }
        return type.flatMap(GroceriesMode.init(rawValue:)) ?? .toBuy
    }

    /// Stores the side a reminder or badge opens, for Groceries' `@AppStorage` to pick up. The tab root calls this
    /// rather than observing the key itself, so a defaults write doesn't re-render every tab.
    static func rememberSide(openedBy type: String?, in defaults: UserDefaults = .standard) {
        defaults.set(side(openedBy: type).rawValue, forKey: modeKey)
    }

    /// To buy's one context card above the list (Screen rule 1: one question at a time).
    enum ContextCard: Equatable {
        case fromPlan, stillGot
    }

    /// At most one card shows. The plan's card comes first: it fills the list, and once added or put off, the
    /// "Still got…?" question takes its place.
    static func contextCard(showsPlan: Bool, hasStillGot: Bool) -> ContextCard? {
        if showsPlan { return .fromPlan }
        return hasStillGot ? .stillGot : nil
    }

    /// "0/5 completed" is an empty zero (Screen rule 6), so the bar waits for the first tick.
    static func showsProgress(checkedCount: Int) -> Bool {
        checkedCount > 0
    }

    /// The filter's store, or nil (All) when none is picked or the picked one was renamed or deleted.
    static func activeStore(_ filter: String, in stores: [String]) -> String? {
        stores.contains(filter) ? filter : nil
    }

    /// The names To buy's add buttons tick as already added while the list shows `store` (nil: all). A food whose lines are
    /// all at other stores isn't one: adding it puts it on screen.
    static func listedNames(_ items: [ShoppingListModel], at store: String?) -> [String] {
        items.filter { $0.isAvailable(at: store) }.map(\.name)
    }

    /// "Shop" opens shop mode while anything showing is still to buy.
    static func offersShopMode(mode: GroceriesMode, isSearching: Bool, items: [ShoppingListModel]) -> Bool {
        mode == .toBuy && !isSearching && items.contains { !$0.isChecked }
    }

    /// While the empty message shows Add items (same sheet), the menu leaves Quick add out: one way in (F5).
    /// The plan's card takes that message's place, so Quick add stays then.
    static func menuOffersQuickAdd(listIsEmpty: Bool, card: ContextCard?) -> Bool {
        !listIsEmpty || card == .fromPlan
    }

    /// Whether a tick just completed the list. The count must have gone up: deleting a ticked item from a
    /// finished list also leaves everything ticked, and that isn't a finished shop.
    static func finishesList(checkedBefore: Int, checkedNow: Int, total: Int) -> Bool {
        checkedNow == total && checkedNow > checkedBefore
    }

    /// Same-food check for the add buttons: " Eggs"/"eggs" and "Courgettes"/"Zucchini" are one item
    /// (`IngredientNormalizer.strictFoodKey`, the shopping list's merge key too).
    static func contains(_ name: String, in names: [String]) -> Bool {
        let key = IngredientNormalizer.strictFoodKey(name)
        return names.contains { IngredientNormalizer.strictFoodKey($0) == key }
    }
}
