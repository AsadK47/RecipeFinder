import Foundation

/// When something At home should be used by. An At home item's date is estimated from when it was put away
/// (`ShelfLife`: USDA FoodKeeper with UK changes), until the cook sets one: a set date (or "No date") is kept as an inventory row of the
/// same name, which already syncs, backs up and drives expiry reminders and Today's "Use it up". Pure.
struct UseBy: Equatable {
    /// Start of the day to use it by.
    let day: Date
    /// Worked out from the put-away date, shown as "about".
    let isEstimate: Bool
}

/// One row of At home's "Use soon" group: an At home item or a tracked inventory item, with its use-by.
struct UseByRow: Identifiable, Equatable {
    enum Subject: Equatable {
        case atHome(KitchenItem)
        case tracked(KitchenInventoryModel)
    }

    let subject: Subject
    let useBy: UseBy
    /// Calendar days from today: 0 = today, negative = past its use-by.
    let daysLeft: Int
    /// "Use today", "Use in about 5 days", or the past-date question.
    let label: String

    var id: UUID {
        switch subject {
        case .atHome(let item): item.id
        case .tracked(let item): item.id
        }
    }

    var name: String {
        switch subject {
        case .atHome(let item): item.name
        case .tracked(let item): item.name
        }
    }

    var isPast: Bool { daysLeft < 0 }
}

enum UseByDate {
    /// What `KitchenItem` decodes a missing put-away date as: unknown, so no estimate. A row bought then is older than
    /// any dated At home item, so it isn't that item's set date (`setRow`).
    static let undated = Date(timeIntervalSinceReferenceDate: 0)

    static let pastQuestion = "Past its use-by — still good?"

    /// Put-away day + how long it usually keeps; nil when there's no guess for it or no put-away date.
    static func estimate(name: String, category: String, dateAdded: Date, calendar: Calendar = .current,
                         shelfLife: ShelfLife = .shared) -> Date? {
        guard dateAdded > undated, let keeps = shelfLife.days(name: name, category: category) else { return nil }
        return calendar.date(byAdding: .day, value: keeps, to: calendar.startOfDay(for: dateAdded))
    }

    /// The date the cook set for this item: an inventory row of the same name written since it was put away. An
    /// older row belongs to an earlier purchase (or is old sample data), so it doesn't count. A date-only row
    /// is what the cook set, "No date" included, so it goes before one tracked with more, which counts only with a date.
    static func setRow(for item: KitchenItem, in inventory: [KitchenInventoryModel]) -> KitchenInventoryModel? {
        let rows = inventory.filter { isSetDate($0, for: item) }
        return rows.first(where: isDateOnly) ?? rows.first { $0.expiryDate != nil }
    }

    /// A row that can carry this item's set date: same name, and written since the item was put away.
    static func isSetDate(_ row: KitchenInventoryModel, for item: KitchenItem) -> Bool {
        row.purchaseDate >= item.dateAdded && row.name.nameKey == item.name.nameKey
    }

    /// A row that only carries a date — what `setUseBy` writes. One the cook tracks with more (a low-stock level, notes)
    /// is theirs, so buying, removing or re-dating the At home item never deletes it.
    static func isDateOnly(_ row: KitchenInventoryModel) -> Bool {
        row.minimumQuantity == nil && !row.isLowStock && (row.notes ?? "").isEmpty
    }

    /// The set date wins (a set "No date" means none); otherwise the estimate.
    static func useBy(for item: KitchenItem, inventory: [KitchenInventoryModel], calendar: Calendar = .current) -> UseBy? {
        if let row = setRow(for: item, in: inventory) {
            return row.expiryDate.map { UseBy(day: calendar.startOfDay(for: $0), isEstimate: false) }
        }
        return estimate(name: item.name, category: item.category, dateAdded: item.dateAdded, calendar: calendar)
            .map { UseBy(day: $0, isEstimate: true) }
    }

    static func daysLeft(until day: Date, now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: day)).day ?? 0
    }

    /// A set date: "Use today", "Use tomorrow", "Use by Tue" within the week, "Use in 9 days" after. An estimate is
    /// only "about" ("Use in about 5 days", "… 3 weeks"), never a weekday it can't promise. Past the date it asks
    /// instead — never a standing "Expired".
    static func label(daysLeft: Int, day: Date, isEstimate: Bool, calendar: Calendar = .current) -> String {
        switch daysLeft {
        case ..<0: return pastQuestion
        case 0 where isEstimate: return "Use about today"
        case _ where isEstimate: return "Use in about \(span(days: daysLeft))"
        case 0...6:
            let when = UseSoon.whenLabel(daysLeft: daysLeft, day: day, calendar: calendar)
            return daysLeft < 2 ? "Use \(when)" : "Use by \(when)"
        default: return "Use in \(daysLeft) days"
        }
    }

    /// A rough length: days under a fortnight, then weeks, months, years.
    private static func span(days: Int) -> String {
        switch days {
        case 1: "a day"
        case ..<14: "\(days) days"
        case ..<60: "\(days / 7) weeks"
        case ..<730: "\(days / 30) months"
        default: "\(days / 365) years"
        }
    }

    /// Longest use-by worth a line on an At home row: past it (rice, spices, salt) there's nothing to act on.
    static let rowLabelMaxDays = 60

    /// What each At home row shows under its name (by item id): its use-by, estimated or set. Left out with no date,
    /// within Use soon's window or past it (the Use soon group says those, once), and beyond `rowLabelMaxDays`.
    /// Groups the inventory by name once, so a long list isn't items × inventory.
    static func rowLabels(items: [KitchenItem], inventory: [KitchenInventoryModel], now: Date,
                          calendar: Calendar = .current, windowDays: Int = UseSoon.windowDays) -> [UUID: String] {
        let rowsByName = Dictionary(grouping: inventory) { $0.name.nameKey }
        var labels: [UUID: String] = [:]
        for item in items {
            let rows = rowsByName[item.name.nameKey] ?? []
            guard let useBy = useBy(for: item, inventory: rows, calendar: calendar) else { continue }
            let days = daysLeft(until: useBy.day, now: now, calendar: calendar)
            guard days > windowDays, days <= rowLabelMaxDays else { continue }
            labels[item.id] = label(daysLeft: days, day: useBy.day, isEstimate: useBy.isEstimate, calendar: calendar)
        }
        return labels
    }

    /// The answers to "Past its use-by — still good?".
    enum PastAnswer: CaseIterable {
        case usedIt, stillGood, binIt

        var title: String {
            switch self {
            case .usedIt: "Used it"
            case .stillGood: "Still good"
            case .binIt: "Bin it"
            }
        }

        /// The new use-by: two more days from today for Still good; nil = it's gone (Used it, Bin it).
        func newDate(now: Date, calendar: Calendar = .current) -> Date? {
            switch self {
            case .stillGood: calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now))
            case .usedIt, .binIt: nil
            }
        }
    }

    /// At home's "Use soon" rows: everything due within `windowDays` or past its date, soonest first. The tracked row
    /// that is an At home item's set date shows once, as the At home item; any other tracked row shows as itself, so
    /// a date that still drives a reminder or Today is always on screen to change.
    static func rows(
        items: [KitchenItem],
        inventory: [KitchenInventoryModel],
        now: Date,
        calendar: Calendar = .current,
        windowDays: Int = UseSoon.windowDays
    ) -> [UseByRow] {
        func row(_ subject: UseByRow.Subject, _ useBy: UseBy) -> UseByRow? {
            let days = daysLeft(until: useBy.day, now: now, calendar: calendar)
            guard days <= windowDays else { return nil }
            return UseByRow(subject: subject, useBy: useBy, daysLeft: days,
                            label: label(daysLeft: days, day: useBy.day, isEstimate: useBy.isEstimate, calendar: calendar))
        }
        let setRowIDs = Set(items.compactMap { setRow(for: $0, in: inventory)?.id })
        let atHome = items.compactMap { item in
            useBy(for: item, inventory: inventory, calendar: calendar).flatMap { row(.atHome(item), $0) }
        }
        let tracked = inventory.compactMap { item -> UseByRow? in
            guard !setRowIDs.contains(item.id), let expiry = item.expiryDate else { return nil }
            return row(.tracked(item), UseBy(day: calendar.startOfDay(for: expiry), isEstimate: false))
        }
        return (atHome + tracked).sorted {
            ($0.daysLeft, $0.name.lowercased()) < ($1.daysLeft, $1.name.lowercased())
        }
    }

    /// The inventory rows that count as food At home, for the plan's card, "Still got the …?" and To buy's "In kitchen".
    /// A row the cook tracks with more than a date is food. Any other (`isDateOnly`, an old backup's undated "Rice, 2 kg" too)
    /// counts only beside its At home item or while it's in Use soon, because it shows nowhere else: one phone can clear
    /// a food while another, offline, dates it.
    static func inventoryAtHome(
        items: [KitchenItem], inventory: [KitchenInventoryModel], now: Date, calendar: Calendar = .current
    ) -> [KitchenInventoryModel] {
        let names = Set(items.map(\.name.nameKey))
        let inUseSoon = Set(rows(items: [], inventory: inventory, now: now, calendar: calendar).map(\.id))
        return inventory.filter { !isDateOnly($0) || names.contains($0.name.nameKey) || inUseSoon.contains($0.id) }
    }

    /// The four items an early build seeded with made-up dates (name, unit, category, place), which then read
    /// "Expired" forever.
    private static let sampleRows: Set<String> = [
        "milk|gallon|Dairy & Eggs|Refrigerator", "chicken breast|lbs|Meat & Seafood|Refrigerator",
        "rice|lbs|Grains & Pasta|Pantry", "tomatoes|count|Produce|Counter",
    ]

    private static func sampleKey(_ item: KitchenInventoryModel) -> String {
        "\(item.name.nameKey)|\(item.unit.nameKey)|\(item.category.rawValue)|\(item.storageLocation.rawValue)"
    }

    /// The inventory with old sample rows' dates cleared; nil when nothing changes. Any other date is kept.
    static func clearingSampleDates(_ inventory: [KitchenInventoryModel]) -> [KitchenInventoryModel]? {
        var changed = false
        let cleared = inventory.map { item -> KitchenInventoryModel in
            guard item.expiryDate != nil, isDateOnly(item), sampleRows.contains(sampleKey(item)) else { return item }
            changed = true
            var copy = item
            copy.expiryDate = nil
            return copy
        }
        return changed ? cleared : nil
    }
}
