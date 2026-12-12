import SwiftUI

/// A horizontal scrolling row of tag pills. Used in recipe rows and detail views.
struct TagRowView: View {
    /// One pill per name (`RecipeTagList.shown`), so an older recipe holding "Vegan" twice shows one pill and the
    /// `ForEach` gets unique ids.
    let visibleTags: [String]
    let hiddenCount: Int
    let font: Font

    init(tags: [String], font: Font = .caption, maxVisible: Int = 5) {
        let shown = RecipeTagList.shown(tags)
        visibleTags = Array(shown.prefix(maxVisible))
        hiddenCount = max(0, shown.count - maxVisible)
        self.font = font
    }

    var body: some View {
        // An older recipe whose tags are all blank has nothing to show — no empty strip.
        if !visibleTags.isEmpty {
            row
        }
    }

    private var row: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppTheme.spacing4) {
                ForEach(visibleTags, id: \.self) { tag in
                    Text(tag)
                        .font(font)
                        .adaptiveSecondaryForeground()
                        .padding(.horizontal, AppTheme.spacing8)
                        .padding(.vertical, AppTheme.spacing2)
                        .background(Color(.systemGray5), in: Capsule())
                }
                if hiddenCount > 0 {
                    Text("+\(hiddenCount)")
                        .font(font)
                        .adaptiveSecondaryForeground()
                }
            }
        }
    }
}
