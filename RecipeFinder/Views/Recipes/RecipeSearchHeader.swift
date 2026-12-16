import SwiftUI

/// The screen title, the search field with Filter and the "+" add-recipe button beside it, and a one-time tip pointing
/// at "+". Collections open from Filters (owner 2026-12-03: title row = title + You). No filter-count badge (the chip
/// bar under it shows active filters) and no streak chip (the streak lives on You) — design pass, Screen rules 3 and 4.
struct RecipeSearchHeader: View {
    @Binding var searchText: String
    var isSearchFocused: FocusState<Bool>.Binding
    let onToggleFilters: () -> Void
    /// Opens the add-recipe sheet (link, web search, paste, photo/PDF, other apps, manual).
    var onAdd: () -> Void = {}
    var showsAddTip = false
    var onDismissAddTip: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: AppTheme.spacing12) {
            headerSection
            searchBarSection
        }
    }

    private var headerSection: some View {
        ScreenTitleHeader("Recipes")
    }

    private var searchBarSection: some View {
        VStack(spacing: AppTheme.spacing12) {
            // At accessibility sizes the two scaled circle buttons left the field ~63 pt and clipped its placeholder
            // (SHIP_BAR F8 audit), so the buttons move to their own row under it.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .trailing, spacing: AppTheme.spacing12))
                : AnyLayout(HStackLayout(spacing: AppTheme.spacing12))
            layout {
                AppSearchField(
                    text: $searchText,
                    placeholder: "What would you like to eat?",
                    isFocused: isSearchFocused,
                    accessibilityID: "recipes.search"
                )
                HStack(spacing: AppTheme.spacing12) {
                    CircleButton(icon: "line.3.horizontal.decrease", action: onToggleFilters)
                        .accessibilityLabel("Filter recipes")
                        .accessibilityIdentifier("recipes.filter")
                    CircleButton(icon: "plus", action: onAdd)
                        .accessibilityLabel("Add a recipe")
                        .accessibilityIdentifier("recipes.add")
                }
            }
            if showsAddTip {
                addTip
            }
        }
        .padding(.horizontal, AppTheme.spacing20)
        .padding(.bottom, AppTheme.spacing12)
    }

    private var addTip: some View {
        HStack(alignment: .center, spacing: AppTheme.spacing12) {
            Image(systemName: "plus.circle.fill")
                .font(.title3)
                .foregroundStyle(AppTheme.accentColor)
                .accessibilityHidden(true)
            Text("Add recipes with **+**")
                .font(.caption)
                .adaptiveForegroundColor()
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: onDismissAddTip) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .adaptiveSecondaryForeground()
                    .frame(width: AppTheme.height44, height: AppTheme.height44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss tip")
            .accessibilityIdentifier("recipes.addTip.dismiss")
        }
        .padding(.leading, AppTheme.spacing16)
        .appCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("recipes.addTip")
    }
}
