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
