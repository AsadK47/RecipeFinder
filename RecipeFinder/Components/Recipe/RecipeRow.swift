import SwiftUI

/// Compact recipe row (image, name, category · difficulty, tags, favourite heart); one shared row so collection screens don't drift apart.
struct RecipeRow: View {
    let recipe: RecipeModel
    /// Clear space kept at the row's trailing end for a control laid over it (a `RowMenuButton`), so the heart and
    /// text never sit under it.
    var trailingReserve: CGFloat = 0

    /// A 44 pt ⋯ over the card's edge, less the card's own 12 pt padding.
    static let menuReserve: CGFloat = AppTheme.height44 - AppTheme.spacing12

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            RecipeImageView(
                recipe: recipe,
                imageName: recipe.heroImageName,
                height: Constants.Sizes.recipeImageSize
            )
            .frame(width: Constants.Sizes.recipeImageSize, height: Constants.Sizes.recipeImageSize)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius8))

            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                Text(recipe.name)
                    .font(.subheadline.weight(.semibold))
                    .adaptiveForegroundColor()
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: AppTheme.spacing6) {
                    if !recipe.category.isEmpty {
                        Text(recipe.category)
                    }
                    if !recipe.category.isEmpty && !recipe.difficulty.isEmpty {
                        Text("\u{2022}")
                    }
                    if !recipe.difficulty.isEmpty {
                        Text(recipe.difficulty)
                    }
                }
                .font(.caption)
                .adaptiveSecondaryForeground()

                if !recipe.tags.isEmpty {
                    TagRowView(tags: recipe.tags)
                }
            }

            Spacer(minLength: 0)

            if recipe.isFavorite {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if trailingReserve > 0 {
                Color.clear
                    .frame(width: trailingReserve)
                    .accessibilityHidden(true)
            }
        }
        .padding(AppTheme.spacing12)
        .appCard(cornerRadius: AppTheme.cornerRadius12)
    }
}
