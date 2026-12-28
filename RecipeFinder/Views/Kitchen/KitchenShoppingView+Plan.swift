import SwiftUI

// Groceries writes itself, slice 1: the "From your plan" card's data and action. The maths is pure and tested
// (`WeekGroceryPlan`); this is the glue to the managers.
extension KitchenShoppingView {
    /// The next seven days from today (`weekShoppingSummary` counts seven days from the given start).
    func refreshPlanNeeds() {
        let now = Date()
        today = Calendar.current.startOfDay(for: now)
        let summary = mealPlanning.weekShoppingSummary(forWeekStarting: now, recipes: recipeStore.recipes)
        let tracked = UseByDate.inventoryAtHome(items: kitchen.items, inventory: kitchen.inventoryItems, now: now).map(\.name)
        planNeeds = WeekGroceryPlan(
            summary: summary,
            kitchenNames: kitchen.items.map(\.name) + tracked,
            listItems: shopping.items
        )
        stillGot = StillGotCheck(summary: summary, kitchenItems: kitchen.items, inventoryNames: tracked, now: now)
    }

    func addPlanNeeds() {
        HapticManager.shared.added(planNeeds.add(to: shopping, at: activeStore))
    }

    /// "Still got the coriander?" — the longest-overdue question, if any.
    @ViewBuilder
    var stillGotCard: some View {
        if let question = stillGot.first(skipping: skippedStillGot) {
            StillGotCard(
                question: question,
                onYes: {
                    question.answerYes(kitchen: kitchen)
                    HapticManager.shared.light()
                },
                // Taking it off At home plays the kitchen's own haptic.
                onNo: { question.answerNo(kitchen: kitchen, shopping: shopping, at: activeStore) },
                onLater: { skippedStillGot.insert(question.id) }
            )
        }
    }
}
