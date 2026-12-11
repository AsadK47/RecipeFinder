import Foundation
import Testing
@testable import RecipeFinder

/// Profile's Milestones: which moments the timeline tells, when, and in what order — never badges (they're the medals).
@Suite("CookingStory")
struct CookingStoryTests {

    /// Fixed Gregorian calendar, Monday weeks, UTC — so week maths doesn't depend on the test machine.
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC") ?? .current
        c.firstWeekday = 2
        return c
    }()

    /// Monday 2 Nov 2026, noon UTC, plus `weeks` and `days`.
    private func day(weeks: Int = 0, days: Int = 0) -> Date {
        let start = Date(timeIntervalSince1970: 1_793_620_800)   // 2026-11-02T12:00:00Z (a Monday)
        return start.addingTimeInterval(TimeInterval((weeks * 7 + days) * 86_400))
    }

    private func moments(_ cooks: [Date]) -> [StoryMoment] {
        CookingStory.moments(cookDates: cooks, now: day(weeks: 200), calendar: calendar)
    }

    private func kinds(_ moments: [StoryMoment]) -> [StoryMoment.Kind] { moments.map(\.kind) }

    @Test("the fixture's start date is a Monday")
    func fixtureIsMonday() {
        #expect(calendar.component(.weekday, from: day()) == 2)
    }

    @Test("no cooks yet → no milestones")
    func emptyBeforeFirstCook() {
        #expect(moments([]).isEmpty)
    }

    @Test("the first cook is dated by the earliest cook, whatever the log's order")
    func firstCookIsEarliest() {
        let story = moments([day(days: 3), day(), day(days: 1)])
        let first = story.first { $0.kind == .firstCook }
        #expect(first?.date == day())
        #expect(first?.title == "Your first cook")
    }

    @Test("meal milestones land on the cook that reached them", arguments: [9, 10, 24, 25, 100])
    func mealMilestones(count: Int) {
        let cooks = (0..<count).map { day(days: $0) }
        let story = moments(cooks)
        for milestone in CookingStory.mealMilestones {
            let moment = story.first { $0.kind == .meals(milestone) }
            if count >= milestone {
                #expect(moment?.date == day(days: milestone - 1))
                #expect(moment?.title == "\(milestone) meals cooked")
            } else {
                #expect(moment == nil)
            }
        }
    }

    @Test("two cooks in one week are one week of streak")
    func sameWeekIsOneWeek() {
        let story = moments([day(), day(days: 2)])
        #expect(!kinds(story).contains(.streak(weeks: 2)))
    }

    @Test("a streak rung lands on the first cook of the week that reached it")
    func streakRungDate() {
        let story = moments([day(), day(weeks: 1, days: 4), day(weeks: 1, days: 5)])
        #expect(story.first { $0.kind == .streak(weeks: 2) }?.date == day(weeks: 1, days: 4))
    }

    @Test("a gap week restarts the count")
    func gapRestarts() {
        let story = moments([day(), day(weeks: 2), day(weeks: 3)])
        let streaks = story.filter { if case .streak = $0.kind { true } else { false } }
        #expect(streaks.map(\.date) == [day(weeks: 3)])
    }

    @Test("four weeks in a row tells 2 and 4 weeks; reaching 2 again later isn't told twice")
    func streakRungsOnce() {
        let cooks = (0..<4).map { day(weeks: $0) } + [day(weeks: 6), day(weeks: 7)]
        let streaks = moments(cooks).filter { if case .streak = $0.kind { true } else { false } }
        #expect(Set(kinds(streaks)) == [.streak(weeks: 2), .streak(weeks: 4)])
        #expect(streaks.count == 2)
    }

    @Test("a cook dated after now (another device's clock) isn't told")
    func futureCooksIgnored() {
        let story = CookingStory.moments(cookDates: [day(), day(weeks: 1)], now: day(days: 1), calendar: calendar)
        #expect(kinds(story) == [.firstCook])
    }

    @Test("newest first, back to the first cook")
    func order() {
        let cooks = (0..<10).map { day(weeks: $0) }
        #expect(kinds(moments(cooks)) == [.meals(10), .streak(weeks: 4), .streak(weeks: 2), .firstCook])
    }

    @Test("ten cooks in one day: the first cook and the tenth meal share the day, first cook told last")
    func sameDayOrder() {
        let cooks = (0..<10).map { day().addingTimeInterval(TimeInterval($0)) }
        #expect(kinds(moments(cooks)) == [.meals(10), .firstCook])
    }

    @Test("a single cook is both the first cook and nothing else")
    func singleCook() {
        #expect(kinds(moments([day()])) == [.firstCook])
    }

    @Test("ids are unique across a long story")
    func uniqueIDs() {
        let cooks = (0..<60).map { day(weeks: $0) }
        let story = moments(cooks)
        #expect(Set(story.map(\.id)).count == story.count)
    }

    @Test("Profile shows the latest three milestones; the rest wait behind See all")
    func previewsThree() {
        #expect(CookingStory.previewCount == 3)
    }
}
