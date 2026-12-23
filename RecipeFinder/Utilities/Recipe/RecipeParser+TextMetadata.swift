import Foundation

/// Free-text heuristics for `RecipeParser` (name, description, times, servings, difficulty) used when no structured data is available.
extension RecipeParser {

    static func extractRecipeName(from html: String, text: String) -> String? {
        if let titleMatch = html.range(of: "<title[^>]*>([^<]+)</title>", options: .regularExpression) {
            var title = String(html[titleMatch])
            title = title.replacingOccurrences(of: "<title[^>]*>", with: "", options: .regularExpression)
            title = title.replacingOccurrences(of: "</title>", with: "")
            title = title.trimmed

            let suffixes = [" - Recipe", " Recipe", " | RecipeName", " - Cooking", " | Food"]
            for suffix in suffixes {
                if title.hasSuffix(suffix) {
                    title = String(title.dropLast(suffix.count))
                }
            }

            // Titles are usually "Recipe Name <sep> Site Name" — keep the first segment; most-specific separators first.
            for separator in [" | ", " – ", " — ", " • ", " - "] {
                if let range = title.range(of: separator) {
                    let candidate = title[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
                    if candidate.count >= 3 {
                        title = candidate
                        break
                    }
                }
            }

            if !title.isEmpty && title.count < 100 {
                return title
            }
        }

        if let h1Match = html.range(of: "<h1[^>]*>([^<]+)</h1>", options: .regularExpression) {
            var h1 = String(html[h1Match])
            h1 = h1.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            h1 = h1.trimmed

            if !h1.isEmpty && h1.count < 100 {
                return h1
            }
        }

        if let firstLine = text.components(separatedBy: .newlines).first(where: { !$0.isEmpty && $0.count < 100 }) {
            return firstLine
        }

        return nil
    }

    static func extractDescription(from text: String, lines: [String]) -> String? {
        var descriptionLines: [String] = []

        for (index, line) in lines.enumerated() {
            if index == 0 { continue }

            if line.lowercased().contains("ingredient") || isIngredientLine(line) {
                break
            }

            if line.count > 30 && line.count < 300 && !line.hasPrefix("-") && !line.hasPrefix("•") {
                descriptionLines.append(line)
            }

            if descriptionLines.count >= 3 { break }
        }

        if !descriptionLines.isEmpty {
            return descriptionLines.joined(separator: " ").trimmed
        }

        return nil
    }

    enum TimeType {
        case prep
        case cook
        case total
    }

    /// What may follow a time's first number on the same line: a range's upper bound ("-30", " to 30") or a clock's
    /// minutes (":30", ":30:00"). [ \t] only, so a bullet "- 2 onions" under "Prep 10" is not a range; spaces round "to"
    /// because `TimeExtractor` reads " to " as a range.
    /// The upper bound may end in a fraction ("1 - 1 1/2 hours", "1 - 1½ hrs") or be one ("½ to ¾ hour", "1/2 - 3/4
    /// hour") when a time unit follows it, so "Prep 5-10 1/2 cup" stays 10. That unit word ends as
    /// `unitEnd(wordBreak:)` says.
    static func rangeOrClockTail(wordBreak: Bool) -> String {
        let unit = #"(?=[ \t]*(?:(?:"# + hoursUnitPattern + "|" + minutesUnitPattern + ")" + unitEnd(wordBreak: wordBreak)
            + #"|[hm]\b))"#
        // A bare fraction ends a range only after an amount that isn't a mixed number: "2 1/2 - 3/4 hours" is no 45.
        let bareUpperBound = #"(?<!\d[ \t-]\d/\d)"# + rangeJoiner + bareTimeFraction + unit + "|"
        return "(?:" + bareUpperBound + rangeJoiner + #"(?:\d+(?:\.\d+)?(?:"# + fractionPart + unit
            + #"|(?![\d/⁄]|\.\d))|"# + fractionGlyphClass + unit + ")" + #"|:[0-5]\d(?::[0-5]\d)?(?!\d))?"#
    }

    /// The dash or " to " between a range's two amounts in `rangeOrClockTail`.
    static let rangeJoiner = #"(?:[ \t]*[-–—][ \t]*| +to +)"#

    /// A whole number's fraction: " 1/2", "-1/2", "½", " ½" (`TimeExtractor` joins each to the whole number).
    static let fractionPart = #"(?:[ \t-]+\d/\d(?!\d)|[ \t-]*"# + fractionGlyphClass + ")"

    /// Any unicode fraction glyph `NumberText.fractions` reads ("½", "⅕", "⅚"), as a regex character class.
    static let fractionGlyphClass = "[" + NumberText.fractionGlyphString + "]"

    /// A fraction standing alone as a time amount ("3/4 hour"): only halves, thirds and quarters, as `TimeExtractor`
    /// reads them — any other "a/b" ("6/8 hours") is a slash for "or".
    static let bareTimeFraction = #"(?:1/[234]|2/3|3/4)(?!\d)"#

    /// A time amount: "20", "1.5", "1 1/2", "1-1/2", "1½", "½", "3/4" (tried first, or "3/4" stops at "3").
    static let timeAmountPattern = "(?:" + bareTimeFraction + #"|\d+(?:\.\d+)?"# + fractionPart + "?|"
        + fractionGlyphClass + ")"

    /// A second duration after a dash or "to" when the first carries its own unit ("45 minutes to 1 hour", "1 hr - 1 hr
    /// 15 min"): `rangeMinutes` reads the range's upper bound. It needs a time unit ending in a word break, so "25 minutes
    /// - 200C" and "20 minutes - 2 medium onions" stay out, and must end the phrase, so a step's "15 minutes - 2 hours
    /// chilling" or "1 hour - 10 minutes active" keeps the left side; a next label after a space also ends it ("45 minutes
    /// to 1 hour Cook time: 30 minutes", inline `<span>`s kept on one line). [ \t] only, as above. On web text
    /// (`wordBreak: false`) a unit word glued to a digit or the next label also ends it ("1 hourServes 4", "1 hour4
    /// servings"; see `unitEnd`): that glue is where the next tag began. Two glued digits after an hour word are its
    /// minutes ("1hr30"), as in `durationUnit`; a glued step word ("10 minutesActive") is no label, so the step keeps
    /// the left side as with a space.
    static func unitRangeTail(wordBreak: Bool) -> String {
        let end = unitEnd(wordBreak: wordBreak)
        let gluedMinutes = wordBreak ? "" : #"(?:(?<=[a-z])[0-5]\d(?![\d/⁄:]|\.\d))?"#
        let unit = "(?:" + hoursUnitPattern + end + gluedMinutes + "|" + minutesUnitPattern + end + #"|[hm]\b)"#
        let phraseEnd = #"(?=[ \t]*(?:$|[\r\n,.;:()|•·])|"# + nextLabel + ")"
        let gluedEnd = wordBreak ? "" : #"|(?<=[a-z\d])(?=\d|"# + rangeEndLabels + ")"
        return #"(?<rangeTail>[ \t]*(?:[-–—]|to\b)[ \t]*(?<rangeEnd>"# + timeAmountPattern + #"[ \t]*"# + unit
            + trailingMinutes(wordBreak: wordBreak) + ")(?:" + phraseEnd + gluedEnd + "))?"
    }

    /// A next label after a space: it ends a duration as a line end does. With its colon ("… Cook time: 30 minutes",
    /// "… Serves: 4"), or capitalised with its number and no colon ("… Serves 4", OCR "… Cook 30 minutes"); "Rest" /
    /// "Active" with no colon need "time" ("… Active time 5"). Any other word may be a step ("15 minutes - 2 hours
    /// chilling", "… cooking 2 batches", "… prepared 2 ways"), so it ends nothing.
    static let nextLabel = #"[ \t]+(?:(?:"# + gluedLabelWords + #")\p{L}*(?:[ \t]+time)?[ \t]*:|(?-i:(?=[A-Z]))(?:"#
        + bareLabelWords + #"(?:[ \t]+time)?|(?:REST|ACTIVE)[ \t]+time)[ \t]*\d)"#

    /// Whole label words that end a duration with no colon when a number follows ("Serves 4", "Cook 30 min").
    static let bareLabelWords = #"(?:PREP(?:ARATION)?|COOK(?:ING)?|TOTAL|BAKE|SERVES|SERVINGS?|YIELDS?|MAKES)\b"#

    /// `gluedLabelWords` less "REST" / "ACTIVE", which alone are a step ("15 minRest 10 min").
    static let labelWordsNotSteps = gluedLabelWords.split(separator: "|")
        .filter { $0 != "REST" && $0 != "ACTIVE" }.joined(separator: "|")

    /// Section headings flattened HTML glues onto a time ("2 hrsIngredients"): the time ends there.
    static let sectionHeadingWords = "INGREDIENTS|METHOD|INSTRUCTIONS|DIRECTIONS|NUTRITION|NOTES|EQUIPMENT"

    /// What starts the next field when glued on, not a step of this time: a label (`labelWordsNotSteps`), a section
    /// heading, or "ACTIVE" / "REST" with "time" ("2 hrsRest time: 10 min").
    static let rangeEndLabels = "(?:" + labelWordsNotSteps + "|" + sectionHeadingWords
        + #"|(?:REST|ACTIVE)[ \t]*TIME\b)"#

    /// A duration's unit after its amount, shared by web and text labels: a minute word or "m", or an hour word or "h"
    /// that may run into the hour's bare minutes. Those join the span only at the line's end ("1h30", "1 hr 30-45 min",
    /// "1 hr 30 to 45 min", or on web text a next label glued on: "1 hr 30-45 minServes 4") or before a range to hours
    /// ("1 hr 30 - 2 hrs", "1 hr 30 - 2 hrsServes 4"); "h" before a digit has no word break.
    /// "1 hr 4 people", "1 hr 4-6 servings" and "1 hr 30 - 15 min resting" keep 1 hr. Minutes glued to "h" are always
    /// the hour's ("1h30 | Cook time…", "1h30Cook time…" on flattened web text). A unit ends at a word break; on web
    /// text (`wordBreak: false`) a unit word also ends where a capitalised word is glued on (`cleanHTML` turns
    /// "10 minutes</span><span>Yield" into "10 minutesYield"), so "5 mint leaves" and "2 hourglass moulds" stay out.
    static func durationUnit(wordBreak: Bool) -> String {
        let hours = "(?:\(hoursUnitPattern)|h)", minutes = "(?:\(minutesUnitPattern)|m)"
        let lineEnd = #"(?=[ \t]*(?:$|[\r\n|•·])|"# + nextLabel + ")", joiner = #"[ \t]*(?:[-–—]|to\b)[ \t]*"#
        // On web text a range's unit may also end where the next label or a digit is glued on ("30-45 minServes",
        // "30-45 min4 servings", "2 hrsServes").
        let gluedMinutes = wordBreak ? "" : "|" + minutesUnitPattern + #"(?=\d|"# + rangeEndLabels + ")"
        let minutesEnd = "(?:" + minutes + #"\b"# + lineEnd + gluedMinutes + ")"
        let hoursEnd = wordBreak ? #"\b"# : #"(?:\b|(?=\d|"# + rangeEndLabels + "))"
        let rangeHours = "(?:" + hoursUnitPattern + hoursEnd + #"|h\b)"#
        let bareMinutes = #"[ \t]*[0-5]?\d(?![\d/⁄:]|\.\d)(?:"# + joiner + #"[0-5]?\d[ \t]*"# + minutesEnd
            + "|" + lineEnd + "|(?=" + joiner + #"\d+(?:\.\d+)?[ \t]*"# + rangeHours + "))"
            + #"|(?<=h)[0-5]\d(?![\d/⁄:]|\.\d)"#
        let hour = "(?:" + hoursUnitPattern + unitEnd(wordBreak: wordBreak) + #"|h\b|"# + hours + #"(?=\d))"#
        return "(?:" + hour + "(?:" + bareMinutes + ")?|" + minuteUnit(wordBreak: wordBreak) + ")"
    }

    /// An hour's minutes after its unit: " 30 minutes", or glued to an hour word ("1hr30min"). A digit glued to a minute
    /// word is the next value ("1 hr 30-45 min10 mins"), so the time ends there.
    static func trailingMinutes(wordBreak: Bool) -> String {
        "(?:(?:(?=[ \\t])|(?<!" + minutesUnitPattern + #"|m))[ \t]*\d+[ \t]*"#
            + minuteUnit(wordBreak: wordBreak) + ")?"
    }

    /// A minute word or "m"; see `durationUnit(wordBreak:)` for what may follow it.
    static func minuteUnit(wordBreak: Bool) -> String {
        "(?:" + minutesUnitPattern + unitEnd(wordBreak: wordBreak) + #"|m\b)"#
    }

    /// Label words that may follow an all-caps unit glued on by `cleanHTML` (see `unitEnd`).
    static let gluedLabelWords = "PREP|COOK|TOTAL|BAKE|REST|ACTIVE|SERV|YIELD|MAKES|COURSE|CUISINE|CALORIES|DIFFICULTY"

    /// `gluedLabelWords` as a title-case label glued onto an all-caps unit ("1 HOURServes 4").
    static let gluedTitleLabels = gluedLabelWords.split(separator: "|")
        .map { String($0.prefix(1)) + $0.dropFirst().lowercased() }.joined(separator: "|")

    /// Where a unit word ends: a word break, or on web text also a glued digit ("25 mins4 servings") or a lowercase letter
    /// meeting a capital ("minutesYield"); all-caps text glues only a next label, all-caps or title-case ("20 MINUTESCOOK
    /// TIME", seed corpus; "1 HOURServes 4"), so "5 MINT LEAVES" stays out.
    /// A lone "h"/"m" always needs the break ("10 mL" is no time).
    /// `(?-i:)` keeps the case test exact inside the labels' case-insensitive regexes; "MINT" has no such join.
    static func unitEnd(wordBreak: Bool) -> String {
        wordBreak ? #"\b"# : #"(?:\b|(?=\d)|(?-i:(?<=[a-z])(?=[A-Z])|(?<=[A-Z])(?=(?:"# + gluedLabelWords + "|"
            + gluedTitleLabels + "))))"
    }

    /// Minutes of a label's span, from `lower` to the end of `match`. With a `unitRangeTail(wordBreak:)` it is read by
    /// `TimeExtractor.unitRangeMinutes`, the rule bare times share when the range ends the
    /// phrase ("25 min - 15 min" → 40 in both).
    /// The label's regex takes a unit from the next line ("Cook time: 2\nhours"), but `TimeExtractor` reads one only on
    /// the number's own line ("30\nHands-on" stays 30), so a line break in the span becomes a space —
    /// unless the unit word opens a heading ("45\nHour 1: brown the beef").
    static func rangeMinutes(from lower: String.Index, in text: String, match: NSTextCheckingResult) -> Int? {
        guard let whole = Range(match.range, in: text) else { return nil }
        let opensHeading = text[whole.upperBound...].range(of: hourHeadingRest, options: [.regularExpression, .anchored]) != nil
        func minutes(_ range: Range<String.Index>) -> Int {
            TimeExtractor.extractMinutes(from: String(text[range].map { $0.isNewline && !opensHeading ? " " : $0 }))
        }
        guard let tail = Range(match.range(withName: "rangeTail"), in: text),
              let end = Range(match.range(withName: "rangeEnd"), in: text) else {
            return minutes(lower..<whole.upperBound)
        }
        return TimeExtractor.unitRangeMinutes(minutes(lower..<tail.lowerBound), minutes(end))
    }

    /// What follows "Hour" in a plan's heading: "Hour 1: …", "Hour 1 - …", "Hours: …", "Hour-by-hour …". A range such as
    /// "hours 4-6 servings" has no space after its dash.
    static let hourHeadingRest = #"(?:[ \t]*:|[ \t]+\d+[ \t]*(?::|[.–—-][ \t])|-\p{L})"#

    /// The commas inside each number that has a time unit after it ("1,440 minutes", "1,25-1,5 hours"), joined by
    /// `NumberText.joiningTimeCommas`, so a label's regex sees the whole number. The unit may be on the
    /// next line, as in a stat box ("1,5\nhours"); an ingredient's "1,500 g" stays as written.
    /// Run after `NumberText.plain`.
    static func joiningCommasBeforeTimeUnits(_ text: String, wordBreak: Bool) -> String {
        guard text.contains(",") else { return text }
        let amount = #"\d+(?:[.,]\d+)*"#
        let pattern = #"(?<![\d.,])"# + amount + "(?:(?:" + rangeJoiner + #"|[ \t]+and[ \t]+)"# + amount + #")?\s*(?:(?:"#
            + hoursUnitPattern + "|" + minutesUnitPattern + ")" + unitEnd(wordBreak: wordBreak) + #"|[hm]\b)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return text }
        // One forward pass: replacing in place moves the rest of the page once per time.
        var joined = "", copied = text.startIndex
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let span = Range(match.range, in: text), text[span].contains(",") else { continue }
            joined += text[copied..<span.lowerBound]
            joined += NumberText.joiningTimeCommas(String(text[span]))
            copied = span.upperBound
        }
        joined += text[copied...]
        return joined
    }

    /// "1:30", "01:30:00".
    static let clockPattern = #"\d{1,3}:[0-5]\d(?::[0-5]\d)?(?!\d)"#

    /// A clock's unit, on its line or the next, with nothing but a bracket or punctuation after it: "1:30\nhours" has
    /// one; "1:30\nMin. temperature" and a video chapter's "05:30 Hour-long braise" don't.
    static let clockUnit = #"\s*(?:"# + hoursUnitPattern + "|" + minutesUnitPattern + #"|[hm])\b"# + timeEnd

    /// Where a time ends its line, or its phrase. No colon: "Minutes: 90" is a label.
    private static let timeEnd = #"(?=\.?[ \t]*(?:$|[\r\n,;()|•·]))"#

    /// A stat box with the hour, its unit and the minutes on lines of their own ("1\nhour\n30\nminutes"). The minutes
    /// must be under 60 and end their line, so the next line's "30 minutes resting" stays out.
    private static let splitDuration = #"\d{1,3}[ \t]*[\r\n]\s*"# + hoursUnitPattern + #"\b\.?[ \t]*[\r\n]\s*[0-5]?\d\s*"#
        + minutesUnitPattern + #"\b"# + timeEnd

    /// Minutes after a "Prep time" / "Cook time" / "Total time" label. The regex finds the whole duration ("1 hour 30
    /// minutes", "20 to 30 min", "1 1/2 hours", "1:30"); `TimeExtractor` reads it, as for every other recipe time.
    static func extractTime(from text: String, type: TimeType) -> Int? {
        // Tried in this order, as before: "Cook time" wins over a "Bake time" earlier on the page.
        let labels: [String]
        switch type {
        case .prep: labels = ["prep time", "preparation time"]
        case .cook: labels = ["cook time", "cooking time", "bake time"]
        case .total: labels = ["total time"]
        }
        let unit = "(?:\(minutesUnitPattern)|\(hoursUnitPattern))"
        let amount = timeAmountPattern
        // A clock needs no unit; any other amount does, so "Cook time: 3 steps" stays nil.
        let clock = clockPattern + "(?:" + clockUnit + #"|[ \t]*"# + unit + ")?"
        let duration = amount + rangeOrClockTail(wordBreak: false) + #"\s*"# + durationUnit(wordBreak: false)
            + trailingMinutes(wordBreak: false) + unitRangeTail(wordBreak: false)
        // "between 20 and 30 min" / "between 45 minutes and 1 hour" / "between 1 and 2 h": `TimeExtractor` reads it as
        // "… to …".
        let betweenUnit = "(?:" + unit + unitEnd(wordBreak: false) + #"|[hm]\b)"#
        let between = #"between[ \t]+"# + amount + #"(?:[ \t]*"# + betweenUnit + #")?[ \t]+and[ \t]+"# + amount
            + #"\s*"# + betweenUnit + #"(?:[ \t]*\d+[ \t]*"# + minuteUnit(wordBreak: false) + ")?"
        let source = joiningCommasBeforeTimeUnits(NumberText.plain(text), wordBreak: false)
        for label in labels {
            let pattern = label + #":?\s*("# + [clock, splitDuration, duration, between].joined(separator: "|") + ")"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: source, options: [], range: NSRange(source.startIndex..., in: source)),
                  let span = Range(match.range(at: 1), in: source) else { continue }
            return rangeMinutes(from: span.lowerBound, in: source, match: match)
        }
        return nil
    }

    static func extractServings(from text: String) -> Int? {
        let patterns = [
            "serves:?\\s*([0-9]+)",
            "servings:?\\s*([0-9]+)",
            "yield:?\\s*([0-9]+)\\s*servings",
            "makes:?\\s*([0-9]+)\\s*servings"
        ]

        for pattern in patterns {
            if let range = text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) {
                let match = String(text[range])
                if let valueRange = match.range(of: "[0-9]+", options: .regularExpression),
                   // Implausible yields are rejected so scanning continues with the remaining patterns.
                   let value = plausibleServings(Int(match[valueRange])) {
                    return value
                }
            }
        }

        return nil
    }

    /// The first "Difficulty: …" / "Skill level: …" / line-leading "Level: …" label, read whole by
    /// `Difficulty(parsing:)` so negations and ranges ("Not for beginners", "Medium-hard") survive the import. A label
    /// needs a colon or dash, or a level word straight after it ("Serves 4 Difficulty Easy" from a stat-row table),
    /// so prose ("The difficulty is it's easy", "Difficulty aside, …") and a mid-line "Spice level: hard" read nothing.
    static func extractDifficulty(from text: String) -> String? {
        let label = #"(?:^[ \t]*level|\b(?:difficulty(?:[ \t]+level)?|skill[ \t]+level))\b"#
        let separator = #"(?:[ \t]*[:–—-]|[ \t]+(?=(?:"# + Difficulty.levelWordPattern + #")\b))"#
        let pattern = label + separator + #"[ \t]*([^\n;|]{1,40})"#
        let values = allCaptures(pattern, in: text, options: [.caseInsensitive, .anchorsMatchLines]).map(difficultyValue)
        guard let value = values.first(where: Difficulty.mentionsLevel) else { return nil }
        return Difficulty(parsing: value).rawValue
    }

    /// A label's value ends where the line's next field starts once it has named a level: a quantity ("Easy 2
    /// hard-boiled eggs"), another label ("Easy Spice level: hard", "Easy Prep time: 10 mins") or a word glued on
    /// ("EasyServes 4"). Before its level word nothing cuts, so "3/5 Medium" and "Not too hard: a weeknight dish" stay whole.
    static func difficultyValue(_ raw: String) -> String {
        let nextField = #"[0-9]|[ \t]+\p{L}+(?:[ \t]+(?i:time|level|size))?[ \t]*:|(?<=\p{Ll})(?=\p{Lu})"#
        var searchStart = raw.startIndex
        while let range = raw.range(of: nextField, options: .regularExpression, range: searchStart..<raw.endIndex) {
            let head = String(raw[..<range.lowerBound])
            if Difficulty.mentionsLevel(head) { return head }
            guard range.upperBound < raw.endIndex else { break }
            searchStart = range.isEmpty ? raw.index(after: range.upperBound) : range.upperBound
        }
        return raw
    }
}
