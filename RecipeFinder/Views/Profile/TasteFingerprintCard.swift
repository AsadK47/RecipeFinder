import SwiftUI

/// Me's "Your taste" card: a one-line headline and a bar for each of the three biggest traits the cook actually makes
/// (no 0% rows); a row opens the recipes behind it. Accent bars only (Screen rule 7).
struct TasteFingerprintCard: View {
    let fingerprint: TasteFingerprint

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing12) {
            VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                Label("Your taste", systemImage: "sparkles")
                    .font(.headline)
                    .adaptiveForegroundColor()
                    .accessibilityAddTraits(.isHeader)
                if let headline = fingerprint.headline {
                    Text(headline)
                        .font(.subheadline.weight(.semibold))
                        .adaptiveSecondaryForeground()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("taste.headline")
                }
            }

            VStack(spacing: AppTheme.spacing8) {
                ForEach(fingerprint.topShares) { share in
                    NavigationLink(value: share.trait) {
                        TasteRow(share: share)
                    }
                    .buttonStyle(.plain)
                    // Straight on the link (no new element), so VoiceOver's double-tap still pushes.
                    .accessibilityLabel(share.trait.title)
                    .accessibilityValue(share.cooks == 1 ? "\(share.percent) percent, 1 meal"
                                            : "\(share.percent) percent, \(share.cooks) meals")
                    .accessibilityHint("Shows the recipes behind it")
                    .accessibilityIdentifier("taste.row.\(share.trait.rawValue)")
                }
            }
        }
        .padding(AppTheme.spacing16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(cornerRadius: AppTheme.cornerRadius16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("taste.card")
    }
}

/// One trait: icon, name, "40%", and an accent bar for its share.
private struct TasteRow: View {
    let share: TasteShare

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            IconBadge(systemName: share.trait.icon, tint: AppTheme.accentColor, diameter: 32)
            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                HStack {
                    Text(share.trait.title)
                        .font(.subheadline.weight(.semibold))
                        .adaptiveForegroundColor()
                    Spacer(minLength: AppTheme.spacing8)
                    Text("\(share.percent)%")
                        .font(.subheadline.monospacedDigit())
                        .adaptiveSecondaryForeground()
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(AppTheme.subtleFill)
                        Capsule().fill(AppTheme.accentColor)
                            .frame(width: proxy.size.width * share.share)
                    }
                }
                .frame(height: 6)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .adaptiveSecondaryForeground()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

/// The recipes behind one trait, most cooked first; a row opens the recipe to cook it again.
struct TasteTraitRecipesView: View {
    let trait: TasteTrait
    let recipes: [RecipeModel]

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                LazyVStack(spacing: AppTheme.cardVerticalSpacing) {
                    ForEach(recipes) { recipe in
                        RecipeLink(recipe: recipe) {
                            RecipeRow(recipe: recipe)
                        }
                    }
                }
                .padding(.horizontal, AppTheme.spacing16)
                .padding(.vertical, AppTheme.spacing12)
                .padding(.bottom, AppTheme.spacing100)
            }
        }
        .appNavigationTitle(trait.title)
        // Me hides its bar for its own header; a pushed list needs it back for the title and Back.
        .toolbar(.visible, for: .navigationBar)
    }
}
