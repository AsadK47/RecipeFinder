import SwiftUI
import Kingfisher

/// Plan's recipe picker (vision reset 2026-11-29): search, then Recent / Favourites / All recipes; one tap plans the
/// day. The meal shows on top, set to Dinner unless another is picked — never a forced step.
struct RecipeSelectionSheet: View {
    @Environment(\.recipeStore) private var recipeStore
    /// The day being planned, named in the title.
    let day: Date
    let onSelect: (RecipeModel, MealTime) -> Void
    /// A snack needn't be a recipe ("an apple"): offered while Snack is the meal. Was reached from the title row's
    /// Add meal, dropped with it (owner 2026-12-03).
    var onQuickSnack: (() -> Void)?
    /// An empty library's way out (F11): Plan closes this sheet and opens the add-recipe flow. Required, so the empty
    /// state's button can't silently go missing.
    let onAddRecipe: () -> Void

    @State private var mealTime: MealTime
    @State private var searchText = ""
    /// Rebuilt when the search or library changes, not on every draw (Performance).
    @State private var sections: [RecipePicker.Section] = []
    /// False until the first build, so the empty state can't flash before the sections are built.
    @State private var loaded = false

    init(mealTime: MealTime = .dinner, day: Date, onSelect: @escaping (RecipeModel, MealTime) -> Void,
         onQuickSnack: (() -> Void)? = nil, onAddRecipe: @escaping () -> Void) {
        _mealTime = State(initialValue: mealTime)
        self.day = day
        self.onSelect = onSelect
        self.onQuickSnack = onQuickSnack
        self.onAddRecipe = onAddRecipe
    }

    var body: some View {
        VStack(spacing: AppTheme.spacing12) {
            mealTimePicker
                .padding(.horizontal)

            AppSearchField(text: $searchText, placeholder: "Search recipes…")
                .padding(.horizontal)

            if mealTime == .snack, let onQuickSnack {
                PrimaryButton("Quick snack, no recipe", systemImage: "carrot", variant: .secondary, action: onQuickSnack)
                    .padding(.horizontal)
                    .accessibilityIdentifier("mealPicker.quickSnack")
            }

            LibraryContent(tryAgainIdentifier: "mealPicker.tryAgain") {
                if !loaded {
                    Spacer()
                } else if sections.isEmpty {
                    Spacer()
                    let action = RecipePicker.EmptyAction(search: searchText)
                    EmptyStateView(
                        icon: "book.closed",
                        title: "No recipes found",
                        message: action.message,
                        actionTitle: action.title,
                        actionIcon: action.icon,
                        onAction: emptyAction(action),
                        actionIdentifier: action.identifier
                    )
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: AppTheme.spacing16) {
                            ForEach(sections) { section in
                                Text(section.title)
                                    .font(.headline)
                                    .adaptiveForegroundColor()
                                    .accessibilityAddTraits(.isHeader)
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                                          spacing: AppTheme.spacing12) {
                                    ForEach(section.recipes) { recipe in
                                        Button {
                                            HapticManager.shared.light()
                                            onSelect(recipe, mealTime)
                                        } label: {
                                            MealPickerRecipeCard(recipe: recipe)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("mealPicker.recipe")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, AppTheme.spacing100)
                    }
                }
            }
        }
        .padding(.top, AppTheme.spacing8)
        .onAppear(perform: rebuild)
        .onChange(of: searchText) { _, _ in rebuild() }
        .onChange(of: recipeStore.recipes) { _, _ in rebuild() }
        .sheetCancelButton()
        .sheetScaffold(BritishDate.weekdayDay(day))
    }

    /// Breakfast / Lunch / Dinner / Snack in view, not hidden in a title menu (owner 2026-12-04: "why can you only add
    /// dinner?").
    private var mealTimePicker: some View {
        Picker("Meal", selection: $mealTime) {
            ForEach(MealTime.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("mealPicker.mealTime")
    }

    private func emptyAction(_ action: RecipePicker.EmptyAction) -> () -> Void {
        switch action {
        case .clearSearch: return { searchText = "" }
        case .addRecipe: return onAddRecipe
        }
    }

    private func rebuild() {
        sections = RecipePicker.sections(recipes: recipeStore.browsableRecipes, search: searchText)
        loaded = true
    }
}

/// Photo-forward meal-planner picker card: image fills the card, name overlays the bottom with a scrim, no separate background/border.
private struct MealPickerRecipeCard: View {
    let recipe: RecipeModel

    @State private var loadFailed = false

    // Shared resolver: handles http/legacy-absolute/relative paths and versions the cache key so a replaced photo never serves stale.
    private var kfSource: Source? {
        RecipeImageView.resolvedSource(for: recipe.heroImageName)
    }

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { photoContent }
            .overlay(alignment: .bottom) { nameOverlay }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius12))
    }

    @ViewBuilder
    private var photoContent: some View {
        if let source = kfSource, !loadFailed {
            KFImage(source: source)
                .onFailure { _ in loadFailed = true }
                .resizable()
                .scaledToFill()
        } else if let name = recipe.imageName, let img = UIImage(named: name) {
            Image(uiImage: img)
                .resizable()
                .scaledToFill()
        } else {
            // Per-recipe coloured placeholder — matches the main recipe tab.
            RecipePlaceholderView(recipeName: recipe.name, category: recipe.category, cuisine: recipe.cuisine)
        }
    }

    private var nameOverlay: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [.clear, .black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 72)

            Text(recipe.name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppTheme.spacing10)
                .padding(.bottom, AppTheme.spacing10)
        }
    }
}
