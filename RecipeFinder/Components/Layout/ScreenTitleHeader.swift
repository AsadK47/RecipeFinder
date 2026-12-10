import SwiftUI

// Consistent main-tab title bar: the bold title on the leading side, nothing else (no avatar: Settings is its own tab,
// owner 2026-12-10). A tab's own actions sit on its controls row below (owner 2026-12-03); `trailing` is for a sheet's
// close button. Leading, not centred, so a long title keeps its width.
struct ScreenTitleHeader<Trailing: View>: View {
    let title: String
    private let trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: AppTheme.spacing8) {
            // No lineLimit, so it wraps at large Dynamic Type (a11y requirement).
            Text(title)
                .font(.largeTitle.weight(.bold))
                .adaptiveForegroundColor()
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("screen.title")

            trailing
        }
        .frame(minHeight: AppTheme.height44)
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
