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

    @Test("Every size is at least 44 pt to tap", arguments: PrimaryButton.Size.allCases)
    func tapTargetIsAtLeast44(size: PrimaryButton.Size) {
        #expect(size.minHeight + 2 * size.hitOutset >= 44)
    }

    @Test("Only the compact pill reaches past what it draws")
    func onlyCompactGrowsItsTarget() {
        #expect(PrimaryButton.Size.compact.hitOutset > 0)
        #expect(PrimaryButton.Size.regular.hitOutset == 0)
        #expect(PrimaryButton.Size.large.hitOutset == 0)
    }
}
