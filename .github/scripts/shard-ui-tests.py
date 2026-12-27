#!/usr/bin/env python3
"""Pick this shard's UI tests from Xcode's own test list, balanced by how long each took.

Usage: shard-ui-tests.py tests.json SHARD SHARDS   (prints -only-testing:... arguments)
       shard-ui-tests.py --times JOB.log ...       (prints fresh SECONDS lines)

To refresh SECONDS, save the logs of the "UI tests" jobs of a few recent runs and pass them to --times:
gh api repos/OWNER/REPO/actions/jobs/JOB_ID/logs > JOB.log. test_shard_ui_tests.py fails when tests
are renamed, deleted or left untimed; it cannot see a test that got slower.

tests.json is `xcodebuild -enumerate-tests -test-enumeration-format json` output, so every UI test Xcode knows
is dealt to exactly one shard: a new test can't be missed, it just gets DEFAULT seconds until it's added below.
Longest first onto the least-loaded shard (LPT), deterministic, so all shards agree without talking.
"""
import json
import re
import statistics
import sys

# Median seconds of each test's passes on the xcode-27 runner, 14 Build & Test runs (2026-12-20 to 12-26).
SECONDS = {
    "RecipeFinderAccessibilityAuditTests/testAddRecipeSheetPassesAudit": 29,
    "RecipeFinderAccessibilityAuditTests/testDiscoverTabPassesLayoutAuditAtLargestTextSize": 24,
    "RecipeFinderAccessibilityAuditTests/testGroceriesSearchResultsPassesAudit": 42,
    "RecipeFinderAccessibilityAuditTests/testGroceriesTabPassesLayoutAuditAtLargestTextSize": 24,
    "RecipeFinderAccessibilityAuditTests/testPlanTabPassesLayoutAuditAtLargestTextSize": 23,
    "RecipeFinderAccessibilityAuditTests/testRecipesTabPassesLayoutAuditAtLargestTextSize": 41,
    "RecipeFinderAccessibilityAuditTests/testSearchFieldIsNamedByItsPlaceholder": 17,
    "RecipeFinderAccessibilityAuditTests/testSettingsTabPassesLayoutAuditAtLargestTextSize": 25,
    "RecipeFinderHabitLoopUITests/testAddToGroceriesTakesAtMostThreeTaps": 23,
    "RecipeFinderHabitLoopUITests/testCookingShowsRatingAndStreakOnYou": 60,
    "RecipeFinderHabitLoopUITests/testImportALinkTakesAtMostThreeTaps": 29,
    "RecipeFinderHabitLoopUITests/testImportScreenHasNoExampleLinks": 17,
    "RecipeFinderHabitLoopUITests/testPlanAMealTakesAtMostThreeTaps": 29,
    "RecipeFinderHabitLoopUITests/testStartCookingTakesAtMostThreeTaps": 22,
    "RecipeFinderImportUITests/testCreateManuallyOpensWizard": 18,
    "RecipeFinderImportUITests/testDraftPhotoOpensPhotoChoiceNotNameEditor": 21,
    "RecipeFinderImportUITests/testOtherAppsOpensImportScreen": 18,
    "RecipeFinderImportUITests/testPastedTextGoesStraightToReview": 27,
    "RecipeFinderImportUITests/testSharedFileSurvivesClosingTheAppDuringOnboarding": 54,
    "RecipeFinderLaunchUITests/testLaunchLandsOnDiscover": 14,
    "RecipeFinderScreenshotTests/testBadgeCardClosesWithASwipeDown": 50,
    "RecipeFinderScreenshotTests/testBadgeRevealViewAllClosesAndOpensYou": 22,
    "RecipeFinderScreenshotTests/testCaptureAFirstLaunchDiscover": 15,
    "RecipeFinderScreenshotTests/testCaptureAtHomeUseSoon": 45,
    "RecipeFinderScreenshotTests/testCaptureBadgeReveal": 17,
    "RecipeFinderScreenshotTests/testCaptureClearKitchen": 61,
    "RecipeFinderScreenshotTests/testCaptureDeleteRecipe": 48,
    "RecipeFinderScreenshotTests/testCaptureDeleteRecipeAtLargeTextSizes": 80,
    "RecipeFinderScreenshotTests/testCaptureDiscoverFeed": 34,
    "RecipeFinderScreenshotTests/testCaptureDiscoverTonight": 34,
    "RecipeFinderScreenshotTests/testCaptureEstimateAmounts": 37,
    "RecipeFinderScreenshotTests/testCaptureImportFailureFallbacks": 51,
    "RecipeFinderScreenshotTests/testCaptureLowConfidenceImport": 20,
    "RecipeFinderScreenshotTests/testCaptureNewRecipeDraft": 23,
    "RecipeFinderScreenshotTests/testCaptureNotificationSettings": 46,
    "RecipeFinderScreenshotTests/testCaptureOtherAppImportSummary": 45,
    "RecipeFinderScreenshotTests/testCaptureRecipeTicks": 104,
    "RecipeFinderScreenshotTests/testCaptureRecipesClearAll": 55,
    "RecipeFinderScreenshotTests/testCaptureRecipesEmptyLibrary": 30,
    "RecipeFinderScreenshotTests/testCaptureRecipesFitsYou": 32,
    "RecipeFinderScreenshotTests/testCaptureReimportMenu": 24,
    "RecipeFinderScreenshotTests/testCaptureScreenshots": 102,
    "RecipeFinderScreenshotTests/testCaptureThemes": 224,
    "RecipeFinderScreenshotTests/testCaptureTrophyShelf": 91,
    "RecipeFinderScreenshotTests/testCaptureWebSearch": 19,
    "RecipeFinderScreenshotTests/testZCaptureMadeIt": 88,
    "RecipeFinderScreenshotTests/testZZCaptureCookbook": 162,
    "RecipeFinderScreenshotTests/testZZZPlanCalendarAndAddToPlan": 124,
    "RecipeFinderScreenshotTests/testZZZPlanDayUseSoon": 53,
    "RecipeFinderScreenshotTests/testZZZPlanMyWeek": 107,
    "RecipeFinderScreenshotTests/testZZZPlanMyWeekAgain": 132,
    "RecipeFinderScreenshotTests/testZZZZGroceriesFromPlan": 107,
    "RecipeFinderScreenshotTests/testZZZZZGroceriesCardsAtAnEmptyStore": 123,
    "RecipeFinderScreenshotTests/testZZZZZGroceriesStillGot": 49,
    "RecipeFinderScreenshotTests/testZZZZZZShowcaseFrames": 1,
    "RecipeFinderScreenshotTests/testZZZZZZZShopModeEndsAboveDone": 94,
    "RecipeFinderSheetPresentationUITests/testCollectionMenuRenamesAndDeletesWithoutALongPress": 61,
    "RecipeFinderSheetPresentationUITests/testCollectionRecipeRemovesWithoutALongPress": 64,
    "RecipeFinderSheetPresentationUITests/testCookTimeEditorOpensFocusedOnFirstPresent": 23,
    "RecipeFinderSheetPresentationUITests/testCookbookPagesSwipeSideways": 60,
    "RecipeFinderSheetPresentationUITests/testCuisineChipOpensRecipesFilteredToThatCuisine": 39,
    "RecipeFinderSheetPresentationUITests/testDeletingStoresLeavesNoBlankCell": 79,
    "RecipeFinderSheetPresentationUITests/testEmptyGroceriesOffersAddItems": 71,
    "RecipeFinderSheetPresentationUITests/testEmptyLibraryCollectionPickerOffersAddARecipe": 47,
    "RecipeFinderSheetPresentationUITests/testEmptyLibraryDiscoverOffersAddARecipe": 20,
    "RecipeFinderSheetPresentationUITests/testEmptyLibraryPlanPickerOffersAddARecipe": 59,
    "RecipeFinderSheetPresentationUITests/testGroceriesReachesAtHomeInOneTap": 54,
    "RecipeFinderSheetPresentationUITests/testGroceriesRowPinsWithoutASwipe": 62,
    "RecipeFinderSheetPresentationUITests/testGroceriesRowSwipesPinAndDelete": 59,
    "RecipeFinderSheetPresentationUITests/testPlannedDinnerMenuWithoutALongPress": 85,
    "RecipeFinderSheetPresentationUITests/testRecipeDetailMenuOffersDelete": 20,
    "RecipeFinderSheetPresentationUITests/testSettingsIsTheLastTab": 28,
    "RecipeFinderSheetPresentationUITests/testSettingsTabShowsTheSettings": 36,
    "RecipeFinderSheetPresentationUITests/testTabActionsSitBelowTheTitleRow": 42,
    "RecipeFinderSheetPresentationUITests/testTonightLineCooksTonightsDinner": 23,
    "RecipeFinderSheetPresentationUITests/testUseSoonRowRemovesWithoutASwipe": 38,
}
DEFAULT = 50   # about the timed tests' mean
TARGET = "RecipeFinderUITests"


def enumerated_tests(node, found):
    if isinstance(node, dict):
        ident = node.get("identifier")
        if isinstance(ident, str) and ident.startswith(TARGET + "/") and ident.count("/") == 2:
            found.add(ident.replace("()", ""))
        for value in node.values():
            enumerated_tests(value, found)
    elif isinstance(node, list):
        for value in node:
            enumerated_tests(value, found)
    return found


def median_times(logs):
    """{test: median seconds of its passes}; a failed or cut test's time says nothing about a green run."""
    times = {}
    for path in logs:
        with open(path, errors="replace") as f:
            for suite, name, seconds in re.findall(
                    rf"Test Case '-\[{TARGET}\.(\w+) (\w+)\]' passed \(([\d.]+) seconds\)", f.read()):
                times.setdefault(f"{suite}/{name}", []).append(float(seconds))
    return {test: max(1, round(statistics.median(passes))) for test, passes in sorted(times.items())}


def main():
    if sys.argv[1] == "--times":
        for test, seconds in median_times(sys.argv[2:]).items():
            print(f'    "{test}": {seconds},')
        return
    path, shard, shards = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    with open(path) as f:
        tests = enumerated_tests(json.load(f), set())
    if not tests:
        sys.exit("No UI tests enumerated. tests.json starts:\n" + open(path).read()[:2000])

    def seconds(test):
        return SECONDS.get(test.split("/", 1)[1], DEFAULT)

    loads = [0] * shards
    picks = [[] for _ in range(shards)]
    for test in sorted(tests, key=lambda t: (-seconds(t), t)):
        lightest = loads.index(min(loads))
        loads[lightest] += seconds(test)
        picks[lightest].append(test)

    mine = sorted(picks[shard - 1])
    print(f"Shard {shard}/{shards}: {len(mine)} of {len(tests)} UI tests, ~{loads[shard - 1]}s "
          f"(shards ~{loads}s)", file=sys.stderr)
    print(" ".join(f"-only-testing:{t}" for t in mine))


if __name__ == "__main__":
    main()
