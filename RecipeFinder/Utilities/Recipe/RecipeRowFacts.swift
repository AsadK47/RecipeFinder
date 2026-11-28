import Foundation

/// What a My recipes row says under the name (design pass, Recipes tab): the total time, and the difficulty only when
/// it isn't Basic — most recipes are Basic, so saying it on every row was noise. A label that names no level (blank,
/// "Serves 4") shows nothing rather than a made-up middle level.
struct RecipeRowFacts: Equatable, Sendable {
    let time: String?
    let difficulty: String?

    init(recipe: RecipeModel) {
        time = recipe.hasTotalTime ? recipe.totalTime : nil
        let level = Difficulty(parsing: recipe.difficulty)
        difficulty = Difficulty.mentionsLevel(recipe.difficulty) && level != .basic ? level.rawValue : nil
    }

    /// VoiceOver reads what the row shows, in the same order.
    func accessibilityLabel(name: String) -> String {
        ([name] + [time, difficulty].compactMap { $0 }).joined(separator: ", ")
    }
}
