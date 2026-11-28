import SwiftUI

/// The screen title with one top-right menu (Collections + Filter recipes), the search field with the "+" add-recipe
/// button, and a one-time tip pointing at "+". No filter-count badge (the chip bar under it shows active filters) and no
/// streak chip (the streak lives on Today and Me) — design pass, Screen rules 3 and 4.
struct RecipeSearchHeader: View {
    @Binding var searchText: String
    var isSearchFocused: FocusState<Bool>.Binding
    let onToggleFilters: () -> Void
    let onShowCollections: () -> Void
    /// Opens the add-recipe sheet (link, web search, paste, photo/PDF, other apps, manual).
    var onAdd: () -> Void = {}
    var showsAddTip = false
    var onDismissAddTip: () -> Void = {}

    var body: some View {
        VStack(spacing: AppTheme.spacing12) {
            headerSection
            searchBarSection
        }
    }

    private var headerSection: some View {
        ScreenTitleHeader("Recipes") {
            filterMenu
        }
    }

    private var filterMenu: some View {
        CircleMenuButton(accessibilityLabel: "Menu") {
            Button(action: onShowCollections) {
                Label("Collections", systemImage: "square.stack")
            }
            Divider()
            Button(action: onToggleFilters) {
                Label("Filter recipes", systemImage: "line.3.horizontal.decrease")
            }
        }
    }

    private var searchBarSection: some View {
        VStack(spacing: AppTheme.spacing12) {
            HStack(spacing: AppTheme.spacing12) {
                AppSearchField(
                    text: $searchText,
                    placeholder: "What would you like to eat?",
                    isFocused: isSearchFocused
                )
                CircleButton(icon: "plus", action: onAdd)
                    .accessibilityLabel("Add a recipe")
                    .accessibilityIdentifier("recipes.add")
            }
            if showsAddTip {
                addTip
            }
        }
        .padding(.horizontal, AppTheme.spacing20)
        .padding(.bottom, AppTheme.spacing12)
    }

    private var addTip: some View {
        HStack(alignment: .top, spacing: AppTheme.spacing12) {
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
