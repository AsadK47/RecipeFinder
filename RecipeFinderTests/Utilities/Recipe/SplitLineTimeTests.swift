import Testing
@testable import RecipeFinder

/// A stat box can put a time's parts in separate blocks, which `cleanHTML` or a paste turns into several lines.
@Suite("Labelled times split over several lines")
struct SplitLineTimeTests {
    @Test("An hour and its minutes split over lines read as one time", arguments: [
        ("1\nhour\n30\nminutes", 90),
        ("1\n\nhour\n\n30\n\nminutes", 90),
        ("2\nhrs\n15\nmins", 135),
        ("1\nhour\n30 minutes", 90),
    ])
    func splitHourKeepsItsMinutes(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)", type: .cook) == minutes)
        #expect(RecipeParser.extractTime(from: "Prep time\n\(amount)\nServes 4", type: .prep) == minutes)
        #expect(pastedCookTime("Cook time: \(amount)") == minutes)
    }

    @Test("Web text: abbreviated units with full stops read across Windows line breaks")
    func splitAbbreviationsRead() {
        #expect(RecipeParser.extractTime(from: "Cook time: 1\r\nhr.\r\n30\r\nmin.", type: .cook) == 90)
    }

    @Test("Web text: minutes that aren't the split hour's stay out", arguments: [
        ("1\nhour\n30 minutes resting", 60),
        ("1\nhour\n30 minutes (resting)", 60),
        ("1\nhour\n30 minutes, resting", 60),
        ("1\nhour\n90\nminutes", 60),
        ("1\nhour\n30\nMint leaves", 60),
        ("1\nhour\nServes\n4", 60),
        ("1 hour\n30 minutes", 60),
        ("1-2\nhours\n30\nminutes", 120),
    ])
    func otherMinutesStayOut(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)", type: .cook) == minutes)
    }

    @Test("Web text: a between range takes its unit from the next line", arguments: [
        ("between 1 and 2\nhours", 120),
        ("between 20 and 30\nminutes", 30),
        ("between 20 and 30\nm", 30),
        ("between 1 and 2\nhours (plus resting)", 120),
        ("between 45 minutes and 1\nhour", 60),
    ])
    func betweenReadsUnit(amount: String, minutes: Int) {
        #expect(RecipeParser.extractTime(from: "Cook time: \(amount)\nServes 4", type: .cook) == minutes)
    }

    @Test("Web text: a between range with no unit after it is no time", arguments: [
        "Heat the oven", "Min. temperature 63 °C", "Hour 1: brown the beef", "Hours of resting: 3",
    ])
    func betweenWithoutUnitReadsNothing(nextLine: String) {
        #expect(RecipeParser.extractTime(from: "Cook time: between 2 and 3\n\(nextLine)", type: .cook) == nil)
    }

    @Test("A clock under its label reads with its unit", arguments: [
        ("1:30\nhours", 90),
        ("1:30 hours", 90),
        ("1:30\nhrs", 90),
        ("1:30 h", 90),
        ("1:30 hours (plus resting)", 90),
        ("8:00\nhours", 480),
    ])
    func clockUnderItsLabelReads(clock: String, minutes: Int) {
        #expect(pastedCookTime("Cook time:\n\(clock)") == minutes)
        #expect(RecipeParser.extractTime(from: "Cook time:\n\(clock)\nServes 4", type: .cook) == minutes)
    }

    @Test("A video chapter under a label is no clock", arguments: [
        "05:30 Cooking", "05:30\nHour 1: brown the beef", "05:30 Hour-long braise", "05:30\nHeat the oven",
    ])
    func chapterIsNoClock(chapter: String) {
        #expect(pastedCookTime("Cook\n\(chapter)") == 5)
    }

    @Test("Pasted opening times under a label are no cook time", arguments: [
        ("18:00 h, 19:00 h", 18), ("9:00\nHours", 9), ("10:00\nminutes", 10),
    ])
    func lateClockReadsItsFirstNumber(clock: String, minutes: Int) {
        #expect(pastedCookTime("Cook\n\(clock)") == minutes)
    }

    @Test("Web text: a clock keeps its hours when the next line isn't its unit", arguments: [
        "Min. temperature 63 °C", "Mint leaves", "Minutes: 90", "Minutes", "Serves 4",
    ])
    func clockKeepsHoursBeforeOtherLine(line: String) {
        #expect(RecipeParser.extractTime(from: "Cook time: 1:30\n\(line)", type: .cook) == 90)
    }

    private func pastedCookTime(_ timeLine: String) -> Int? {
        TextRecipeParser.parse("""
        Beef Stew
        \(timeLine)

        Ingredients
        500 g beef
        2 onions

        Method
        1. Brown the beef.
        2. Add the onions and simmer.
        """)?.cookTime
    }
}
