import Foundation

/// One of Profile's Milestones: a dated line with an icon, newest first.
struct StoryMoment: Identifiable, Equatable {
    enum Kind: Hashable {
        case firstCook
        case meals(Int)
        case streak(weeks: Int)
    }

    let kind: Kind
    let date: Date
    let title: String
    let icon: String

    var id: String {
        switch kind {
        case .firstCook: "first-cook"
        case .meals(let count): "meals-\(count)"
        case .streak(let weeks): "streak-\(weeks)"
        }
    }
}

/// Profile's Milestones (was "Your cooking story"): first cook, meal and streak milestones read from the cook log, so
/// they're right even when a badge was earned late (e.g. after a restore). Badges aren't told here — they live once,
/// as medals (owner 2026-12-10 redesign: every item shown once). Pure, so the timeline is pinned by tests.
enum CookingStory {
    /// The same rungs as the cook-count and streak badges, so the milestones and the shelf tell one story.
    static let mealMilestones = [10, 25, 50, 100]
    static let streakMilestones = [2, 4, 12, 52]

    /// Newest first. Empty until the first cook — before that the header and the cookbook carry the invitation. Cooks
    /// after `now` (another device's wrong clock) are left out, as the streak leaves them out.
    static func moments(cookDates: [Date], now: Date = Date(), calendar: Calendar = .current) -> [StoryMoment] {
        let cooks = cookDates.filter { $0 <= now }.sorted()
        guard let first = cooks.first else { return [] }

        var moments = [StoryMoment(kind: .firstCook, date: first, title: "Your first cook", icon: "flag.fill")]
        for milestone in mealMilestones where cooks.count >= milestone {
            moments.append(StoryMoment(kind: .meals(milestone), date: cooks[milestone - 1],
                                       title: "\(milestone) meals cooked", icon: "fork.knife"))
        }
        moments += streakMoments(cooks: cooks, calendar: calendar)
        // Newest first; on the same instant keep the order above (first cook, meals, streaks).
        return moments.enumerated()
            .sorted { $0.element.date != $1.element.date ? $0.element.date > $1.element.date : $0.offset < $1.offset }
            .map(\.element)
    }

    /// The cook that first made each streak rung: weeks in a row with at least one cook, counted the way the streak is.
    /// A rung is told once, the first time it's reached, even if a later run reaches it again.
    private static func streakMoments(cooks: [Date], calendar: Calendar) -> [StoryMoment] {
        var moments: [StoryMoment] = []
        var reached = Set<Int>()
        var run = 0
        var lastWeek: Date?
        for cook in cooks {
            let week = calendar.dateInterval(of: .weekOfYear, for: cook)?.start ?? calendar.startOfDay(for: cook)
            if week == lastWeek { continue }
            if let lastWeek, calendar.date(byAdding: .weekOfYear, value: 1, to: lastWeek) == week {
                run += 1
            } else {
                run = 1
            }
            lastWeek = week
            if streakMilestones.contains(run), reached.insert(run).inserted {
                moments.append(StoryMoment(kind: .streak(weeks: run), date: cook, title: "\(run) weeks in a row",
                                           icon: "flame.fill"))
            }
        }
        return moments
    }

    /// How many milestones Profile shows before "See all".
    static let previewCount = 3
}
