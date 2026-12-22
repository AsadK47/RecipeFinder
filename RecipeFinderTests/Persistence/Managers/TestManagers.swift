import Foundation
@testable import RecipeFinder

/// Builds managers for tests with every side-effect seam faked, so a test never reaches the app's real
/// `BadgeManager.shared` or `NotificationManager.shared` (which would award real badges or schedule real
/// notifications). Pass a seam only when the test asserts on it.
@MainActor
enum TestManagers {
    /// The one way tests make a `MealPlanningManager` (Script tests trap `meal-planning-direct-init`).
    /// Defaults: a badge manager on the same storage with an in-memory badge store, and fake reminder/nudge schedulers.
    static func mealPlanning(
        storage: LocalStore,
        mealPlanStore: any MealPlanStoring = InMemoryMealPlanStore(),
        badgeManager: BadgeManager? = nil,
        reminders: any MealReminderScheduling = FakeMealReminderScheduler(),
        planNudges: any PlanNudgeScheduling = FakePlanNudgeScheduler()
    ) -> MealPlanningManager {
        MealPlanningManager(
            storage: storage,
            mealPlanStore: mealPlanStore,
            badgeManager: badgeManager ?? BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore()),
            reminders: reminders,
            planNudges: planNudges
        )
    }

    /// A `KitchenInventoryManager` whose use-by reminders go to a fake notification center.
    static func kitchen(
        storage: LocalStore,
        kitchenStore: any KitchenStoring = InMemoryKitchenStore(),
        center: FakeNotificationCenter = FakeNotificationCenter()
    ) -> KitchenInventoryManager {
        KitchenInventoryManager(
            storage: storage, kitchenStore: kitchenStore, notifications: NotificationManager(center: center.client)
        )
    }
}
