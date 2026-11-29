import SwiftUI

// Shared CTA capsule so always-enabled actions share one look; bespoke disabled/loading buttons keep their own styling.
// `.primary` is the themed accent fill; `.secondary` is a frosted card capsule for lesser actions beside or instead of a primary.
struct PrimaryButton: View {
    /// Screen rule 2: `.large` for a screen's one primary action (body text, ≥ 50 pt), `.regular` 44 pt, `.compact` pill.
    enum Size: CaseIterable {
        case large, regular, compact

        /// The height it draws at; 0 = whatever its padding gives.
        var minHeight: CGFloat {
            switch self {
            case .large: 50
            case .regular, .compact: 0
            }
        }

        /// How far the tap target reaches past what it draws, on each side.
        var hitOutset: CGFloat { self == .compact ? AppTheme.spacing6 : 0 }
    }
    enum Variant { case primary, secondary }

    let title: String
    let systemImage: String?
    let fillWidth: Bool
    /// Grows to the height its row offers (with the row's `.fixedSize(vertical:)`), e.g. beside a segmented control.
    let fillHeight: Bool
    let size: Size
    let variant: Variant
    let action: () -> Void

    init(
        _ title: String,
        systemImage: String? = nil,
        fillWidth: Bool = false,
        fillHeight: Bool = false,
        size: Size = .regular,
        variant: Variant = .primary,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.fillWidth = fillWidth
        self.fillHeight = fillHeight
        self.size = size
        self.variant = variant
        self.action = action
    }

    var body: some View {
        Button {
            HapticManager.shared.light()
            action()
        } label: {
            surface(
                label
                    .font(font)
                    .foregroundStyle(variant == .primary ? AppTheme.onAccent : AppTheme.textColor())
                    .padding(.horizontal, size == .compact ? AppTheme.spacing12 : AppTheme.spacing20)
                    .padding(.vertical, verticalPadding)
                    .frame(maxWidth: fillWidth ? .infinity : nil, minHeight: size.minHeight > 0 ? size.minHeight : nil,
                           maxHeight: fillHeight ? .infinity : nil)
            )
            // A compact pill is 32 pt to see and 44 pt to hit (Screen rule 2).
            .contentShape(Rectangle().inset(by: -size.hitOutset))
        }
        .buttonStyle(.plain)
    }

    private var font: Font {
        switch size {
        case .large: .body.weight(.semibold)
        case .regular: .subheadline.weight(.semibold)
        case .compact: .caption.weight(.semibold)
        }
    }

    private var verticalPadding: CGFloat {
        switch size {
        case .large: AppTheme.spacing14
        case .regular: AppTheme.spacing12
        case .compact: AppTheme.spacing6
        }
    }

    @ViewBuilder
    private func surface(_ content: some View) -> some View {
        switch variant {
        case .primary: content.background(Capsule().fill(AppTheme.accentColor))
        case .secondary: content.appCard(in: Capsule())
        }
    }

    @ViewBuilder
    private var label: some View {
        if let systemImage {
            if size == .compact {
                // Tighter icon gap than Label's default so the small pill doesn't look gappy.
                HStack(spacing: AppTheme.spacing6) {
                    Image(systemName: systemImage).font(.caption)
                    Text(title)
                }
            } else {
                Label(title, systemImage: systemImage)
            }
        } else {
            Text(title)
        }
    }
}
