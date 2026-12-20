import Testing
@testable import RecipeFinder

@Suite("LaunchArgument")
struct LaunchArgumentTests {

    @Test("every switch is a distinct dash-led word, so no two read as one")
    func switchesAreDistinct() {
        let raw = LaunchArgument.allCases.map(\.rawValue)
        #expect(Set(raw).count == raw.count)
        #expect(raw.allSatisfy { $0.hasPrefix("-") && !$0.contains(" ") })
    }

    @Test("a switch is passed only when its exact word is among the arguments")
    func isPassedMatchesExactWord() {
        let arguments = ["-ui-testing", "-seed-tonight-plan"]
        #expect(LaunchArgument.uiTesting.isPassed(in: arguments))
        #expect(LaunchArgument.seedTonightPlan.isPassed(in: arguments))
        #expect(!LaunchArgument.seedStillGot.isPassed(in: arguments))
        #expect(!LaunchArgument.onboarding.isPassed(in: ["-ui-onboarding-x"]))
    }

    @Test("a list launches with each switch's word, in order")
    func listKeepsOrder() {
        #expect(LaunchArgument.list(.uiTesting, .seedCookbook) == ["-ui-testing", "-seed-cookbook"])
        #expect(LaunchArgument.list().isEmpty)
    }

    @Test("the app's existing names read the same words")
    func existingNamesMatch() {
        #expect(LaunchArgument.emptyLibrary.rawValue == "-ui-empty-library")
        #expect(LaunchArgument.avoidMilk.rawValue == "-ui-avoid-milk")
        #expect(LaunchArgument.importFixture.rawValue == "-import-fixture")
    }
}
