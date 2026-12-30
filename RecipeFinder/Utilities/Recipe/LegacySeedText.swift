import Foundation

/// Tells a built-in as the September to November 2026 builds seeded it from one the cook has changed since. Those builds
/// parsed the recipes on the phone, so no shipped version matches that text; `legacy_seed_fingerprints.json` holds the
/// fingerprint of every recipe each of those parsers produced (`tools/legacy-seed.py`, which compiles this file too).
enum LegacySeedText {
    /// 64-bit FNV-1a of the recipe's text, as hex. Ingredient names count in lower case: a copy saved again since may
    /// hold them title-cased.
    static func fingerprint(
        name: String, category: String, difficulty: String, prepTime: String, cookingTime: String, servings: Int,
        ingredients: [(quantity: Double, unit: String, name: String)],
        prePrep: [String], steps: [String], notes: String, cuisine: String
    ) -> String {
        let lines = ingredients.map { "\($0.quantity)\u{1D}\($0.unit)\u{1D}\($0.name.lowercased())" }
        let text = [
            name, category, difficulty, prepTime, cookingTime, "\(servings)", lines.joined(separator: "\u{1E}"),
            prePrep.joined(separator: "\u{1E}"), steps.joined(separator: "\u{1E}"), notes, cuisine
        ].joined(separator: "\u{1F}")
        let hash = text.utf8.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
        return String(hash, radix: 16)
    }
}
