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

extension View {
    /// Pull to refresh on a screen's recipes. When the library can't be read they stay, and a toast says so with Try again.
    func refreshesLibrary() -> some View {
        modifier(LibraryRefreshModifier())
    }
}

private struct LibraryRefreshModifier: ViewModifier {
    @Environment(\.recipeStore) private var recipeStore
    @State private var failure: String?

    func body(content: Content) -> some View {
        content
            .refreshable { await refresh() }
            .toast($failure, icon: "exclamationmark.triangle", action: (title: "Try again", perform: tryAgain))
    }

    /// The tap takes the toast away.
    private func tryAgain() {
        Task {
            await toastLeaves()
            await refresh()
        }
    }

    private func refresh() async {
        if failure != nil {
            failure = nil
            await toastLeaves()
        }
        // While the library is still loading, its load says so itself if it fails (`UnreadLibraryView`).
        if await !recipeStore.refresh(), recipeStore.reading == .read { failure = "Couldn't refresh your recipes" }
    }

    /// `.appGentle`, 0.4 s: without the gap a second failure shows the same toast, so nothing seems to have happened.
    private func toastLeaves() async {
        try? await Task.sleep(for: .milliseconds(400)) // Cancelled, it goes on at once.
    }
}
