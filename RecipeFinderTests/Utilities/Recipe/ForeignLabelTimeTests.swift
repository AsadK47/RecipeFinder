import Testing
@testable import RecipeFinder

/// Pasted recipes label their times in the page's own language ("Kochzeit: 1-2 Stunden").
@Suite("Times after another language's label")
struct ForeignLabelTimeTests {
    @Test("A range reads its upper bound", arguments: [
        ("Kochzeit: 1-2 Stunden", 120),
        ("Kochzeit: 1 – 2 Std.", 120),
        ("Kochzeit: 1 bis 2 Stunden", 120),
        ("Kochzeit: 20-30 Minuten", 30),
        ("Kochzeit: 1,5-2 Stunden", 120),
        ("Kochzeit: 1-1,5 Stunden", 90),
        ("Kochzeit: 1,25-1,5 Stunden", 90),
        ("Cuisson : 1 à 2 heures", 120),
        ("Cuisson : 20 à 25 min", 25),
        ("Cottura: 2-3 ore", 180),
        ("Cocción: 1 a 2 horas", 120),
    ])
    func rangeReadsUpperBound(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A decimal point or a fraction reads as part of the amount", arguments: [
        ("Kochzeit: 1.5 Stunden", 90),
        ("Kochzeit: 1.5 Std.", 90),
        ("Cuisson : 1.5h", 90),
        ("Kochzeit: 1.440 Minuten", 1440),
        ("Kochzeit: 1 1/2 Stunden", 90),
        ("Kochzeit: 1½ Stunden", 90),
        ("Kochzeit: ½ Stunde", 30),
    ])
    func wholeAmountReads(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A unit alone on the next line belongs to the time", arguments: [
        ("Kochzeit: 2\nStunden", 120),
        ("Kochzeit: 2\n\nStd.", 120),
        ("Kochzeit: 1,5\nStunden", 90),
        ("Kochzeit: 1-2\nStunden", 120),
        ("Cottura: 2\nore", 120),
        ("Kochzeit: 20-30\nMin.", 30),
    ])
    func nextLineUnitReads(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A next line with more than a unit leaves the number as it is", arguments: [
        ("Cottura: 30\nOra unite il sale", 30),
        ("Kochzeit: 45\nStunde 1: Fleisch anbraten", 45),
        ("Kochzeit: 20\nHackfleisch anbraten", 20),
    ])
    func otherNextLineIsNoUnit(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A number that isn't the time's stays out of it", arguments: [
        ("Backzeit: 45,180 °C", 45),
        ("Backzeit: 45.180 °C", 45),
        ("Backzeit: 45-180 °C", 45),
        ("Backzeit: 45 bis 180 °C", 45),
        ("Backzeit: 1 Stunde 180 °C", 60),
        ("Backzeit: 1-2 Stunden 180 °C", 120),
        ("Kochzeit: 1 Stunde 4 Portionen", 60),
        ("Cuisson : 1 h 4 personnes", 60),
        ("Kochzeit: 2 Herdplatten", 2),
        ("Kochzeit: 20,30 Minuten", 20),
        ("Backzeit: 1 Std. 15 °C", 60),
        ("Backzeit: 1 Std. 50 Grad", 60),
    ])
    func otherNumbersStayOut(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("Hours with minutes still read whole", arguments: [
        ("Cuisson : 1h15", 75), ("Cuisson : 1 h 15", 75), ("Cuisson : 1 h 15 à 180 °C", 75),
        ("Kochzeit: 1 Std. 15", 75), ("Kochzeit: 1 Std. 10 Min.", 70), ("Kochzeit: 1 Std. 10-15 Min.", 70),
        ("Cottura: 1 ora 30 minuti", 90), ("Kochzeit: 45", 45), ("Cocción: 2hs", 120),
        ("Kochzeit: 2 Stdn.", 120), ("Cuisson : 20-30 m", 30),
    ])
    func hoursAndMinutesReadWhole(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("What follows the hour's minutes leaves them in the time", arguments: [
        ("Cuisson : 1h15 Portions : 4", 75), ("Kochzeit: 1 Std. 15 Portionen: 4", 75),
        ("Cuisson : 1h30/180 °C", 90), ("Cuisson : 1h15,180 °C", 75),
    ])
    func followingTextLeavesMinutes(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A label glued onto the unit ends the time", arguments: [
        ("Kochzeit: 2 StundenRuhezeit: 10 Min.", 120), ("Cuisson : 1 hPréparation : 20 min", 60),
        ("Kochzeit: 1-2 StundenPortionen: 4", 120),
    ])
    func gluedLabelEndsTime(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("Two digits after a point are the hour's minutes, unless they are a quarter", arguments: [
        ("Kochzeit: 1.30 Std.", 90), ("Cottura: 1.15 ore", 75), ("Kochzeit: 1-1.30 Std.", 90),
        ("Kochzeit: 1.25 Std.", 75), ("Kochzeit: 1.75 Std.", 105),
    ])
    func pointReadsAsClock(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("An hour keeps its minutes before a serving label or a slash", arguments: [
        ("Kochzeit: 1 Std. 30 Personen: 4", 90), ("Cuisson : 1h30 Portions 4", 90), ("Cottura: 1h30 Porzioni (4)", 90),
        ("Cuisson : 1h30/2h", 90), ("Cuisson : 1h15/1h30", 75), ("Cuisson : 1h30/4 personnes", 90),
        ("Cuisson : 1h15,4 personnes", 75),
    ])
    func hourKeepsItsMinutes(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A label in capitals glued onto the unit ends the time", arguments: [
        ("KOCHZEIT: 2 STUNDENRUHEZEIT: 10 MIN", 120), ("CUISSON : 2 HEURESREPOS : 1 H", 120),
        ("COCCIÓN: 2 HORASPORCIONES: 4", 120),
    ])
    func gluedCapitalsEndTime(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("An amount after the hour is no minute count, and a Windows line break is one break", arguments: [
        ("Cuisson : 1 h 1/2", 60), ("Kochzeit: 1 Stunde 1,5 kg", 60), ("Kochzeit: 2\r\nStunden", 120),
    ])
    func amountAndWindowsBreak(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test func prepReadsTheSameWay() {
        #expect(parsed("Zubereitungszeit: 1-2 Stunden")?.prepTime == 120)
        #expect(parsed("Préparation : 1.5 h")?.prepTime == 90)
    }

    private func cookTime(_ timeLine: String) -> Int? { parsed(timeLine)?.cookTime }

    private func parsed(_ timeLine: String) -> RecipeWizardView.PrefilledRecipeData? {
        TextRecipeParser.parse("""
        Beef Stew
        \(timeLine)

        Ingredients
        500 g beef
        2 onions

        Method
        1. Brown the beef.
        2. Add the onions and simmer.
        """)
    }
}
