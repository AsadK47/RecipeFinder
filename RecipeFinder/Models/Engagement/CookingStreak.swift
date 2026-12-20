import Foundation

/// Pure weekly-cooking-streak math over recorded cook dates.
///
/// We reward the act of *cooking*, not opening the app (browsing is the retention anti-pattern for
/// recipe apps). A week "counts" if it contains at least one cook. The streak is the run of
/// consecutive counted weeks ending at the current week — with a one-week grace: not having cooked
/// *yet* this week doesn't break last week's run, it just means this week is still pending.
struct CookingStreak: Equatable {
    /// Consecutive weeks (ending at this week, or last week via grace) that each contain a cook.
    let currentWeeks: Int
    /// Cooks recorded in the current calendar week.
    let cooksThisWeek: Int
    /// Whether the user has cooked at least once this week.
    var cookedThisWeek: Bool { cooksThisWeek > 0 }

    /// Live streak but no cook yet this week — the grace window where the streak is about to lapse.
    /// Drives the loss-aversion "cook this week to keep it" nudge (amber flame).
    var isAtRisk: Bool { currentWeeks > 0 && !cookedThisWeek }

    static let empty = CookingStreak(currentWeeks: 0, cooksThisWeek: 0)

    /// When to fire the "don't lose your streak" nudge: the last day of the current week at `hour`,
    /// but only when the streak is live-but-at-risk and that moment is still in the future. Pure + testable.
    static func lapseReminder(
        for streak: CookingStreak,
        now: Date,
        calendar: Calendar = .current,
        hour: Int = 18
    ) -> Date? {
        guard streak.isAtRisk else { return nil }
        guard let weekEnd = calendar.dateInterval(of: .weekOfYear, for: now)?.end,
              let lastDay = calendar.date(byAdding: .day, value: -1, to: weekEnd),
              let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: lastDay) else { return nil }
        return fire > now ? fire : nil
    }

    /// The start of the week holding `date` — the one week both the streak and Profile's Milestones count by.
    static func weekStart(of date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// The week straight before `week` (a `weekStart`): two cooked weeks are "in a row" when one is this of the other.
    /// Read off the instant before `week`, not "minus 7 days": where the clocks skip midnight (Santiago, 6 Sep 2026) a
    /// week starts at 01:00 and "minus a week" lands on 01:00, an hour after the week before really starts.
    static func week(before week: Date, calendar: Calendar) -> Date? {
        calendar.dateInterval(of: .weekOfYear, for: week.addingTimeInterval(-1))?.start
    }

    static func compute(cookDates: [Date], now: Date = Date(), calendar: Calendar = .current) -> CookingStreak {
        guard !cookDates.isEmpty else { return .empty }

        func weekStart(_ date: Date) -> Date { Self.weekStart(of: date, calendar: calendar) }

        let cookedWeeks = Set(cookDates.map(weekStart))
        let thisWeek = weekStart(now)
        let cooksThisWeek = cookDates.filter { weekStart($0) == thisWeek }.count

        // Anchor the count at this week if cooked, else last week (grace), else there's no live streak.
        let lastWeek = week(before: thisWeek, calendar: calendar) ?? thisWeek
        var cursor: Date
        if cookedWeeks.contains(thisWeek) {
            cursor = thisWeek
        } else if cookedWeeks.contains(lastWeek) {
            cursor = lastWeek
        } else {
            return CookingStreak(currentWeeks: 0, cooksThisWeek: cooksThisWeek)
        }

        var weeks = 0
        while cookedWeeks.contains(cursor) {
            weeks += 1
            guard let previous = week(before: cursor, calendar: calendar) else { break }
            cursor = previous
        }
        return CookingStreak(currentWeeks: weeks, cooksThisWeek: cooksThisWeek)
    }
}
