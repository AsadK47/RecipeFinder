import CoreGraphics
import Testing
@testable import RecipeFinder

@Suite("Columns layout")
struct ColumnsLayoutTests {
    /// Food preferences on a 402 pt phone: a 330 pt card, chips 120–200 pt wide, 8 pt apart.
    private let phone = ColumnsLayout.Cells(width: 330, minimum: 120, maximum: 200, spacing: 8)

    @Test("a phone card fits two 161 pt columns")
    func phoneColumns() {
        #expect(phone.columns == 2)
        #expect(phone.columnWidth == 161)
        #expect(phone.leading == 0)
    }

    @Test("seven chips fill four rows, left to right")
    func sevenChips() {
        let result = phone.arrange(heights: Array(repeating: 44, count: 7))
        #expect(result.origins[0] == CGPoint(x: 0, y: 0))
        #expect(result.origins[1] == CGPoint(x: 169, y: 0))
        #expect(result.origins[2] == CGPoint(x: 0, y: 52))
        #expect(result.origins[6] == CGPoint(x: 0, y: 156))
        #expect(result.size == CGSize(width: 330, height: 200))
    }

    @Test("a row is as tall as its tallest cell")
    func tallestCell() {
        let result = phone.arrange(heights: [44, 60, 44])
        #expect(result.origins[2].y == 68)
        #expect(result.size.height == 112)
    }

    @Test("columns stop at the maximum and sit centred")
    func cappedColumns() {
        let cells = ColumnsLayout.Cells(width: 250, minimum: 100, maximum: 110, spacing: 10)
        #expect(cells.columns == 2)
        #expect(cells.columnWidth == 110)
        #expect(cells.leading == 10)
        #expect(cells.arrange(heights: [44, 44]).origins[1] == CGPoint(x: 130, y: 0))
    }

    @Test("a wide screen fits more columns")
    func wideScreen() {
        let cells = ColumnsLayout.Cells(width: 1000, minimum: 120, maximum: 200, spacing: 8)
        #expect(cells.columns == 7)
        #expect(cells.columnWidth == 136)
    }

    @Test("narrower than one chip gives one column the full width")
    func narrow() {
        let cells = ColumnsLayout.Cells(width: 50, minimum: 120, maximum: 200, spacing: 8)
        #expect(cells.columns == 1)
        #expect(cells.columnWidth == 50)
    }

    @Test("no chips take no height")
    func empty() {
        #expect(phone.arrange(heights: []).size.height == 0)
        #expect(phone.arrange(heights: []).origins.isEmpty)
    }

    @Test("an unbounded width falls back to one column at the minimum")
    func unbounded() {
        let cells = ColumnsLayout.Cells(width: .infinity, minimum: 120, maximum: 200, spacing: 8)
        #expect(cells.columns == 1)
        #expect(cells.columnWidth == 120)
    }

    /// Appearance's swatches: two flexible columns in a 322 pt card, 12 pt apart.
    @Test("a fixed count shares the width equally")
    func fixedCount() {
        let cells = ColumnsLayout.Cells(width: 322, minimum: 0, maximum: .infinity, spacing: 12, count: 2)
        #expect(cells.columns == 2)
        #expect(cells.columnWidth == 155)
        #expect(cells.leading == 0)
        #expect(cells.arrange(heights: [44, 44, 44]).origins[2] == CGPoint(x: 0, y: 56))
    }

    @Test("a fixed count of one fills the width")
    func fixedOne() {
        let layout = ColumnsLayout.fixed(1, spacing: 12)
        let cells = ColumnsLayout.Cells(width: 322, minimum: layout.minimum, maximum: layout.maximum,
                                        spacing: layout.spacing, count: layout.count)
        #expect(cells.columns == 1)
        #expect(cells.columnWidth == 322)
    }

    @Test("a fixed count below one still gives one column")
    func fixedZero() {
        let cells = ColumnsLayout.Cells(width: 322, minimum: 0, maximum: .infinity, spacing: 12, count: 0)
        #expect(cells.columns == 1)
    }

    /// Filters: 100–120 pt chips in a 354 pt sheet (402 pt phone less 24 pt padding a side).
    @Test("filter chips fit three capped columns, centred")
    func filterChips() {
        let cells = ColumnsLayout.Cells(width: 354, minimum: 100, maximum: 120, spacing: 8)
        #expect(cells.columns == 3)
        #expect(abs(cells.columnWidth - 338.0 / 3) < 0.001)
    }
}
