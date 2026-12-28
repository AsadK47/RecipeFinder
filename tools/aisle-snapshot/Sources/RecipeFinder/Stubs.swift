import Foundation

// The copied files name these types, but no bundled ingredient's aisle goes through them; the real ones need SwiftUI.

struct RecipeModel: Identifiable {
    let id: UUID
    let name: String
    let baseServings: Int
    let ingredients: [Ingredient]
    let lastCookedAt: Date?
}

protocol ShoppingListManaging: AnyObject {
    var items: [ShoppingListModel] { get }
    @discardableResult func addItem(name: String, quantity: Int, unit: String, category: String?) -> Bool
    @discardableResult func topUp(name: String, quantity: Int, unit: String, at store: String?) -> Bool
}
