import SwiftUI
import Testing
@testable import RecipeFinder

@Suite("CookingModeLayout")
struct CookingModeLayoutTests {

    /// (horizontal, vertical, gets the iPad layout). Plus/Max iPhones in landscape are regular width + compact height.
    static let cases: [(UserInterfaceSizeClass?, UserInterfaceSizeClass?, Bool)] = [
        (.regular, .regular, true),    // full-screen or half-split iPad
        (.compact, .regular, false),   // iPhone portrait, iPad Slide Over / ⅓ split
        (.regular, .compact, false),   // Plus/Max iPhone landscape
        (.compact, .compact, false),   // smaller iPhone landscape
        (nil, nil, false),             // size class not known yet
        (.regular, nil, false),
    ]

    @Test("Only a screen regular in both directions gets the iPad layout", arguments: cases.indices)
    func iPadLayoutNeedsBothSizeClassesRegular(_ i: Int) {
        let (horizontal, vertical, isPad) = Self.cases[i]
        let layout = CookingModeLayout(horizontal: horizontal, vertical: vertical)
        #expect(layout.centersStep == isPad)
        #expect((layout.maxContentWidth != nil) == isPad)
    }

    @Test("A phone keeps the edge-to-edge cooking layout it has always had")
    func phoneLayoutIsUnchanged() {
        let layout = CookingModeLayout(horizontal: .compact, vertical: .regular)
        #expect(layout.maxContentWidth == nil)
        #expect(layout.stepTextStyle == .title2)
        #expect(layout.stepIngredientStyle == .body)
        #expect(layout.checklistTitleStyle == .title2)
        #expect(layout.checklistRowStyle == .body)
        #expect(layout.checklistIconStyle == .title3)
    }

    @Test("An iPad gets a readable column and larger step text")
    func iPadUsesTheScreen() {
        let layout = CookingModeLayout(horizontal: .regular, vertical: .regular)
        #expect(layout.maxContentWidth == 760)
        #expect(layout.stepTextStyle == .largeTitle)
        #expect(layout.stepIngredientStyle == .title3)
    }

    @Test("An iPad's gather-your-ingredients list matches the step screens' larger type")
    func iPadChecklistMatchesSteps() {
        let layout = CookingModeLayout(horizontal: .regular, vertical: .regular)
        #expect(layout.checklistTitleStyle == .largeTitle)
        #expect(layout.checklistRowStyle == layout.stepIngredientStyle)
        #expect(layout.checklistIconStyle == .title2)
    }
}

/// Owner 2026-11-22: step changes felt "slightly aggressive in its speed". Full-screen moves get a slower,
/// critically damped page spring (Material: ≥375 ms for full-screen transitions; Apple: no bounce).
@Suite("CookingStepMotion")
struct CookingStepMotionTests {

    @Test("The page spring is at least 375 ms and never bounces")
    func pageSpringIsCalm() {
        #expect(AppTheme.pageSpringResponse >= 0.375)
        #expect(AppTheme.pageSpringDamping == 1)
    }

    @Test("A page move is slower than the default UI spring it replaces")
    func pageSpringIsSlowerThanAppSpring() {
        #expect(AppTheme.pageSpringResponse > AppTheme.springResponse)
        #expect(AppTheme.fadeDuration < AppTheme.pageSpringResponse)
    }

    @Test("Steps move on the page spring with a small slide, not a full-screen one")
    func stepsSlideALittle() {
        let motion = CookingStepMotion(reduceMotion: false)
        #expect(motion.curve == .pageSpring)
        #expect(motion.slideDistance == AppTheme.pageSlideDistance)
        #expect(motion.slideDistance > 0)
        #expect(motion.slideDistance <= 32)
    }

    @Test("Next brings the new step in from the trailing side, Back from the leading side")
    func slideFollowsDirection() {
        let motion = CookingStepMotion(reduceMotion: false)
        #expect(motion.insertionOffset(forward: true) == motion.slideDistance)
        #expect(motion.insertionOffset(forward: false) == -motion.slideDistance)
    }

    @Test("Reduce Motion cross-fades only: no slide and no spring")
    func reduceMotionCrossFades() {
        let motion = CookingStepMotion(reduceMotion: true)
        #expect(motion.slideDistance == 0)
        #expect(motion.insertionOffset(forward: true) == 0)
        #expect(motion.insertionOffset(forward: false) == 0)
        #expect(motion.curve == .crossFade)
    }
}
