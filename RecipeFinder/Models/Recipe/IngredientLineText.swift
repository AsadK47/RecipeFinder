import Foundation

/// The one home for an ingredient's "amount name" text ("200 g Butter, melted"), so the recipe screen, cook mode,
/// share, print, import preview and editor never drift apart. An amount is (quantity, unit), either part nil when absent.
enum IngredientLineText {
    typealias Amount = (quantity: String?, unit: String?)

    /// The amount column exactly as the recipe screen shows it: scaled, converted, snapped to cook-friendly fractions.
    static func amount(for ingredient: Ingredient, scaleFactor: Double, system: MeasurementSystem) -> Amount {
        let converted = UnitConversion.convert(
            value: ingredient.scaledQuantity(for: scaleFactor),
            unit: ingredient.unit,
            to: system,
            ingredientName: ingredient.name
        )
        // 0.1 kg as 100 g: the nearest cooking fraction is "⅛ kg" (125 g), and 0.05 kg would read "0 kg".
        let measured = UnitConversion.inSmallUnits(converted.quantity, unit: converted.unit)
            ?? UnitConversion.inSmallSpoons(converted.quantity, unit: converted.unit)
            ?? converted
        // The unit follows the number shown: 1.1 cups shows 1, so "1 cup".
        let shown = prettyQuantity(measured.quantity, unit: measured.unit)
        return (quantityText(shown), measured.unit.isEmpty ? nil : displayUnit(measured.unit, quantity: shown))
    }

    /// `ingredient` as a line scaled by `scaleFactor` shows it: "about 2 onions", saved with no amount, is 2 onions to scale, as in
    /// Groceries. At the recipe's own servings, or with a second number in it, the line stays as saved. Its notes in brackets, which the reading drops, go last.
    static func shown(_ ingredient: Ingredient, scaleFactor: Double) -> Ingredient {
        guard scaleFactor != 1, ingredient.withAmountAfterAbout != nil, IngredientLineParser.scalesAfterAbout(ingredient.writtenName) else { return ingredient }
        let (line, notes) = withoutNotes(ingredient.writtenName)
        guard let read = ingredient.renamed(line).withAmountAfterAbout else { return ingredient }
        return read.renamed(([read.writtenName] + notes).joined(separator: " "))
    }

    /// The text outside brackets, and each bracket whole: "onions (red (big)), sliced" is "onions, sliced" and "(red (big))".
    private static func withoutNotes(_ text: String) -> (line: String, notes: [String]) {
        var (line, note, notes, depth) = ("", "", [String](), 0)
        for character in text {
            if character == "(" { depth += 1 }
            if depth > 0 { note.append(character) } else { line.append(character) }
            guard character == ")", depth > 0 else { continue }
            depth -= 1
            if depth == 0 {
                notes.append(note)
                note = ""
            }
        }
        // Never closed: it stays where it was, at the end of the line.
        line += note
        return (line.replacingOccurrences(of: " ,", with: ","), notes)
    }

    /// The number as text, or nil when there's nothing to show, so no line ever reads "0 kg".
    private static func quantityText(_ quantity: Double) -> String? {
        let text = quantity > 0 ? FractionFormatter.format(quantity) : "0"
        return text == "0" ? nil : text
    }

    /// "200 g", "2", "pinch" — or "" when the line has no amount at all.
    static func text(_ amount: Amount) -> String {
        [amount.quantity, amount.unit].compactMap { $0 }.joined(separator: " ")
    }

    /// The amount, then the name: "200 g Butter", or just "Butter" when there's no amount.
    static func line(_ amount: Amount, name: String) -> String {
        let qty = text(amount)
        return qty.isEmpty ? name : "\(qty) \(name)"
    }

    /// The line as the recipe screen reads it (cook mode, shop sheet).
    static func line(for ingredient: Ingredient, scaleFactor: Double, system: MeasurementSystem) -> String {
        let shown = shown(ingredient, scaleFactor: scaleFactor)
        return line(amount(for: shown, scaleFactor: scaleFactor, system: system), name: shown.displayName)
    }

    /// The amount as the recipe gives it — unscaled, unconverted — for share, print, the import preview and the
    /// amount-estimate prompt, which all describe the recipe as written. A zero amount is nil, never "0".
    static func writtenAmount(for ingredient: Ingredient) -> Amount {
        let unit = ingredient.unit.trimmingCharacters(in: .whitespaces)
        return (quantityText(ingredient.baseQuantity),
                unit.isEmpty ? nil : displayUnit(unit, quantity: ingredient.baseQuantity))
    }

    /// "200 g Plain flour", "Salt and pepper, to taste" — the recipe as written.
    static func writtenLine(for ingredient: Ingredient) -> String {
        line(writtenAmount(for: ingredient), name: ingredient.displayName)
    }

    /// One line of the editor's ingredient box, which the editor parses back on save: the stored amount, unit and name
    /// as written, so the save no longer Title-Cases the name (it used to save "Salt And Pepper, To Taste"). The parser
    /// still drops most brackets, canonicalises units and reads a leading number in the name, so a save keeps the stored
    /// ingredient for every line left untouched (`RecipeWizardBuilder.makeIngredients(from:keeping:)`).
    static func editorLine(for ingredient: Ingredient) -> String {
        let unit = ingredient.unit.trimmingCharacters(in: .whitespaces)
        let quantity = ingredient.baseQuantity > 0 ? editorAmount(ingredient.baseQuantity) : nil
        let written = line((quantity, unit.isEmpty ? nil : unit), name: ingredient.writtenName)
        guard quantity == nil else { return written }
        // No amount is left out ("salt, to taste") unless the parser would then lift a number from later in the name
        // ("rice, about 200g" → 200 g); there the leading "0" stays, as before.
        return IngredientLineParser.parse(written).quantityText.isEmpty ? written : "0 \(written)"
    }

    /// The amount as the editor shows it: the first of "2½", a 6-decimal "250.5" or a 15-decimal number that both
    /// editor readers (amount field, text-box line) read back as `value` — "250½" read back as "250 1/2" (½ g) and
    /// "0.004" formatted as "0".
    static func editorAmount(_ value: Double) -> String {
        let candidates = [FractionFormatter.format(value), FractionFormatter.decimal(value)]
        let readsBack = { (text: String) in
            abs(RecipeWizardBuilder.parseAmount(text) - value) < 1e-9
                && abs(IngredientLineParser.parse("\(text) g x").quantity - value) < 1e-9
        }
        return candidates.first(where: readsBack) ?? FractionFormatter.decimal(value, digits: 15)
    }

    // Snaps converted quantities to cooking-sensible precision so conversions don't surface ugly values like "14.79 ml".
    /// Nearest of the fractions cooks use — eighths/quarters OR thirds, whichever is closer (⅓ used to become ⅜).
    static func prettyQuantity(_ q: Double, unit: String = "") -> Double {
        // Nearer 1/16 than ⅛. The eighths below would round these to 0 or double them; under 0.05 the number stays as it is.
        guard q >= 0.09375 else { return q >= 0.05 ? 0.0625 : q }
        if q >= 100 { return (q / 5).rounded() * 5 }
        let measure = UnitConversion.canonicalUnit(unit)
        if q >= 10 {
            // A quarter of a pound still matters at this size: half-pound steps read 6 kg (13.2 lb) as "13 lb".
            if measure == "lbs" { return (q * 4).rounded() / 4 }
            // Half an ounce matters; half a gram, millilitre or clove doesn't.
            let keepsHalves = UnitConversion.getUnitType(unit) != .none && !["g", "ml"].contains(measure)
            return keepsHalves ? (q * 2).rounded() / 2 : q.rounded()
        }
        // A quarter of a big measure is a lot of food: 18 oz is 1⅛ lb, not 1¼, and 1.1 kg read "1 kg", 100 g short.
        let stepsInEighths = q < 1 || ["lbs", "kg", "l"].contains(measure)
        return UnitConversion.nearestStepOrThird(q, step: stepsInEighths ? 0.125 : 0.25)
    }

    /// "L" (not "l", which reads as "I") and plural cups ("2 cups", not "2 cup").
    static func displayUnit(_ unit: String, quantity: Double) -> String {
        let lower = unit.lowercased()
        if lower == "l" { return "L" }
        if lower == "cup", quantity > 1 { return "cups" }
        return lower
    }
}
