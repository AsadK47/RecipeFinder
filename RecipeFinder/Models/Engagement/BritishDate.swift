import Foundation

/// Profile's dates, British on every device (owner 2026-12-10, "23 Nov" not "Nov 23, 2026"): the year only when it
/// isn't this year, and "today" / "yesterday" where a relative day reads better. Pure so the wording is pinned by tests.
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
