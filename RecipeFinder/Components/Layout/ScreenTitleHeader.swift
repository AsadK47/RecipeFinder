import SwiftUI

// Consistent main-tab title bar: the bold title centred, nothing else (owner 2026-12-10: centred, as top apps do; no
// avatar: Settings is its own tab). A tab's own actions sit on its controls row below (owner 2026-12-03); `trailing` is
// for a sheet's close button, overlaid on the right with matching room kept on both sides so the title stays centred.
struct ScreenTitleHeader<Trailing: View>: View {
    let title: String
    private let trailing: Trailing
    private let hasTrailing: Bool

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
        self.hasTrailing = Trailing.self != EmptyView.self
    }

    var body: some View {
        // No lineLimit, so it wraps at large Dynamic Type (a11y requirement).
        Text(title)
            .font(.largeTitle.weight(.bold))
            .adaptiveForegroundColor()
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, hasTrailing ? AppTheme.height44 + AppTheme.spacing8 : 0)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("screen.title")
            .frame(minHeight: AppTheme.height44)
            .overlay(alignment: .trailing) { trailing }
            .padding(.horizontal, AppTheme.spacing20)
            .padding(.top, AppTheme.spacing16)
            .padding(.bottom, AppTheme.spacing4)
    }
}

extension ScreenTitleHeader where Trailing == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}
