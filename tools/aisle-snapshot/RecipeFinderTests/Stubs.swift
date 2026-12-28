import Foundation
@testable import RecipeFinder

// The app's tests declare these beside tests that need Core Data, so the suites here get their own.

enum TestFixtures {
    static func recipe(
        name: String = "Dinner", prepTime: String = "", cookingTime: String = "",
        baseServings: Int = 2, currentServings: Int? = nil, ingredients: [Ingredient] = [], instructions: [String] = []
    ) -> RecipeModel {
        RecipeModel(
            id: UUID(), name: name, baseServings: baseServings,
            currentServings: currentServings ?? baseServings, ingredients: ingredients, lastCookedAt: nil
        )
    }

    static func storage() throws -> LocalStore { LocalStore() }
}

final class InMemoryShoppingListStore: ShoppingListStoring {
    private var items: [ShoppingListModel]
    private var stores: [String]

    init(_ items: [ShoppingListModel] = [], stores: [String] = []) {
        self.items = items
        self.stores = stores
    }

    func fetchItems() -> [ShoppingListModel] { items }
    func replaceItems(with replacement: [ShoppingListModel]) { items = replacement }
    func fetchStores() -> [String] { stores }
    func replaceStores(with replacement: [String]) { stores = replacement }
}

final class InMemoryEarnedBadgeStore {}

extension BadgeManager {
    convenience init(storage: LocalStore, badgeStore: InMemoryEarnedBadgeStore) { self.init() }
}

extension LocalStore {
    convenience init(userDefaults: UserDefaults) { self.init() }
}
