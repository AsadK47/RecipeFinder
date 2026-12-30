// Built by tools/legacy-seed.py beside one commit's TextRecipeParser and IngredientLineParser: prints each recipe that
// commit's PersonalRecipeSeedService would have saved, as JSON.
import Foundation

enum RecipeWizardView {
    struct PrefilledRecipeData {
        let name: String?
        let description: String?
        let ingredients: [String]?
        let instructions: [String]?
        var prePrepInstructions: [String]? = nil
        let prepTime: Int?
        let cookTime: Int?
        let servings: Int?
        let difficulty: String?
        let notes: String?
        let category: String?
        let isFavorite: Bool?
        let imageURL: String?
        var tags: [String]? = nil
        var cuisine: String? = nil
        var galleryImageURLs: [String]? = nil
    }
}

struct Entry: Decodable { let name: String; let rawText: String }
struct Line: Encodable { let quantity: Double; let unit: String; let name: String }
struct Seeded: Encodable {
    let entry, name: String
    let servings: Int
    let prepTime, cookingTime: String
    let ingredients: [Line]
    let instructions: [String]
    let fingerprint: String
}

let entries = try JSONDecoder().decode([Entry].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
let seeded = entries.compactMap { entry -> Seeded? in
    guard let prefill = TextRecipeParser.parse(entry.rawText) else { return nil }
    // As in PersonalRecipeSeedService.makeModel.
    let name = prefill.name.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 } ?? entry.name
    var lines = (prefill.ingredients ?? []).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.map { line -> Line in
        let parsed = IngredientLineParser.parse(line)
        return Line(quantity: parsed.quantity, unit: parsed.unit, name: parsed.name)
    }
    if lines.isEmpty { lines = [Line(quantity: 1, unit: "", name: "See recipe")] }
    let prep = prefill.prepTime.map { "\($0) minutes" } ?? "10 minutes"
    let cook = prefill.cookTime.map { "\($0) minutes" } ?? "30 minutes"
    let steps = prefill.instructions ?? []
    return Seeded(
        entry: entry.name, name: name, servings: prefill.servings ?? 4, prepTime: prep, cookingTime: cook,
        ingredients: lines, instructions: steps,
        fingerprint: LegacySeedText.fingerprint(
            name: name, category: prefill.category ?? "Main", difficulty: prefill.difficulty ?? "Medium",
            prepTime: prep, cookingTime: cook, servings: prefill.servings ?? 4,
            ingredients: lines.map { ($0.quantity, $0.unit, $0.name) },
            prePrep: prefill.prePrepInstructions ?? [], steps: steps, notes: prefill.notes ?? "", cuisine: prefill.cuisine ?? ""))
}
FileHandle.standardOutput.write(try JSONEncoder().encode(seeded))
