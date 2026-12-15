import SwiftUI
import Testing
@testable import RecipeFinder

@Suite("CookingModeLayout")
struct CookingModeLayoutTests {

    @Test("A phone keeps the edge-to-edge cooking layout it has always had")
    func compactWidthIsUnchanged() {
        let layout = CookingModeLayout(regularWidth: false)
        #expect(layout.maxContentWidth == nil)
        #expect(layout.stepTextStyle == .title2)
        #expect(layout.stepIngredientStyle == .body)
        #expect(!layout.centersStep)
    }

    @Test("An iPad gets a readable column, larger step text and the step centred")
    func regularWidthUsesTheScreen() {
        let layout = CookingModeLayout(regularWidth: true)
        #expect(layout.maxContentWidth == 760)
        #expect(layout.stepTextStyle == .largeTitle)
        #expect(layout.stepIngredientStyle == .title3)
        #expect(layout.centersStep)
    }

    @Test("The iPad column caps width on a 13-inch iPad and fills an iPad mini")
    func columnFitsTheSmallestIPad() throws {
        // The column caps width on big iPads; on iPad mini (744 pt portrait) it is wider than the space, so it just fills.
        let width = try #require(CookingModeLayout(regularWidth: true).maxContentWidth)
        #expect(width <= 1032 - 2 * AppTheme.spacing20)  // 13" iPad Pro portrait
        #expect(width > 744 - 2 * AppTheme.spacing20)     // wider than mini → mini just fills its width
    }
}
