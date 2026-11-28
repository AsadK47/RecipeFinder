import Foundation

/// Everything Today shows, built once per data change from the stores' current state. Pure so the wiring between the
/// parts (tomorrow's plans, the week's plans, Tonight's picks left out of "Plan tomorrow", the one context card) is
/// testable without the view.
struct TodaySnapshot: Equatable {
    let feed: TodayFeed
    /// Next seven days' plans — only its one-tap Plan tomorrow pick shows (Plan owns the week).
    let week: TodayWeek
    /// The one card under the hero (`TodayContextCard.pick`).
    let context: TodayContextCard?

    /// - Parameter plansOn: the meal plans on a given day (the planner's own lookup, so recurring copies count).
    static func make(
        recipes: [RecipeModel],
        plansOn: (Date) -> [MealPlanModel],
        kitchenItemNames: [String],
        inventoryItems: [KitchenInventoryModel],
        eatAt: Int = TonightTiming.defaultEatAt,
        now: Date,
        calendar: Calendar = .current
    ) -> TodaySnapshot {
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        let feed = TodayFeed.make(
            recipes: recipes,
            todaysPlans: plansOn(now),
            kitchenItemNames: kitchenItemNames,
            tomorrowsPlans: tomorrow == now ? [] : plansOn(tomorrow),
            inventoryItems: inventoryItems,
            eatAt: eatAt,
            now: now,
            calendar: calendar
        )
        let weekPlans = (0..<TodayWeek.dayCount).flatMap { offset in
            calendar.date(byAdding: .day, value: offset, to: now).map(plansOn) ?? []
        }
        let week = TodayWeek.make(recipes: recipes, plans: weekPlans, tonightIDs: feed.leadIDs, now: now, calendar: calendar)
        return TodaySnapshot(
            feed: feed,
            week: week,
            context: TodayContextCard.pick(nudge: feed.nudge, planTomorrow: week.planTomorrow, isNewUser: feed.isNewUser)
        )
    }
}
