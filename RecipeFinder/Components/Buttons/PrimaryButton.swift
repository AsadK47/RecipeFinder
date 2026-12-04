import SwiftUI

// Shared CTA capsule so every action button shares one look and the three sizes (Screen rule 2).
// `.primary` is the themed accent fill; `.secondary` is a frosted card capsule for lesser actions beside or instead of a primary.
struct PrimaryButton: View {
    /// Screen rule 2, the only three sizes: `.large` for a screen's one primary action (body text, 50 pt),
    /// `.regular` 44 pt, `.compact` 32 pt pill. Equal-rank buttons in a row share a size.
    enum Size: CaseIterable {
        case large, regular, compact

        /// The height it draws at (it grows past this with larger text).
        var minHeight: CGFloat {
            switch self {
            case .large: 50
            case .regular: 44
            case .compact: 32
            }
        }

        /// How far the tap target reaches past what it draws, on each side, so every size is 44 pt to hit.
        var hitOutset: CGFloat { max(0, (44 - minHeight) / 2) }
    }
    enum Variant { case primary, secondary }

    let title: String
    let systemImage: String?
    let fillWidth: Bool
    /// Grows to the height its row offers (with the row's `.fixedSize(vertical:)`), e.g. beside a segmented control.
    let fillHeight: Bool
    let size: Size
    let variant: Variant
    /// Shows a spinner in place of the title and ignores taps (e.g. while a backup is prepared).
    let isLoading: Bool
    let action: () -> Void

    init(
        _ title: String,
        systemImage: String? = nil,
        fillWidth: Bool = false,
        fillHeight: Bool = false,
        size: Size = .regular,
        variant: Variant = .primary,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.fillWidth = fillWidth
        self.fillHeight = fillHeight
        self.size = size
        self.variant = variant
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button {
            HapticManager.shared.light()
            action()
        } label: {
            PrimaryButtonLabel(
                title, systemImage: systemImage, fillWidth: fillWidth, fillHeight: fillHeight,
                size: size, variant: variant, isLoading: isLoading
            )
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
    }
}

/// `PrimaryButton`'s capsule on its own, for controls that bring their own action (e.g. a `ShareLink`).
struct PrimaryButtonLabel: View {
    let title: String
    let systemImage: String?
    let fillWidth: Bool
    let fillHeight: Bool
    let size: PrimaryButton.Size
    let variant: PrimaryButton.Variant
    let isLoading: Bool

    /// Nonisolated so `PhotosPicker`'s `@Sendable` label closure can build it; `body` still reads the theme on the main actor.
    nonisolated init(
        _ title: String,
        systemImage: String? = nil,
        fillWidth: Bool = false,
        fillHeight: Bool = false,
        size: PrimaryButton.Size = .regular,
        variant: PrimaryButton.Variant = .primary,
        isLoading: Bool = false
    ) {
        self.title = title
        self.systemImage = systemImage
        self.fillWidth = fillWidth
        self.fillHeight = fillHeight
        self.size = size
        self.variant = variant
        self.isLoading = isLoading
    }

    private var foreground: Color { variant == .primary ? AppTheme.onAccent : AppTheme.textColor() }

    var body: some View {
        surface(
            content
                .font(font)
                .foregroundStyle(foreground)
                .padding(.horizontal, size == .compact ? AppTheme.spacing12 : AppTheme.spacing20)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: fillWidth ? .infinity : nil, minHeight: size.minHeight,
                       maxHeight: fillHeight ? .infinity : nil)
        )
        .contentShape(Rectangle().inset(by: -size.hitOutset))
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
    private var content: some View {
        if isLoading {
            // Keeps the title's width under the spinner so the button doesn't jump.
            label.hidden().overlay { ProgressView().tint(foreground) }
        } else {
            label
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
