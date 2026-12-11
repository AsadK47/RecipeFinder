import Foundation

/// One dish in My Cookbook: the cook's own picture of it, how often and when it was made, and its stars.
struct CookbookPage: Identifiable, Equatable {
    /// The recipe's id, so tapping the page opens it to cook again.
    let id: UUID
    let name: String
    let imageName: String?
    let category: String
    let cuisine: String?
    let lastCookedAt: Date?
    let timesCooked: Int
    let rating: Int
    /// "Made 3 times · 2 Nov", worked out when the pages are built rather than on every render.
    let line: String
    /// Profile's photo-row card: "2 Dec · ★★★★★", always British dates.
    let cardLine: String
}

/// My Cookbook builds itself from cook history — no entry. Pure so the page rules are pinned by tests.
enum MyCookbook {
    /// Every cooked dish, most recently cooked first; dishes with a count but no date (older data) follow A–Z.
    static func pages(from recipes: [RecipeModel], now: Date = Date(),
                      calendar: Calendar = .current) -> [CookbookPage] {
        recipes
            .filter { $0.cookCount > 0 || $0.lastCookedAt != nil }
            .map { recipe in
                let timesCooked = max(recipe.cookCount, 1)
                return CookbookPage(
                    id: recipe.id,
                    name: recipe.name,
                    // The cook's last-added photo is the memory; the web picture or built-in art stands in until then.
                    imageName: recipe.photoNames.last ?? recipe.heroImageName,
                    category: recipe.category,
                    cuisine: recipe.cuisine,
                    lastCookedAt: recipe.lastCookedAt,
                    timesCooked: timesCooked,
                    rating: recipe.rating,
                    line: pageLine(timesCooked: timesCooked, lastCookedAt: recipe.lastCookedAt, now: now,
                                   calendar: calendar),
                    cardLine: cardLine(timesCooked: timesCooked, lastCookedAt: recipe.lastCookedAt,
                                       rating: recipe.rating, now: now, calendar: calendar)
                )
            }
            .sorted(by: isBefore)
    }

    /// "Made 3 times · 2 Nov" on a page, British dates on every device (owner 2026-12-10).
    static func pageLine(timesCooked: Int, lastCookedAt: Date?, now: Date, calendar: Calendar) -> String {
        let made = "Made \(timesText(timesCooked))"
        guard let cooked = lastCookedAt else { return made }
        return "\(made) · \(BritishDate.day(cooked, now: now, calendar: calendar, relative: true))"
    }

    /// "2 Dec · ★★★★★" on a card: when (or how often, for older data without a date), then the filled stars.
    /// British dates on every device (owner 2026-12-10).
    static func cardLine(timesCooked: Int, lastCookedAt: Date?, rating: Int, now: Date,
                         calendar: Calendar) -> String {
        let when = lastCookedAt.map { date -> String in
            let day = BritishDate.day(date, now: now, calendar: calendar, relative: true)
            return day.prefix(1).uppercased() + day.dropFirst()
        } ?? "Made \(timesText(timesCooked))"
        guard rating > 0 else { return when }
        return "\(when) · \(String(repeating: "★", count: min(rating, 5)))"
    }

    // MARK: - Share a page

    /// "★★★★☆" on the shared card; nil when unrated so the card leaves the line out.
    static func starText(rating: Int) -> String? {
        guard rating > 0 else { return nil }
        let filled = min(rating, 5)
        return String(repeating: "★", count: filled) + String(repeating: "☆", count: 5 - filled)
    }

    /// "Made 3 times · 16 Nov" on the shared card: always a British date, never "today", because the picture is kept
    /// and seen days later.
    static func shareLine(for page: CookbookPage, now: Date = Date(), calendar: Calendar = .current) -> String {
        let made = "Made \(timesText(page.timesCooked))"
        guard let cooked = page.lastCookedAt else { return made }
        return "\(made) · \(BritishDate.day(cooked, now: now, calendar: calendar))"
    }

    /// Text that travels with the shared picture (message body, post caption).
    static func shareCaption(for page: CookbookPage, now: Date = Date(), calendar: Calendar = .current) -> String {
        "\(page.name) · \(shareLine(for: page, now: now, calendar: calendar))"
            + " — from my cookbook in RecipeFinder"
    }

    private static func timesText(_ count: Int) -> String {
        count == 1 ? "once" : "\(count) times"
    }

    private static func isBefore(_ lhs: CookbookPage, _ rhs: CookbookPage) -> Bool {
        switch (lhs.lastCookedAt, rhs.lastCookedAt) {
        case let (left?, right?) where left != right: left > right
        case (.some, nil): true
        case (nil, .some): false
        default: lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}
