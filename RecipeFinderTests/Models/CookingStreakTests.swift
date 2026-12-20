import Testing
import Foundation
@testable import RecipeFinder

/// Pure weekly-cooking-streak math. Dates are built by subtracting whole weeks from a fixed `now`,
/// so they land in deterministic weeks regardless of locale/week-start.
@Suite struct CookingStreakTests {

    private let cal = Calendar.current
    /// A fixed Wednesday noon: a real `Date()` near a week boundary (e.g. Sunday 00:30 with a Sunday week start)
    /// put `now - 3h` in the previous week and failed `multipleCooksSameWeek_countThisWeek`.
    private let now = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 14, hour: 12)) ?? Date()

    private func weeksAgo(_ n: Int) -> Date {
        cal.date(byAdding: .weekOfYear, value: -n, to: now)!
    }

    private func compute(_ dates: [Date]) -> CookingStreak {
        CookingStreak.compute(cookDates: dates, now: now, calendar: cal)
    }

    @Test func empty_isZero() {
        let s = compute([])
        #expect(s.currentWeeks == 0)
        #expect(s.cooksThisWeek == 0)
        #expect(s.cookedThisWeek == false)
    }

    @Test func cookedThisWeek_isStreakOne() {
        let s = compute([now])
        #expect(s.currentWeeks == 1)
        #expect(s.cooksThisWeek == 1)
        #expect(s.cookedThisWeek)
    }

    @Test func threeConsecutiveWeeks_isStreakThree() {
        let s = compute([now, weeksAgo(1), weeksAgo(2)])
        #expect(s.currentWeeks == 3)
    }

    @Test func gapBreaksStreak() {
        // This week + two weeks ago, but last week missing → only this week counts.
        let s = compute([now, weeksAgo(2)])
        #expect(s.currentWeeks == 1)
    }

    @Test func graceWeek_notCookedThisWeekButLastWeek_keepsStreak() {
        // No cook this week yet, but last + the week before → streak of 2 via grace, this week pending.
        let s = compute([weeksAgo(1), weeksAgo(2)])
        #expect(s.currentWeeks == 2)
        #expect(s.cooksThisWeek == 0)
        #expect(s.cookedThisWeek == false)
    }

    @Test func lapsed_lastCookTwoWeeksAgo_isZero() {
        let s = compute([weeksAgo(2), weeksAgo(3)])
        #expect(s.currentWeeks == 0)
    }

    @Test func isAtRisk_whenLiveStreakButNoCookThisWeek() {
        // Cooked last week + the week before, nothing yet this week → streak alive but at risk.
        let s = compute([weeksAgo(1), weeksAgo(2)])
        #expect(s.currentWeeks == 2)
        #expect(s.isAtRisk)
    }

    @Test func notAtRisk_whenCookedThisWeek() {
        #expect(compute([now, weeksAgo(1)]).isAtRisk == false)
    }

    @Test func notAtRisk_whenNoStreak() {
        #expect(compute([]).isAtRisk == false)
    }

    // MARK: - Lapse reminder

    @Test func lapseReminder_atRisk_isEndOfWeekAtSixPM_inFuture() throws {
        let day = cal.date(from: DateComponents(year: 2030, month: 6, day: 3, hour: 9))!
        let atRisk = CookingStreak(currentWeeks: 2, cooksThisWeek: 0)

        let fire = try #require(CookingStreak.lapseReminder(for: atRisk, now: day, calendar: cal, hour: 18))
        #expect(fire > day)
        let weekEnd = cal.dateInterval(of: .weekOfYear, for: day)!.end
        let lastDay = cal.date(byAdding: .day, value: -1, to: weekEnd)!
        #expect(fire == cal.date(bySettingHour: 18, minute: 0, second: 0, of: lastDay)!)
    }

    @Test func lapseReminder_notAtRisk_isNil() {
        #expect(CookingStreak.lapseReminder(for: CookingStreak(currentWeeks: 2, cooksThisWeek: 1), now: now) == nil)
    }

    @Test func lapseReminder_noStreak_isNil() {
        #expect(CookingStreak.lapseReminder(for: .empty, now: now) == nil)
    }

    @Test func multipleCooksSameWeek_countThisWeek() {
        let s = compute([now, cal.date(byAdding: .hour, value: -3, to: now)!])
        #expect(s.cooksThisWeek == 2)
        #expect(s.currentWeeks == 1)
    }

    // MARK: - Week rules (shared with Profile's Milestones)

    /// London, Monday weeks: crosses the clocks going forward on Sunday 29 March 2026.
    private static let london: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        c.firstWeekday = 2
        return c
    }()

    private func londonDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) throws -> Date {
        try #require(Self.london.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    @Test("a cook's week starts on the calendar's first weekday at midnight")
    func weekStart_isMidnightOfFirstWeekday() throws {
        let wednesday = try londonDate(2026, 4, 1, hour: 12)
        let monday = try londonDate(2026, 3, 30)
        #expect(CookingStreak.weekStart(of: wednesday, calendar: Self.london) == monday)
    }

    @Test("the week before, across the clocks going forward and across New Year",
          arguments: [((2026, 3, 30), (2026, 3, 23)), ((2027, 1, 4), (2026, 12, 28))])
    func weekBefore(week: (Int, Int, Int), expected: (Int, Int, Int)) throws {
        let start = try londonDate(week.0, week.1, week.2)
        let before = try londonDate(expected.0, expected.1, expected.2)
        #expect(CookingStreak.week(before: start, calendar: Self.london) == before)
    }

    @Test("four weeks in a row across the clocks changing is a streak of four")
    func streakAcrossClockChange() throws {
        let cooks = try [(3, 18), (3, 25), (4, 1), (4, 8)].map { try londonDate(2026, $0.0, $0.1, hour: 19) }
        let now = try londonDate(2026, 4, 9, hour: 12)
        let streak = CookingStreak.compute(cookDates: cooks, now: now, calendar: Self.london)
        #expect(streak.currentWeeks == 4)
    }

    /// Santiago, Sunday weeks: the clocks skip from 00:00 to 01:00 on Sunday 6 September 2026, so that week starts at 01:00.
    private static let santiago: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Santiago") ?? .current
        c.firstWeekday = 1
        return c
    }()

    private func santiagoDate(_ month: Int, _ day: Int, hour: Int) throws -> Date {
        try #require(Self.santiago.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)))
    }

    @Test("the week before a week whose midnight the clocks skip is the real start of the week before")
    func weekBefore_whenMidnightIsSkipped() throws {
        let wednesday = try santiagoDate(9, 9, hour: 12)
        let wednesdayBefore = try santiagoDate(9, 2, hour: 12)
        let skippedWeek = CookingStreak.weekStart(of: wednesday, calendar: Self.santiago)
        let weekBefore = CookingStreak.weekStart(of: wednesdayBefore, calendar: Self.santiago)
        #expect(CookingStreak.week(before: skippedWeek, calendar: Self.santiago) == weekBefore)
    }

    @Test("four weeks in a row across a skipped midnight (Santiago, 6 Sep 2026) is a streak of four")
    func streakAcrossSkippedMidnight() throws {
        let cooks = try [(8, 26), (9, 2), (9, 9), (9, 16)].map { try santiagoDate($0.0, $0.1, hour: 19) }
        let now = try santiagoDate(9, 17, hour: 12)
        #expect(CookingStreak.compute(cookDates: cooks, now: now, calendar: Self.santiago).currentWeeks == 4)
    }
}
