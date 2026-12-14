import SwiftUI

/// Equal-width columns, as many as fit at `minimum` wide (each at most `maximum`, centred), filled row by row — the
/// look of an adaptive `LazyVGrid`, but every cell is built up front. The lazy grid left its first rows out of the
/// accessibility tree on Food preferences: drawn, yet unreachable by VoiceOver and UI tests (Build & Test
/// 49272649002), so short chip sets use this instead.
struct ColumnsLayout: Layout {
    let minimum: CGFloat
    let maximum: CGFloat
    let spacing: CGFloat
    /// A fixed column count (like `GridItem(.flexible())` × n) instead of as many as fit at `minimum`.
    var count: Int?
    /// Space between rows when it differs from the space between columns.
    var rowSpacing: CGFloat?

    /// `count` equal columns sharing the width, like a `LazyVGrid` of flexible items.
    static func fixed(_ count: Int, spacing: CGFloat, rowSpacing: CGFloat? = nil) -> ColumnsLayout {
        ColumnsLayout(minimum: 0, maximum: .infinity, spacing: spacing, count: count, rowSpacing: rowSpacing)
    }

    /// The cells for a given width — both layout passes go through here, so tests cover what is drawn.
    func cells(width: CGFloat) -> Cells {
        Cells(width: width, minimum: minimum, maximum: maximum, spacing: spacing, count: count, rowSpacing: rowSpacing)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let cells = self.cells(width: proposal.replacingUnspecifiedDimensions().width)
        return cells.arrange(heights: heights(of: subviews, in: cells)).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cells = self.cells(width: bounds.width)
        let heights = heights(of: subviews, in: cells)
        let origins = cells.arrange(heights: heights).origins
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: bounds.minX + origins[index].x, y: bounds.minY + origins[index].y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: cells.columnWidth, height: heights[index])
            )
        }
    }

    private func heights(of subviews: Subviews, in cells: Cells) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: cells.columnWidth, height: nil)).height }
    }

    /// The column maths, pure so it can be tested without a view.
    struct Cells: Equatable {
        let columns: Int
        let columnWidth: CGFloat
        /// Space before the first column, so capped columns sit centred.
        let leading: CGFloat
        let spacing: CGFloat
        let rowSpacing: CGFloat

        init(width: CGFloat, minimum: CGFloat, maximum: CGFloat, spacing: CGFloat, count: Int? = nil,
             rowSpacing: CGFloat? = nil) {
            self.spacing = spacing
            self.rowSpacing = rowSpacing ?? spacing
            guard width.isFinite, width > 0 else {
                columns = max(1, count ?? 1)
                columnWidth = minimum
                leading = 0
                return
            }
            columns = max(1, count ?? Int(((width + spacing) / (minimum + spacing)).rounded(.down)))
            let gaps = spacing * CGFloat(columns - 1)
            columnWidth = max(0, min(maximum, (width - gaps) / CGFloat(columns)))
            leading = max(0, (width - columnWidth * CGFloat(columns) - gaps) / 2)
        }

        /// Each cell's top-left corner and the whole grid's size; a row is as tall as its tallest cell.
        func arrange(heights: [CGFloat]) -> (origins: [CGPoint], size: CGSize) {
            let rowCount = (heights.count + columns - 1) / columns
            let rowHeights = (0..<rowCount).map { row in
                heights[(row * columns)..<min(heights.count, (row + 1) * columns)].max() ?? 0
            }
            var rowTops: [CGFloat] = []
            var top: CGFloat = 0
            for height in rowHeights {
                rowTops.append(top)
                top += height + rowSpacing
            }
            let origins = heights.indices.map { index in
                CGPoint(x: leading + CGFloat(index % columns) * (columnWidth + spacing), y: rowTops[index / columns])
            }
            let width = leading * 2 + columnWidth * CGFloat(columns) + spacing * CGFloat(columns - 1)
            return (origins, CGSize(width: width, height: rowHeights.isEmpty ? 0 : top - rowSpacing))
        }
    }
}
