import Foundation

/// The one card under Today's hero (design pass, owner 2026-11-28: one screen, Screen rule 3). Red stub.
enum TodayContextCard: Equatable {
    case nudge(TodayNudge)
    case planTomorrow(RecipeModel)

    static func pick(nudge: TodayNudge?, planTomorrow: RecipeModel?, isNewUser: Bool) -> TodayContextCard? {
        nil
    }
}

/// The one "add a recipe" card Today shows. Red stub.
enum TodayAddCard: Equatable {
    case clipboard
    case firstRecipe

    static func pick(clipboardOffered: Bool, isNewUser: Bool) -> TodayAddCard? {
        nil
    }
}
