import Foundation

/// "Still got the coriander?" — the plan trusts what's At home, so a bunch of coriander put away a fortnight ago keeps
/// it off the list. This asks about the perishables the next week's plan counts on once they've been At home longer
/// than they usually keep; pantry staples are trusted. Derived from the existing put-away date (nothing new stored). Pure.
struct StillGotCheck: Equatable {
    struct Question: Equatable, Identifiable {
        let item: KitchenItem
        /// The plan's lines for this ingredient (one per unit), what "No" puts on the list.
        let needs: [WeekShoppingSummary.Item]
        let daysAtHome: Int

        var id: UUID { item.id }

        var title: String { "Still got the \(item.name.trimmed.lowercased())?" }

        var detail: String {
            daysAtHome > 30 ? "At home for over a month" : "At home for \(daysAtHome) days"
        }

        /// Gone: off At home, and what the plan needs onto the list (minus what's already there, so it never doubles),
        /// on a line showing at `store` (nil: all).
        @MainActor
        func answerNo(
            kitchen: any KitchenInventoryManaging, shopping: any ShoppingListManaging, at store: String?
        ) {
            kitchen.removeItem(item)
            let plan = WeekGroceryPlan(
                summary: WeekShoppingSummary(items: needs, mealsCovered: 0, missingRecipeNames: []),
                kitchenNames: [],
                listItems: shopping.items
            )
            plan.add(to: shopping, at: store)
        }

        /// Still there: counts as put away today, so it isn't asked again until it's old again.
        @MainActor
        func answerYes(kitchen: any KitchenInventoryManaging) {
            kitchen.stillHave(item)
        }
    }

    /// Longest overdue first.
    let questions: [Question]

    var first: Question? { questions.first }

    /// The question to show, skipping what the cook said "Ask me later" to this session.
    func first(skipping skipped: Set<UUID>) -> Question? {
        questions.first { !skipped.contains($0.id) }
    }

    static let empty = StillGotCheck(questions: [])

    private init(questions: [Question]) {
        self.questions = questions
    }

    /// `inventoryNames`: tracked inventory (with its own expiry dates) also counts as At home, so a name there isn't
    /// asked about — "No" couldn't take it off.
    init(summary: WeekShoppingSummary, kitchenItems: [KitchenItem], inventoryNames: [String] = [], now: Date,
         calendar: Calendar = .current, shelfLife: ShelfLife = .shared) {
        let tracked = GarlicClove.withGarlic(Self.foodKeys(of: inventoryNames))
        var needsByName: [String: [WeekShoppingSummary.Item]] = [:]
        for need in summary.items {
            needsByName[IngredientNormalizer.sameFoodKey(need.name), default: []].append(need)
        }
        let today = calendar.startOfDay(for: now)
        let asked: [(question: Question, overdue: Int)] = kitchenItems.compactMap { item in
            // Undated (stored before put-away dates were kept): unknown isn't old, so it isn't asked.
            guard item.dateAdded > Self.undated,
                  let keeps = shelfLife.days(name: item.name, category: item.category) else { return nil }
            let foods = Self.foodKeys(of: [item.name])
            guard !foods.isSubset(of: tracked) else { return nil }
            // Every need this item covers in `WeekGroceryPlan`, so nothing stays off the list unasked.
            let needs = GarlicClove.withGarlic(foods).sorted()
                .flatMap { needsByName[$0] ?? [] }
            guard !needs.isEmpty else { return nil }
            let added = calendar.startOfDay(for: item.dateAdded)
            let days = calendar.dateComponents([.day], from: added, to: today).day ?? 0
            guard days > keeps else { return nil }
            return (Question(item: item, needs: needs, daysAtHome: days), days - keeps)
        }
        questions = asked
            .sorted { $0.overdue != $1.overdue ? $0.overdue > $1.overdue : $0.question.item.name < $1.question.item.name }
            .map(\.question)
    }

    private static func foodKeys(of names: [String]) -> Set<String> {
        Set(names.flatMap(SaltAndPepper.foods(in:)).map { IngredientNormalizer.sameFoodKey($0) })
    }

    /// What `KitchenItem` decodes a missing put-away date as.
    private static let undated = Date(timeIntervalSinceReferenceDate: 0)
}
