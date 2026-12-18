import Testing
import CoreGraphics
@testable import RecipeFinder

@Suite("Badge reveal")
struct BadgeRevealTests {

    // MARK: - Waiting for other sheets

    @Test func revealWaitsWhileAnotherSheetIsUp() {
        #expect(BadgeReveal.showing(.headChef, isAnotherSheetUp: true, cleared: true) == nil)
    }

    @Test func revealShowsOnceTheOtherSheetHasClosed() {
        #expect(BadgeReveal.showing(.headChef, isAnotherSheetUp: false, cleared: true) == .headChef)
    }

    @Test(arguments: [
        (true, false, false, false), (false, true, false, false),
        (false, false, true, false), (false, false, false, true),
    ])
    func revealIsHeldWhileASheetOrSettingsIsUp(madeIt: Bool, adding: Bool, importingFile: Bool, onSettings: Bool) {
        #expect(BadgeReveal.isHeld(
            madeItBusy: madeIt, addingRecipe: adding, importingFile: importingFile, onSettings: onSettings
        ))
    }

    /// Saving a shared file from Settings switches to Recipes while the import sheet is still closing: the badge the
    /// save earned waits for the sheet, not just for Settings.
    @Test func revealWaitsForAClosingFileImportAfterLeavingSettings() {
        #expect(BadgeReveal.isHeld(madeItBusy: false, addingRecipe: false, importingFile: true, onSettings: false))
        #expect(BadgeReveal.showing(.headChef, isAnotherSheetUp: BadgeReveal.isHeld(
            madeItBusy: false, addingRecipe: false, importingFile: true, onSettings: false
        ), cleared: true) == nil)
    }

    /// Nightly 50213838324: a badge earned while Groceries' Quick add was up covered it, and Quick add was gone once
    /// the badge closed. Until ContentView has seen nothing else presented, the reveal waits.
    @Test func revealWaitsUntilNothingElseIsPresented() {
        #expect(BadgeReveal.showing(.headChef, isAnotherSheetUp: false, cleared: false) == nil)
    }

    @Test func revealWaitsForTheNamedSheetsEvenOnceCleared() {
        #expect(BadgeReveal.showing(.headChef, isAnotherSheetUp: true, cleared: true) == nil)
    }

    @MainActor @Test func gateStaysShutWithNothingDue() async {
        var looks = 0
        let cleared = await BadgeReveal.clearedAfterWaiting(due: false, isSheetUp: { looks += 1; return false },
                                                            sleep: { _ in })
        #expect(!cleared)
        #expect(looks == 0)
    }

    /// Quick add up for the first 3 looks: the gate opens only after 2 clear looks in a row once it has closed.
    @MainActor @Test func gateOpensOnceEverySheetHasClosed() async {
        var looks = 0
        let cleared = await BadgeReveal.clearedAfterWaiting(due: true, isSheetUp: { looks += 1; return looks <= 3 },
                                                            sleep: { _ in })
        #expect(cleared)
        #expect(looks == 3 + SharedFileOpen.clearLooksNeeded)
    }

    @MainActor @Test func cancelledWaitLeavesTheGateShut() async {
        let wait = Task { @MainActor in
            await BadgeReveal.clearedAfterWaiting(due: true, isSheetUp: { true }, sleep: { _ in await Task.yield() })
        }
        wait.cancel()
        #expect(await wait.value == false)
    }

    @Test func revealIsNotHeldOnAnotherTabWithNothingUp() {
        #expect(!BadgeReveal.isHeld(madeItBusy: false, addingRecipe: false, importingFile: false, onSettings: false))
    }

    @Test func nothingPendingShowsNothing() {
        #expect(BadgeReveal.showing(nil, isAnotherSheetUp: false, cleared: true) == nil)
    }

    // MARK: - Closing by itself

    @Test func revealClosesItselfAfterEightSeconds() {
        #expect(BadgeReveal.autoCloseAfter(voiceOverOn: false, heldForUITest: false) == .seconds(8))
    }

    @Test func voiceOverUsersCloseTheRevealThemselves() {
        #expect(BadgeReveal.autoCloseAfter(voiceOverOn: true, heldForUITest: false) == nil)
    }

    @Test func screenshotRunHoldsTheRevealOpen() {
        #expect(BadgeReveal.autoCloseAfter(voiceOverOn: false, heldForUITest: true) == nil)
    }

    // MARK: - Motion

    @Test func fullMotionFlipsSweepsCelebratesAndSettles() {
        let motion = BadgeReveal.motion(reduceMotion: false)
        #expect(motion.flipFromDegrees == 90)
        #expect(motion.sweepsShine)
        #expect(motion.firesConfetti)
        #expect(motion.settles)
    }

    @Test func reduceMotionShowsTheBadgeStill() {
        let motion = BadgeReveal.motion(reduceMotion: true)
        #expect(motion.flipFromDegrees == 0)
        #expect(!motion.sweepsShine)
        #expect(!motion.firesConfetti)
        #expect(!motion.settles)
    }

    // MARK: - Tilt to shine

    @Test func holdingThePhoneAsItWasOpenedCentresTheShine() {
        let offset = BadgeShine.offset(roll: 0.2, pitch: 0.8, baselineRoll: 0.2, baselinePitch: 0.8)
        #expect(offset == .zero)
    }

    @Test func tiltingRightMovesTheShineRight() {
        let offset = BadgeShine.offset(roll: 0.3, pitch: 0, baselineRoll: 0, baselinePitch: 0)
        #expect(offset.width == 0.5)
        #expect(offset.height == 0)
    }

    @Test func tiltingTheTopAwayMovesTheShineUp() {
        let offset = BadgeShine.offset(roll: 0, pitch: 1.1, baselineRoll: 0, baselinePitch: 0.8)
        #expect(offset.height < 0)
        #expect(offset.width == 0)
    }

    @Test(arguments: [3.0, -3.0])
    func aBigTiltStopsAtTheEdge(roll: Double) {
        let offset = BadgeShine.offset(roll: roll, pitch: -roll, baselineRoll: 0, baselinePitch: 0)
        #expect(abs(offset.width) == 1)
        #expect(abs(offset.height) == 1)
    }

    @Test func aBadSensorReadingKeepsTheShineCentred() {
        let offset = BadgeShine.offset(roll: .nan, pitch: .infinity, baselineRoll: 0, baselinePitch: 0)
        #expect(offset == .zero)
    }
}
