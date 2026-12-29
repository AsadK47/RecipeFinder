import Foundation

enum FractionFormatter {
    static func toFraction(_ value: Double) -> String? {
        guard value.isFinite else { return nil }
        let tolerance = 0.001
        let whole = Int(value)
        let decimal = value - Double(whole)
        
        let fractions: [(Double, String)] = [
            (0.125, "⅛"), (1.0 / 6.0, "⅙"), (0.25, "¼"), (0.333, "⅓"), (0.375, "⅜"),
            (0.5, "½"), (0.625, "⅝"), (0.666, "⅔"), (0.75, "¾"), (5.0 / 6.0, "⅚"), (0.875, "⅞")
        ]
        
        for (decimalValue, fractionSymbol) in fractions {
            if abs(decimal - decimalValue) < tolerance {
                if whole == 0 {
                    return fractionSymbol
                } else {
                    return "\(whole)\(fractionSymbol)"
                }
            }
        }
        
        return nil
    }

    static func format(_ value: Double) -> String {
        guard value.isFinite else { return "0" }
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        }
        if let fraction = toFraction(value) {
            return fraction
        }
        // No glyph for it, and not in `toFraction`: after a whole number "11/16" would read as eleven sixteenths.
        if value == 0.0625 { return "1/16" }
        // Two decimals would show "0". Under a millionth there's no amount worth showing.
        if value >= 0.000001, value < 0.01 {
            return value.formatted(.number.precision(.significantDigits(1...2)).grouping(.never).locale(amountLocale))
        }
        return value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(amountLocale))
    }

    /// "250.5", "0.004": up to `digits` decimals, Latin digits, a point, no grouping, never "1e-07" — the editor's
    /// fallback when `format`'s text wouldn't read back as the same amount.
    static func decimal(_ value: Double, digits: Int = 6) -> String {
        guard value.isFinite else { return "0" }
        return value.formatted(.number.precision(.fractionLength(0...digits)).grouping(.never).locale(amountLocale))
    }

    /// "1250.5": Latin digits, a point, no grouping on every device (SHIP_BAR F10). The editor parses this text back
    /// on save, and a grouping comma ("1,250.3") read as a decimal comma lost the amount. en_DE's "1250,3" would parse
    /// back, but the English line around it shouldn't change with the region.
    /// `BritishDate.locale`'s value; spelled here because the share extension builds this file without BritishDate.
    private static let amountLocale = Locale(identifier: "en_GB")
}

/// Web and JSON-LD text writes "1⁄2" with U+2044 and dashes as U+2010/U+2011/U+2012/U+2212 (or their small and
/// full-width forms): read them as "/" and "-". A superscript fraction flattened to text ("1¹⁄₂" → "11⁄2") puts the
/// whole number right against a one-digit numerator: split it ("1 1/2"), or "11/2" reads as 5½.
/// `&nbsp;` decodes to U+00A0; typeset pages also use thin, narrow and other fixed-width spaces (U+2000–U+200A,
/// U+202F, U+205F, U+3000): read them all as a space, or "1\u{00A0}½ hours" slips past the parsers' `[ \t]` gaps.
/// Arabic-Indic, Persian and full-width digits read as ASCII ("٣٠ minutes" → "30 minutes").
/// Shared by step timers, recipe times and ingredient amounts so all three read a number the same way.
enum NumberText {
    private static let unusualScalars: Set<Unicode.Scalar> = [
        "\u{2044}", "\u{2010}", "\u{2011}", "\u{2012}", "\u{2212}", "\u{FE63}", "\u{FF0D}",
        "\u{00A0}", "\u{2000}", "\u{2001}", "\u{2002}", "\u{2003}", "\u{2004}", "\u{2005}", "\u{2006}", "\u{2007}",
        "\u{2008}", "\u{2009}", "\u{200A}", "\u{202F}", "\u{205F}", "\u{3000}"
    ]

    /// The one table of unicode fraction glyphs: timers, recipe times and ingredient amounts all read a glyph from it.
    static let fractions: [(glyph: Character, top: Int, bottom: Int)] = [
        ("¼", 1, 4), ("½", 1, 2), ("¾", 3, 4), ("⅓", 1, 3), ("⅔", 2, 3), ("⅛", 1, 8), ("⅜", 3, 8), ("⅝", 5, 8),
        ("⅞", 7, 8), ("⅕", 1, 5), ("⅖", 2, 5), ("⅗", 3, 5), ("⅘", 4, 5), ("⅙", 1, 6), ("⅚", 5, 6)
    ]
    /// Each glyph as a value: "½" → 0.5.
    static let fractionValues: [Character: Double] = Dictionary(
        uniqueKeysWithValues: fractions.map { ($0.glyph, Double($0.top) / Double($0.bottom)) }
    )
    /// Every glyph, for a regex character class or a `contains` check.
    static let fractionGlyphString = String(fractions.map(\.glyph))
    static let fractionGlyphs = Set(fractionGlyphString)

    /// "About" in the other languages an import reads: "ca. 30 Min.", "environ 200 g", "cerca de 40 minutos". For a regex.
    static let foreignAbout = #"(?:(?:ca|circa|etwa|ungefähr|environ|env|aprox|aproximadamente|unos|unas|cerca[ \t]+de)\b\.?)"#
    /// "About", "approx." or "~" before an ingredient's amount; only a regex that finds the amount beside it may drop it.
    static let about = #"(?<![\p{L}\d])(?:(?:about|approximately|approx|roughly|around)\b\.?|[~≈]|"# + foreignAbout + ")"

    /// A dash between a digit and a glyph joins a mixed number ("1-½" → "1½"): a glyph is below any whole number,
    /// so it is never a range. The one dash rule for timers, recipe times and ingredient amounts. `acrossSpaces` also
    /// joins "1 – ½": only for a field that is one duration (a recipe time) — in step or ingredient text a spaced dash
    /// is punctuation ("gas mark 4 – ½ hour", "3 – ½ cup milk"). Never across a line break.
    /// Run after `plain`, which folds the other hyphens to "-".
    static func joiningDashedFractions(_ text: String, acrossSpaces: Bool = false) -> String {
        guard text.contains(where: fractionGlyphs.contains) else { return text }
        let glyphs = String(fractionGlyphs.sorted())
        let gap = acrossSpaces ? "[ \\t]*" : ""
        return text.replacingOccurrences(of: "(\\d)\(gap)[-–—]\(gap)(?=[\(glyphs)])", with: "$1",
                                         options: .regularExpression)
    }

    /// A comma between two numbers written with no space after it, which `joiningTimeCommas` would read as one amount:
    /// after an oven setting ("gas mark 4,2 hours", "180,120 minutes"; "gas 1,5 hours" is a low flame for 1.5 hours),
    /// before a single unit ("Prep 5,1 hour cook"), and from 20 hours up any decimal but ",0", ",5" and quarters
    /// ("Prep 30,2 hours cook").
    private static let listComma: String = {
        let gasMark = #"\b(?:(?:gas[ \t]*+)?mark[ \t]*+(?:\d[ \t]*+[-–—/][ \t]*+)?\d{1,2}|gas[ \t]*+[2-9])(?=,\d)"#
        let ovenDegrees = #"(?:[1-4]\d[05]|500)(?=,[1-3]\d\d(?!,?\d))"#
        let singleUnit = #"\d{1,2}(?=,1\s*(?:hour|hr)\b)"#
        let manyHours = #"[2-9]\d(?=,[1-46-9]\s*(?:(?:[-–—]|to\b|or\b)\s*[\d.,]+\s*)?h)"#
        return "(?:" + gasMark + #"|(?<![\d.,])(?:"# + ovenDegrees + "|" + singleUnit + "|" + manyHours + ")),"
    }()

    /// A comma inside a time's amount: thousands go ("1,440 minutes" → "1440 minutes"), a decimal comma becomes a point
    /// ("1,5 hours" → "1.5 hours"). Two decimals count only as quarters of an hour ("1,25 hours", "1,25-1,5
    /// hours"), because "steps 4,25 minutes" is two numbers; so is a run ("1,2,3"). A `listComma` gets the space it lacks.
    /// For times only: ingredient amounts also weigh the unit (`IngredientLineParser.joiningThousands`).
    static func joiningTimeCommas(_ text: String) -> String {
        // Most steps have commas but none inside a number: skip the slower rewriting.
        guard text.contains(","), text.range(of: #"\d,\d"#, options: .regularExpression) != nil else { return text }
        return text
            .replacingOccurrences(of: listComma, with: "$0 ", options: [.regularExpression, .caseInsensitive])
            .replacing(/(^|[^\d.,])([1-9]\d{0,2}(?:,\d{3})+)(?!,?\d)/) { match in
                "\(match.output.1)\(match.output.2.filter { $0 != "," })"
            }
            .replacing(/(^|[^\d.,])(\d{1,2}),(\d|(?:25|50|75)(?=\s*(?:(?:[-–—]|to\b|or\b)\s*[\d.,]+\s*)?[hH]))(?!,?\d)/) { match in
                "\(match.output.1)\(match.output.2).\(match.output.3)"
            }
    }

    /// Arabic-Indic, Persian and full-width digits (plus full-width ASCII such as "ｇ", "／", "（" and the ideographic
    /// space) as plain ASCII, so amounts, step numbers and servings parse whatever script the recipe is written in.
    static func asciiDigits(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: { asciiEquivalent(of: $0) != nil }) else { return text }
        var scalars = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            scalars.append(asciiEquivalent(of: scalar) ?? scalar)
        }
        return String(scalars)
    }

    private static func asciiEquivalent(of scalar: Unicode.Scalar) -> Unicode.Scalar? {
        if scalar.isASCII { return nil }
        switch scalar.value {
        case 0xFF01...0xFF5E: return Unicode.Scalar(scalar.value - 0xFEE0)  // full-width ASCII forms
        case 0x3000: return " "                                             // ideographic space
        case 0x066B: return "."                                             // Arabic decimal separator "١٫٥"
        default: break
        }
        guard scalar.properties.numericType == .decimal, let value = scalar.properties.numericValue,
              (0...9).contains(value) else { return nil }
        return Unicode.Scalar(UInt32(48 + Int(value)))
    }

    static func plain(_ text: String) -> String {
        let text = asciiDigits(text)
        // Most text has none of these; skip the regex work (cards parse times hundreds of times per rebuild).
        guard text.unicodeScalars.contains(where: { unusualScalars.contains($0) }) else { return text }
        return text
            .replacingOccurrences(of: "(\\d)([1-9])\u{2044}([2-9])(?!\\d)", with: "$1 $2/$3", options: .regularExpression)
            .replacingOccurrences(of: "\u{2044}", with: "/")
            .replacingOccurrences(of: "[\u{2010}\u{2011}\u{2012}\u{2212}\u{FE63}\u{FF0D}]", with: "-",
                                  options: .regularExpression)
            .replacingOccurrences(of: "[\u{00A0}\u{2000}-\u{200A}\u{202F}\u{205F}\u{3000}]", with: " ",
                                  options: .regularExpression)
    }
}

enum TimeExtractor {
    /// The longest time one amount gives, about 694 days; a range written high to low adds its amounts up
    /// (`unitRangeMinutes`) and can pass it. A step past it gets no timer (`CookingPlan.timerMinutes(in:)`).
    static let maxMinutes = 1_000_000.0

    /// The longest text read as a time (the longest bundled one is 11 bytes). A shared recipe file can hold megabytes
    /// here, and `upperBoundOfUnitRange` reads each part of a range inside the last, so an endless one fills the stack.
    static let maxTextBytes = 200

    /// Fraction glyphs as values. A glyph is always a fraction (it can't mean "or"), so it skips the slash rule below.
    private static let vulgarFractions = NumberText.fractionValues

    /// ½, ⅓, ⅔, ¼, ¾ — the fractions a recipe time is written in; nil for anything else.
    private static func timeFraction(top: Substring, bottom: Substring) -> Double? {
        let allowed: Set<String> = ["1/2", "1/3", "2/3", "1/4", "3/4"]
        guard allowed.contains("\(top)/\(bottom)"), let top = Double(top), let bottom = Double(bottom) else { return nil }
        return top / bottom
    }

    /// Two durations joined by a dash or "to": a right side at least as long is the range's upper bound ("45 minutes
    /// to 1 hour" → 60); a shorter one is more time ("25 min - 15 min" → 40, "1 hr - 30 min" → 90) — over-reading is
    /// safer for a timer or Quick meals than under-reading. Shared with labels (`RecipeParser.rangeMinutes`) when the range
    /// ends the phrase; with words after it ("15 min rest") a label keeps its left side and a bare time adds the step.
    static func unitRangeMinutes(_ left: Int, _ right: Int) -> Int { right >= left ? right : left + right }

    /// "45 minutes to 1 hour", "1 hr – 1 hr 15 min": a range whose left side carries its own unit, read by
    /// `unitRangeMinutes`. Nil when the text isn't one: the right side must start with an hour/minute amount
    /// ("25 minutes - 200C" is a temperature). The left side may end in the bare minutes of an hour amount ("1 hr 30 -
    /// 2 hrs", "1h30-2h"); then a shorter right side is nil — the scanner reads "1 hr 30 - 45 min" as 1 hr 30–45 min.
    private static func upperBoundOfUnitRange(in text: String) -> Int? {
        guard text.contains(" to ") || text.contains(where: { "-–—".contains($0) }),
              let match = text.firstMatch(
                of: /^(.*?[0-9][^a-z\n]*(?:h[a-z]*\.?[ \t]*[0-9.]+|[a-z]+\.?))\s*(?:\bto\b|[-–—])\s*([0-9.]+\s*[hm].*)$/)
        else { return nil }
        let lower = extractMinutes(from: String(match.output.1)), upper = extractMinutes(from: String(match.output.2))
        if upper >= lower { return upper }
        let leftEndsInUnit = match.output.1.last.map { $0.isLetter || $0 == "." } ?? false
        return leftEndsInUnit ? unitRangeMinutes(lower, upper) : nil
    }

    /// Sums hours and minutes in a free-form duration ("1 hr 30 min" → 90, "1.5 hours" → 90, "1 1/2 hours" → 90);
    /// bare number = minutes; unparseable, or longer than `maxTextBytes`, = 0.
    static func extractMinutes(from timeString: String) -> Int {
        guard timeString.utf8.count <= maxTextBytes else { return 0 }
        let plain = NumberText.joiningTimeCommas(NumberText.plain(timeString.lowercased()))
        var text = NumberText.joiningDashedFractions(plain, acrossSpaces: true)
        if text.contains(where: { vulgarFractions[$0] != nil }) {
            // "1½" and "1 ½" are one amount (dashes joined above); then a lone "½".
            text = text.replacing(/(\d+)\s*([¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚])/) { match in
                guard let whole = Double(match.output.1), let glyph = match.output.2.first,
                      let part = vulgarFractions[glyph] else { return String(match.output.0) }
                return String(whole + part)
            }
            text = text.map { character in vulgarFractions[character].map { " \($0) " } ?? String(character) }.joined()
        }
        // Fractions as decimals: a mixed number ("1 1/2", US "1-1/2") is one amount, then a lone "3/4" → 0.75. Without
        // this the scanner reads "1 1/2 hours" as 1 + 1 + 2 hours. Only halves, thirds and quarters are time fractions;
        // any other "a/b" is a slash for "or" ("10/12 minutes", "6/8 hours") and reads as the range a-b.
        if text.contains("/") {
            text = text.replacing(/(^|[^\d.\/])(\d+)[\s-]+(\d+)\/(\d+)/) { match in
                guard let whole = Double(match.output.2),
                      let part = timeFraction(top: match.output.3, bottom: match.output.4) else { return String(match.output.0) }
                return "\(match.output.1)\(whole + part)"
            }
            text = text.replacing(/(\d+)\/(\d+)/) { match in
                timeFraction(top: match.output.1, bottom: match.output.2).map { String($0) }
                    ?? "\(match.output.1)-\(match.output.2)"
            }
        }
        // A clock-style "1:30" (or "1:30:00", "1:30 hours", "1:30 horas") is hours and minutes; its unit word goes with
        // it so the scanner can't scale it again. Followed by a minute word ("10:00 min") it is minutes and seconds.
        if text.contains(":") {
            text = text.replacing(/(^|[^\d.])(\d{1,3}):([0-5]\d)(?::[0-5]\d)?(?:\s*([hm][a-z]*))?/) { match in
                guard let first = Int(match.output.2), let second = Int(match.output.3) else { return String(match.output.0) }
                let minutes = match.output.4?.first == "m" ? Double(first) + Double(second) / 60 : Double(first * 60 + second)
                return "\(match.output.1)\(minutes)"
            }
        }
        // "between 20 and 30 min" is "20 to 30 min"; a plain "and" stays a sum ("1 hour and 30 minutes").
        if text.contains("between") {
            text = text.replacing(/between\s+([0-9.][^\n]*?)\s+and\s+(?=[0-9.])/) { "\($0.output.1) to " }
        }
        if let upper = upperBoundOfUnitRange(in: text) { return upper }
        // "20 to 30 min" is a range like "20-30 min".
        if text.contains(" to ") {
            text = text.replacing(/([0-9.]+)\s+to\s+(?=[0-9.])/) { "\($0.output.1)-" }
        }
        // Collapse a numeric range to its upper bound ("20-30 min" → "30 min") so the hyphen isn't scanned as a negative sign.
        // The Regex is slow and cards, Today and discovery parse hundreds of times per rebuild, so only run it when
        // there's a dash to collapse. (No MemoCache: this file is also built into the share extension.)
        let normalized = text.contains(where: { "-–—".contains($0) })
            ? text.replacing(/([0-9.]+)\s*[-–—]\s*([0-9.]+)/) { String($0.output.2) }
            : text

        let scanner = Scanner(string: normalized)
        scanner.charactersToBeSkipped = .whitespaces

        var totalMinutes = 0.0

        while !scanner.isAtEnd {
            guard let number = scanner.scanDouble() else {
                _ = scanner.scanCharacter()
                continue
            }
            let unit = scanner.scanCharacters(from: .letters) ?? ""
            // Hours scale up; minutes and bare/unknown units count as minutes.
            totalMinutes += unit.hasPrefix("h") ? number * 60 : number
        }

        // Both ends are checked before Int(), which traps on a number past its range (garbage/OCR). Not-a-number (two
        // enormous opposite amounts) fails `> 0` too.
        guard totalMinutes > 0 else { return 0 }
        return Int(min(totalMinutes.rounded(), maxMinutes))
    }
}

/// The app's two duration formats, so every time label and countdown reads the same.
enum DurationFormatter {
    /// `.long` spells out minutes under an hour ("45 minutes"); `.short` fits compact lines ("45 min").
    enum Style: Sendable { case long, short }

    /// "45 minutes" (or "45 min" when `.short`) under an hour, then "1 hr" / "9 hr 45 min" ("585 minutes" is unreadable).
    static func label(minutes total: Int, style: Style = .long) -> String {
        guard total >= 60 else { return style == .short ? "\(total) min" : "\(total) minutes" }
        let hours = total / 60, minutes = total % 60
        return minutes == 0 ? "\(hours) hr" : "\(hours) hr \(minutes) min"
    }

    static func hours(of total: Int) -> Int { total / 60 }
    static func minutes(of total: Int) -> Int { total % 60 }

    /// New total after picking an hour count, keeping the minutes.
    static func total(_ total: Int, settingHours hours: Int) -> Int { hours * 60 + minutes(of: total) }

    /// New total after picking a minute count, keeping the hours.
    static func total(_ total: Int, settingMinutes minutes: Int) -> Int { hours(of: total) * 60 + minutes }

    /// 0, 5 … 55, plus the current minutes when an import gave an odd value (e.g. 7), so the picker can show it.
    static func minuteChoices(including total: Int) -> [Int] {
        let steps = Array(stride(from: 0, through: 55, by: 5))
        let current = minutes(of: total)
        return steps.contains(current) ? steps : (steps + [current]).sorted()
    }

    /// Countdown clock: "12:00", "0:45", "1:05:00" — minutes and seconds, hours only when there are some.
    static func clock(seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600, minutes = (s % 3600) / 60, secs = s % 60
        let tail = String(format: "%02d", secs)
        return hours > 0 ? "\(hours):\(String(format: "%02d", minutes)):\(tail)" : "\(minutes):\(tail)"
    }
}
