import SwiftUI

// Shared chrome for the Recipe Wizard steps, extracted from `RecipeWizardView`.

/// Card surface for each wizard section; delegates to `.appCard()` so it matches every other card (and respects solid/frosted) instead of hand-rolling a fill.
struct WizardCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content().appCard()
    }
}

/// One labelled field inside a wizard card: a headline title over its control, so every section reads the same.
struct WizardField<Content: View>: View {
    let title: LocalizedStringKey
    let spacing: CGFloat
    let content: Content

    init(_ title: LocalizedStringKey, spacing: CGFloat = AppTheme.spacing8, @ViewBuilder content: () -> Content) {
        self.title = title
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
            content
        }
    }
}
