import Foundation

/// The app's dates, British on every device (owner 2026-12-10, "23 Nov" not "Nov 23, 2026"; SHIP_BAR F10): the year
/// only when it isn't this year, and "today" / "yesterday" where a relative day reads better. Pure so the wording is
/// pinned by tests that run with a US calendar.
enum BritishDate {
    static let locale = Locale(identifier: "en_GB")

    /// "23 Nov", "30 Dec 2025"; with `relative`, "today" or "yesterday" for those days.
    static func day(_ date: Date, now: Date = Date(), calendar: Calendar = .current, relative: Bool = false) -> String {
        if relative, calendar.isDate(date, inSameDayAs: now) { return "today" }
        if relative, let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "yesterday" }
        let gregorian = gregorian(in: calendar)
        let sameYear = gregorian.component(.year, from: date) == gregorian.component(.year, from: now)
        return formatter(template: sameYear ? "dMMM" : "dMMMyyyy", calendar: gregorian).string(from: date)
    }

    /// What VoiceOver reads: "23 November 2026".
    static func spoken(_ date: Date, calendar: Calendar = .current) -> String {
        formatter(template: "dMMMMyyyy", calendar: gregorian(in: calendar)).string(from: date)
    }

    // Plan's and import's dates below keep the caller's calendar (unlike Profile's, above), so on an Islamic or Hebrew
    // calendar the header names the same month the Plan grid shows; only the field order and words are fixed British.
    // FormatStyle, not DateFormatter: Foundation caches it, and Plan's views read these from `body`.

    /// "28 Nov 2026", year always: text that is kept (import notes) and Plan's day header.
    static func full(_ date: Date, calendar: Calendar = .current) -> String {
        date.formatted(style(calendar).day().month(.abbreviated).year())
    }

    /// "Saturday 28 Nov": Plan's day titles.
    static func weekdayDay(_ date: Date, calendar: Calendar = .current) -> String {
        date.formatted(style(calendar).weekday(.wide).day().month(.abbreviated))
    }

    /// "Saturday", "Sat" or "S": Plan's weekday-only labels, in English whatever the device language (SHIP_BAR F10).
    static func weekday(_ date: Date, _ width: Date.FormatStyle.Symbol.Weekday = .wide,
                        calendar: Calendar = .current) -> String {
        date.formatted(style(calendar).weekday(width))
    }

    /// "M T W T F S S": the month grid's header, Monday first like the grid (`PlanWeek.mondayFirst`).
    static let mondayFirstLetters: [String] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        guard symbols.count == 7 else { return symbols }
        return Array(symbols[1...] + symbols[..<1])
    }()

    /// "November": a month name on its own (VoiceOver's month-day labels).
    static func monthName(_ date: Date, calendar: Calendar = .current) -> String {
        date.formatted(style(calendar).month(.wide))
    }

    /// "21": Plan's day-strip and month-grid digits, Latin on every device (SHIP_BAR F10), in the caller's calendar.
    static func dayNumber(_ date: Date, calendar: Calendar = .current) -> String {
        date.formatted(style(calendar).day())
    }

    /// "2 minutes ago", "yesterday", "3 days ago": a recipe's last cook, in English whatever the device language.
    static func relative(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.locale = locale
        formatter.calendar = calendar
        return formatter.localizedString(for: date, relativeTo: now)
    }

    /// "November 2026": Plan's month header and Me's "Cooking since".
    static func month(_ date: Date, calendar: Calendar = .current) -> String {
        date.formatted(style(calendar).month(.wide).year())
    }

    /// "23–29 Nov", "30 Nov – 6 Dec", "28 Dec – 3 Jan": Plan's week header, `first` and `last` both shown. The interval
    /// style adds both years when they differ, which left no room for Plan's "Month" button, so that week joins its days
    /// here, with the thin spaces the style puts round its dash.
    static func range(_ first: Date, _ last: Date, calendar: Calendar = .current) -> String {
        let start = min(first, last), end = max(first, last)
        guard calendar.isDate(start, equalTo: end, toGranularity: .year) else {
            let day = style(calendar).day().month(.abbreviated)
            return "\(start.formatted(day))\u{2009}–\u{2009}\(end.formatted(day))"
        }
        let style = Date.IntervalFormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .day().month(.abbreviated)
        return (start..<end).formatted(style)
    }

    private static func style(_ calendar: Calendar) -> Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    /// Gregorian years whatever the device calendar (a Buddhist or Japanese calendar would show 2569 or an era), in
    /// the caller's time zone so "today" and the day shown agree.
    private static func gregorian(in calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }

    private static func formatter(template: String, calendar: Calendar) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }
}
