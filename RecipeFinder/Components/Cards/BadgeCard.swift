import SwiftUI

/// One badge on the trophy shelf. Earned: full colour. Locked: a grey silhouette with a ring showing how far along you
/// are (threshold badges only).
struct BadgeCard: View {
    let badge: Badge
    /// Share done (0…1) toward a locked threshold badge; nil hides the ring.
    var progress: Double?
    /// Replaces the "Locked" line, e.g. "7 / 10 cooks" under a Next-up badge.
    var caption: String?
    /// Disc and column width: the shelf's 60 / 88 pt, or Profile's smaller medals so four fit across a phone.
    var discSize: CGFloat = AppTheme.width60
    var width: CGFloat = AppTheme.width88

    var badgeColor: Color { Badge.color(for: badge.color) }

    var body: some View {
        VStack(spacing: AppTheme.spacing6) {
            ZStack {
                Circle()
                    .fill(badge.isUnlocked ? badgeColor.opacity(AppTheme.cardDarkMediumOpacity) : AppTheme.subtleFill)
                    .frame(width: discSize, height: discSize)

                if !badge.isUnlocked, let progress {
                    Circle()
                        .stroke(AppTheme.subtleStroke, lineWidth: 3)
                        .frame(width: discSize + 6, height: discSize + 6)
                    Circle()
                        .trim(from: 0, to: max(0.02, min(progress, 1)))
                        .stroke(badgeColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: discSize + 6, height: discSize + 6)
                }

                Image(systemName: badge.icon)
                    .font(.system(size: AppTheme.fontSize28))
                    .foregroundStyle(badge.isUnlocked ? badgeColor : AppTheme.secondaryText.opacity(AppTheme.glassLightOpacity))
            }
            .frame(width: discSize + 10, height: discSize + 10)

            // Full title — first-word truncation turned "First Bite" / "Head Chef" into "First" / "Head".
            // Fixed width on the Text itself: a horizontal scroll proposes infinite width, so without it the title
            // stays on one line and is clipped ("Kitchen Veterar"). Fixed grey was unreadable on the gradient.
            Text(badge.title)
                .font(.caption2)
                .fontWeight(.semibold)
                .adaptiveForegroundColor(opacity: badge.isUnlocked ? 1 : AppTheme.subduedEmphasisOpacity)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
                .frame(width: width)

            if let caption {
                Text(caption)
                    .font(.system(size: AppTheme.fontSize11))
                    .adaptiveSecondaryForeground()
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(width: width)
            }
            // No "Locked" or date line: the ring and grey already say locked, and badges earned together share one
            // date, repeated under each — the badge card (tap) shows when it was earned.
        }
        .frame(width: width)
    }
}
