import Testing
@testable import RecipeFinder

@Suite("MealTimeReorder")
struct MealTimeReorderTests {
    @Test("Moving an item downward places it after the target")
    func movesDownwardAfterTarget() {
        let order: [MealTime] = [.breakfast, .lunch, .dinner]
        #expect(MealTimeReorder.moved(order, moving: .breakfast, to: .dinner) == [.lunch, .dinner, .breakfast])
    }

    @Test("Moving an item upward places it before the target")
    func movesUpwardBeforeTarget() {
        let order: [MealTime] = [.breakfast, .lunch, .dinner]
        #expect(MealTimeReorder.moved(order, moving: .dinner, to: .breakfast) == [.dinner, .breakfast, .lunch])
    }

    @Test("Adjacent downward move swaps the two")
    func adjacentSwap() {
        let order: [MealTime] = [.breakfast, .lunch, .dinner, .snack]
        #expect(MealTimeReorder.moved(order, moving: .lunch, to: .dinner) == [.breakfast, .dinner, .lunch, .snack])
    }

    @Test("Dropping an item onto itself is a no-op")
    func sameItemNoOp() {
        let order: [MealTime] = [.breakfast, .lunch, .dinner]
        #expect(MealTimeReorder.moved(order, moving: .lunch, to: .lunch) == order)
    }

    @Test("Items absent from the order leave it unchanged")
    func absentItemsNoOp() {
        let order: [MealTime] = [.breakfast, .lunch]
        #expect(MealTimeReorder.moved(order, moving: .dinner, to: .breakfast) == order)
        #expect(MealTimeReorder.moved(order, moving: .breakfast, to: .snack) == order)
    }
}

// MARK: - MealTime.dayOrder

@Suite("MealTime.dayOrder")
struct MealTimeDayOrderTests {

    @Test("initialises from empty in natural sort order")
    func initialisesEmpty() {
        let result = MealTime.dayOrder(
            existing: [],
            selected: [.lunch, .dinner]
        )
        #expect(result == [.lunch, .dinner])
    }

    @Test("preserves custom order and slots a new meal ahead of the first later one")
    func preservesCustomOrderAndSlotsNewByTime() {
        // A 3pm snack goes ahead of the dragged-up 7pm dinner; the dragged order of the rest stays.
        let result = MealTime.dayOrder(
            existing: [.dinner, .breakfast, .lunch],
            selected: [.breakfast, .dinner, .lunch, .snack]
        )
        #expect(result == [.snack, .dinner, .breakfast, .lunch])
    }

    @Test("a day opens in time order: a 3pm snack sits between lunch and dinner")
    func snackSitsBetweenLunchAndDinner() {
        #expect(MealTime.dayOrder(existing: [], selected: [.dinner, .snack, .lunch, .breakfast])
            == [.breakfast, .lunch, .snack, .dinner])
    }

    @Test("a reminder time the cook set orders the day")
    func reminderTimesOrderTheDay() {
        // A late breakfast (brunch at 12:30) after an early lunch at 12:00.
        let minutes: [MealTime: Int] = [.breakfast: 12 * 60 + 30, .lunch: 12 * 60]
        let result = MealTime.dayOrder(
            existing: [], selected: [.breakfast, .lunch]
        ) { minutes[$0] ?? $0.defaultMinuteOfDay }
        #expect(result == [.lunch, .breakfast])
    }

    @Test("a meal added to a day slots in by time, ahead of later meals")
    func addedMealSlotsInByTime() {
        // Owner 2026-11-22: dinner from Plan my week, then lunch added → lunch must show above dinner.
        #expect(MealTime.dayOrder(existing: [.dinner], selected: [.dinner, .lunch])
            == [.lunch, .dinner])
        #expect(MealTime.dayOrder(existing: [.lunch, .dinner], selected: [.breakfast, .lunch, .dinner])
            == [.breakfast, .lunch, .dinner])
    }

    @Test("a meal added after a drag keeps the dragged order")
    func addedMealKeepsDraggedOrder() {
        #expect(MealTime.dayOrder(existing: [.dinner, .lunch], selected: [.breakfast, .lunch, .dinner])
            == [.breakfast, .dinner, .lunch])
    }

    @Test("removes items no longer selected")
    func removesUnselected() {
        let result = MealTime.dayOrder(
            existing: [.breakfast, .lunch, .dinner],
            selected: [.breakfast, .dinner]
        )
        #expect(result == [.breakfast, .dinner])
    }

    @Test("returns empty when selection is empty")
    func returnsEmptyForEmptySelection() {
        let result = MealTime.dayOrder(
            existing: [.breakfast, .dinner],
            selected: []
        )
        #expect(result.isEmpty)
    }
}
