import Testing
@testable import RecipeFinder

@Suite("TimeExtractor.extractMinutes")
struct TimeExtractorTests {

    @Test("Parses minute, hour, and combined durations", arguments: [
        ("30 min", 30),
        ("0 min", 0),
        ("45 minutes", 45),
        ("90 min", 90),
        ("1 hour", 60),
        ("1 hr", 60),
        ("2 hrs", 120),
        ("2 hours", 120),
        ("1 hour 30 min", 90),
        ("1 hr 15 mins", 75),
        ("1.5 hours", 90),
        ("30", 30),
        // Ranges collapse to the upper bound; the hyphen must not become a
        // negative sign (previously "20-30 min" parsed to -10).
        ("20-30 min", 30),
        ("1-2 hours", 120),
        ("-5 min", 0)
    ])
    func parses(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    @Test("A thousands or decimal comma is part of the amount", arguments: [
        ("1,440 min", 1_440),
        ("1,440-1,500 min", 1_500),
        ("1,5 hours", 90),
        ("1,25 h", 75),
        ("0,5 hours", 30),
        ("1,5-2 hours", 120),
        ("1,25-1,5 hours", 90),
        ("1,5 to 2,5 hours", 150),
        ("1 hour, 30 min", 90),
    ])
    func commasInAmounts(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    // Smell (13): recipe times read non-Latin digits the way ingredient amounts do.
    @Test("Arabic-Indic, Persian and full-width digits read as the plain amount", arguments: [
        ("٣٠ min", 30),
        ("١ hour ٣٠ min", 90),
        ("۲ hours", 120),
        ("４５ minutes", 45),
        ("١٫٥ hours", 90),
    ])
    func nonLatinDigits(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    // Challenger 2026-11-27: imported times use U+2011/U+2212 dashes, U+2044 fraction slashes and mixed numbers;
    // "20‑30 min" summed to 50, "1 1/2 hours" to 122. One shared normaliser with CookingPlan's timers.
    @Test("Unicode dashes, fraction slashes and mixed numbers read as the plain amount", arguments: [
        ("20\u{2011}30 min", 30),
        ("20\u{2212}30 min", 30),
        ("20\u{2010}30 min", 30),
        ("1 1/2 hours", 90),
        ("1-1/2 hours", 90),
        ("1\u{2011}1/2 hours", 90),
        ("1/2 hour", 30),
        ("1\u{2044}2 hour", 30),
        ("1 1\u{2044}2 hours", 90),
        ("11\u{2044}2 hours", 90),
        ("1\u{BD} hours", 90),
        ("\u{BD} hour", 30),
        ("1-\u{BD} hours", 90),
        ("1 hr 30 min", 90),
        ("3/4 hour", 45),
        // Reviewers 2026-11-27: ranges around fractions, and a slash meaning "or" is a range, never a fraction.
        ("1/2-1 hour", 60),
        ("1\u{BD}-2 hours", 120),
        ("\u{BD}-1 hour", 60),
        ("1/2 - 3/4 hour", 45),
        ("10/12 minutes", 12),
        ("6/8 hours", 480),
        ("4/5 min per side", 5),
        // Builder reviewer 2026-11-28: an en/em dash joins a mixed number too ("1–¾ hours" read 45 min).
        ("1\u{2013}\u{BE} hours", 105),
        ("1\u{2014}\u{BD} hours", 90),
        ("1 \u{2013} \u{BD} hours", 90),
        ("1\u{2013}2 hours", 120),
        ("1 - \u{BD} hours", 90),
        ("1\u{A0}\u{2013}\u{A0}\u{BD} hours", 90),          // a recipe time is one duration: spaces join too
    ])
    func unicodeAndFractions(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    // Challenger 2026-11-27: "20 to 30 min" summed to 50 and "1:30" read 31 — "to" is a range like a dash, h:mm is a clock.
    @Test("A worded range reads its upper bound and h:mm reads as hours and minutes", arguments: [
        ("20 to 30 min", 30),
        ("1 to 2 hours", 120),
        ("1/2 to 1 hour", 60),
        ("1 to 1 1/2 hours", 90),
        ("up to 30 min", 30),
        ("1:30", 90),
        ("0:45", 45),
        ("1:05", 65),
        ("1:30 hours", 90),
        ("1:30 hrs", 90),
        ("1:30:00", 90),
        ("1:30:45", 90),
        ("1:30 horas", 90),
        ("1:30 heures", 90),
        ("10:00 min", 10),
        ("45:00 minutes", 45),
        ("1:30 mins", 2),
        ("1:30-2:00", 120),
        ("1:30 to 2:00", 120),
    ])
    func wordedRangeAndClock(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    // Challenger 2026-12-07: a range with a unit on both sides added up ("45 minutes to 1 hour" → 105).
    @Test("A range with a unit on each side reads its upper bound", arguments: [
        ("45 minutes to 1 hour", 60),
        ("1 hour to 1 hour 15 min", 75),
        ("between 20 and 30 min", 30),
        ("between 45 minutes and 1 hour", 60),
        ("45 min - 1 hour", 60),
        ("45 min\u{2013}1 hr", 60),
        ("1 hr 30 min to 2 hours", 120),
        ("\u{BD} hour to 1 hour", 60),
        ("15 minutes to 2 hours", 120),
        ("45 min\u{2014}1 hr", 60),
        ("45min-1hr", 60),
        // Challenger 2026-12-07: a left side ending in the bare minutes of "1 hr 30" was missed (→ 180).
        ("1 hr 30 - 2 hrs", 120),
        ("1h30 - 2h", 120),
        ("1h30-2h", 120),
        ("1 hr 30 to 2 hours", 120),
        ("1 hour 15 - 1 hour 30", 90),
        ("2 hours 15 \u{2013} 2 hours 45 min", 165),
        ("1 hr. 30 - 2 hrs", 120),
        // Not ranges: a sum, a purpose, two steps and a temperature stay as they were (challenger 2026-12-07).
        ("1 hour and 30 minutes", 90),
        ("25 min - 15 min rest", 40),
        ("10 min prep - 1 hr cook", 70),
        ("1 hr 30 min - 20 min resting", 110),
        ("25 minutes - 200C", 225),
        ("10 minutes to marinate", 10),
        ("1 hour 30 min", 90),
        // A bare number after hours is that time's minutes, so a shorter right side is "1 hr 30-45 min", and a bare
        // number after minutes isn't an hour's minutes at all.
        ("1 hr 30 - 45 min", 105),
        ("5 min 10 - 15 min", 20),
        // The bare minutes sit on the hour's line: across a line break they are the next step's range.
        ("Marinate 1 hr\n2 - 3 hrs bake", 240),
    ])
    func unitRange(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    // Reviewer 2026-12-07: label "25 min - 15 min" read 25 but the bare time 40 — one rule (`unitRangeMinutes`): a
    // right side shorter than a left that ends in a unit adds up ("1 hr - 30 min" is 1 hr 30, not a range run
    // backwards); over-reading a time is safer for the timer and Quick Meals than under-reading it (challenger).
    @Test("A unit range written high-to-low adds up", arguments: [
        ("25 min - 15 min", 40),
        ("25 min - 15 min.", 40),
        ("1 hr - 30 min", 90),
        ("2 hrs - 1 hr 30 min", 210),
        ("1 hr 15 min \u{2013} 1 hr", 135),
        ("25min-15min", 40),
        ("1h-30m", 90),
        ("25 min - 15 min rest", 40),
        // A bare number after hours is that hour's minutes: "1 hr 30-45 min".
        ("1 hr 30 - 45 min", 105),
    ])
    func highToLowUnitRange(input: String, expected: Int) {
        #expect(TimeExtractor.extractMinutes(from: input) == expected)
    }

    @Test("A labelled range and the same bare time agree", arguments: [
        "25 min - 15 min", "45 minutes to 1 hour", "1 hr - 1 hr 15 min", "1 hr - 30 min", "2 hrs - 1 hr 30 min",
        "25 min - 15 min (rest)",
    ])
    func labelAndBareAgree(span: String) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(span)", type: .cook)
                == TimeExtractor.extractMinutes(from: span))
    }

    @Test("Every fraction glyph the parsers know reads as part of an hour")
    func everyFractionGlyph() {
        for glyph in RecipeParser.unicodeFractionCharacters {
            let minutes = TimeExtractor.extractMinutes(from: "\(glyph) hour")
            #expect(minutes > 0 && minutes < 60, "\(glyph) hour → \(minutes)")
        }
    }

    // Challenger 2026-12-22: these trapped in `Int(_:)`, so a damaged recipe file or web page crashed the app.
    @Test("A time below zero or not a number reads as none", arguments: [
        "-100000000000000000000 min", "1e308 h, -1e308 h",
    ])
    func impossibleTimeReadsAsNone(input: String) {
        #expect(TimeExtractor.extractMinutes(from: input) == 0)
    }

    @Test("An enormous time stops at the limit", arguments: ["100000000000000000000 min", "1e308 h"])
    func enormousTimeStopsAtTheLimit(input: String) {
        #expect(TimeExtractor.extractMinutes(from: input) == Int(TimeExtractor.maxMinutes))
    }

    // Challenger 2026-12-22: a shared recipe file sets this text, and each part of a range was read inside the last.
    @Test("A time text far longer than any real one reads as none", arguments: [200, 20_000])
    func endlessRangeReadsAsNone(parts: Int) {
        #expect(TimeExtractor.extractMinutes(from: String(repeating: "1h-", count: parts) + "1h") == 0)
    }

    // Off the main thread, as imports read it: that stack is the smaller one.
    @Test("The longest range allowed still reads on a background thread")
    func longestRangeStillReads() async {
        let parts = (TimeExtractor.maxTextBytes - 2) / 3
        let minutes = await Task.detached {
            TimeExtractor.extractMinutes(from: String(repeating: "1h-", count: parts) + "1h")
        }.value
        #expect(minutes == 60)
    }

    @Test("A time with a long note reads up to the length limit, then as none")
    func longNoteReadsUpToTheLimit() {
        let time = "45 minutes "
        let atLimit = time + String(repeating: "z", count: TimeExtractor.maxTextBytes - time.utf8.count)
        #expect(TimeExtractor.extractMinutes(from: atLimit) == 45)
        #expect(TimeExtractor.extractMinutes(from: atLimit + "z") == 0)
    }

    @Test("A note on the line after a bare number is no unit", arguments: ["30\nHands-on", "30\nhot oven"])
    func noteOnNextLineIsNoUnit(input: String) {
        #expect(TimeExtractor.extractMinutes(from: input) == 30)
    }

    @Test("Non-durations extract to zero", arguments: ["N/A", "", "unknown"])
    func nonDuration_returnsZero(input: String) {
        #expect(TimeExtractor.extractMinutes(from: input) == 0)
    }
}

@Suite struct DurationFormatterTests {

    @Test("Human label: minutes under an hour, then hr/min", arguments: [
        (0, "0 minutes"), (45, "45 minutes"), (60, "1 hr"), (90, "1 hr 30 min"), (585, "9 hr 45 min"),
    ])
    func label(minutes: Int, expected: String) {
        #expect(DurationFormatter.label(minutes: minutes) == expected)
    }

    @Test("Short label: min under an hour, then hr/min", arguments: [
        (0, "0 min"), (1, "1 min"), (45, "45 min"), (60, "1 hr"), (120, "2 hr"), (90, "1 hr 30 min"),
    ])
    func shortLabel(minutes: Int, expected: String) {
        #expect(DurationFormatter.label(minutes: minutes, style: .short) == expected)
    }

    @Test("Countdown clock shows minutes:seconds, hours only when there are some", arguments: [
        (720, "12:00"), (45, "0:45"), (3900, "1:05:00"), (0, "0:00"), (-3, "0:00"), (59, "0:59"), (3909, "1:05:09"),
    ])
    func clock(seconds: Int, expected: String) {
        #expect(DurationFormatter.clock(seconds: seconds) == expected)
    }

    @Test("Total minutes split into hours and minutes", arguments: [
        (0, 0, 0), (45, 0, 45), (60, 1, 0), (125, 2, 5),
    ])
    func split(total: Int, hours: Int, minutes: Int) {
        #expect(DurationFormatter.hours(of: total) == hours)
        #expect(DurationFormatter.minutes(of: total) == minutes)
    }

    @Test("Changing one part keeps the other", arguments: [
        (125, 3, 185), (125, 0, 5), (0, 1, 60),
    ])
    func settingHours(total: Int, hours: Int, expected: Int) {
        #expect(DurationFormatter.total(total, settingHours: hours) == expected)
    }

    @Test("Changing minutes keeps the hours", arguments: [
        (125, 30, 150), (125, 0, 120), (0, 15, 15),
    ])
    func settingMinutes(total: Int, minutes: Int, expected: Int) {
        #expect(DurationFormatter.total(total, settingMinutes: minutes) == expected)
    }

    @Test("Minute choices step by 5 and keep an imported odd value selectable")
    func minuteChoices() {
        #expect(DurationFormatter.minuteChoices(including: 10) == Array(stride(from: 0, through: 55, by: 5)))
        let odd = DurationFormatter.minuteChoices(including: 67)
        #expect(odd.contains(7))
        #expect(odd == odd.sorted())
        #expect(odd.count == 13)
    }
}
