import SwiftUI

/// Single source of truth for card/tile surfaces so they stay consistent: frosted glass in the given shape.
/// `elevated` adds the drop shadow used by stand-alone cards.
extension View {
    func appCard(cornerRadius: CGFloat = AppTheme.cornerRadius16, elevated: Bool = false) -> some View {
        appCard(in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), elevated: elevated)
    }

    /// The same surface in any shape — circles for icon buttons, capsules for pills.
    func appCard<S: Shape>(in shape: S, elevated: Bool = false) -> some View {
        modifier(AppCardModifier(shape: shape, elevated: elevated))
    }

    /// The small capsule chip (filter tags, store picker, status badges): 12×6 padding on a filled capsule.
    /// Larger pills and buttons size themselves on purpose — this is only for chips.
    func chipStyle<S: ShapeStyle>(_ fill: S) -> some View {
        padding(.horizontal, AppTheme.spacing12)
            .padding(.vertical, AppTheme.spacing6)
            .background(Capsule().fill(fill))
    }
}

private struct AppCardModifier<S: Shape>: ViewModifier {
    let shape: S
    let elevated: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content.background {
            shape
                // Reduce Transparency: a solid card, so the gradient never shows through behind text.
                .fill(reduceTransparency ? AnyShapeStyle(AppTheme.solidCard) : AnyShapeStyle(.ultraThinMaterial))
                .shadow(
                    color: elevated
                        ? AppTheme.adaptive(light: .black.opacity(0.15), dark: .black.opacity(0.3))
                        : .clear,
                    radius: 10, x: 0, y: 4
                )
        }
    }
}

/// Profile's opaque grouped surfaces (owner 2026-12-10 redesign: "see-through mint cards on mint" looked cheap):
/// white cards on light grey, dark grey on black at night — Apple's own grouped look, the accent kept for accents.
extension AppTheme {
    static let groupedBackground = Color(.systemGroupedBackground)
    static let groupedCard = Color(.secondarySystemGroupedBackground)
}

extension View {
    /// A card on `AppTheme.groupedBackground`; never on the gradient, where `.appCard()` is the surface.
    func groupedCard(cornerRadius: CGFloat = AppTheme.cornerRadius16) -> some View {
        background(AppTheme.groupedCard, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
