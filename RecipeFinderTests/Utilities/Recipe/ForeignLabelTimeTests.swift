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

    @Test("A clock after the label is hours and minutes", arguments: [
        ("Kochzeit: 1:30 Std.", 90), ("Kochzeit: 1:30 Stunden", 90), ("Cuisson : 1:30 h", 90), ("Cottura: 0:45", 45),
        ("Kochzeit: 1:30", 90), ("Kochzeit: 1:30-2:00 Std.", 120), ("Kochzeit: 1:30 bis 2 Std.", 120),
        ("Kochzeit: 1:30\nStunden", 90), ("Kochzeit: 45:00 Min.", 45),
    ])
    func clockReadsWhole(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A time of day is no cook time in hours", arguments: [
        ("Zubereitung 18:00 Uhr\nKochzeit: 18:00", 18), ("Kochzeit: 1:30 Uhr", 1), ("Kochzeit: 1:300", 1),
    ])
    func timeOfDayIsNoClock(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("Two digits after a comma are the hour's minutes, unless they are a quarter", arguments: [
        ("Cottura: 1,30 ore", 90), ("Cottura: 1,30-2 ore", 120), ("Cottura: 1-1,30 ore", 90),
        ("Cottura: 1,30-1,45 ore", 105), ("Cottura: 1,25 ore", 75), ("Kochzeit: 20,30 Stunden", 20),
    ])
    func commaReadsAsClock(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("\"Or\" between two amounts reads the longer one", arguments: [
        ("Kochzeit: 1 oder 2 Stunden", 120), ("Cuisson : 1 ou 2 heures", 120), ("Cottura: 2 o 3 ore", 180),
    ])
    func orReadsUpperBound(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("\"And\" joins the minutes to the hour", arguments: [
        ("Kochzeit: 1 Std. und 30 Min.", 90), ("Kochzeit: 1 Stunde und 30 Minuten", 90),
        ("Cuisson : 1 heure et 15 minutes", 75), ("Cottura: 1 ora e 30", 90), ("Cocción: 1 hora y 20 minutos", 80),
        ("Kochzeit: 1 Std. und 10-15 Min.", 70),
    ])
    func andJoinsMinutes(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("\"And\" before anything but minutes ends the time", arguments: [
        ("Kochzeit: 1 Stunde und 2 Zwiebeln", 60), ("Backzeit: 1 Std. und 50 Grad", 60),
        ("Cuisson : 1 h et 4 personnes", 60),
    ])
    func andBeforeOtherWordsStaysOut(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A range with a unit on each side reads its upper bound", arguments: [
        ("Kochzeit: 45 Min. bis 1 Std.", 60), ("Cuisson : 1h30 à 2h", 120), ("Kochzeit: 45 Min. - 1 Std.", 60),
        ("Kochzeit: 1 Std. bis 1 Std. 30 Min.", 90), ("Cottura: 50 minuti a 1 ora", 60),
        ("Cuisson : 45 min à 1 h à feu doux", 60),
    ])
    func unitRangeReadsUpperBound(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A second time that is no upper bound stays out", arguments: [
        ("Kochzeit: 1 Std. - 30 Min. Ruhezeit", 60), ("Kochzeit: 30 Min. - 1 Std. Ruhezeit", 30),
        ("Cuisson : 1 h à 180 °C", 60), ("Cuisson : 30 min ou 1 h au bain-marie", 30),
    ])
    func otherSecondTimeStaysOut(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("\"About\" before the amount is skipped", arguments: [
        ("Kochzeit: ca. 30 Min.", 30), ("Kochzeit ca. 1-2 Stunden", 120), ("Kochzeit: etwa 45 Minuten", 45),
        ("Cuisson : environ 1 h 15", 75), ("Cottura: circa 2 ore", 120), ("Cocción: unos 20 minutos", 20),
        ("Cozimento: cerca de 40 minutos", 40), ("Cocción: aprox. 1 hora", 60),
    ])
    func aboutIsSkipped(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A resting time after the cook time stays out", arguments: [
        ("Cuisson : 1 heure et 30 minutes de repos", 60), ("Kochzeit: 1 Std. und 30 Min. Ruhezeit", 60),
        ("Cottura: 1 ora e 30 minuti di riposo", 60), ("Cocción: 1 hora y 30 minutos de reposo", 60),
        ("Kochzeit: 30 Min. - 1 Std. (Ruhezeit)", 30), ("Cuisson : 20 min - 2 h, repos compris", 20),
        ("Cocción: 5 minutos a 1 hora de reposo", 5),
        ("Cottura: 1 ora e 30 minuti di lievitazione", 60), ("Kochzeit: 1 Std. und 30 Min. Kühlzeit", 60),
    ])
    func restingTimeStaysOut(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("Words after the time that aren't about resting leave it whole", arguments: [
        ("Cottura: 3 ore e 30 minuti a fuoco lento", 210), ("Cuisson : 1 h et 15 min à 180 °C", 75),
        ("Kochzeit: 45 Min. - 1 Std. (je nach Größe)", 60), ("Kochzeit: 45 Min. - 1 Std., abgedeckt", 60),
        ("Cuisson : 1 h et 30 min, repos : 2 h", 90), ("Kochzeit: ca. 30 Min. Ruhezeit: ca. 1 Std.", 30),
        ("Kochzeit: 45 Min. bis 1 Std., Ruhezeit: 30 Min.", 60),
    ])
    func otherWordsLeaveTimeWhole(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("\"About\" before anything but a labelled time doesn't hide the real one", arguments: [
        ("Cuisson : environ 200 g de riz\nCuisson : 20 min", 20), ("Backzeit: ca. 180 °C\nBackzeit: 45 Min.", 45),
        ("Tras la cocción unos 10 minutos de reposo.\nCocción: 40 min", 40),
        ("Cuisson : environ 2 heures avant, sortez le beurre.\nCuisson : 15 min", 15),
    ])
    func aboutNeedsALabelledTime(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("From 9:00 up a clock is a time of day, with or without a unit", arguments: [
        ("Cuisson : 18:00 h", 18), ("Kochzeit: 8:30 - 9:00 Uhr", 8), ("Kochzeit: 1:30-2:00", 120),
        ("Kochzeit: 1:30 bis 2:00", 120), ("Kochzeit: 1:30 h", 90),
    ])
    func clockNeedsToBeADuration(line: String, minutes: Int) {
        #expect(cookTime(line) == minutes)
    }

    @Test("A step that opens with a label and \"about\" stays a step", arguments: [
        "Cuisson : environ 20 minutes à feu doux, en remuant souvent.",
        "Backzeit ca. 45 Min. bei 180 °C, dann abkühlen lassen.",
        "Zubereitung: Etwa 2 Liter Wasser aufkochen.",
    ])
    func aboutSentenceIsAStep(step: String) {
        let recipe = TextRecipeParser.parse("Rindereintopf\n500 g Rindfleisch\n200 ml Wasser\n\(step)")
        #expect(recipe?.instructions == [step])
    }

    @Test func aboutTimeIsNoStep() {
        let recipe = TextRecipeParser.parse("""
        Rindereintopf
        Kochzeit: ca. 30 Min.
        500 g Rindfleisch
        200 ml Wasser
        Das Fleisch anbraten.
        """)
        #expect(recipe?.instructions == ["Das Fleisch anbraten."])
        #expect(recipe?.cookTime == 30)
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
