import Foundation

/// Shared picking rules — what counts as quick, and which recipes the kitchen already covers — used by Discover's
/// chapters, Plan my week and the taste fingerprint. Pure so the rules are testable.
enum RecipePicks {
    struct KitchenMatch: Equatable {
        let recipe: RecipeModel
        let have: Int
        let total: Int
    }

    static let quickLimitMinutes = 30

    /// Prep + cook minutes when known and no more than `quickLimitMinutes`, else nil.
    static func quickMinutes(of recipe: RecipeModel) -> Int? {
        let minutes = recipe.totalMinutes
        return (1...quickLimitMinutes).contains(minutes) ? minutes : nil
    }

    /// Recipes whose ingredients the kitchen covers at least half of; best coverage, then most matched, then name.
    static func kitchenMatches(recipes: [RecipeModel], kitchenItemNames: [String]) -> [KitchenMatch] {
        let pantry = Set(kitchenItemNames.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        guard !pantry.isEmpty else { return [] }
        let prepared = RecipeModel.normalizedPantry(pantry)

        return recipes
            .compactMap { recipe -> KitchenMatch? in
                let total = recipe.ingredients.count
                guard total > 0 else { return nil }
                let have = total - recipe.missingIngredients(fromPrepared: prepared).count
                guard have > 0, have * 2 >= total else { return nil }
                return KitchenMatch(recipe: recipe, have: have, total: total)
            }
            .sorted { a, b in
                let ra = Double(a.have) / Double(a.total), rb = Double(b.have) / Double(b.total)
                if ra != rb { return ra > rb }
                if a.have != b.have { return a.have > b.have }
                return a.recipe.name < b.recipe.name
            }
    }
}

/// The old name, while `PlanDeck` (the Plan lane's file) still uses it; rename there once that lane lands.
typealias TodayFeed = RecipePicks
