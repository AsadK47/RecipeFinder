import SwiftUI

/// Profile's My Cookbook (redesign mock-up 2FPMfiXgDWo9DbvTkiDbLo): a row of small photo cards — name, "2 Dec ·
/// ★★★★★" — most recent first, with See all opening every page full size (and its share button). Tap a card → the
/// recipe, to cook it again. Empty → one slim card that is the button to go and pick something to cook.
struct MyCookbookSection: View {
    let pages: [CookbookPage]
    let onSeeAll: () -> Void

    @State private var sharing: CookbookPage?

    /// Grows with Dynamic Type so a long name and its line still fit under the picture.
    @ScaledMetric(relativeTo: .footnote) private var scaledCardWidth: CGFloat = 138
    /// Capped so at the largest text sizes one card still fits whole on a 375 pt phone.
    private var cardWidth: CGFloat { min(scaledCardWidth, 260) }
    private var pictureHeight: CGFloat { cardWidth * 104 / 138 }

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing8) {
            ProfileSectionHeader(title: "My Cookbook", action: pages.isEmpty ? nil : "See all",
                                 actionIdentifier: "cookbook.seeAll", actionLabel: "See all of My Cookbook",
                                 onAction: onSeeAll)

            if pages.isEmpty {
                emptyCard
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: AppTheme.spacing12) {
                        ForEach(pages) { page in
                            NavigationLink(value: page.id) {
                                card(page)
                            }
                            .buttonStyle(.plain)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(page.name)
                            .accessibilityValue(CookbookPageView.spokenDetails(page))
                            .accessibilityHint("Opens the recipe to cook it again")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityIdentifier("cookbook.page")
                            .contextMenu {
                                Button("Share", systemImage: "square.and.arrow.up") { sharing = page }
                            }
                        }
                    }
                    .padding(.horizontal, AppTheme.cardHorizontalPadding)
                }
                // Edge to edge, so the next card visibly slides in from the screen's side.
                .padding(.horizontal, -AppTheme.cardHorizontalPadding)
                .accessibilityIdentifier("cookbook.pages")
            }
        }
        .sheet(item: $sharing) { page in
            CookbookShareSheet(page: page)
        }
    }

    private func card(_ page: CookbookPage) -> some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing4) {
            RecipeImageView(imageName: page.imageName, height: pictureHeight, recipeName: page.name,
                            category: page.category, cuisine: page.cuisine)
                .frame(width: cardWidth, height: pictureHeight)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius12, style: .continuous))
            // Width on the Text itself: a horizontal scroll proposes infinite width (DesignSystem 2026-11-12).
            Text(page.name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2, reservesSpace: true)
                .frame(width: cardWidth, alignment: .leading)
            Text(page.cardLine)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: cardWidth, alignment: .leading)
        }
        .contentShape(Rectangle())
    }

    /// One slim row, not a half-screen box: the whole card is the one button (Screen rule 6).
    private var emptyCard: some View {
        Button {
            HapticManager.shared.light()
            NotificationCenter.default.post(name: BadgeEarnAction.cook.notification, object: nil)
        } label: {
            HStack(spacing: AppTheme.spacing12) {
                IconBadge(systemName: "book.closed.fill", tint: AppTheme.accentColor, diameter: 40)
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text(BadgeEarnAction.cook.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("Cook something and it lands here")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: AppTheme.height44)
            .padding(.horizontal, AppTheme.spacing16)
            .padding(.vertical, AppTheme.spacing12)
            .groupedCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cookbook.empty.cook")
    }
}

/// Profile's section title: the name on the left, an optional accent link ("See all", "See all 5") on the right.
struct ProfileSectionHeader: View {
    let title: String
    let action: String?
    let actionIdentifier: String
    /// What VoiceOver reads for the link, so several "See all"s on one screen are told apart.
    var actionLabel: String?
    let onAction: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button(action) {
                    HapticManager.shared.light()
                    onAction()
                }
                .font(.subheadline)
                .tint(AppTheme.accentColor)
                .frame(minHeight: AppTheme.height44)
                .contentShape(Rectangle())
                .accessibilityLabel(actionLabel ?? "\(action) \(title)")
                .accessibilityIdentifier(actionIdentifier)
            }
        }
        .padding(.horizontal, AppTheme.spacing4)
    }
}

extension ProfileSectionHeader {
    /// A title with no link (Your taste).
    init(title: String) {
        self.init(title: title, action: nil, actionIdentifier: "", onAction: {})
    }
}
