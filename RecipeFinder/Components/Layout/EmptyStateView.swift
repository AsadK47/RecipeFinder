import SwiftUI

// Standard empty-state block (icon, title, message, optional CTA) so empty states stay consistent across screens.
struct EmptyStateView: View {
    let icon: String
    var iconTint: Color?
    let title: String
    let message: String?
    var actionTitle: String?
    var actionIcon: String?
    var onAction: (() -> Void)?
    /// The action button's accessibility identifier, so UI tests can tell it from a same-titled button elsewhere.
    var actionIdentifier: String?
    /// Secondary where the empty state sits under a screen's own primary action (search, a day card).
    var actionVariant: PrimaryButton.Variant

    init(
        icon: String,
        iconTint: Color? = nil,
        title: String,
        message: String?,
        actionTitle: String? = nil,
        actionIcon: String? = nil,
        onAction: (() -> Void)? = nil,
        actionIdentifier: String? = nil,
        actionVariant: PrimaryButton.Variant = .primary
    ) {
        self.icon = icon
        self.iconTint = iconTint
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.actionIcon = actionIcon
        self.onAction = onAction
        self.actionIdentifier = actionIdentifier
        self.actionVariant = actionVariant
    }

    var body: some View {
        VStack(spacing: AppTheme.spacing16) {
            Image(systemName: icon)
                .font(.system(size: AppTheme.fontSize60))
                .foregroundStyle(iconTint?.opacity(0.5) ?? AppTheme.textColor(opacity: AppTheme.lowEmphasisOpacity))

            Text(title)
                .font(.title2).fontWeight(.bold)
                .adaptiveForegroundColor()
                .multilineTextAlignment(.center)

            if let message {
                Text(message)
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppTheme.spacing32)
            }

            if let actionTitle, let onAction {
                let button = PrimaryButton(
                    actionTitle, systemImage: actionIcon ?? "plus.circle.fill", variant: actionVariant, action: onAction
                )
                if let actionIdentifier {
                    button.accessibilityIdentifier(actionIdentifier)
                } else {
                    button
                }
            }
        }
        .padding(.top, AppTheme.spacing40)
        .frame(maxWidth: .infinity)
    }
}
