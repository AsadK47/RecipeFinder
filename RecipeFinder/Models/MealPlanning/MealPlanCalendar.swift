import Foundation

/// Pure calendar/date math for the planner, extracted from `MealPlanningView` for testability; `Calendar` injected for determinism.
struct MealPlanCalendar {
    let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    /// The seven dates of the week containing `date`, from the calendar's first weekday.
    func daysInWeek(containing date: Date) -> [Date] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return []
        }

        var days: [Date] = []
        var current = week.start
        for _ in 0..<7 {
            days.append(current)
            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else {
                break
            }
            current = next
        }
        return days
    }

    static let rollingNightCount = 7

    /// Seven nights from `date`'s day on: the rolling week Today's "This week" and Plan both show.
    func rollingWeek(from date: Date) -> [Date] {
        let start = calendar.startOfDay(for: date)
        return (0..<Self.rollingNightCount).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// The month as a 7-column grid: leading/trailing `nil`s pad partial weeks, one entry per day; count is a multiple of 7.
    func monthGrid(containing date: Date) -> [Date?] {
        guard let month = calendar.dateInterval(of: .month, for: date),
              let firstWeek = calendar.dateInterval(of: .weekOfMonth, for: month.start) else {
            return []
        }

        var days: [Date?] = []
        var current = firstWeek.start
        while current < month.end {
            if calendar.isDate(current, equalTo: date, toGranularity: .month) {
                days.append(current)
            } else {
                // Leading pad before the 1st; interior days are always in-month.
                days.append(nil)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else {
                break
            }
            current = next
        }

        while days.count % 7 != 0 {
            days.append(nil)
        }
        return days
    }

    /// Start and inclusive end dates of the week containing `date`.
    func weekRange(containing date: Date) -> (start: Date, end: Date)? {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return nil
        }
        guard let end = calendar.date(byAdding: .day, value: -1, to: week.end) else {
            return (week.start, week.start)
        }
        return (week.start, end)
    }

    /// What Plan does when it comes back to the front or a minute ticks over.
    enum Rollover: Equatable {
        /// Still the same day.
        case stay
        /// The planner still shows the old today: open the new one, so "Add meal" can't plan yesterday.
        case moveTo(Date)
        /// A day the cook picked stays put, but the seven nights moved on: copy weekly dinners into any calendar week
        /// that just came into view.
        case refreshWeeks
    }

    /// After midnight (Plan left open, or back from the background), decides whether the planner moves to the new
    /// today or only refreshes the weeks on show.
    func rollover(selected: Date, lastToday: Date, now: Date) -> Rollover {
        guard !calendar.isDate(lastToday, inSameDayAs: now) else { return .stay }
        return calendar.isDate(selected, inSameDayAs: lastToday) ? .moveTo(now) : .refreshWeeks
    }

    /// Starts of every calendar week the nights touch, earliest first (a rolling week spans two).
    func weekStarts(touching nights: [Date]) -> [Date] {
        Set(nights.compactMap { weekRange(containing: $0)?.start }).sorted()
    }
}
