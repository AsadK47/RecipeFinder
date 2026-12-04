import SwiftUI

/// Groceries tab header: title and the add/search field. The side's actions (⋯) sit on the To buy / At home row
/// (owner 2026-12-03: title row = title + You).
struct GroceriesHeader: View {
    @Binding var searchText: String
    var isSearchFocused: FocusState<Bool>.Binding
    let placeholder: String
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: AppTheme.spacing12) {
            ScreenTitleHeader("Groceries")

            searchBar
        }
    }

    private var searchBar: some View {
        AppSearchField(
            text: $searchText,
            placeholder: placeholder,
            isFocused: isSearchFocused,
            onSubmit: onSubmit,
            accessibilityID: "groceries.search"
        )
        .padding(.horizontal, AppTheme.spacing20)
        .padding(.bottom, AppTheme.spacing12)
    }
}
