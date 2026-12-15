import Foundation

/// "Plan my week": one card per empty dinner, drawn by the Fill-my-week rules — quick on weeknights, longer ones at
/// weekends, not the same cuisine two nights running, kitchen items that are expiring first, then favourites and
/// well-rated dishes. ♥ plans the card for its night; ✕ shows another dish for the same night. A dish already on the
/// week or picked here is never dealt again; one passed on comes back on a later night only once the fresh ones are
/// gone, so a small library still fills the week; one passed in an earlier deck (`PlanDeckMemory`, 30 days) starts out
/// passed. A night marked busy deals quick dishes first (the shortest cook
/// when nothing is quick), whatever the day. Dishes that clash with the cook's food preferences are never dealt
/// (`FoodPreferenceMatcher`, as on Discover). Pure value type, seeded, so the deck is testable.
struct PlanDeck {
    struct Card: Equatable, Identifiable {
        let day: Date
        let recipe: RecipeModel
        let reason: String
        var id: String { "\(day.timeIntervalSinceReferenceDate)-\(recipe.id)" }
    }

    struct Pick: Equatable {
        let day: Date
        let recipe: RecipeModel
    }

    /// One dish the deck can deal, with what the rules need worked out once.
    private struct Candidate {
        let recipe: RecipeModel
        let minutes: Int
        let cuisine: String?
        /// Expiring kitchen items this dish uses, in kitchen order.
        let expiring: [String]
    }

    /// Longer than this on a weeknight counts against a dish.
    static let longWeeknightMinutes = 45

    /// The empty dinners being planned, in order.
    let days: [Date]
    private(set) var dayIndex = 0
    private(set) var current: Card?
    private(set) var picks: [Pick] = []
    /// Dishes passed on in this deck with Not this one / swipe left, in order — Busy night and Leave open aren't
    /// passes. What the cook's 30-day memory (`PlanDeckMemory`) records.
    private(set) var passes: [RecipeModel] = []
    /// Left open across midnight until every night was over (`dropPastNights`): the closing card says so.
    private(set) var nightsEnded = false
    private let candidates: [Candidate]
    /// The cook's food preferences left at least one dish out of the deck.
    private let preferencesLeftSomeOut: Bool
    /// On the week already or picked here: never dealt again.
    private var taken: Set<UUID>
    /// Passed on for some night (here or in a recent deck): dealt again only behind every fresh dish.
    private var passed: Set<UUID>
    /// Already shown for the night being planned.
    private var shownTonight: Set<UUID> = []
    /// Nights the cook marked busy in this deck: quick dishes first.
    private var busyDays: Set<Date> = []
    /// Cuisine of each dinner already on the plan (or picked here), by start of day.
    private var cuisineByDay: [Date: String]
    private let calendar: Calendar

    /// - Parameters:
    ///   - days: the empty dinners to plan (see `emptyDinnerDays`).
    ///   - plannedThisWeek: the week's existing plans — their dishes aren't dealt again and their cuisines count for
    ///     variety.
    ///   - expiringItemNames: kitchen items expiring soon, most urgent first.
    ///   - recentlyPassed: dishes passed on in a recent deck (`PlanDeckMemory`): dealt behind fresh ones.
    ///   - preferences: the cook's food preferences — dishes that don't fit are never dealt.
    init(
        days: [Date],
        recipes: [RecipeModel],
        plannedThisWeek: [MealPlanModel],
        expiringItemNames: [String],
        recentlyPassed: Set<UUID> = [],
        preferences: FoodPreferences = .empty,
        seed: UInt64,
        calendar: Calendar = .current
    ) {
        self.calendar = calendar
        self.days = days.map { calendar.startOfDay(for: $0) }
        let byID = Dictionary(recipes.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        taken = Set(plannedThisWeek.map(\.recipeId))
        passed = recentlyPassed
        var cuisines: [Date: String] = [:]
        for plan in plannedThisWeek where plan.mealTime == .dinner {
            if let cuisine = byID[plan.recipeId].flatMap(Self.cuisineKey) {
                cuisines[calendar.startOfDay(for: plan.date)] = cuisine
            }
        }
        cuisineByDay = cuisines

        let expiringTerms = expiringItemNames.compactMap { name in
            KitchenRecipeMatcher.matchTerm(name).map { (name, $0) }
        }
        // Mains first, then preferences: when every main clashes the deck runs dry rather than dealing a pudding.
        let dinners = Self.dinnerRecipes(recipes)
        let fitting = FoodPreferenceMatcher.suggestions(from: dinners, for: preferences)
        preferencesLeftSomeOut = fitting.count < dinners.count
        var generator = SeededGenerator(seed: seed)
        candidates = fitting
            .sorted { $0.name < $1.name }
            .shuffled(using: &generator)
            .map { recipe in
                // Normalising is regex work: skip it for the whole library when nothing is expiring.
                let terms: [KitchenRecipeMatcher.MatchTerm] = expiringTerms.isEmpty
                    ? [] : recipe.ingredients.compactMap { KitchenRecipeMatcher.matchTerm($0.name) }
                let uses = expiringTerms.filter { item in
                    terms.contains { KitchenRecipeMatcher.ingredientMatches($0, item.1) }
                }.map(\.0)
                return Candidate(recipe: recipe, minutes: recipe.totalMinutes,
                                 cuisine: Self.cuisineKey(recipe), expiring: uses)
            }
        current = deal()
    }

    /// Days from today to the end of `week` with no dinner planned: the nights Plan my week deals (`PlanWeek.action`).
    static func emptyDinnerDays(
        week: [Date], plans: [MealPlanModel], today: Date, calendar: Calendar = .current
    ) -> [Date] {
        let start = calendar.startOfDay(for: today)
        return week
            .map { calendar.startOfDay(for: $0) }
            .filter { $0 >= start }
            .filter { day in !MealPlanModel.hasDinner(on: day, plans: plans, calendar: calendar) }
    }

    /// Dinner courses (`RecipeCourse`); a library with none offers everything.
    static func dinnerRecipes(_ recipes: [RecipeModel]) -> [RecipeModel] {
        let mains = recipes.filter(RecipeCourse.isDinner)
        return mains.isEmpty ? recipes : mains
    }

    var isFinished: Bool { current == nil }

    /// "2 of 5" — the night being planned, counted from 1.
    var position: (night: Int, of: Int) {
        (min(dayIndex + 1, days.count), days.count)
    }

    /// The closing card's heading and line once every night has been dealt.
    var finishedCopy: (title: String, message: String) {
        if !picks.isEmpty {
            let dinners = picks.count == 1 ? "1 dinner" : "\(picks.count) dinners"
            return ("\(dinners) planned", "They're on your week. Tap one there to cook it.")
        }
        if nightsEnded {
            return ("It's a new day", "Open Plan my week again to plan from tonight.")
        }
        if days.isEmpty {
            return ("Your week is planned", "Every dinner from today has a dish.")
        }
        if preferencesLeftSomeOut {
            return ("That's every dish for now",
                    "Plan the rest from your week, or add recipes that suit your food preferences on Recipes.")
        }
        return ("That's every dish for now", "Plan the rest from your week, or add recipes on Recipes for more to choose from.")
    }

    /// Plans the current card's dish for its night and moves to the next night.
    mutating func plan() {
        guard let card = current else { return }
        picks.append(Pick(day: card.day, recipe: card.recipe))
        taken.insert(card.recipe.id)
        if let cuisine = Self.cuisineKey(card.recipe) { cuisineByDay[card.day] = cuisine }
        nextNight()
    }

    /// Passes on the current dish and deals another for the same night (or moves on when none is left).
    mutating func skip() {
        guard let card = current else { return }
        passed.insert(card.recipe.id)
        passes.append(card.recipe)
        current = deal()
    }

    var isCurrentNightBusy: Bool {
        current.map { busyDays.contains($0.day) } ?? false
    }

    /// Marks the current night busy (or not) and deals the best dish for it again. The card on screen can come back;
    /// others already shown for this night don't (the cook said no to them for it).
    mutating func setBusy(_ busy: Bool) {
        guard let card = current, busy != busyDays.contains(card.day) else { return }
        if busy { busyDays.insert(card.day) } else { busyDays.remove(card.day) }
        shownTonight.remove(card.recipe.id)
        current = deal()
    }

    /// Leaves the current night empty and moves to the next one; its dish stays fresh for the nights after.
    mutating func skipNight() {
        guard current != nil else { return }
        nextNight()
    }

    /// Left open across midnight: moves past every night before `today`, so a dish is never planned on a night that's
    /// over. Picks already made stay. Returns whether the card on screen changed.
    @discardableResult
    mutating func dropPastNights(today: Date) -> Bool {
        guard isNightOver(today: today) else { return false }
        let start = calendar.startOfDay(for: today)
        while dayIndex < days.count, days[dayIndex] < start { dayIndex += 1 }
        shownTonight = []
        current = deal()
        // Only when no night is left: one dropped on the way to tonight still ends on the usual copy.
        nightsEnded = current == nil
        return true
    }

    /// The night on screen ended before `today` (the deck was left open across midnight).
    func isNightOver(today: Date) -> Bool {
        guard let card = current else { return false }
        return card.day < calendar.startOfDay(for: today)
    }

    /// Plan it, unless the night on screen is over: then the deck moves to tonight and nothing is planned (nil), so
    /// a dish is never saved on a past night.
    mutating func planCurrent(today: Date) -> Pick? {
        guard !dropPastNights(today: today), let card = current else { return nil }
        plan()
        return Pick(day: card.day, recipe: card.recipe)
    }

    private mutating func nextNight() {
        dayIndex += 1
        shownTonight = []
        current = deal()
    }

    /// The best dish not yet shown for the current night, fresh ones before passed ones; a night with nothing left
    /// is left empty.
    private mutating func deal() -> Card? {
        while dayIndex < days.count {
            let day = days[dayIndex]
            // A busy night ranks by time first: a quick dish passed on earlier beats a fresh long cook, but among
            // equally quick ones fresh still comes first.
            let busy = busyDays.contains(day)
            var best: (candidate: Candidate, rank: (Int, Int, Int))?  // (time, fresh, score)
            for candidate in candidates {
                let id = candidate.recipe.id
                guard !taken.contains(id), !shownTonight.contains(id) else { continue }
                let rank = (busy ? busyTimeRank(candidate) : 0, passed.contains(id) ? 0 : 1, score(candidate, on: day))
                if best.map({ rank > $0.rank }) ?? true { best = (candidate, rank) }
            }
            if let best {
                shownTonight.insert(best.candidate.recipe.id)
                return Card(day: day, recipe: best.candidate.recipe, reason: reason(best.candidate, on: day))
            }
            dayIndex += 1
            shownTonight = []
        }
        return nil
    }

    private func isWeekend(_ day: Date) -> Bool { calendar.isDateInWeekend(day) }

    private func neighbourCuisines(of day: Date) -> [String] {
        [-1, 1].compactMap { offset in
            // Re-anchored: where DST starts at midnight, day + 1 isn't that day's start.
            calendar.date(byAdding: .day, value: offset, to: day).flatMap { cuisineByDay[calendar.startOfDay(for: $0)] }
        }
    }

    /// Busy nights: every quick dish ranks equal and above the rest, then the shorter cook; untimed counts as an hour.
    private func busyTimeRank(_ candidate: Candidate) -> Int {
        guard RecipePicks.quickMinutes(of: candidate.recipe) == nil else { return 0 }
        return -(candidate.minutes > 0 ? candidate.minutes : 60)
    }

    private func score(_ candidate: Candidate, on day: Date) -> Int {
        var total = 0
        let quick = RecipePicks.quickMinutes(of: candidate.recipe) != nil
        if busyDays.contains(day) {
            // Time already ranked first (busyTimeRank); the rules below only break ties.
        } else if isWeekend(day) {
            if candidate.minutes > RecipePicks.quickLimitMinutes { total += 1 }
        } else if quick {
            total += 3
        } else if candidate.minutes > Self.longWeeknightMinutes {
            total -= 3
        }
        if let cuisine = candidate.cuisine, neighbourCuisines(of: day).contains(cuisine) { total -= 4 }
        total += min(candidate.expiring.count, 2) * 2
        if candidate.recipe.isFavorite { total += 1 }
        if candidate.recipe.rating >= 4 { total += 1 }
        return total
    }

    /// Why this dish, for this night — the strongest rule that picked it.
    private func reason(_ candidate: Candidate, on day: Date) -> String {
        if busyDays.contains(day) {
            guard candidate.minutes > 0 else { return "Check the cook time suits a busy night" }
            let time = DurationFormatter.label(minutes: candidate.minutes)
            return RecipePicks.quickMinutes(of: candidate.recipe) != nil
                ? "Quick for a busy night · \(time)" : "Shortest cook left for a busy night · \(time)"
        }
        if let item = candidate.expiring.first {
            return "Uses your \(item.lowercased()) while it's fresh"
        }
        let minutes = candidate.minutes
        if !isWeekend(day), RecipePicks.quickMinutes(of: candidate.recipe) != nil {
            return "Quick for a weeknight · \(DurationFormatter.label(minutes: minutes))"
        }
        if isWeekend(day), minutes > RecipePicks.quickLimitMinutes {
            return "A weekend cook · \(DurationFormatter.label(minutes: minutes))"
        }
        if candidate.recipe.isFavorite { return "One of your favourites" }
        if candidate.recipe.rating >= 4 { return "You rated it \(candidate.recipe.rating) stars" }
        if let cuisine = candidate.recipe.cuisine?.trimmingCharacters(in: .whitespacesAndNewlines), !cuisine.isEmpty {
            return "A night of \(cuisine) food"
        }
        return "Something new for the week"
    }

    private static func cuisineKey(_ recipe: RecipeModel) -> String? {
        let key = recipe.cuisine.map(RecipeFilterCriteria.cuisineKey) ?? ""
        return key.isEmpty ? nil : key
    }
}
