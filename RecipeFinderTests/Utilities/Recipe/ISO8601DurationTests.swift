import Testing
@testable import RecipeFinder

/// `parseISO8601Duration` once required a literal "PT", so durations with a date component (e.g. "P0DT0H30M" from Google/AllRecipes) failed to match and the time silently vanished on import.
@Suite("parseISO8601Duration")
struct ISO8601DurationTests {

    @Test(
        "Parses common time-only durations to minutes",
        arguments: [
            ("PT15M", 15),
            ("PT30M", 30),
            ("PT1H", 60),
            ("PT1H30M", 90),
            ("PT2H15M", 135),
        ]
    )
    func timeOnly(duration: String, expected: Int) {
        #expect(RecipeParser.parseISO8601Duration(duration) == expected)
    }

    @Test(
        "Parses durations that include a date (day/week) component",
        arguments: [
            ("P0DT0H30M", 30),
            ("P0DT1H30M", 90),
            ("P1DT2H", 1560),   // 1 day + 2 hours
            ("P1D", 1440),
        ]
    )
    func withDateComponent(duration: String, expected: Int) {
        #expect(RecipeParser.parseISO8601Duration(duration) == expected)
    }

    @Test(
        "Returns nil when there is no usable duration",
        arguments: ["", "PT", "P", "PT0M", "garbage"]
    )
    func noUsableDuration(duration: String) {
        #expect(RecipeParser.parseISO8601Duration(duration) == nil)
    }

    @Test(
        "Absurdly large components are clamped, not overflow-trapped",
        arguments: ["P916000000000000W", "PT999999999999999999H", "P100000000000000DT0H0M"]
    )
    func hugeComponentsDoNotCrash(duration: String) {
        // Previously trapped on Int overflow in the minute arithmetic; now clamped.
        let result = RecipeParser.parseISO8601Duration(duration)
        #expect(result == nil || result! > 0)
    }
}

/// `extractTime` read only the first number and one unit: "Cook time: 20 to 30 min" and "1:30" gave nil, and
/// "1 hour 30 minutes" gave 60. It now hands the whole span to `TimeExtractor`.
@Suite("RecipeParser extractTime")
struct RecipeParserExtractTimeTests {

    @Test(
        "A labelled duration is read whole",
        arguments: [
            ("Cook time: 20 to 30 min", 30),
            ("Cook time: 20-30 minutes", 30),
            ("Cook time: 1:30", 90),
            ("Cooking time: 1 hour 30 minutes", 90),
            ("Bake time: 1 1/2 hours", 90),
            ("Cook time: 45 mins", 45),
            ("Cook time:\n2 hours", 120),
        ]
    )
    func cookTime(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    @Test(
        "Prep and total labels use the same reading",
        arguments: [
            ("Prep time: 10\u{2011}15 minutes", RecipeParser.TimeType.prep, 15),
            ("Preparation time: 25 min", .prep, 25),
            ("Total time: 2 hrs 15 mins", .total, 135),
        ]
    )
    func otherLabels(text: String, type: RecipeParser.TimeType, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: type) == expected)
    }

    @Test("Cook time wins over a bake time earlier on the page, as before")
    func cookTimeLabelComesFirst() {
        #expect(RecipeParser.extractTime(from: "Bake time: 25 minutes\nCook time: 10 minutes", type: .cook) == 10)
    }

    // The label span stopped after the left side: "45 minutes to 1 hour" read 45, "between 20 and 30 min" nil.
    @Test(
        "A labelled range with a unit on each side reads its upper bound",
        arguments: [
            ("Cook time: 45 minutes to 1 hour", 60),
            ("Cook time: 1 hr - 1 hr 15 min", 75),
            ("Cook time: 45min-1hr", 60),
            ("Cook time: 1 hour 30 minutes to 2 hours", 120),
            ("Cook time: between 20 and 30 min", 30),
            ("Cook time: between 45 minutes and 1 hour", 60),
            ("Cook time: 45 minutes to 1 hour.\nServes 4", 60),
            // A fraction on the right side: the range stopped at "1" and the label read 45 (reviewer 2026-12-07).
            ("Cook time: 45 minutes to 1½ hours", 90),
            ("Cook time: 45 min - 1 ½ hrs", 90),
            ("Cook time: 1 - 1 1/2 hours", 90),
            ("Cook time: 1 - 1½ hours", 90),
            ("Cook time: 1 - 1½ h", 90),
            ("Cook time: 1-1/2 hours", 90),
            ("Cook time: 1½ hours", 90),
            ("Cook time: ½ hour", 30),
        ]
    )
    func unitRange(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    @Test(
        "A dash before something that isn't a later time keeps the left side",
        arguments: [
            ("Cook time: 25 minutes - 200C", 25),
            ("Cook time: 20 minutes - 2 medium onions", 20),
            // A step after the dash is not the range's upper bound, nor more time to add (challenger 2026-12-07).
            ("Cook time: 25 min - 15 min rest", 25),
            // High-to-low adds up, as a bare time does (`TimeExtractor.unitRangeMinutes`).
            ("Cook time: 25 min - 15 min", 40),
            ("Cook time: 20 minutes - 5 minutes per side", 20),
            ("Cook time: 15 minutes - 2 hours chilling", 15),
        ]
    )
    func notAUnitRange(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    @Test func totalWithActivePartKeepsTheTotal() {
        #expect(RecipeParser.extractTime(from: "Total time: 1 hour - 10 minutes active", type: .total) == 60)
    }

    @Test("A label without a duration gives none", arguments: ["Cook time: 3 steps", "Prep time: see below", "No times"])
    func noDurationGivesNil(text: String) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == nil)
        #expect(RecipeParser.extractTime(from: text, type: .prep) == nil)
    }
}
