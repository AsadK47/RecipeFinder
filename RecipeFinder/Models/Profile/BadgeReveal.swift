import CoreGraphics

/// Rules for the full-screen badge reveal, kept pure so tests can pin them.
enum BadgeReveal {
    /// The reveal waits while the Made it or "+" sheet is up: the same cook or import often earns the badge, and two
    /// modals at once left neither on screen. `cleared`: nothing else was presented when this run of celebrations
    /// began — `ContentView` waits for every sheet, cover and alert, not only the ones `isHeld` names (a tab's own
    /// Quick add was dropped under the cover, nightly 50213838324). Queued badges then swap in under the open cover.
    static func showing(_ pending: BadgeType?, isAnotherSheetUp: Bool, cleared: Bool) -> BadgeType? {
        isAnotherSheetUp || !cleared ? nil : pending
    }

    /// The `cleared` gate for `showing`: false while nothing is due; otherwise true once `isSheetUp` has looked clear
    /// `SharedFileOpen.clearLooksNeeded` times in a row (every sheet, cover and alert, a tab's own included). False when
    /// cancelled — a newer due state or tab replaced this wait.
    @MainActor
    static func clearedAfterWaiting(
        due: Bool,
        isSheetUp: @MainActor () -> Bool,
        sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) async -> Bool {
        guard due else { return false }
        do {
            try await SharedFileOpen.waitUntilClear(isSheetUp: isSheetUp, sleep: sleep)
        } catch {
            return false
        }
        return !Task.isCancelled
    }

    /// Whether the reveal waits: the Made it, "+" or shared-file import sheet is up (until fully dismissed), or
    /// Settings is showing. Settings' screens raise their own sheets and alerts (an import summary, a photo
    /// picker), and a cover presented with one drops one of them; the badge shows once the cook moves to another
    /// tab. Saving a shared file switches to Recipes while its sheet is still closing, so leaving Settings alone
    /// doesn't release the badge.
    static func isHeld(madeItBusy: Bool, addingRecipe: Bool, importingFile: Bool, onSettings: Bool) -> Bool {
        madeItBusy || addingRecipe || importingFile || onSettings
    }

    /// How long the reveal stays before closing itself; nil = it waits for the cook. 8 s, not 4: 4 was too short to
    /// reach "View all badges". VoiceOver users close it themselves (it would vanish mid-read), and the screenshot run
    /// holds it so a slow simulator's ✕ tap isn't beaten by the timer.
    static func autoCloseAfter(voiceOverOn: Bool, heldForUITest: Bool) -> Duration? {
        voiceOverOn || heldForUITest ? nil : .seconds(8)
    }

    /// How the reveal moves. Reduce Motion keeps the moment (title, haptic) but drops the flip, shine, confetti and
    /// the settle toward the tab bar.
    struct Motion: Equatable {
        /// Degrees around the vertical axis the medallion flips in from (0 = already facing you).
        let flipFromDegrees: Double
        let sweepsShine: Bool
        let firesConfetti: Bool
        /// Shrinks the medallion down toward the tab bar when the reveal closes.
        let settles: Bool
    }

    static func motion(reduceMotion: Bool) -> Motion {
        reduceMotion
            ? Motion(flipFromDegrees: 0, sweepsShine: false, firesConfetti: false, settles: false)
            : Motion(flipFromDegrees: 90, sweepsShine: true, firesConfetti: true, settles: true)
    }
}

/// Where the shine sits on an earned badge as the phone tilts.
enum BadgeShine {
    /// Radians of tilt (~35°) that move the shine from the centre to the edge.
    static let fullTravel = 0.6

    /// Offset per axis in -1...1, relative to how the phone was held when the card opened (so holding it at any
    /// angle starts centred). Tilting right moves the shine right; tilting the top away moves it up.
    static func offset(roll: Double, pitch: Double, baselineRoll: Double, baselinePitch: Double) -> CGSize {
        CGSize(
            width: travel(roll - baselineRoll),
            height: -travel(pitch - baselinePitch)
        )
    }

    private static func travel(_ radians: Double) -> CGFloat {
        guard radians.isFinite else { return 0 }
        return CGFloat(min(max(radians / fullTravel, -1), 1))
    }
}
