import SwiftUI

struct RecipeCard: View {
    let recipe: RecipeModel
    let viewMode: RecipeViewMode
    /// Set when the recipe clashes with the cook's food preferences: shows its `cardMark` ("Has milk").
    let dietNotice: RecipeDietNotice?

    private enum Layout {
        static let nameLineLimit: Int = 2
        static let nameMinScaleFactor: CGFloat = 0.9
        static let accessibilityNameLineLimit: Int = 4
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(recipe: RecipeModel, viewMode: RecipeViewMode = .list, dietNotice: RecipeDietNotice? = nil) {
        self.recipe = recipe
        self.viewMode = viewMode
        self.dietNotice = dietNotice
    }

    var body: some View {
        let facts = RecipeRowFacts(recipe: recipe)
        HStack(spacing: AppTheme.cardVerticalSpacing) {
            ZStack(alignment: .topLeading) {
                RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: AppTheme.cardImageSize)
                    .frame(width: AppTheme.cardImageSize, height: AppTheme.cardImageSize)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius * AppTheme.goldenRatioInverse))

                if recipe.isFavorite {
                    ZStack {
                        Circle()
                            .fill(Color.white)
                            .frame(width: AppTheme.iconSize24, height: AppTheme.iconSize24)
                            .shadow(color: .black.opacity(AppTheme.overlayLightOpacity), radius: AppTheme.shadowRadiusSmall)

                        Image(systemName: "heart.fill")
                            .font(.system(size: AppTheme.fontSize12))
                            .foregroundStyle(HeartPalette.gradient)
                    }
                    .offset(x: -AppTheme.spacing4, y: -AppTheme.spacing4)
                }
            }

            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                // Text styles at the old point sizes (callout 16, footnote 13, caption 12), so the card grows with
                // Dynamic Type (SHIP_BAR F8 audit flagged the fixed-size "55 minutes").
                Text(recipe.name)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(AppTheme.adaptiveEmphasis())
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? Layout.accessibilityNameLineLimit : Layout.nameLineLimit)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .minimumScaleFactor(Layout.nameMinScaleFactor)

                if facts.time != nil || facts.difficulty != nil {
                    // Stacked at accessibility sizes, where time and difficulty won't share a line.
                    let factsLayout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.spacing4))
                        : AnyLayout(HStackLayout(spacing: AppTheme.spacing10))
                    factsLayout {
                        if let time = facts.time {
                            fact(time, icon: "clock")
                        }
                        if let difficulty = facts.difficulty {
                            fact(difficulty, icon: "chart.bar")
                        }
                    }
                }

                if let dietMark = dietNotice?.cardMark {
                    HStack(spacing: AppTheme.spacing5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.warning)
                            .accessibilityHidden(true)
                        Text(dietMark)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(AppTheme.adaptiveCardTextEmphasis)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    }
                    .accessibilityIdentifier("recipe.card.dietMark")
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: AppTheme.fontSize14, weight: .semibold))
                .foregroundStyle(AppTheme.adaptiveSubtitle)
        }
        .padding(AppTheme.spacing16)
        .appCard(cornerRadius: AppTheme.cardCornerRadius)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardCornerRadius))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            ([facts.accessibilityLabel(name: recipe.name)] + [dietNotice?.spokenCardMark].compactMap { $0 }).joined(separator: ", ")
        )
        .accessibilityHint("Double tap to view recipe details")
    }

    /// One neutral icon colour for every fact (Screen rule 7: no multi-colour icon sets).
    private func fact(_ value: String, icon: String) -> some View {
        HStack(spacing: AppTheme.spacing5) {
            Image(systemName: icon)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppTheme.adaptiveSubtitle)
                .accessibilityHidden(true)
            Text(value)
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppTheme.adaptiveCardTextEmphasis)
        }
    }
}
