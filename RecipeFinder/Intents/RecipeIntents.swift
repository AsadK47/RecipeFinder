import AppIntents
import Foundation

// MARK: - Add to Shopping List

struct AddToShoppingListIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Item to Groceries"
    static let description = IntentDescription(
        "Adds an ingredient or item to your RecipeFinder groceries.",
        categoryName: "Groceries"
    )

    @Parameter(title: "Item", description: "The ingredient or item to add.")
    var itemName: String

    /// `changed` is false when the item's line already holds the most it can.
    static func reply(adding name: String, changed: Bool) -> String {
        changed ? "\(name) added to your groceries." : "\(name) already at the limit in your groceries."
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let name = itemName.trimmed
        guard !name.isEmpty else {
            throw $itemName.needsValueError("What item would you like to add?")
        }
        let changed = await MainActor.run {
            ShoppingListManager.shared.addItem(name: name, quantity: 1, category: nil)
        }
        return .result(
            value: name,
            dialog: IntentDialog(stringLiteral: Self.reply(adding: name, changed: changed))
        )
    }
}

// MARK: - What's for dinner?

struct WhatsForDinnerIntent: AppIntent {
    static let title: LocalizedStringResource = "What's for Dinner?"
    static let description = IntentDescription(
        "Tells you what's planned for dinner tonight in RecipeFinder.",
        categoryName: "Meal Planning"
    )

    /// The title to speak: the live recipe's (found by id) when it has one, else the title the plan was saved under.
    /// With the app closed nothing has run `followRecipeNames`, so a rename synced in the background would otherwise
    /// still read the old title (challenger 2026-12-09). Read-only: the plan row isn't rewritten from here.
    static func dinnerName(planned: String, live: String?) -> String {
        if let live, !live.trimmed.isEmpty { return live.trimmed }
        return planned.trimmed
    }

    static func reply(dinner: String?) -> String {
        guard let dinner, !dinner.trimmed.isEmpty else {
            return "Nothing is planned for dinner tonight. Open RecipeFinder to add something."
        }
        return "Tonight's dinner is \(dinner.trimmed)."
    }

    /// Tonight's dinner title for `plan`, its recipe's current title read by id through `liveName`; nil with no plan.
    static func dinner(_ plan: MealPlanModel?, liveName: (UUID) -> String?) -> String? {
        guard let plan else { return nil }
        return dinnerName(planned: plan.recipeName, live: liveName(plan.recipeId))
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let dinner: String? = await MainActor.run {
            Self.dinner(MealPlanningManager.shared.mealPlan(for: Date(), mealTime: .dinner)) {
                PersistenceController.shared.fetchRecipe(withId: $0)?.name
            }
        }
        return .result(value: dinner ?? "", dialog: IntentDialog(stringLiteral: Self.reply(dinner: dinner)))
    }
}

// MARK: - Open Recipe

struct OpenRecipeIntent: AppIntent {
    static let title: LocalizedStringResource = "Open a Recipe"
    static let description = IntentDescription(
        "Opens a specific recipe by name in RecipeFinder.",
        categoryName: "Recipes"
    )
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Recipe Name", description: "The name of the recipe to open.")
    var recipeName: String

    static func request(for recipeId: UUID) -> RecipeOpenRequest {
        RecipeOpenRequest(recipeId: recipeId)
    }

    /// The recipe a spoken name means: an exact `nameKey` match first, so "Chicken Soup" doesn't open "Chicken" and a
    /// saved "Fish pie\n" still answers "Fish pie"; else the first name containing it. Shared with Start Cooking.
    static func recipe(named name: String, in recipes: [RecipeModel]) -> RecipeModel? {
        let key = name.nameKey
        return recipes.first { $0.name.nameKey == key }
            ?? recipes.first { $0.name.localizedCaseInsensitiveContains(name.trimmed) }
    }

    /// Spoken without the stray newline or spaces a scraped name can carry.
    static func reply(opening recipeName: String) -> String {
        "Opening \(recipeName.trimmed)."
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let name = recipeName.trimmed
        guard !name.isEmpty else {
            throw $recipeName.needsValueError("Which recipe would you like to open?")
        }
        let recipes = await MainActor.run { PersistenceController.shared.fetchRecipes() }
        let match = Self.recipe(named: name, in: recipes)
        guard let recipe = match else {
            throw $recipeName.needsValueError("Couldn't find a recipe called \"\(name)\". Try a different name.")
        }
        let request = Self.request(for: recipe.id)
        await MainActor.run {
            NotificationCenter.default.post(name: .openRecipe, object: nil, userInfo: request.userInfo)
        }
        return .result(
            value: recipe.name,
            dialog: IntentDialog(stringLiteral: Self.reply(opening: recipe.name))
        )
    }
}

// MARK: - Start Cooking

struct StartCookingIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Cooking a Recipe"
    static let description = IntentDescription(
        "Opens a recipe in RecipeFinder cooking mode, one step at a time.",
        categoryName: "Recipes"
    )
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Recipe Name", description: "The name of the recipe to cook.")
    var recipeName: String

    /// Opens the recipe and starts cooking mode, as its Cook button does.
    static func request(for recipeId: UUID) -> RecipeOpenRequest {
        RecipeOpenRequest(recipeId: recipeId, startsCooking: true)
    }

    /// What to say instead of starting, when cooking mode is already open: a second cooking screen can't open over
    /// the first, and Next step would keep driving the old recipe. Nil when nothing is cooking.
    static func busyReply(starting recipeName: String, whileCooking activeRecipe: String?) -> String? {
        guard let activeRecipe else { return nil }
        let spoken = activeRecipe.trimmed
        if activeRecipe.nameKey == recipeName.nameKey {
            return "You're already cooking \(spoken)."
        }
        return "You're cooking \(spoken) right now. Close it first, then ask again."
    }

    /// Spoken without the stray newline or spaces a scraped name can carry.
    static func reply(starting recipeName: String) -> String {
        "Let's cook \(recipeName.trimmed)."
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let name = recipeName.trimmed
        guard !name.isEmpty else {
            throw $recipeName.needsValueError("What would you like to cook?")
        }
        let recipes = await MainActor.run { PersistenceController.shared.fetchRecipes() }
        let match = OpenRecipeIntent.recipe(named: name, in: recipes)
        guard let recipe = match else {
            throw $recipeName.needsValueError("Couldn't find a recipe called \"\(name)\". Try a different name.")
        }
        let activeRecipe = await MainActor.run { CookingSession.shared.recipeName }
        if let busy = Self.busyReply(starting: recipe.name, whileCooking: activeRecipe) {
            return .result(value: recipe.name, dialog: IntentDialog(stringLiteral: busy))
        }
        let request = Self.request(for: recipe.id)
        await MainActor.run {
            NotificationCenter.default.post(name: .openRecipe, object: nil, userInfo: request.userInfo)
        }
        return .result(
            value: recipe.name,
            dialog: IntentDialog(stringLiteral: Self.reply(starting: recipe.name))
        )
    }
}

// MARK: - Next Cooking Step

struct NextCookingStepIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Cooking Step"
    static let description = IntentDescription(
        "Advances to the next step in RecipeFinder cooking mode.",
        categoryName: "Cooking"
    )

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let isActive = await MainActor.run { CookingSession.shared.isActive }
        guard isActive else {
            return .result(dialog: "No recipe is currently open in RecipeFinder cooking mode.")
        }
        let text = await MainActor.run { () -> String in
            // advance() is a no-op at the last step, so detect "no change" and report completion instead of re-reading the final step.
            let before = CookingSession.shared.currentStepText
            CookingSession.shared.advance()
            let after = CookingSession.shared.currentStepText
            if before == after {
                return "That's the last step — you've finished the recipe."
            }
            return after ?? "You've finished the recipe."
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

// MARK: - Previous Cooking Step

struct PreviousCookingStepIntent: AppIntent {
    static let title: LocalizedStringResource = "Previous Cooking Step"
    static let description = IntentDescription(
        "Goes back to the previous step in RecipeFinder cooking mode.",
        categoryName: "Cooking"
    )

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let isActive = await MainActor.run { CookingSession.shared.isActive }
        guard isActive else {
            return .result(dialog: "No recipe is currently open in RecipeFinder cooking mode.")
        }
        let text = await MainActor.run {
            CookingSession.shared.retreat()
            return CookingSession.shared.currentStepText ?? "You're at the beginning."
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

// MARK: - Shortcuts provider

struct RecipeShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddToShoppingListIntent(),
            phrases: [
                "Add item to my \(.applicationName) list",
                "Add something to my \(.applicationName) groceries"
            ],
            shortTitle: "Add to Groceries",
            systemImageName: "cart.badge.plus"
        )
        AppShortcut(
            intent: WhatsForDinnerIntent(),
            phrases: [
                "What's for dinner in \(.applicationName)",
                "What's on my \(.applicationName) dinner plan"
            ],
            shortTitle: "What's for Dinner?",
            systemImageName: "fork.knife"
        )
        AppShortcut(
            intent: OpenRecipeIntent(),
            phrases: [
                "Open recipe in \(.applicationName)",
                "Show me a recipe from \(.applicationName)"
            ],
            shortTitle: "Open Recipe",
            systemImageName: "book.fill"
        )
        AppShortcut(
            intent: StartCookingIntent(),
            phrases: [
                "Start cooking in \(.applicationName)",
                "Help me cook in \(.applicationName)"
            ],
            shortTitle: "Start Cooking",
            systemImageName: "fork.knife.circle.fill"
        )
        AppShortcut(
            intent: NextCookingStepIntent(),
            phrases: [
                "Next step in \(.applicationName)",
                "Next cooking step in \(.applicationName)"
            ],
            shortTitle: "Next Cooking Step",
            systemImageName: "chevron.right.circle.fill"
        )
        AppShortcut(
            intent: PreviousCookingStepIntent(),
            phrases: [
                "Previous step in \(.applicationName)",
                "Go back a step in \(.applicationName)"
            ],
            shortTitle: "Previous Step",
            systemImageName: "chevron.left.circle.fill"
        )
    }
}
