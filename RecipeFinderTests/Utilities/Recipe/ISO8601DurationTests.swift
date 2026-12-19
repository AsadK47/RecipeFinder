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
            ("Cook time: 1-1/2 hours", 90),
            ("Cook time: 1½ hours", 90),
            ("Cook time: ½ hour", 30),
            // A fraction on the left side, as text labels read it.
            ("Cook time: 1½ to 2 hrs", 120),
            ("Cook time: 1 1/2 - 2 hours", 120),
            ("Cook time: ½ to 1 hour", 60),
            ("Cook time: ¼ to ½ hour until golden", 30),
            // Fifths and sixths: the label's glyph class held five glyphs, so these read nothing or the left side.
            ("Cook time: 1⅕ hours", 72),
            ("Cook time: ⅙ hour", 10),
            ("Cook time: 1 - 1⅕ hours", 72),
            ("Cook time: ⅙ to ⅕ hour", 12),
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

    // `&nbsp;` decodes to U+00A0, which the label regexes' [ \t] gaps skipped: "1\u{00A0}½ hours" read nil and
    // "45 min\u{00A0}–\u{00A0}1½ hrs" 45 (challenger 2026-12-08). U+202F is the narrow form French pages use.
    @Test(
        "A no-break space reads as a space",
        arguments: [
            ("Cook time: 1\u{00A0}½ hours", 90),
            ("Cook time: 45 min\u{00A0}–\u{00A0}1½ hrs", 90),
            ("Cook time:\u{00A0}1\u{00A0}hour\u{00A0}30\u{00A0}minutes", 90),
            ("Cook time: between 20\u{202F}and\u{202F}30\u{00A0}min", 30),
            // Thin space (U+2009), common on typeset pages.
            ("Cook time: 1\u{2009}½ hours", 90),
        ]
    )
    func noBreakSpace(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    // Web labels had no single "h" ("Prep time: 1h30" → nil) and stopped before an hour's bare minutes ("1 hr 30 - 2
    // hrs" → 60); they now read the span as text labels do (challenger 2026-12-08).
    @Test(
        "A web label reads an hour's bare minutes and a single h",
        arguments: [
            ("Prep time: 1h30", RecipeParser.TimeType.prep, 90),
            ("Cook time: 1 hr 30 - 2 hrs", .cook, 120),
            ("Cook time: 1h30-2h", .cook, 120),
            ("Cook time: 1 hour 15", .cook, 75),
            ("Cook time: 1 hr 30-45 min", .cook, 105),
            ("Cook time: 1 hr 30 to 45 min", .cook, 105),
            ("Cook time: 1h30m", .cook, 90),
            ("Total time: 2h 30m", .total, 150),
            ("Cook time: 2h", .cook, 120),
            ("Prep time: 1h30\nCook time: 20 min", .prep, 90),
            // A number with words after it is not the hour's minutes; nor is a range with words after it.
            ("Cook time: 1 hr 4 people", .cook, 60),
            ("Cook time: 1 hr 4-6 servings", .cook, 60),
            ("Cook time: 1 hr 30 - 15 min resting", .cook, 60),
            ("Cook time: 1 hr 2. Preheat the oven", .cook, 60),
            // `cleanHTML` glues the next tag's word onto the unit (cucumber-mint-raita fixture; reviewer 2026-12-08).
            ("Prep time: 10 minutesYield: Makes 2 cups", .prep, 10),
            ("Total time: 2 hoursServes 4", .total, 120),
            ("Cook time: 1 hr 30 minsServings: 4", .cook, 90),
            // Minutes glued to "h" are the hour's even with more on the line (challenger 2026-12-08).
            ("Prep time: 1h30 | Cook time: 20 min", .prep, 90),
            ("Prep time: 1h30Cook time: 20 min", .prep, 90),
            ("Total time: 1h30.", .total, 90),
            // A lone "m" needs a word break: "medium" is not minutes.
            ("Cook time: 1 hour 2 medium onions", .cook, 60),
        ]
    )
    func hourBareMinutes(text: String, type: RecipeParser.TimeType, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: type) == expected)
    }

    @Test("A lone h or m is a unit only at a word break (h: or before a number)",
          arguments: ["Cook time: 20 heaped spoons", "Cook time: 2 hob rings", "Cook time: 3 medium onions"])
    func singleHNeedsABreak(text: String) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == nil)
    }

    // A unit word ends at a word break or where flattened HTML glues the next capitalised word on ("10 minutesYield"),
    // so the start of an ingredient word is not a unit (challenger 2026-12-08).
    @Test(
        "A unit word needs a word break or a glued capitalised word after it",
        arguments: [
            ("Cook time: 1 hour 2 minced garlic", 60),
            ("Cook time: 20 MINUTES", 20),
            ("Cook time: between 1 and 2 h", 120),
            ("Cook time: between 10 and 20 m", 20),
            ("Cook time: between 1 and 2 hours 5 mint leaves", 120),
            ("Cook time: between 1 and 2 hoursServes 4", 120),
            ("Cook time: 25 mins4 servings", 25),
            // All-caps glue before the next label: theflavorbender kottu roti page in the seed corpus (reviewers 2026-12-09).
            ("PREP TIME: 20 MINUTESCOOK TIME: 30 MINUTESTOTAL TIME: 50 MINUTES", 30),
            ("COOK TIME: 1 HOURSERVINGS: 4", 60),
        ]
    )
    func unitWordNeedsABreak(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    // A range's right side needed a hard word break, so flattened HTML "… 1 hourServes 4" read the left side only
    // (challenger 2026-12-09).
    @Test(
        "A range's right side ends at a glued word or digit on web text",
        arguments: [
            ("Cook time: 45 minutes to 1 hourServes 4", 60),
            ("Cook time: 1 hr - 1 hr 15 minServings: 4", 75),
            ("Cook time: 45 minutes to 1 hour4 servings", 60),
            ("COOK TIME: 45 MINUTES TO 1 HOURSERVINGS: 4", 60),
            ("Cook time: 1 - 1 1/2 hoursServes 4", 90),
            ("Cook time: 45 min - 1½ hrsYield: 4", 90),
            // An ingredient word glued on is still no unit, and words after a break still end no range.
            ("Cook time: 45 minutes to 1 hourglass", 45),
            ("Cook time: 20 minutes - 5 mint leaves", 20),
            // A label with its number ends the range after a break; a label word with neither is no label.
            ("Cook time: 45 minutes to 1 hour Serves 4 people", 60),
            ("Cook time: 45 minutes to 1 hour serving suggestion", 45),
            // Glued bare minutes are the hour's, as on the left side; a glued step word is no next label, so the step
            // still keeps the left side (reviewer + challenger 2026-12-09).
            ("Cook time: 45 mins - 1hr30", 90),
            ("Cook time: 45 mins - 1 hour30Serves 4", 90),
            ("Cook time: 1 hour - 10 minutesActive", 60),
            ("Cook time: 25 min - 15 minRest 10 min", 25),
            ("Cook time: 15 minutes - 2 hoursChilling", 15),
        ]
    )
    func gluedRangeEnd(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    // An hour's bare minutes joined a range only before a unit with a hard word break, and all-caps units glued only
    // all-caps labels, so flattened HTML read the left side (challenger 2026-12-09).
    @Test(
        "An hour's bare minutes join a range that ends at a glued label on web text",
        arguments: [
            ("Cook time: 1 hr 30 - 2 hrsServes 4", 120),
            ("Cook time: 1 hr 30-45 minServes 4", 105),
            ("Cook time: 1 hr 30 to 45 minsServings: 4", 105),
            ("Cook time: 45 MINUTES TO 1 HOURServes 4", 60),
            ("Cook time: 20 MINUTESCook time", 20),
            // A glued step word is no next label, and an ingredient word is still no unit.
            ("Cook time: 1 hr 30-45 minActive", 60),
            ("Cook time: 1 hr 30 - 45 minutes resting", 60),
            ("Cook time: 1 hr 30 - 2 hourglass", 60),
            ("Cook time: 45 MINUTES TO 1 HOURSoak", 45),
            // A section heading glued on ends the range as a label does (reviewer + challenger 2026-12-14).
            ("Cook time: 1 hr 30 - 2 hrsIngredients", 120),
            ("Cook time: 45 minutes to 1 hourMethod", 60),
            ("Cook time: 1 hr 30 - 2 hrsInstructions", 120),
            ("Cook time: 1 hr 30 - 2 hrsDirections", 120),
            ("Cook time: 1 hr 30 - 2 hrsNutrition", 120),
            ("Cook time: 1 hr 30 - 2 hrsNotes", 120),
            ("Cook time: 1 hr 30 - 2 hrsEquipment", 120),
            // An hour range ending in an unknown glued word keeps the hour alone, not "1 hr 30" (challenger).
            ("Cook time: 1 hr 30 - 2 hrsChilling", 60),
        ]
    )
    func gluedLeftSide(text: String, expected: Int) {
        #expect(RecipeParser.extractTime(from: text, type: .cook) == expected)
    }

    // Owner #39 (F10): these read short — 45, nil, 60 and 60.
    @Test(
        "A range reads its upper bound before a next label, as two fractions, or glued to a digit",
        arguments: [
            ("Prep time: 45 minutes to 1 hour Cook time: 30 minutes", RecipeParser.TimeType.prep, 60),
            ("Prep time: 45 minutes to 1 hour Cook time: 30 minutes", .cook, 30),
            ("Prep time: 1/2 - 3/4 hour", .prep, 45),
            ("Cook time: 1 hr 30 - 2 hrsRest time: 10 min", .cook, 120),
            ("Cook time: 1 hr 30 - 2 hrs Rest time: 10 min", .cook, 120),
            ("Cook time: 1 hr 30-45 min4 servings", .cook, 105),
            ("Cook time: 3/4 hour", .cook, 45),
            // A next label after a space ends an hour's bare minutes too (challenger 2026-12-14).
            ("Cook time: 1 hr 30-45 min Serves: 4", .cook, 105),
            ("Prep time: 1 hr 30 Cook time: 20 min", .prep, 90),
            // Still short after #39 (reviewer + challenger 2026-12-14): a label with its number and no colon, a "|"
            // separator, and a digit glued to a minute word (the next value, not the hour's minutes).
            ("Cook time: 45 minutes to 1 hour Serves 4", .cook, 60),
            ("Prep time: 1 hr 30 Cook 20 min", .prep, 90),
            ("Cook time: 1 hr 30-45 min | Serves 4", .cook, 105),
            ("Cook time: 1 hr 30 • Serves 4", .cook, 90),
            ("Cook time: 1 hr 30-45 min10 mins", .cook, 105),
            ("Cook time: 20 min10 mins", .cook, 20),
            // Glued to an hour word or after a space, the number is still the hour's minutes.
            ("Cook time: 1hr30min", .cook, 90),
            ("Cook time: 1 hour 30 minutes", .cook, 90),
            // "Rest" with a number and no colon or "time" is a step, as glued: the left side stays.
            ("Cook time: 25 min - 15 min Rest 10 min", .cook, 25),
            // A lowercase or longer word starting like a label is a step too (reviewer 2026-12-15).
            ("Cook time: 15 minutes - 2 hours cooking 2 batches", .cook, 15),
            ("Cook time: 1 hr 30 - 45 minutes baking 2 trays", .cook, 60),
            ("Prep time: 1 hr 30 prepared 2 ways", .prep, 60),
            // Challenger 2026-12-15: "Active time" with its number ends the hour's minutes; "·" ends a line; a digit
            // glued to a range end's minute word is the next value too.
            ("Cook time: 1 hr 30 Active time 5", .cook, 90),
            ("Cook time: 1 hr 30 · Serves 4", .cook, 90),
            ("Cook time: 20 min - 30 min10 mins", .cook, 30),
            // A bare fraction after a mixed number is no range's end: 2½–¾ h is not 45 minutes.
            ("Cook time: 2 1/2 - 3/4 hours", .cook, nil),
            // A step word stays a step: "Rest"/"Active" without "time", or a word with no colon.
            ("Cook time: 25 min - 15 minRest 10 min", .cook, 25),
            ("Cook time: 1 hr 30-45 minActive", .cook, 60),
            ("Cook time: 15 minutes - 2 hours chilling", .cook, 15),
            // Any other "a/b" is a slash for "or", not a time fraction.
            ("Cook time: 1/2 cup stock", .cook, nil),
        ] as [(String, RecipeParser.TimeType, Int?)]
    )
    func ownerRangesReadWhole(text: String, type: RecipeParser.TimeType, expected: Int?) {
        #expect(RecipeParser.extractTime(from: text, type: type) == expected)
    }

    @Test("An ingredient word starting like a unit is no duration",
          arguments: ["Prep time: 5 mint leaves", "Prep time: 5 MINT LEAVES", "Prep time: 2 hourglass moulds",
                      "Prep time: between 1 and 2 minced cloves", "Prep time: 10 mL water"])
    func unitPrefixIsNoDuration(text: String) {
        #expect(RecipeParser.extractTime(from: text, type: .prep) == nil)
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
