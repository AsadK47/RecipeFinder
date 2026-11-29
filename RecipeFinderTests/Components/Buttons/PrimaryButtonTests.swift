import Testing
import CoreGraphics
@testable import RecipeFinder

/// Screen rule 2: three sizes only — large for a screen's one primary, regular 44 pt, compact 32 pt — and every one
/// is at least 44 × 44 pt to tap.
@Suite("PrimaryButton sizes")
struct PrimaryButtonTests {

    @Test("Each size draws at its own height", arguments: [
        (PrimaryButton.Size.large, CGFloat(50)),
        (PrimaryButton.Size.regular, CGFloat(44)),
        (PrimaryButton.Size.compact, CGFloat(32))
    ])
    func sizeHasItsHeight(size: PrimaryButton.Size, height: CGFloat) {
        #expect(size.minHeight == height)
    }

    @Test("Every size is 44 pt to tap: the compact pill reaches 6 pt past each edge", arguments: [
        (PrimaryButton.Size.large, CGFloat(0)),
        (PrimaryButton.Size.regular, CGFloat(0)),
        (PrimaryButton.Size.compact, CGFloat(6))
    ])
    func tapTargetReaches44(size: PrimaryButton.Size, outset: CGFloat) {
        #expect(size.hitOutset == outset)
        #expect(size.minHeight + 2 * outset >= 44)
    }
}
