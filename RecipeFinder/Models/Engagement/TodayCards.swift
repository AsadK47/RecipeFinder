import Foundation

/// The one card under Today's hero, so Today fits one screen (design pass, owner 2026-11-28; Screen rule 3).
/// Most pressing first: a nudge (Prep ahead, then Use it up — `TodayNudge.pick` keeps an item going off *today*
/// ahead of prep, since it's wasted by tomorrow), else a one-tap Plan tomorrow. A new cook has no recipe of their own to
/// plan yet, so they get no Plan tomorrow.
enum TodayContextCard: Equatable {
    case nudge(TodayNudge)
    case planTomorrow(RecipeModel)

    static func pick(nudge: TodayNudge?, planTomorrow: RecipeModel?, isNewUser: Bool) -> TodayContextCard? {
        if let nudge { return .nudge(nudge) }
        guard !isNewUser, let planTomorrow else { return nil }
        return .planTomorrow(planTomorrow)
    }
}

/// The one "add a recipe" card Today shows: a copied link is the quickest way in, so it takes the place of the new
/// cook's "Bring in your first recipe" card (dismissing it brings that card back).
enum TodayAddCard: Equatable {
    case clipboard
    case firstRecipe

    static func pick(clipboardOffered: Bool, isNewUser: Bool) -> TodayAddCard? {
        if clipboardOffered { return .clipboard }
        return isNewUser ? .firstRecipe : nil
    }
}
