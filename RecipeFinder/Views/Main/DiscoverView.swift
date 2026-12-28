import SwiftUI

/// Discover tab — find something you want to cook (PRODUCT.md, vision reset 2026-11-29): the endless photo feed is the
/// whole screen. When tonight's dinner is planned and not yet cooked, one slim "Tonight: X · Cook" line sits above it;
/// nothing else comes before the food. Day one works too: the bundled recipes fill the feed.
struct DiscoverView: View {
    /// Opens the "+" add-recipe sheet (the empty library's one button).
    let onAddRecipe: () -> Void

    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.mealPlanning) private var mealPlanning
    @Environment(\.kitchen) private var kitchen
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.foodPreferences) private var foodPreferences

    /// Pushes the recipe with cooking mode already up, so finishing lands on its detail (Made it, rating).
    private struct CookRoute: Hashable { let recipeID: UUID }

    @State private var path = NavigationPath()
    /// Endless chapters, rebuilt on library/kitchen change and paged as you scroll.
    @State private var feed = DiscoveryFeedModel()
    @State private var recentlyCooked: [RecipeModel] = []
    /// Tonight's planned dinner while it's still to cook; refreshed on data change and day change, not computed in `body`.
    @State private var tonight: RecipeModel?
    /// The chip's ✕: show everything for this visit; preferences stay saved.
    @State private var showsEverything = false
    @State private var showFoodPreferences = false
    /// The chip's "12 hidden" opens what preferences keep out of the feed (owner #30).
    @State private var showsHidden = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AppBackground()

                VStack(spacing: 0) {
                    ScreenTitleHeader("Discover")
                    if recipeStore.couldNotReadLibrary, recipeStore.browsableRecipes.isEmpty {
                        UnreadLibraryView(onTryAgain: { recipeStore.load() }, actionIdentifier: "discover.tryAgain")
                    } else if recipeStore.browsableRecipes.isEmpty, !recipeStore.isLoading {
                        emptyLibrary
                    } else {
                        scroll
                    }
                }
            }
            .appNavigationTitle("")
            // Discover draws its own title header; an empty bar above it would only waste space.
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: CookRoute.self) { route in
                if let recipe = recipeStore.recipes.first(where: { $0.id == route.recipeID }) {
                    RecipeDetailView(recipe: recipe, startsCooking: true)
                }
            }
            .navigationDestination(isPresented: $showFoodPreferences) { FoodPreferencesView() }
            .navigationDestination(for: UUID.self) { id in
                if let recipe = recipeStore.recipes.first(where: { $0.id == id }) {
                    RecipeDetailView(recipe: recipe)
                }
            }
        }
        // The sheet reads the library itself each time its list shows, so a recipe edited or deleted from inside it
        // doesn't linger with an old reason.
        .sheet(isPresented: $showsHidden) {
            DiscoverHiddenSheet(load: hiddenSuggestions, onShowEverything: showEverything)
        }
        .onAppear {
            refreshTonight()
            updateFeed()
        }
        .onChange(of: recipeStore.recipes) { _, _ in
            refreshTonight()
            updateFeed()
        }
        // A plan arriving from iCloud while Discover is on screen: tonight's line follows it. No `propagateRecurring`
        // here — mid-import it could rebuild a weekly copy the cook took off on another device.
        .onChange(of: todaysPlans) { _, plans in
            tonight = TonightDinner.toCook(plans: plans, recipes: recipeStore.recipes)
        }
        .onChange(of: kitchen.items) { _, _ in updateFeed() }
        .onChange(of: foodPreferences.preferences) { _, _ in
            showsEverything = false
            updateFeed()
        }
        // Back after midnight: tonight is a new day's dinner.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshTonight() }
        }
        // Left open across midnight (or the clock/time zone changes the day): yesterday's dinner mustn't linger (#35).
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in () }) {
                refreshTonight()
            }
        }
    }

    private var scroll: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: AppTheme.cardVerticalSpacing) {
                if foodPreferences.offersSuggestionCard {
                    FoodPreferencesCard(onTailor: { showFoodPreferences = true })
                        .onAppear { foodPreferences.markSuggestionCardSeen() }
                } else if !showsEverything, let summary = foodPreferences.preferences.summary {
                    FoodPreferencesFilterChip(
                        summary: summary,
                        hiddenLabel: HiddenSuggestions.countLabel(feed.leftOutCount),
                        spokenHiddenLabel: HiddenSuggestions.spokenCountLabel(feed.leftOutCount),
                        onShowHidden: { showsHidden = true }, onShowEverything: showEverything
                    )
                }
                // The Recently cooked row may still hold the one or two that fit; then it isn't a blank feed.
                if feed.fitsTooFew, recentlyCooked.isEmpty {
                    DiscoverNothingFitsNote(onShowEverything: showEverything)
                }
                if let tonight {
                    DiscoverTonightLine(
                        recipe: tonight,
                        onOpen: { path.append(tonight.id) },
                        onCook: { path.append(CookRoute(recipeID: tonight.id)) }
                    )
                }
                if !recentlyCooked.isEmpty {
                    DiscoveryChapterView(chapter: DiscoveryChapter(
                        id: -1, kind: .recentlyCooked, layout: .row, recipes: recentlyCooked
                    ))
                }
                ForEach(feed.chapters) { chapter in
                    DiscoveryChapterView(chapter: chapter)
                        .padding(.top, AppTheme.spacing12)
                        .onAppear { feed.chapterAppeared(chapter) }
                }
            }
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.top, AppTheme.spacing8)
            .padding(.bottom, AppTheme.cardHorizontalPadding)
        }
        .refreshable { await recipeStore.refresh() }
    }

    /// Every recipe deleted: one invitation with one button (Screen rule 6), never a blank feed.
    private var emptyLibrary: some View {
        VStack(spacing: AppTheme.spacing16) {
            Spacer(minLength: 0)
            Image(systemName: "fork.knife")
                .font(.largeTitle)
                .adaptiveSecondaryForeground()
                .accessibilityHidden(true)
            Text("Add a recipe and Discover fills with ideas")
                .font(.headline)
                .adaptiveForegroundColor()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton("Add a recipe", systemImage: "plus", size: .large, action: onAddRecipe)
                .accessibilityIdentifier("discover.addRecipe")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppTheme.spacing20)
        .frame(maxWidth: .infinity)
    }

    /// Today's plans as the planner holds them now; read in `body` only to be watched (a small filter, no I/O).
    private var todaysPlans: [MealPlanModel] {
        mealPlanning.mealPlans(for: Calendar.current.startOfDay(for: Date()))
    }

    private func refreshTonight() {
        let today = Calendar.current.startOfDay(for: Date())
        // Weekly meals are copied in when Plan opens a week; do it here too so tonight's shows.
        mealPlanning.propagateRecurring(toWeekStarting: today)
        tonight = TonightDinner.toCook(plans: mealPlanning.mealPlans(for: today), recipes: recipeStore.recipes)
    }

    /// The chip's ✕ or "Show everything": every recipe for this visit; preferences stay saved.
    private func showEverything() {
        showsEverything = true
        updateFeed()
    }

    /// What the chip's sheet lists: the same recipes and preferences the feed was dealt from.
    private func hiddenSuggestions() -> HiddenSuggestions {
        HiddenSuggestions(recipes: recipeStore.browsableRecipes, preferences: foodPreferences.preferences)
    }

    /// Reads the kitchen here, not in `body`, so pantry toggles in a pushed recipe don't re-render the feed.
    private func updateFeed() {
        // Built-ins without a picture stay out of suggestions (`PicturelessRecipes`).
        let recipes = recipeStore.browsableRecipes
        let preferences: FoodPreferences = showsEverything ? .empty : foodPreferences.preferences
        recentlyCooked = DiscoveryFeedModel.recentlyCooked(recipes, preferences: preferences)
        // Kept out of the first deal: the Recently cooked row above already shows these.
        feed.update(
            recipes: recipes, kitchenItemNames: kitchen.items.map(\.name), alreadyShown: Set(recentlyCooked.map(\.id)),
            preferences: preferences
        )
    }
}

/// Food preferences leave too few recipes to suggest: say so and offer everything, never a blank feed (Screen rule 6).
struct DiscoverNothingFitsNote: View {
    let onShowEverything: () -> Void

    var body: some View {
        VStack(spacing: AppTheme.spacing12) {
            Text("Few suggestions fit your food preferences yet")
                .font(.headline)
                .adaptiveForegroundColor()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            PrimaryButton("Show everything", systemImage: "square.grid.2x2", size: .compact, action: onShowEverything)
                .accessibilityHint("Shows every recipe this time; your food preferences stay saved")
                .accessibilityIdentifier("discover.showEverything")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppTheme.spacing20)
    }
}

/// "Tonight: Dal · Cook" — one slim line: the name opens the recipe, Cook opens cooking mode.
struct DiscoverTonightLine: View {
    let recipe: RecipeModel
    let onOpen: () -> Void
    let onCook: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            Button(action: onOpen) {
                (Text("Tonight: ").foregroundStyle(.secondary) + Text(recipe.name))
                    .font(.subheadline.weight(.semibold))
                    .adaptiveForegroundColor()
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: AppTheme.height44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tonight: \(recipe.name)")
            .accessibilityHint("Opens the recipe")
            .accessibilityIdentifier("discover.tonight")

            PrimaryButton("Cook", systemImage: "frying.pan.fill", size: .compact, action: onCook)
                .accessibilityLabel("Cook \(recipe.name)")
                .accessibilityIdentifier("discover.tonight.cook")
        }
        .padding(.leading, AppTheme.spacing16)
        .padding(.trailing, AppTheme.spacing8)
        .appCard()
    }
}

#Preview {
    DiscoverView(onAddRecipe: {})
}
