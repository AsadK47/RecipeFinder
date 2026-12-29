import SwiftUI

/// Shown where recipes go when the library couldn't be read (`RecipeStoring.couldNotReadLibrary`): the recipes may
/// all be there, so it offers another try, never "No recipes yet".
struct UnreadLibraryView: View {
    let onTryAgain: () -> Void
    let actionIdentifier: String

    var body: some View {
        ScrollView {
            EmptyStateView(
                icon: "arrow.clockwise.circle",
                title: "Couldn't load your recipes",
                message: "Try again. If this keeps happening, close RecipeFinder and open it again.",
                actionTitle: "Try again",
                actionIcon: "arrow.clockwise",
                onAction: onTryAgain,
                actionIdentifier: actionIdentifier
            )
        }
    }
}

/// Wraps what a screen shows of the library, its empty state included, so "No recipes" is said once the library has
/// been read: before that it shows the list loading, or `UnreadLibraryView`.
struct LibraryContent<Content: View>: View {
    @Environment(\.recipeStore) private var recipeStore
    let tryAgainIdentifier: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        switch recipeStore.reading {
        case .loading: RecipeListSkeleton()
        case .unread: UnreadLibraryView(onTryAgain: { recipeStore.load() }, actionIdentifier: tryAgainIdentifier)
        case .read: content()
        }
    }
}
