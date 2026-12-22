import Foundation

/// The latest recipe list as plans need it: each recipe's current title, and which recipe a plan whose id is gone
/// belongs to. `MealPlanningManager` keeps it, so plans arriving later (iCloud, a backup, Undo) follow it too.
struct PlanRecipeLinks {
    /// The latest recipe titles by id.
    private let names: [UUID: String]
    /// Live recipe ids by lowercased title, for titles exactly one recipe has; empty unless relinking by title.
    private let idsByTitle: [String: UUID]

    var isEmpty: Bool { names.isEmpty }

    /// `relinkingByTitle` only when `recipes` is the whole library (`RecipeStoring.holdsWholeLibrary`).
    init(_ recipes: [RecipeModel] = [], relinkingByTitle: Bool = false) {
        names = Dictionary(recipes.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        guard relinkingByTitle else {
            idsByTitle = [:]
            return
        }
        let byTitle = Dictionary(grouping: recipes.filter { !$0.name.trimmed.isEmpty }) { $0.name.trimmed.lowercased() }
        // A title two recipes share links neither: guessing could link the wrong dish.
        idsByTitle = byTitle.compactMapValues { $0.count == 1 ? $0.first?.id : nil }
    }

    /// `plan` linked to its live recipe (by title, when `relinking`, its id is gone and the library was whole) and
    /// under that recipe's current title, never a blank one; nil when nothing changes.
    func following(_ plan: MealPlanModel, relinking: Bool) -> MealPlanModel? {
        var followed = plan
        if relinking, names[followed.recipeId] == nil,
           let live = idsByTitle[followed.recipeName.trimmed.lowercased()] {
            followed.recipeId = live
        }
        if let name = names[followed.recipeId], !name.trimmed.isEmpty {
            followed.recipeName = name
        }
        return followed.recipeId == plan.recipeId && followed.recipeName == plan.recipeName ? nil : followed
    }
}
