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

    @Test("a fixed count splits the width evenly, whatever it is")
    func fixedCount() {
        let cells = ColumnsLayout.Cells(width: 330, count: 2, spacing: 12)
        #expect(cells.columns == 2)
        #expect(cells.columnWidth == 159)
        #expect(cells.leading == 0)
        #expect(cells.arrange(heights: [44, 44, 44]).origins[2] == CGPoint(x: 0, y: 56))
    }

    @Test("one fixed column takes the full width")
    func oneFixedColumn() {
        let cells = ColumnsLayout.Cells(width: 330, count: 1, spacing: 12)
        #expect(cells.columns == 1)
        #expect(cells.columnWidth == 330)
        #expect(cells.arrange(heights: [44, 44]).origins[1] == CGPoint(x: 0, y: 56))
    }

    @Test("a count below one still gives one column")
    func zeroCount() {
        #expect(ColumnsLayout.Cells(width: 330, count: 0, spacing: 12).columns == 1)
    }
}
