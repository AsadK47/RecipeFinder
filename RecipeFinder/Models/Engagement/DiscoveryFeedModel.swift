import Foundation
import Observation

/// The discovery chapters dealt so far below the library, paged as the cook scrolls. Owned by the Recipes list; the
/// ranking and paging rules live in the pure `DiscoveryPool` / `DiscoveryPager`.
@MainActor @Observable
final class DiscoveryFeedModel {
    private(set) var chapters: [DiscoveryChapter] = []
    /// The library has recipes but `preferences` leave too few to deal a chapter (one fitting recipe can't fill one) —
    /// Discover offers "Show everything" instead of a blank feed under the filter chip.
    private(set) var fitsTooFew = false
    /// How many of the recipes given to `update` the preferences leave out — the chip's "12 hidden" (owner #30).
    private(set) var leftOutCount = 0
    @ObservationIgnored private var pager: DiscoveryPager?
    @ObservationIgnored private let seed: UInt64
    @ObservationIgnored private let now: () -> Date

    static let firstPage = 4
    static let pageSize = 3

    /// A fresh seed per feed (once per launch), so each launch deals something new.
    init(seed: UInt64 = UInt64.random(in: .min ... .max), now: @escaping () -> Date = Date.init) {
        self.seed = seed
        self.now = now
    }

    /// Rebuilds the pool after a library or kitchen change. The first call deals the first page; later ones keep the
    /// chapters already on screen (with fresh recipe copies, deleted ones gone) and carry on without repeats.
    /// `alreadyShown` only applies to the first deal (see `DiscoveryPager.init`). `preferences` narrows what's dealt
    /// (`FoodPreferenceMatcher`); pass `.empty` to show everything.
    func update(
        recipes: [RecipeModel],
        kitchenItemNames: [String],
        alreadyShown: Set<UUID> = [],
        preferences: FoodPreferences = .empty
    ) {
        defer { fitsTooFew = preferences.narrowsSuggestions && !recipes.isEmpty && chapters.isEmpty }
        let suggested = FoodPreferenceMatcher.suggestions(from: recipes, for: preferences)
        leftOutCount = recipes.count - suggested.count
        let pool = DiscoveryPool.make(
            recipes: suggested,
            kitchenItemNames: kitchenItemNames,
            now: now()
        )
        guard var pager else {
            var fresh = DiscoveryPager(pool: pool, seed: seed, alreadyShown: alreadyShown)
            chapters = fresh.next(Self.firstPage)
            self.pager = fresh
            return
        }
        pager.replacePool(pool)
        self.pager = pager
        // Chapters on screen drop recipes that no longer fit, as well as deleted ones.
        let byID = Dictionary(suggested.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        chapters = chapters.compactMap { $0.refreshed(with: byID) }
        if chapters.isEmpty { loadMore() }
    }

    /// The "Recently cooked" row above the feed: the last few cooked recipes that fit `preferences`, newest first.
    nonisolated static func recentlyCooked(_ recipes: [RecipeModel], preferences: FoodPreferences) -> [RecipeModel] {
        let cooked = recipes.filter { $0.lastCookedAt != nil }
        return DiscoveryPool.recentlyCooked(FoodPreferenceMatcher.suggestions(from: cooked, for: preferences))
    }

    /// Deals the next page once `chapter` is one of the last two on screen — the scroll is nearing the end.
    func chapterAppeared(_ chapter: DiscoveryChapter) {
        guard let index = chapters.firstIndex(where: { $0.id == chapter.id }), index >= chapters.count - 2 else { return }
        loadMore()
    }

    private func loadMore() {
        guard var pager else { return }
        let more = pager.next(Self.pageSize)
        self.pager = pager
        chapters.append(contentsOf: more)
    }
}
