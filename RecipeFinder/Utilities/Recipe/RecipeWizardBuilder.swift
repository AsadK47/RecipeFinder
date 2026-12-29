import Foundation

/// Pure recipe-assembly logic extracted from `RecipeWizardView` so validation/construction is testable without a running UI.
enum RecipeWizardBuilder {

    /// Validation-alert errors; wording matches the wizard's originals so the extraction is behaviour-preserving.
    enum BuilderError: LocalizedError {
        case missingIngredients
        case missingInstructions

        var errorDescription: String? {
            switch self {
            case .missingIngredients:
                return "Please add at least one ingredient"
            case .missingInstructions:
                return "Please add at least one cooking instruction"
            }
        }
    }

    /// What the user has entered, compared by content only (row ids and blank rows ignored), so the wizard can tell
    /// whether Cancel would throw away real edits.
    struct Draft: Equatable {
        let name: String
        let prepTime: Int
        let cookTime: Int
        let difficulty: String
        let category: String
        let servings: Int
        let ingredients: [[String]]
        /// Each `ingredients` row's group ("" = none), kept parallel so a regrouping counts as an edit.
        let ingredientSections: [String]
        let prePrep: [String]
        let steps: [String]
        let notes: String
        let tags: [String]
        let cuisine: String
        let imageReference: String?
        let galleryReferences: [String]

        init(
            name: String, prepTime: Int, cookTime: Int, difficulty: String, category: String, servings: Int,
            ingredientItems: [RecipeWizardView.IngredientItem], prePrepSteps: [EditableStep],
            mainInstructions: [EditableStep], notes: String, tags: [String], cuisine: String,
            imageReference: String?, galleryReferences: [String]
        ) {
            self.name = name.trimmed
            self.prepTime = prepTime
            self.cookTime = cookTime
            self.difficulty = difficulty
            self.category = category
            self.servings = servings
            let filled = ingredientItems.filter { item in
                [item.quantity, item.unit, item.name].contains { !$0.trimmed.isEmpty }
            }
            self.ingredients = filled.map { [$0.quantity.trimmed, $0.unit.trimmed, $0.name.trimmed] }
            self.ingredientSections = filled.map(\.section.trimmed)
            self.prePrep = prePrepSteps.nonEmptyTexts
            self.steps = mainInstructions.nonEmptyTexts
            self.notes = notes.trimmed
            self.tags = tags
            self.cuisine = cuisine.trimmed
            self.imageReference = imageReference
            self.galleryReferences = galleryReferences
        }
    }

    /// The three difficulty levels, easiest first — the one list the editor and the filter sheet both show.
    static let difficultyLevels = Difficulty.allCases.map(\.rawValue)

    /// Maps a free-text difficulty label onto one of the wizard's three levels (rules on `Difficulty(parsing:)`).
    static func normalizeDifficulty(_ raw: String) -> String {
        Difficulty(parsing: raw).rawValue
    }

    /// Non-blank ingredient rows as domain `Ingredient`s, trimmed. A blank amount stays 0 ("no amount", shown as a
    /// plain line) — the same rule as `IngredientLineParser`; it used to become a made-up 1 ("1 salt").
    /// Fractions ("1/2", "1 1/2", "⅓") and decimal commas ("1,5") parse; an amount in words ("a few") isn't lost —
    /// it's kept at the front of the name with amount 0.
    static func makeIngredients(from items: [RecipeWizardView.IngredientItem]) -> [Ingredient] {
        items.compactMap { makeIngredient(from: $0) }
    }

    private static func makeIngredient(from item: RecipeWizardView.IngredientItem) -> Ingredient? {
        var name = item.name.trimmed
        guard !name.isEmpty else { return nil }
        let text = item.quantity.trimmed
        var quantity = 0.0
        if startsWithNumber(text) {
            quantity = parseAmount(text, unit: item.unit.trimmed)
        } else if !text.isEmpty {
            name = "\(text) \(name)"
        }
        let section = item.section.trimmed
        return Ingredient(baseQuantity: quantity, unit: item.unit.trimmed, name: name,
                          section: section.isEmpty ? nil : section)
    }

    /// A stored ingredient as an editor row, exactly as written — "egg (large)" keeps its bracket, "tins" its unit,
    /// an amount-less "2 eggs" its number in the name.
    static func item(for ingredient: Ingredient) -> RecipeWizardView.IngredientItem {
        RecipeWizardView.IngredientItem(
            quantity: ingredient.baseQuantity > 0 ? IngredientLineText.editorAmount(ingredient.baseQuantity) : "",
            unit: ingredient.unit.trimmed, name: ingredient.writtenName, section: ingredient.section ?? "")
    }

    /// Like `makeIngredients(from:)`, but a row still reading as the editor first showed it keeps its stored
    /// ingredient exactly (id, amount, unit, name; group taken from the row): the line parser drops most brackets,
    /// canonicalises units and lifts numbers out of names, so re-reading an untouched line rewrote it.
    static func makeIngredients(
        from items: [RecipeWizardView.IngredientItem], keeping stored: [Ingredient]
    ) -> [Ingredient] {
        // Matched on the row exactly as shown (the text box keeps untouched rows as they were, never re-parsed);
        // each stored ingredient is claimed once, same group first, so identical lines keep their own.
        var unclaimed: [(row: String, ingredient: Ingredient)] = stored.map { ingredient in
            (IngredientTextBlock.line(for: item(for: ingredient)), ingredient)
        }
        return items.compactMap { item in
            let row = IngredientTextBlock.line(for: item)
            guard !row.isEmpty else { return nil }
            let section = item.section.trimmed
            guard let index = unclaimed.firstIndex(where: { $0.row == row && ($0.ingredient.section ?? "").trimmed == section })
                    ?? unclaimed.firstIndex(where: { $0.row == row }) else {
                return makeIngredient(from: item)
            }
            var kept = unclaimed.remove(at: index).ingredient
            kept.section = section.isEmpty ? nil : section
            return kept
        }
    }

    /// The amount field's number: unicode fractions, "1 1/2", a thousands comma ("1,250" → 1250; `unit` tells
    /// "1,500 kg" apart, see `IngredientLineParser.joiningThousands`), a European decimal comma ("1,5" → 1.5)
    /// and a comma left at the end while typing ("5," → 5, "1½," → 1.5).
    static func parseAmount(_ text: String, unit: String = "") -> Double {
        let digits = NumberText.asciiDigits(text).replacingOccurrences(of: "(?<=[\\d\(NumberText.fractionGlyphString)])\\s*,\\s*$", with: "", options: .regularExpression)
        let decimalPoint = IngredientLineParser.joiningThousands(digits, unit: unit).replacingOccurrences(of: #"^(\d*),(\d+)"#, with: "$1.$2", options: .regularExpression)
        let normalised = IngredientLineParser.normaliseUnicodeFractions(decimalPoint)
        let leadingZero = normalised.hasPrefix(".") ? "0" + normalised : normalised
        return IngredientLineParser.parseQuantity(leadingZero)
    }

    /// Digits, ".5", ",5" or a unicode fraction ("½") — anything else in the amount field is words ("a few").
    static func startsWithNumber(_ text: String) -> Bool {
        // The fraction normaliser pads with spaces ("½" → " 1/2 "), so trim before looking at the first character.
        guard let first = IngredientLineParser.normaliseUnicodeFractions(text).trimmed.first else { return false }
        return first.isNumber || first == "." || first == ","
    }

    /// Validates inputs, throwing on first failure in the wizard's original order (name → servings → ingredients → instructions) so the same alert appears.
    static func validate(
        name: String,
        servings: Int,
        ingredientItems: [RecipeWizardView.IngredientItem],
        mainInstructions: [EditableStep]
    ) throws {
        try Validator.validateRecipeName(name)
        try Validator.validateServings(servings)
        guard !makeIngredients(from: ingredientItems).isEmpty else {
            throw BuilderError.missingIngredients
        }
        guard !mainInstructions.nonEmptyTexts.isEmpty else {
            throw BuilderError.missingInstructions
        }
    }

    /// Builds the final recipe from validated inputs. Call `validate` first.
    static func assemble(
        recipeId: UUID,
        name: String,
        category: String,
        difficulty: String,
        prepTime: Int,
        cookTime: Int,
        servings: Int,
        ingredientItems: [RecipeWizardView.IngredientItem],
        prePrepSteps: [EditableStep],
        mainInstructions: [EditableStep],
        notes: String,
        imageReference: String?,
        isFavorite: Bool,
        tags: [String] = [],
        cuisine: String? = nil,
        photoNames: [String] = [],
        sourceText: String? = nil,
        storedIngredients: [Ingredient] = []
    ) -> RecipeModel {
        RecipeModel(
            id: recipeId,
            name: name.trimmed,
            category: category,
            difficulty: difficulty,
            prepTime: "\(prepTime) minutes",
            cookingTime: "\(cookTime) minutes",
            baseServings: servings,
            currentServings: servings,
            ingredients: makeIngredients(from: ingredientItems, keeping: storedIngredients),
            prePrepInstructions: prePrepSteps.nonEmptyTexts,
            instructions: mainInstructions.nonEmptyTexts,
            notes: notes,
            imageName: imageReference,
            isFavorite: isFavorite,
            tags: tags,
            cuisine: cuisine,
            photoNames: photoNames,
            sourceText: sourceText
        )
    }

    /// An edit only covers the wizard's fields; carry over everything else from the stored recipe. Without this, editing
    /// reset rating + dietary info and flipped bundled recipes to "user" ones (re-enabling source re-checks and badges).
    static func mergeEdit(_ edited: RecipeModel, onto stored: RecipeModel) -> RecipeModel {
        var merged = edited
        merged.isSampleRecipe = stored.isSampleRecipe
        merged.rating = stored.rating
        merged.dietaryInfo = stored.dietaryInfo
        merged.cookCount = stored.cookCount
        merged.lastCookedAt = stored.lastCookedAt
        merged.sourceText = edited.sourceText ?? stored.sourceText
        return merged
    }
}

/// Manual entry as one text area: one ingredient per line, parsed by the same `IngredientLineParser` imports use,
/// so typing, pasting and importing produce identical rows.
enum IngredientTextBlock {
    /// Rows for each non-blank line, in order; a header line ("For the sauce:") groups the rows below it.
    static func items(from text: String) -> [RecipeWizardView.IngredientItem] {
        items(from: text, reusing: [])
    }

    /// Like `items(from:)`, but a line still reading exactly as one of `previous` wrote it keeps that row (each once,
    /// same group first), so seeding the box or editing one line never re-parses the rest — the parser would turn
    /// "1 egg (large)" into "1 egg" and "tins" into "can", and the save could no longer tell them from an edit.
    /// A header line for any of `previous`' groups or `knownGroups` stays a header.
    static func items(
        from text: String, reusing previous: [RecipeWizardView.IngredientItem], knownGroups: Set<String> = []
    ) -> [RecipeWizardView.IngredientItem] {
        var unclaimed = previous
        let titles = knownGroups.union(Self.groups(in: previous))
        return IngredientSections.items(
            fromLines: text.components(separatedBy: .newlines), knownTitles: titles
        ) { line, section in
            let group = section ?? ""
            if let index = unclaimed.firstIndex(where: { Self.line(for: $0) == line && $0.section.trimmed == group })
                ?? unclaimed.firstIndex(where: { Self.line(for: $0) == line }) {
                var kept = unclaimed.remove(at: index)
                kept.section = group
                return kept
            }
            let parsed = IngredientLineParser.parse(line)
            return RecipeWizardView.IngredientItem(
                quantity: parsed.quantityText, unit: parsed.unit, name: parsed.name, section: section ?? "")
        }
    }

    /// The non-empty group names the rows carry.
    static func groups(in items: [RecipeWizardView.IngredientItem]) -> Set<String> {
        Set(items.map(\.section.trimmed).filter { !$0.isEmpty })
    }

    /// The text area's contents for existing rows ("200 g flour"), with a header line where each group starts; rows
    /// without a name are dropped.
    static func text(from items: [RecipeWizardView.IngredientItem]) -> String {
        let named = items.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        return IngredientSections.lines(named, section: { $0.section.trimmed.isEmpty ? nil : $0.section.trimmed }) {
            line(for: $0)
        }
        .joined(separator: "\n")
    }

    /// One row as the text box writes it: "200 g flour".
    static func line(for item: RecipeWizardView.IngredientItem) -> String {
        [item.quantity.trimmingCharacters(in: .whitespaces), item.unit, item.name.trimmingCharacters(in: .whitespaces)]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

/// Steps as one text area: one step per line; blank lines and pasted numbering ("1.", "2)", "Step 3:") are dropped.
enum StepTextBlock {
    static func steps(from text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { line in
                line.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: #"^(?:step\s*)?\d+\s*(?:[.)](?!\d)|:)\s*"#, with: "",
                                          options: [.regularExpression, .caseInsensitive])
                    .trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.isEmpty }
    }

    static func text(from steps: [String]) -> String {
        steps.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
