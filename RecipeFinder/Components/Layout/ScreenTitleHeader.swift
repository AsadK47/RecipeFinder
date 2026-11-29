import SwiftUI

// Consistent main-tab title bar: bold title on the leading side, the screen's own action and — on a tab root — the
// You avatar on the trailing side (Apple's pattern for the account: top right; vision reset 2026-11-29). Leading,
// not centred, so the title keeps its width beside two buttons ("Groceries" wrapped when centred between them).
struct ScreenTitleHeader<Trailing: View>: View {
    let title: String
    private let trailing: Trailing
    @Environment(\.openYou) private var openYou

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

            trailing
            if let openYou {
                YouAvatarButton(action: openYou)
            }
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
