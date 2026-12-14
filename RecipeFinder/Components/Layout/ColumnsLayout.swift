import SwiftUI

/// Equal-width columns, as many as fit at `minimum` wide (each at most `maximum`, centred), filled row by row — the
/// look of an adaptive `LazyVGrid`, but every cell is built up front. The lazy grid left its first rows out of the
/// accessibility tree on Food preferences: drawn, yet unreachable by VoiceOver and UI tests (Build & Test
/// 49272649002), so short chip sets use this instead. `init(count:spacing:)` is the look of `count` flexible columns.
struct ColumnsLayout: Layout {
    private let sizing: Sizing
    let spacing: CGFloat

    /// Adaptive: as many columns as fit at `minimum` wide, each at most `maximum`.
    init(minimum: CGFloat, maximum: CGFloat, spacing: CGFloat) {
        sizing = .adaptive(minimum: minimum, maximum: maximum)
        self.spacing = spacing
    }

    /// Fixed: `count` equal columns sharing the width.
    init(count: Int, spacing: CGFloat) {
        sizing = .fixed(count: count)
        self.spacing = spacing
    }

    private enum Sizing {
        case adaptive(minimum: CGFloat, maximum: CGFloat)
        case fixed(count: Int)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let cells = makeCells(width: proposal.replacingUnspecifiedDimensions().width)
        return cells.arrange(heights: heights(of: subviews, in: cells)).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cells = makeCells(width: bounds.width)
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

    private func makeCells(width: CGFloat) -> Cells {
        switch sizing {
        case let .adaptive(minimum, maximum):
            Cells(width: width, minimum: minimum, maximum: maximum, spacing: spacing)
        case let .fixed(count):
            Cells(width: width, count: count, spacing: spacing)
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

        init(width: CGFloat, minimum: CGFloat, maximum: CGFloat, spacing: CGFloat) {
            self.spacing = spacing
            guard width.isFinite, width > 0 else {
                columns = 1
                columnWidth = minimum
                leading = 0
                return
            }
            columns = max(1, Int(((width + spacing) / (minimum + spacing)).rounded(.down)))
            let gaps = spacing * CGFloat(columns - 1)
            columnWidth = max(0, min(maximum, (width - gaps) / CGFloat(columns)))
            leading = max(0, (width - columnWidth * CGFloat(columns) - gaps) / 2)
        }

        init(width: CGFloat, count: Int, spacing: CGFloat) {
            self.spacing = spacing
            columns = max(1, count)
            let gaps = spacing * CGFloat(columns - 1)
            columnWidth = width.isFinite ? max(0, (width - gaps) / CGFloat(columns)) : 0
            leading = 0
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
                top += height + spacing
            }
            let origins = heights.indices.map { index in
                CGPoint(x: leading + CGFloat(index % columns) * (columnWidth + spacing), y: rowTops[index / columns])
            }
            let width = leading * 2 + columnWidth * CGFloat(columns) + spacing * CGFloat(columns - 1)
            return (origins, CGSize(width: width, height: rowHeights.isEmpty ? 0 : top - spacing))
        }
    }
}
