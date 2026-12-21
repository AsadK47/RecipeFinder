import Foundation

struct MealPlanModel: Identifiable, Codable, Hashable {
    var id: UUID
    var recipeId: UUID
    var recipeName: String
    var date: Date
    var mealTime: MealTime
    var servings: Int
    var notes: String?
    var isCompleted: Bool
    var isRecurring: Bool
    var createdDate: Date
    /// Clock time (hour/minute meaningful; day ignored) at which to fire a reminder; nil = no reminder (opt-in).
    var reminderTime: Date?

    // Explicit keys so isRecurring is encoded and decodes to false for JSON predating the field.
    private enum CodingKeys: String, CodingKey {
        case id, recipeId, recipeName, date, mealTime, servings, notes,
             isCompleted, isRecurring, createdDate, reminderTime
    }

    init(
        id: UUID = UUID(),
        recipeId: UUID,
        recipeName: String,
        date: Date,
        mealTime: MealTime,
        servings: Int = 4,
        notes: String? = nil,
        isCompleted: Bool = false,
        isRecurring: Bool = false,
        createdDate: Date = Date(),
        reminderTime: Date? = nil
    ) {
        self.id = id
        self.recipeId = recipeId
        self.recipeName = recipeName
        self.date = date
        self.mealTime = mealTime
        self.servings = servings
        self.notes = notes
        self.isCompleted = isCompleted
        self.isRecurring = isRecurring
        self.createdDate = createdDate
        self.reminderTime = reminderTime
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id           = try c.decode(UUID.self,     forKey: .id)
        recipeId     = try c.decode(UUID.self,     forKey: .recipeId)
        recipeName   = try c.decode(String.self,   forKey: .recipeName)
        date         = try c.decode(Date.self,     forKey: .date)
        mealTime     = try c.decode(MealTime.self, forKey: .mealTime)
        servings     = try c.decode(Int.self,      forKey: .servings)
        notes        = try c.decodeIfPresent(String.self, forKey: .notes)
        isCompleted  = try c.decode(Bool.self,     forKey: .isCompleted)
        isRecurring  = try c.decodeIfPresent(Bool.self, forKey: .isRecurring) ?? false
        createdDate  = try c.decode(Date.self,     forKey: .createdDate)
        reminderTime = try c.decodeIfPresent(Date.self, forKey: .reminderTime)
    }
    
    var normalizedDate: Date {
        Calendar.current.startOfDay(for: date)
    }
    
    var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    func isOn(_ day: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(date, inSameDayAs: day)
    }

    /// Same day and meal time — the identity of a planner slot.
    func isSlot(_ day: Date, _ slotMealTime: MealTime, calendar: Calendar = .current) -> Bool {
        mealTime == slotMealTime && isOn(day, calendar: calendar)
    }
    
    /// Toast text after Undo when some meals couldn't go back (another meal holds their slot now); nil when all did.
    /// Counts dishes, not plans: one weekly dish's copies for later weeks are still one meal to the cook.
    static func notPutBackMessage(_ skipped: [MealPlanModel]) -> String? {
        var dishes: [MealPlanModel] = []
        for plan in skipped where !dishes.contains(where: { $0.recipeId == plan.recipeId }) { dishes.append(plan) }
        switch dishes.count {
        case 0: return nil
        case 1: return "\(dishes[0].recipeName) stayed off: another meal is planned there now"
        default: return "\(dishes.count) meals stayed off: other meals are planned there now"
        }
    }

    /// A night's dinner is taken: planned, or a weekly dinner on that weekday from an earlier week will be copied in
    /// (`propagateRecurring` fills a week only when it's shown, so a week ahead can look open when it isn't).
    static func hasDinner(on day: Date, plans: [MealPlanModel], calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: day)
        let start = calendar.startOfDay(for: day)
        return plans.contains { plan in
            guard plan.mealTime == .dinner else { return false }
            if plan.isOn(day, calendar: calendar) { return true }
            return plan.isRecurring && plan.date < start && calendar.component(.weekday, from: plan.date) == weekday
        }
    }

    /// The dish behind this plan: by id, then by name, so a re-imported recipe (new id, same name) keeps its plans.
    /// Names match by `nameKey`, so an imported "Fish pie\n" still finds "Fish pie".
    func recipe(in recipes: [RecipeModel]) -> RecipeModel? {
        if let byId = recipes.first(where: { $0.id == recipeId }) { return byId }
        let key = recipeName.nameKey
        return recipes.first { $0.name.nameKey == key }
    }

    /// Cooked on its day: marked when Made it is recorded (`markCooked`), or its recipe's last cook fell on that day
    /// (cooks recorded before plans were marked).
    func wasCooked(in recipes: [RecipeModel], calendar: Calendar = .current) -> Bool {
        if isCompleted { return true }
        guard let cookedAt = recipe(in: recipes)?.lastCookedAt else { return false }
        return calendar.isDate(cookedAt, inSameDayAs: date)
    }

    /// Plan shows a past day only as what was cooked (owner 2026-11-20: "don't show expired plans unless cooked");
    /// today and later always show.
    func isShown(now: Date, recipes: [RecipeModel], calendar: Calendar = .current) -> Bool {
        date >= calendar.startOfDay(for: now) || wasCooked(in: recipes, calendar: calendar)
    }

    var isPast: Bool {
        date < Date()
    }
    
    var isUpcoming: Bool {
        !isToday && !isPast
    }
}

enum MealTime: String, Codable, CaseIterable {
    case breakfast = "Breakfast"
    case lunch = "Lunch"
    case dinner = "Dinner"
    case snack = "Snack"
    
    var icon: String {
        switch self {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .dinner: return "moon.stars.fill"
        case .snack: return "star.fill"
        }
    }
    
    var timeRange: String {
        switch self {
        case .breakfast: return "Morning"
        case .lunch: return "Afternoon"
        case .dinner: return "Evening"
        case .snack: return "Anytime"
        }
    }
    
    var sortOrder: Int {
        switch self {
        case .breakfast: return 0
        case .lunch: return 1
        case .dinner: return 2
        case .snack: return 3
        }
    }

    /// Sensible default reminder clock time per slot (breakfast 08:00, lunch 13:00, dinner 19:00, snack 15:00).
    var defaultReminderHourMinute: (hour: Int, minute: Int) {
        switch self {
        case .breakfast: return (8, 0)
        case .lunch: return (13, 0)
        case .dinner: return (19, 0)
        case .snack: return (15, 0)
        }
    }

    /// Minutes after midnight this slot is usually eaten (its default reminder time): orders a day by time, so a
    /// 3pm snack sits between lunch and dinner.
    var defaultMinuteOfDay: Int {
        let (hour, minute) = defaultReminderHourMinute
        return hour * 60 + minute
    }

    /// Today's date at this slot's default reminder time — a ready default for the time picker.
    var defaultReminderTime: Date {
        let (hour, minute) = defaultReminderHourMinute
        return Calendar.current.date(
            bySettingHour: hour, minute: minute, second: 0, of: Date()
        ) ?? Date()
    }
}

extension MealTime {
    /// Stable order for `selected`: keeps `existing` sequence (a dragged order), slots new meals in by time of day.
    static func dayOrder(
        existing: [MealTime],
        selected: Set<MealTime>,
        minuteOfDay: (MealTime) -> Int = { $0.defaultMinuteOfDay }
    ) -> [MealTime] {
        // Read once up front: `minuteOfDay` is non-escaping, so the comparator closure can't hold it.
        let minutes = Dictionary(uniqueKeysWithValues: MealTime.allCases.map { ($0, minuteOfDay($0)) })
        let key = { (time: MealTime) in (minutes[time] ?? time.defaultMinuteOfDay, time.sortOrder) }
        var result = existing.filter { selected.contains($0) }
        for mealTime in selected.sorted(by: { key($0) < key($1) }) where !result.contains(mealTime) {
            // A newly added meal slots in by when it's eaten (lunch above dinner, a 3pm snack between them), ahead of
            // the first later meal, so any dragged order is kept.
            let index = result.firstIndex { key($0) > key(mealTime) } ?? result.endIndex
            result.insert(mealTime, at: index)
        }
        return result
    }
}

extension MealPlanModel {
    /// Minutes after midnight this meal is eaten: its reminder time when the cook set one, else its slot's usual time.
    func minuteOfDay(calendar: Calendar = .current) -> Int {
        guard let reminderTime else { return mealTime.defaultMinuteOfDay }
        let time = calendar.dateComponents([.hour, .minute], from: reminderTime)
        return (time.hour ?? 0) * 60 + (time.minute ?? 0)
    }

    /// Earlier in the day first; slot order breaks a tie (lunch and a snack both at 1pm).
    static func eatenBefore(_ a: MealPlanModel, _ b: MealPlanModel) -> Bool {
        (a.minuteOfDay(), a.mealTime.sortOrder) < (b.minuteOfDay(), b.mealTime.sortOrder)
    }
}

struct WeeklyMealPlan: Identifiable {
    let id = UUID()
    let startDate: Date
    let endDate: Date
    var meals: [MealPlanModel]
    
    init(startDate: Date, meals: [MealPlanModel]) {
        self.startDate = Calendar.current.startOfDay(for: startDate)
        self.endDate = Calendar.current.date(byAdding: .day, value: 6, to: self.startDate) ?? self.startDate
        self.meals = meals
    }
    
    var mealsByDay: [Date: [MealPlanModel]] {
        Dictionary(grouping: meals) { meal in
            Calendar.current.startOfDay(for: meal.date)
        }
    }
    
    var totalMealsPlanned: Int {
        meals.count
    }
    
    var completedMealsCount: Int {
        meals.filter { $0.isCompleted }.count
    }
}

extension MealPlanModel {
    static let samples: [MealPlanModel] = [
        MealPlanModel(
            recipeId: UUID(),
            recipeName: "Pancakes",
            date: Date(),
            mealTime: .breakfast,
            servings: 2
        ),
        MealPlanModel(
            recipeId: UUID(),
            recipeName: "Caesar Salad",
            date: Date(),
            mealTime: .lunch,
            servings: 4
        ),
        MealPlanModel(
            recipeId: UUID(),
            recipeName: "Grilled Salmon",
            date: Date(),
            mealTime: .dinner,
            servings: 4
        ),
        MealPlanModel(
            recipeId: UUID(),
            recipeName: "Pasta Carbonara",
            date: Calendar.current.date(byAdding: .day, value: 1, to: Date())!,
            mealTime: .dinner,
            servings: 4
        )
    ]
}
