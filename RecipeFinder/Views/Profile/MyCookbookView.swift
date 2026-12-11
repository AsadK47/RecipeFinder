import SwiftUI

/// Profile › My Cookbook › See all: every dish the cook has made, newest first, as big photo pages with a share
/// button on each. Tap a page → the recipe, to cook it again.
struct MyCookbookView: View {
    let pages: [CookbookPage]

    @State private var sharing: CookbookPage?

    /// Grows with Dynamic Type so the text over the picture is never clipped.
    @ScaledMetric(relativeTo: .title3) private var pageHeight: CGFloat = 300

    var body: some View {
        ZStack {
            AppTheme.groupedBackground.ignoresSafeArea()
            ScrollView {
                LazyVStack(spacing: AppTheme.spacing16) {
                    ForEach(pages) { page in
                        NavigationLink(value: page.id) {
                            CookbookPageView(page: page, height: pageHeight)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(page.name)
                        .accessibilityValue(CookbookPageView.spokenDetails(page))
                        .accessibilityHint("Opens the recipe to cook it again")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("cookbook.fullPage")
                        .overlay(alignment: .topTrailing) { shareButton(for: page) }
                    }
                }
                .padding(.top, AppTheme.spacing8)
                .padding(.horizontal, AppTheme.cardHorizontalPadding)
                .padding(.bottom, AppTheme.spacing40)
            }
        }
        .navigationTitle("My Cookbook")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.groupedBackground, for: .navigationBar)
        .sheet(item: $sharing) { page in
            CookbookShareSheet(page: page)
        }
    }

    /// On the page itself, so sharing a dish is one tap and doesn't hide behind a long-press.
    private func shareButton(for page: CookbookPage) -> some View {
        Button {
            HapticManager.shared.light()
            sharing = page
        } label: {
            // Fixed size: the circle is a fixed 44 pt tap target, so a Dynamic Type glyph would overflow it.
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 16, weight: .semibold))
                .adaptiveForegroundColor()
                .frame(width: 44, height: 44)
                .appCard(in: Circle())
        }
        .buttonStyle(.plain)
        .padding(AppTheme.spacing8)
        .accessibilityLabel("Share \(page.name)")
        .accessibilityIdentifier("cookbook.page.share")
    }
}

/// One full-bleed page: the dish picture with its name, when it was made and its stars over a soft shade.
struct CookbookPageView: View {
    let page: CookbookPage
    let height: CGFloat

    static func spokenDetails(_ page: CookbookPage) -> String {
        page.rating > 0 ? "\(page.line), \(page.rating) of 5 stars" : page.line
    }

    var body: some View {
        RecipeImageView(imageName: page.imageName, height: height, recipeName: page.name,
                        category: page.category, cuisine: page.cuisine)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                    Text(page.name)
                        .font(.title3.weight(.bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(page.line)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if page.rating > 0 {
                        HStack(spacing: AppTheme.spacing2) {
                            ForEach(1...5, id: \.self) { star in
                                Image(systemName: star <= page.rating ? "star.fill" : "star")
                                    .font(.caption)
                            }
                        }
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppTheme.spacing16)
                // Dark under every line of text, so a pale dish or light art never washes the name out.
                .background(
                    LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.75)], startPoint: .top,
                                   endPoint: .bottom)
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius16, style: .continuous))
    }
}
