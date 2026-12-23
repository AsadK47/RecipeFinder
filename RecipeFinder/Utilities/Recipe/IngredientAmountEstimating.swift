import Foundation

/// One suggested amount for the ingredient at `index` (0-based) in the recipe's list.
struct AmountEstimate: Equatable, Sendable {
    let index: Int
    let quantity: Double
    let unit: String
}

/// What the estimator sees: the recipe as written, with the gaps marked. Built only when there is a gap to fill.
struct AmountEstimateRequest: Equatable, Sendable {
    /// Keeps the prompt inside the on-device model's small context window.
    static let maxSteps = 12

    let recipeName: String
    let servings: Int
    /// One line per ingredient, numbered from 1: "2. Plain flour — MISSING" or "3. Sugar — 100 g".
    let ingredientLines: [String]
    let steps: [String]
    let missingIndices: [Int]

    init?(recipeName: String, servings: Int, ingredients: [Ingredient], steps: [String]) {
        let missing = ingredients.indices.filter { ingredients[$0].isMissingAmount }
        guard !missing.isEmpty else { return nil }
        self.recipeName = recipeName
        self.servings = servings
        self.missingIndices = missing
        self.steps = Array(steps.prefix(Self.maxSteps))
        self.ingredientLines = ingredients.enumerated().map { offset, ingredient in
            "\(offset + 1). \(ingredient.displayName) — \(Self.amountText(ingredient))"
        }
    }

    var prompt: String {
        var lines = ["Recipe: \(recipeName) (serves \(servings))", "Ingredients:"]
        lines += ingredientLines
        if !steps.isEmpty {
            lines.append("Method:")
            lines += steps.map { "- \($0)" }
        }
        return lines.joined(separator: "\n")
    }

    private static func amountText(_ ingredient: Ingredient) -> String {
        if ingredient.isMissingAmount { return "MISSING" }
        guard ingredient.baseQuantity > 0 else { return "no amount needed" }
        return IngredientLineText.text(IngredientLineText.writtenAmount(for: ingredient))
    }
}

/// Suggests amounts for ingredients a recipe didn't give; production uses the on-device model (iOS 26+), tests a fake.
protocol IngredientAmountEstimating: Sendable {
    /// False when the model can't run here — the "Estimate amounts" action is hidden rather than offered and failing.
    var isAvailable: Bool { get }
    /// Suggestions for the request's missing ingredients, or nil when the model can't run — the action is then hidden.
    func estimateAmounts(for request: AmountEstimateRequest) async throws -> [AmountEstimate]?
}

/// For devices without the on-device model (pre-iOS 26 or Apple Intelligence off).
struct UnavailableIngredientAmountEstimator: IngredientAmountEstimating {
    var isAvailable: Bool { false }
    func estimateAmounts(for request: AmountEstimateRequest) async throws -> [AmountEstimate]? { nil }
}

/// Merges accepted estimates into a recipe's ingredients without touching anything the recipe already gave.
enum AmountEstimateApplier {
    /// Fills only real gaps (`isMissingAmount`) with a positive amount; first estimate per ingredient wins.
    static func apply(_ estimates: [AmountEstimate], to ingredients: [Ingredient]) -> [Ingredient] {
        var result = ingredients
        var filled = Set<Int>()
        for estimate in estimates {
            guard result.indices.contains(estimate.index),
                  !filled.contains(estimate.index),
                  result[estimate.index].isMissingAmount,
                  estimate.quantity.isFinite, estimate.quantity > 0 else { continue }
            let unit = estimate.unit.trimmingCharacters(in: .whitespaces)
            result[estimate.index] = result[estimate.index].withAmount(estimate.quantity, unit: unit)
            filled.insert(estimate.index)
        }
        return result
    }
}

/// One editable row in the review sheet: a missing ingredient and the amount the user is about to accept.
struct AmountEstimateDraftRow: Identifiable, Equatable, Sendable {
    let index: Int
    let name: String
    var quantityText: String
    var unit: String
    var id: Int { index }
}

/// Turns suggestions into editable rows and the user's edits back into estimates — the review sheet's only logic.
enum AmountEstimateDraft {
    /// One row per missing ingredient, pre-filled with the first suggestion for it (blank when there was none).
    static func rows(for request: AmountEstimateRequest, ingredients: [Ingredient],
                     estimates: [AmountEstimate]) -> [AmountEstimateDraftRow] {
        request.missingIndices.compactMap { index in
            guard ingredients.indices.contains(index) else { return nil }
            let suggestion = estimates.lazy.filter { $0.index == index }.map(inSmallUnits).first(where: isUsable)
            return AmountEstimateDraftRow(
                index: index,
                name: ingredients[index].displayName,
                quantityText: suggestion.map { editableText($0.quantity) } ?? "",
                unit: suggestion?.unit.trimmingCharacters(in: .whitespaces) ?? ""
            )
        }
    }

    /// 0.004 kg as 4 g and 0.5 l as 500 ml: the recipe page rounds to cooking fractions, so it would show "0 kg".
    private static func inSmallUnits(_ estimate: AmountEstimate) -> AmountEstimate {
        let smaller = ["kg": "g", "l": "ml"][UnitConversion.canonicalUnit(estimate.unit)]
        guard let smaller, estimate.quantity < 1 else { return estimate }
        return AmountEstimate(index: estimate.index, quantity: estimate.quantity * 1000, unit: smaller)
    }

    /// The model can suggest any number. One past what a grocery line holds, or under a tenth of its unit (the
    /// recipe page shows 0.05 tsp as "0 tsp"), is no help to a cook. Also false for a not-a-number amount.
    private static func isUsable(_ estimate: AmountEstimate) -> Bool {
        estimate.quantity >= 0.1 && estimate.quantity <= Double(ShoppingListModel.maxQuantity(unit: estimate.unit))
    }

    /// Rows left with a readable positive amount ("200", "1.5", "1 1/2", "1,500"), read as the recipe editor reads its
    /// amount field; blank or unreadable rows stay missing.
    static func estimates(from rows: [AmountEstimateDraftRow]) -> [AmountEstimate] {
        rows.compactMap { row in
            let quantity = RecipeWizardBuilder.parseAmount(row.quantityText.trimmed, unit: row.unit)
            guard quantity > 0 else { return nil }
            return AmountEstimate(index: row.index, quantity: quantity, unit: row.unit)
        }
    }

    /// Plain digits the number pad can edit, never "½": at most two decimals.
    static func editableText(_ quantity: Double) -> String {
        FractionFormatter.decimal(quantity, digits: 2)
    }
}

#if DEBUG
/// UI-test estimator (`-fake-amount-estimates`): suggests 200 g for every gap so Screenshots can show the review sheet
/// on simulators without Apple Intelligence.
struct FakeIngredientAmountEstimator: IngredientAmountEstimating {
    var isAvailable: Bool { true }
    func estimateAmounts(for request: AmountEstimateRequest) async throws -> [AmountEstimate]? {
        request.missingIndices.map { AmountEstimate(index: $0, quantity: 200, unit: "g") }
    }
}
#endif

/// The estimator for this device: the on-device model where available, otherwise one that always declines.
func makeIngredientAmountEstimator() -> IngredientAmountEstimating {
    #if DEBUG
    if LaunchArgument.fakeAmountEstimates.isPassed() { return FakeIngredientAmountEstimator() }
    #endif
    #if canImport(FoundationModels)
    if #available(iOS 26.0, *) {
        return FoundationModelsAmountEstimator()
    }
    #endif
    return UnavailableIngredientAmountEstimator()
}

#if canImport(FoundationModels)
import FoundationModels

/// On-device (private/free/offline) amount estimation via guided generation; nil when the model can't run.
@available(iOS 26.0, *)
struct FoundationModelsAmountEstimator: IngredientAmountEstimating {
    var isAvailable: Bool { SystemLanguageModel.default.isAvailable }

    @Generable
    struct GeneratedAmount {
        @Guide(description: "The number of the MISSING ingredient in the list")
        var ingredientNumber: Int
        @Guide(description: "A typical quantity for this recipe and serving size, e.g. 200")
        var quantity: Double
        @Guide(description: "The unit, e.g. g, ml, tbsp, tsp; empty for whole items such as eggs or onions")
        var unit: String
    }

    @Generable
    struct GeneratedAmounts {
        @Guide(description: "One entry per MISSING ingredient")
        var amounts: [GeneratedAmount]
    }

    func estimateAmounts(for request: AmountEstimateRequest) async throws -> [AmountEstimate]? {
        guard isAvailable else { return nil }
        let instructions = """
        You help a home cook fill in ingredient amounts a recipe left out. For each ingredient marked MISSING, \
        suggest a typical amount for this dish and serving size. Leave ingredients that have an amount alone.
        """
        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(to: request.prompt, generating: GeneratedAmounts.self)
        return response.content.amounts.map {
            AmountEstimate(index: $0.ingredientNumber - 1, quantity: $0.quantity, unit: $0.unit)
        }
    }
}
#endif
