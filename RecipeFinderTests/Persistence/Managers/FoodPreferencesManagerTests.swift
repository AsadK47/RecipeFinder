import Foundation
import Testing
@testable import RecipeFinder

@MainActor
@Suite("FoodPreferencesManager")
struct FoodPreferencesManagerTests {

    private func makeStorage() throws -> LocalStore {
        LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    }

    @Test func startsEmptyAndOffersTheCard() throws {
        let sut = FoodPreferencesManager(storage: try makeStorage())
        #expect(sut.preferences == .empty)
        #expect(sut.offersSuggestionCard)
    }

    @Test func savedPreferencesSurviveARelaunch() throws {
        let storage = try makeStorage()
        let prefs = FoodPreferences(diets: [.vegetarian], avoid: [.peanuts], dislikes: ["olives"])
        FoodPreferencesManager(storage: storage).save(prefs)
        #expect(FoodPreferencesManager(storage: storage).preferences == prefs)
    }

    @Test func choosingSomethingOrDismissingHidesTheCard() throws {
        let storage = try makeStorage()
        let chose = FoodPreferencesManager(storage: storage)
        chose.save(FoodPreferences(avoid: [.sesame]))
        #expect(!chose.offersSuggestionCard)

        let dismissed = FoodPreferencesManager(storage: try makeStorage())
        dismissed.dismissSuggestionCard()
        #expect(!dismissed.offersSuggestionCard)
    }

    @Test func dismissalSurvivesARelaunch() throws {
        let storage = try makeStorage()
        FoodPreferencesManager(storage: storage).dismissSuggestionCard()
        #expect(!FoodPreferencesManager(storage: storage).offersSuggestionCard)
    }

    @Test func theCardIsOfferedOnTheFirstVisitOnly() throws {
        let storage = try makeStorage()
        let firstLaunch = FoodPreferencesManager(storage: storage)
        firstLaunch.markSuggestionCardSeen()
        #expect(firstLaunch.offersSuggestionCard, "stays while the cook is still looking at it")
        #expect(!FoodPreferencesManager(storage: storage).offersSuggestionCard)
    }

    @Test func savingNothingRemovesTheStoredCopy() throws {
        let storage = try makeStorage()
        let sut = FoodPreferencesManager(storage: storage)
        sut.save(FoodPreferences(avoid: [.sesame]))
        sut.save(.empty)
        #expect(storage.data(forKey: FoodPreferencesManager.preferencesKey) == nil)
    }

    @Test func removeAllForgetsPreferencesAndDismissal() throws {
        let storage = try makeStorage()
        let sut = FoodPreferencesManager(storage: storage)
        sut.save(FoodPreferences(diets: [.vegan]))
        sut.dismissSuggestionCard()
        sut.markSuggestionCardSeen()
        sut.removeAll()
        #expect(sut.preferences == .empty)
        #expect(sut.offersSuggestionCard)
        #expect(FoodPreferencesManager(storage: storage).preferences == .empty)
        #expect(FoodPreferencesManager(storage: storage).offersSuggestionCard)
    }

    /// Reset clears the `rf.` namespace (`LocalStore.clearAll`), so the preferences go with the cook's other data.
    @Test func resetsClearAllRemovesThem() throws {
        let storage = try makeStorage()
        FoodPreferencesManager(storage: storage).save(FoodPreferences(avoid: [.milk]))
        FoodPreferencesManager(storage: storage).dismissSuggestionCard()
        storage.clearAll()
        let fresh = FoodPreferencesManager(storage: storage)
        #expect(fresh.preferences == .empty)
        #expect(fresh.offersSuggestionCard)
    }

    /// `-ui-avoid-milk` (Screenshots): the run starts with milk avoided, so Recipes shows "Fits you" and "Has milk".
    @Test func uiTestLaunchWithAvoidMilkStartsAvoidingMilk() throws {
        let storage = try makeStorage()
        FoodPreferencesManager.prepareForUITesting(
            arguments: LaunchArgument.list(.uiTesting, .avoidMilk), storage: storage
        )
        let sut = FoodPreferencesManager(storage: storage)
        #expect(sut.preferences == FoodPreferences(avoid: [.milk]))
        #expect(sut.preferences.narrowsSuggestions)
    }

    /// Any other UI-test run starts with none, whatever an earlier run left (a shot taps a dislike).
    @Test func uiTestLaunchWithoutTheArgumentStartsWithNone() throws {
        let storage = try makeStorage()
        FoodPreferencesManager(storage: storage).save(FoodPreferences(dislikes: ["mushrooms"]))
        FoodPreferencesManager.prepareForUITesting(arguments: LaunchArgument.list(.uiTesting), storage: storage)
        #expect(FoodPreferencesManager(storage: storage).preferences == .empty)
    }
}
