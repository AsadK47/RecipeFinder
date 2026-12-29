import Foundation

/// Parses free-form recipe text (notes, captions, messages) into wizard prefill: S1 splits on loose section headers ("INGREDIENTS 👇", "Method:"), filling any missing section via S2 line classification (quantity/bullet/emoji = ingredient, numbered/imperative = instruction).
enum TextRecipeParser {

    static func parse(_ text: String) -> RecipeWizardView.PrefilledRecipeData? {
        let source = NumberText.asciiDigits(text)
        let cleaned = source
            .components(separatedBy: .newlines)
            .map { RecipeTextCleanup.normalizingKeycapNumber($0.trimmingCharacters(in: .whitespaces)) }
            .map(RecipeTextCleanup.normalizingCircledNumber)
            .filter { !$0.isEmpty && !RecipeTextCleanup.isBoilerplate($0) }
        let (lines, trailingNotes) = RecipeTextCleanup.separatingTrailingSections(cleaned)
        var noteLines = trailingNotes

        guard lines.count >= 3 else { return nil }

        let servings = RecipeParser.plausibleServings(
            firstIntMatch(#"(?:serves|servings?|yield|"# + servingsLabels + #")\s*:?\s*(\d+)"#, in: source)
                ?? firstIntMatch(#"(?<!\d)(\d{1,3})\s*(?:"# + servingsCountWords + ")", in: source)
                ?? firstIntMatch(#"\b(?:für|para|per|pour)\s+(\d{1,3})\s*(?:"# + portionCountWords + ")", in: source))
        // "time" optional so "Prep 20 minutes" resolves; extractMinutes handles hours so "2 hours" → 120, not 2.
        let prepTime = extractMinutes(#"prep(?:aration)?(?:\s*time)?\s*:?\s*"# + timeAmount, in: source)
            ?? foreignMinutes(foreignPrepTime, in: source)
        let cookTime = extractMinutes(#"cook(?:ing)?(?:\s*time)?\s*:?\s*"# + timeAmount, in: source)
            ?? foreignMinutes(foreignCookTime, in: source)

        var ingredients: [String]
        var instructions: [String]

        if let sections = splitBySectionHeaders(lines) {
            ingredients = sections.ingredients
            instructions = mergeInstructionLines(sections.instructions)
            // If only one section was found via headers, fill the other via line classification.
            if ingredients.isEmpty || instructions.isEmpty {
                let classified = classifyLines(lines)
                if ingredients.isEmpty { ingredients = classified.ingredients }
                if instructions.isEmpty { instructions = mergeInstructionLines(classified.instructions) }
            }
        } else {
            (ingredients, instructions) = classifyLines(lines)
            instructions = mergeInstructionLines(instructions)
        }

        // Footnotes move to notes on the raw line first (before markers stripped) so a leading "*" footnote is recognisable.
        noteLines += (ingredients + instructions).filter(isAsideLine).map(stripListMarker)
        ingredients = ingredients.filter { !isAsideLine($0) }.map(stripListMarker).filter { !$0.isEmpty && !isMetadataLine($0) }
        // isMetadataLine NOT applied to instructions: a merged step like "Prep the tin…10 minutes" would be wrongly dropped.
        instructions = instructions.filter { !isAsideLine($0) }.map(stripListMarker).filter { !$0.isEmpty }

        guard !ingredients.isEmpty, !instructions.isEmpty else { return nil }

        return RecipeWizardView.PrefilledRecipeData(
            name: title(from: lines),
            description: nil,
            ingredients: ingredients,
            instructions: instructions,
            prepTime: prepTime,
            cookTime: cookTime,
            servings: servings,
            difficulty: nil,
            notes: noteLines.isEmpty ? nil : noteLines.joined(separator: "\n"),
            category: nil,
            isFavorite: nil,
            imageURL: nil
        )
    }

    // MARK: - Other languages

    /// "Portionen: 4", "Rendimento: 4" — the label comes first.
    private static let servingsLabels = "portionen|porciones|porzioni|porções|raciones|rendimiento|rendimento"
    /// "Pour 6 personnes", "Para 4 personas", "2人分", "لـ ٤ أشخاص" — the count comes first. People, not portions:
    /// "4 porciones de salmón" is an ingredient.
    private static let servingsCountWords = "personnes|personen|personas|persone|pessoas|人分|人前|أشخاص|اشخاص"
    /// "Für 4 Portionen", "Per 4 porzioni" — only after "for", since a bare "4 porciones de salmón" is an amount.
    private static let portionCountWords = "portionen|porciones|porzioni|porções|raciones|portions"
    private static let foreignPrepLabels = "préparation|preparación|preparazione|zubereitungszeit|zubereitung|arbeitszeit|preparo"
    private static let foreignCookLabels = "cuisson|cocción|cottura|kochzeit|backzeit|garzeit|cozimento"

    // MARK: - Title

    private static func title(from lines: [String]) -> String? {
        let candidates = lines.filter { !isSectionHeader($0) && !isMetadataLine($0) }
        guard let first = candidates.first else { return nil }

        var cleaned = stripTrailingBullets(stripLeadingBullets(first))
            .replacingOccurrences(of: #"^(recipe\s*:?\s*)"#, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespaces)
        // "15 minute garlic pasta" is a title, not an amount: a count of minutes/ingredients/steps leads it.
        let isCountedTitle = cleaned.range(of: #"^\d+[\s-]*(minutes?|mins?|hours?|ingredients?|steps?|ways?)\b"#,
                                           options: [.regularExpression, .caseInsensitive]) != nil
        guard cleaned.count <= 80, isCountedTitle || !looksLikeIngredient(cleaned) else { return nil }

        // OCR may split a wrapped ALL-CAPS title across two lines; merge line 2 when both are short, all-caps, digit-free.
        if candidates.count >= 2 {
            let raw2 = candidates[1].trimmingCharacters(in: .whitespaces)
            // `isUppercase`, not `isLetter`: Japanese/Arabic have no case, so every line would look "all caps".
            let isAllCaps1 = cleaned == cleaned.uppercased() && cleaned.contains(where: { $0.isUppercase })
            let isAllCaps2 = raw2 == raw2.uppercased() && raw2.contains(where: { $0.isUppercase })
            let noDigits2 = !raw2.contains(where: { $0.isNumber })
            let combined = cleaned + " " + raw2
            if isAllCaps1 && isAllCaps2 && noDigits2 && raw2.count <= 25 && combined.count <= 70
                && !looksLikeIngredient(raw2) {
                cleaned = combined
            }
        }

        // Convert ALL CAPS cookbook headers to title case so they don't shout at the user.
        if cleaned == cleaned.uppercased() && cleaned.contains(where: { $0.isLetter }) {
            cleaned = cleaned.localizedCapitalized
        }

        return cleaned.trimmingCharacters(in: .whitespaces).isEmpty ? nil : cleaned.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Section-header strategy

    private static func splitBySectionHeaders(_ lines: [String]) -> (ingredients: [String], instructions: [String])? {
        var ingredientLines: [String] = []
        var instructionLines: [String] = []
        var current: Section?
        let hasInstructionHeader = lines.contains { RecipeParser.isHeader($0, in: RecipeParser.instructionHeaderWords) }

        // Indices in `ingredientLines` of group headers kept as "For the sauce:" lines, so they're never mistaken for
        // a step sub-heading below.
        var groupHeaderIndices = Set<Int>()

        for line in lines {
            if RecipeParser.isHeader(line, in: RecipeParser.ingredientSectionHeaderWords) {
                current = .ingredients
                continue
            }
            if RecipeParser.isHeader(line, in: RecipeParser.ingredientSubsectionHeaderWords)
                || (current != .instructions && isIngredientGroupHeader(line)) {
                current = .ingredients
                groupHeaderIndices.insert(ingredientLines.count)
                ingredientLines.append(IngredientSections.headerLine(for: groupTitle(line)))
                continue
            }
            if RecipeParser.isHeader(line, in: RecipeParser.instructionHeaderWords) {
                current = .instructions
                continue
            }
            // No method header: the first real step ends the ingredient list, taking a step sub-heading
            // ("PREPARE THE DOUGH:") just above it along, instead of every step landing in ingredients.
            if current == .ingredients, !hasInstructionHeader, startsInstructions(line) {
                current = .instructions
                if let last = ingredientLines.last, isStepSubheading(last),
                   !groupHeaderIndices.contains(ingredientLines.count - 1) {
                    instructionLines.append(ingredientLines.removeLast())
                }
            }

            switch current {
            case .ingredients: ingredientLines.append(line)
            case .instructions: instructionLines.append(line)
            case nil: break
            }
        }

        let ingredients = droppingEmptyGroups(ingredientLines)
        guard !ingredients.isEmpty || !instructionLines.isEmpty else { return nil }
        return (ingredients, instructionLines)
    }

    /// "For the sauce" in sentence case, whatever the source's capitals, colon or emoji.
    private static func groupTitle(_ line: String) -> String {
        let words = RecipeParser.normalizedHeader(line)
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// Header lines with no ingredient under them (back-to-back or at the end) dropped, so a group never comes out empty.
    private static func droppingEmptyGroups(_ lines: [String]) -> [String] {
        lines.enumerated().compactMap { index, line in
            guard IngredientSections.title(ofHeaderLine: line) != nil else { return line }
            let next = lines.indices.contains(index + 1) ? lines[index + 1] : nil
            return next.map { IngredientSections.title(ofHeaderLine: $0) == nil } == true ? line : nil
        }
    }

    private enum Section {
        case ingredients
        case instructions
    }

    /// Cookbook group headers outside the fixed vocabulary: "FOR THE CHICKEN", "To make the glaze:".
    private static func isIngredientGroupHeader(_ line: String) -> Bool {
        guard line.split(separator: " ").count <= 6 else { return false }
        return line.range(of: #"^(for|to make) the [^\d:.]{2,30}:?$"#, options: [.regularExpression, .caseInsensitive]) != nil
            // "Pour la pâte :", "Für den Teig:", "Para la salsa:", "Per il ripieno:"
            || line.range(of: #"^(pour (la|le|les)|für (den|die|das)|para (el|la|los|las|o|a)|per (il|la|lo|le|i)) [^\d:.,]{2,30}\s*:?$"#,
                          options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// A line that can only be a method step: a numbered step that isn't an amount, or a full sentence with no amount.
    private static func startsInstructions(_ line: String) -> Bool {
        if looksLikeNumberedStep(line) { return !looksLikeIngredient(stripListMarker(line)) }
        let words = line.split(separator: " ").count
        return !looksLikeIngredient(line) && words >= 6 && ".!?".contains(line.last ?? " ")
    }

    /// A short label ending in ":" or in ALL CAPS ("ASSEMBLY:", "PREPARE THE DOUGH:") with no amount in it.
    private static func isStepSubheading(_ line: String) -> Bool {
        guard line.split(separator: " ").count <= 6, !line.contains(where: \.isNumber) else { return false }
        return line.hasSuffix(":") || (line == line.uppercased() && line.contains(where: \.isLetter))
    }

    private static func isSectionHeader(_ line: String) -> Bool {
        RecipeParser.isHeader(line, in: RecipeParser.ingredientHeaderWords + RecipeParser.instructionHeaderWords)
    }

    // MARK: - Line-classification strategy

    private static func classifyLines(_ lines: [String]) -> (ingredients: [String], instructions: [String]) {
        var ingredients: [String] = []
        var instructions: [String] = []
        // Captions sometimes repeat the title on line 2 ("Margaritas\nMargaritas\n…"); skip it so it can't merge into the first real step.
        let normalizedTitle = stripListMarker(lines.first ?? "").lowercased()

        // Skip the title line when classifying.
        let content = lines.dropFirst().filter { !isMetadataLine($0) }
        let stepIndices = numberedStepIndices(in: content)
        for (index, line) in content.enumerated() {
            let stripped = stripListMarker(line)
            guard !stripped.isEmpty else { continue }
            if stripped.lowercased() == normalizedTitle && !looksLikeIngredient(line) { continue }

            // Numbered steps take priority (digit-led, else they'd match looksLikeIngredient); anything non-ingredient defaults to instruction, no verb whitelist.
            if stepIndices.contains(index) {
                instructions.append(line)
            } else if looksLikeIngredient(line) {
                ingredients.append(line)
            } else {
                instructions.append(line)
            }
        }

        return (ingredients, instructions)
    }

    private static func looksLikeIngredient(_ line: String) -> Bool {
        // Quantity-led ("2 cups flour", ".5 kg flour"), bulleted ("- flour"), or emoji-led ("🧄 garlic"). ".5 cm thick" is a wrapped step.
        line.range(of: #"^[-•*]?\s*(\d|\.(?=\d)(?!"# + IngredientLineParser.sizeOrPercentage + #")|["# + RecipeParser.unicodeFractionCharacters + "])", options: .regularExpression) != nil
            || line.range(of: #"^[-•*]\s+\S"#, options: .regularExpression) != nil
            || startsWithBullet(line)
    }

    private static func looksLikeNumberedStep(_ line: String) -> Bool {
        hasStepMarker(line) || startsWithNumberAndCapital(line)
    }

    /// "1. Preheat…", "2) Mix…", "Step 3: …"
    private static func hasStepMarker(_ line: String) -> Bool {
        // `(?!\d)` so a decimal amount ("1.75 tbsp ghee") isn't read as list marker "1.".
        line.range(of: #"^(step\s+\d+|\d+[\.\)](?!\d))\s*"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// OCR drops the period ("1 Preheat oven…"); case-sensitive so "2 cups flour" isn't mistaken for a step.
    private static func startsWithNumberAndCapital(_ line: String) -> Bool {
        line.range(of: #"^\d+\s+[A-Z][a-z]"#, options: .regularExpression) != nil
    }

    /// Which of these lines are numbered steps. "2 Zwiebeln" and "2 Drain" have the same shape, so a number with no
    /// period is a step when its run of rising numbers has a step marker or a sentence in it, or counts 1, 2, 3… below
    /// an amount ("200 g rice"); 1, 2 is enough when no prose that could be the method follows. The last run is also
    /// steps when no such prose follows, unless it is one more food below others ("2 Zwiebeln", "1 Ei").
    private static func numberedStepIndices(in lines: [String]) -> Set<Int> {
        var runs: [[(index: Int, number: Int)]] = []
        for (index, line) in lines.enumerated() where looksLikeNumberedStep(line) {
            let number = Int(line.drop { !$0.isNumber }.prefix { $0.isNumber }) ?? Int.max
            if let previous = runs.last?.last, number > previous.number {
                runs[runs.count - 1].append((index, number))
            } else {
                runs.append([(index, number)])
            }
        }
        guard let lastIndex = runs.last?.last?.index else { return [] }
        let firstAmount = lines.firstIndex { looksLikeIngredient($0) && !looksLikeNumberedStep($0) } ?? lines.count
        let methodFollows = lines.dropFirst(lastIndex + 1).contains(where: isUnnumberedProse)
        let isStepRun = runs.map { run in run.contains { hasStepMarker(lines[$0.index]) || readsAsSentence(lines[$0.index]) } }
        // "1 Ei", "2 Karotten", then "1. Mehl sieben.": the method starts at the later 1, so the first count is foods.
        let methodStart = runs.indices.last { isStepRun[$0] && runs[$0].first?.number == 1 } ?? 0
        var steps: Set<Int> = []
        var hasFoodRun = false
        for (position, run) in runs.enumerated() {
            let indices = run.map { $0.index }
            let startsAtOne = run.prefix(2).map { $0.number } == [1, 2]
            let isLast = indices.last == lastIndex
            let countsBelowAmount = startsAtOne && firstAmount < indices[0] && position >= methodStart
                && (run.count >= 3 || !methodFollows)
            let isOnlyMethod = isLast && !methodFollows && (startsAtOne || !hasFoodRun)
            if isStepRun[position] || countsBelowAmount || isOnlyMethod {
                steps.formUnion(indices)
            } else {
                hasFoodRun = true
            }
        }
        return steps
    }

    /// Ends like a sentence, or is too long for a food: 6 words before a note ("2 Karotten, geschält und…"), or 8 with
    /// it ("1 Fry onions, garlic and spices until soft"). Brackets ("(400 g)") don't count.
    private static func readsAsSentence(_ line: String) -> Bool {
        if ".!?".contains(line.last ?? " ") { return true }
        let words = line.replacingOccurrences(of: #"\([^()]*\)"#, with: "", options: .regularExpression)
        let food = words.replacingOccurrences(of: #"^(\d+\s+\S+(?:\s+\S+)?),.*$"#, with: "$1", options: .regularExpression)
        return words.split(separator: " ").count >= 8 || food.split(separator: " ").count >= 6
    }

    /// A line that could be the method itself: not a wrapped line's lowercase rest, a tip or a one-word "Enjoy!".
    private static func isUnnumberedProse(_ line: String) -> Bool {
        !looksLikeIngredient(line) && !isAsideLine(line) && line.first?.isLowercase != true
            && line.split(separator: " ").count >= 2
    }

    // MARK: - Cleanup

    private static func stripListMarker(_ line: String) -> String {
        let withoutNumber = line.replacingOccurrences(
            of: #"^(step\s+\d+\s*[:\.\)]?|\d+[\.\)](?!\d))\s*"#,
            with: "", options: [.regularExpression, .caseInsensitive]
        )
        return stripLeadingBullets(withoutNumber).trimmingCharacters(in: .whitespaces)
    }

    private static func stripLeadingBullets(_ s: String) -> String {
        let chars = Array(s)
        var i = 0
        while i < chars.count, chars[i].isWhitespace || isBulletCharacter(chars[i]) { i += 1 }
        return String(chars[i...])
    }

    private static func stripTrailingBullets(_ s: String) -> String {
        let chars = Array(s)
        var j = chars.count
        while j > 0, chars[j - 1].isWhitespace || isBulletCharacter(chars[j - 1]) { j -= 1 }
        return String(chars[0..<j])
    }

    private static func startsWithBullet(_ line: String) -> Bool {
        guard let first = line.drop(while: { $0.isWhitespace }).first else { return false }
        return isBulletCharacter(first)
    }

    /// A leading decoration (dash/star bullet or emoji), never a letter/digit/fraction (those are content to keep).
    private static func isBulletCharacter(_ c: Character) -> Bool {
        if c.isLetter || c.isNumber { return false }
        if RecipeParser.listMarkerCharacters.contains(c) { return true }
        // Emoji, but not low-codepoint symbols like fractions or punctuation.
        return c.unicodeScalars.contains { $0.properties.isEmoji && ($0.value > 0x238C || $0.properties.isEmojiPresentation) }
    }

    /// Footnotes/asides that aren't ingredient or step: a "Note:"/"Tip:" line or a "*"-glued footnote; a spaced "* " bullet ("* 2 eggs") is real content and is NOT matched.
    private static func isAsideLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.range(of: #"^(note|notes|tip|tips)\b\s*[:.\-]"#, options: [.regularExpression, .caseInsensitive]) != nil
            || trimmed.range(of: #"^\*[^\s*]"#, options: .regularExpression) != nil
            // "* To slice the mint…" / "** If whole cumin…": a starred full sentence is a footnote, not a "* 2 eggs" bullet.
            || (trimmed.range(of: #"^\*{1,3}\s*[A-Za-z]"#, options: .regularExpression) != nil
                && trimmed.split(separator: " ").count >= 6 && ".!?".contains(trimmed.last ?? " "))
    }

    /// Non-ingredient sidebar/metadata lines OCR/captions mix in (servings, times, lone labels/numbers) so they never become "ingredients".
    private static func isMetadataLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let patterns: [String] = [
            #"^\d+$"#,                                                   // lone number ("2" under SERVES)
            #"^(time|serves|servings?)$"#,                               // lone label
            #"^(serves|servings?|yield)\b"#,                             // "Serves 2", "Yield: 4"
            // "Pour 6 personnes" (a label, so no sentence end — "Servir pour 4 personnes." is a step)
            #"^[^\d.!?]{0,12}\d+\s*("# + servingsCountWords + #")[\s)]*$"#,
            // "Cuisson : 35 min", "Tempo de preparo: 15" — a number straight after the label, not "Cuisson : enfournez…"
            "^(\(foreignPrepLabels)|\(foreignCookLabels)|tempo|tiempo|temps)(\\s+de\\s+\\p{L}+)?\\s*:?\\s*\\d",
            #"^(prep(?:aration)?|cook(?:ing)?|total)\b.*\b"# + "(\(RecipeParser.minutesUnitPattern)|\(RecipeParser.hoursUnitPattern))" + #"\b"#  // "Prep 20 minutes"
        ]
        return patterns.contains {
            trimmed.range(of: $0, options: [.regularExpression, .caseInsensitive]) != nil
        } || aboutTimeLine?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)) != nil
    }

    /// "Kochzeit: ca. 30 Min." with nothing after it; "Cuisson : environ 20 minutes à feu doux…" is a step.
    /// Compiled once: a pattern this long takes milliseconds to compile, and every line is checked.
    private static let aboutTimeLine = try? NSRegularExpression(
        pattern: "^(?:" + foreignPrepLabels + "|" + foreignCookLabels + #")\s*:?\s*"# + foreignAbout + foreignDuration
            + "(?:" + foreignUnitRangeTail + #")?\s*(?:"# + RecipeParser.minutesUnitPattern + #"|m)?[\s.]*$"#,
        options: .caseInsensitive)

    // MARK: - Instruction line merging

    /// Joins OCR/column-wrapped lines into logical steps (one OCR observation per physical line would otherwise fragment a step): new step begins only when the previous line ended in .!? and this one starts uppercase, or it's an explicit numbered step.
    private static func mergeInstructionLines(_ lines: [String]) -> [String] {
        guard !lines.isEmpty else { return [] }
        var steps: [String] = []
        var current = lines[0]
        for line in lines.dropFirst() {
            if beginsNewStep(line, afterLine: current) {
                steps.append(current)
                current = line
            } else {
                // Lowercase-start or mid-sentence wrap: rejoin with a space.
                current = current + " " + line
            }
        }
        steps.append(current)
        return steps
    }

    private static func beginsNewStep(_ line: String, afterLine previous: String) -> Bool {
        if looksLikeNumberedStep(line) || startsWithBullet(line) { return true }
        let prevEndsSentence = ".!?。！？؟".contains(previous.last ?? " ")
        // Scripts without capitals (Japanese, Arabic) start a new sentence with any letter.
        let startsSentence = line.first.map { $0.isUppercase || ($0.isLetter && !$0.isLowercase) } ?? false
        return prevEndsSentence && startsSentence
    }

    private static let foreignPrepTime = foreignTimeRegex(after: foreignPrepLabels)
    private static let foreignCookTime = foreignTimeRegex(after: foreignCookLabels)

    /// A time after another language's label on the same line ([ \t]: "Zubereitung" is also the method header above
    /// "1. …"): "1-2 Stunden", "1.5 Std.", "1h15", "ca. 30 Min.", a bare clock ("1:30"), or a bare first number when no
    /// time unit follows ("45,180 °C" → 45).
    private static func foreignTimeRegex(after labels: String) -> NSRegularExpression? {
        let bareClock = clock + #"(?:(?:[ \t]*[-–—][ \t]*|"# + foreignRangeWord + ")" + clock + ")?"
            + #"(?![\d:]|[ \t]*(?:(?:[-–—]|bis\b)[ \t]*\d{1,2}:\d\d[ \t]*)?uhr)"#
        let label = "(?:" + labels + #")[ \t]*+"#
        // "About" also opens sentences ("Nach der Zubereitung ca. 2 Stunden kalt stellen"): it needs a colon or a label
        // that starts its line, and a time after it ("environ 200 g de riz").
        let aboutLabel = #"(?:(?:^|(?<=[\r\n]))[ \t]*"# + label + #"(?::[ \t]*+)?|"# + label + #":[ \t]*+)"#
            + foreignAbout + "(?=" + foreignDuration + notAnotherTime + ")"
        let pattern = "(?:" + aboutLabel + "|" + label + #"(?::[ \t]*+)?)(?<time>"# + foreignDuration
            + "(?:" + foreignUnitRangeTail + ")?|" + bareClock + #"|\d{1,4})"#
        return try? NSRegularExpression(pattern: pattern, options: .caseInsensitive)
    }

    /// Minutes of the first time `regex` (a `foreignTimeRegex`) finds.
    private static func foreignMinutes(_ regex: NSRegularExpression?, in rawText: String) -> Int? {
        // French typesets a no-break space before ":" and "h".
        let text = NumberText.plain(rawText)
        guard let match = regex?.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)),
              let time = Range(match.range(withName: "time"), in: text) else { return nil }
        guard let tail = Range(match.range(withName: "tail"), in: text),
              let end = Range(match.range(withName: "end"), in: text) else { return foreignMinutes(in: text[time]) }
        // "1 Std. - 30 Min." has no upper bound on its right: the second time is something else.
        return max(foreignMinutes(in: text[time.lowerBound..<tail.lowerBound]), foreignMinutes(in: text[end]))
    }

    /// Minutes of one `foreignDuration`, in the words `TimeExtractor` reads.
    private static func foreignMinutes(in duration: Substring) -> Int {
        // Longer than any time `TimeExtractor` reads: a long run of spaces would slow the replacements below.
        guard duration.utf8.count <= TimeExtractor.maxTextBytes else { return 0 }
        // `TimeExtractor` reads hours from a leading "h", a range from "to", and a unit on the number's own line.
        let span = String(duration.map { $0.isNewline ? " " : $0 })
            .replacingOccurrences(of: #"stunden?|stdn?\.?|ore|ora"#, with: "h", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: foreignRangeWord, with: " to ", options: [.regularExpression, .caseInsensitive])
            // The point is a thousands mark in these languages: "1.440 Minuten".
            .replacingOccurrences(of: #"(?<![\d.,])([1-9]\d{0,2})\.(\d{3})(?![\d.,])"#, with: "$1$2", options: .regularExpression)
            // "1.30 Std." and "1,30 ore" are 1 h 30, "1.25 Std." a quarter; "20,30 Stunden" is two numbers.
            .replacingOccurrences(of: #"(?<![\d.,])(\d{1,2}(?=\.)|[0-8](?=,))[.,](?!25|50|75)([0-5]\d)(?=(?:[ \t]*(?:[-–—]|to\b)[ \t]*[\d.,:]+)?[ \t]*h)"#,
                                  with: "$1:$2", options: [.regularExpression, .caseInsensitive])
        // A comma still there is between two numbers ("20,30 Minuten"): the first one is the time.
        return TimeExtractor.extractMinutes(from: String(NumberText.joiningTimeCommas(span).prefix { $0 != "," }))
    }

    /// "1 bis 2 Stunden", "1 à 2 heures", "1 a 2 horas", and "or" between two amounts of one unit ("1 oder 2 Stunden").
    private static let foreignRangeWord = #"[ \t]+(?:bis|à|a|oder|ou|o)[ \t]+"#

    /// "About" before a time: "ca. 30 Min.", "environ 1 h", "cerca de 40 minutos".
    private static let foreignAbout = "(?:" + NumberText.foreignAbout + #"[ \t]*+)"#

    /// A clock short enough to be a duration: from 9:00 up it is more likely a time of day ("18:00 h").
    private static let clock = #"0?[0-8]:[0-5]\d(?::[0-5]\d)?(?!\d)"#

    /// Not followed by words that make it a resting time or a head start: "30 Min. Ruhezeit", "(repos)", "2 heures avant".
    /// With a colon the word is the next label: "1 h et 30 min, repos : 2 h".
    private static let notAnotherTime =
        #"(?![ns]?\.?[ \t,(]*(?:(?:de|di)[ \t]+)?(?:ruhe|repos|ripos|descans|kühl|lievit|avant\b|vorher|antes\b)(?!\p{L}*[ \t]*:))"#

    /// The upper bound of a range with a unit on each side: "45 Min. bis 1 Std.", "1h30 à 2h". After a dash it must end
    /// the phrase, or "30 Min. - 1 Std. Ruhezeit" would cook for the resting time. No "or" here: "30 min ou 1 h au
    /// bain-marie" is another way to cook it.
    private static let foreignUnitRangeTail: String = {
        let minutes = #"(?:[ \t]*(?:"# + RecipeParser.minutesUnitPattern + #"|m)\b)?"#
        let end = foreignDuration + minutes
        let dash = #"[ \t]*[-–—][ \t]*(?="# + end + #"\.?[ \t]*(?:$|[\r\n,;()|•·]))"#
        return "(?<tail>" + minutes + #"\.?(?:[ \t]+(?:bis|à|a)[ \t]+|"# + dash + ")(?<end>" + end + ")" + notAnotherTime + ")"
    }()

    /// An amount or a range with its time unit, and an hour's minutes ("1 Std. 15"). The unit may stand alone on the
    /// next line, as in a stat box; with more words there it isn't one ("30\nOra unite il sale": "ora" is also "now").
    /// Neither an oven temperature nor a serving count is the hour's minutes ("1 Stunde 180 °C", "1 h 4 personnes").
    private static let foreignDuration: String = {
        let minuteClock = #"\d{1,3}:[0-5]\d(?=[ \t]*(?:"# + RecipeParser.minutesUnitPattern + #"|m)\b)"#
        let amount = "(?:" + clock + "|" + minuteClock + #"|\d+,\d{1,3}|"# + RecipeParser.timeAmountPattern + ")"
        let range = "(?:" + RecipeParser.rangeJoiner + "|" + foreignRangeWord + ")" + amount
        // Or where the next label is glued on ("2 StundenRuhezeit"), as in a pasted stat box.
        let unitEnd = #"(?:(?!\p{L})|(?-i:(?<=\p{Ll})(?=\p{Lu})))"#
        // The long words need no end: a label in capitals is glued on without one ("2 STUNDENRUHEZEIT").
        let hours = "(?:stunden?|heures?|horas?|(?:" + RecipeParser.hoursUnitPattern + #"|stdn?\.?|ore|ora|hs?)"# + unitEnd + ")"
        let minutes = "(?:" + RecipeParser.minutesUnitPattern + "|m)" + unitEnd
        // "30 Personen: 4" is 30 minutes and a label: the serving count comes after the word.
        let servings = "(?:" + servingsCountWords + "|" + portionCountWords + #")\b(?![ \t]*[:(\d])"#
        let otherCount = #"[ \t]*(?:°|grad\b|"# + servings + ")"
        // "1 h 1/2" and "1 h 1,5 kg" give no minutes, "1h30/2h" and "1h15,4 personnes" do.
        let bareMinutes = #"[ \t]*(?!\d(?:[/⁄]\d|[.,]\d{1,2})(?!\d))\d{1,2}(?!\d|"# + otherCount + ")"
        // After "and" they need their unit or the line's end ("1 Stunde und 2 Zwiebeln"), and no rest ("… Ruhezeit").
        let andMinutes = #"[ \t]+(?:und|et|e|y)[ \t]+[0-5]?\d(?=(?:[ \t]*[-–—][ \t]*\d+)?[ \t]*(?:"# + minutes + notAnotherTime + #"|$|[\r\n]))"#
        let hourMinutes = "(?:" + bareMinutes + "|" + andMinutes + ")?"
        let nextLineUnit = #"[ \t]*(?:\r?\n[ \t]*){1,2}(?:"# + hours + "|" + minutes + #")(?=\.?[ \t]*(?:$|[\r\n]))"#
        let sameLineUnit = #"[ \t]*(?:"# + hours + hourMinutes + "|" + minutes + ")"
        return "\(amount)(?:\(range))?(?:\(sameLineUnit)|\(nextLineUnit))"
    }()

    /// A time's amount as group 1 — "20", "1.5", "1 1/2", "1-1/2", "1½", "½", "3/4" (tried first, or "3/4" stops at
    /// "3") — so `TimeExtractor` sees the whole number. Any fraction needs a time unit after it, or after a range's
    /// other end ("1½ to 2 hrs"), so a method's "Cook ½ cup onions" doesn't hide a later "Cook time: 30 min" and "Prep
    /// 10 1/2 cup" stays 10.
    private static let timeAmount: String = {
        let range = "(?:" + RecipeParser.rangeJoiner + RecipeParser.timeAmountPattern + ")?"
        let unit = "(?=" + range + #"\s*(?:"# + RecipeParser.hoursUnitPattern + "|" + RecipeParser.minutesUnitPattern
            + #"|h|m)\b)"#
        let glyph = RecipeParser.fractionGlyphClass
        let fraction = #"(?:\d[/⁄]\d(?!\d)|"# + glyph + ")" + unit
        return #"(\d[/⁄]\d(?!\d)"# + unit + #"|\d+(?:\.\d+)?(?:[ \t-]*"# + fraction + ")?|" + glyph + unit + ")"
    }()

    /// Time in minutes after a label (pattern must capture the number in group 1): the regex only finds the duration's span
    /// ("2 hours", "1 hr 30 min", "20 to 30 min", "45 minutes to 1 hour", "1:30", bare "45"); `TimeExtractor` does the
    /// unit and range maths.
    private static func extractMinutes(_ pattern: String, in rawText: String) -> Int? {
        let text = RecipeParser.joiningCommasBeforeTimeUnits(NumberText.plain(rawText), wordBreak: true)
        // Single letters allowed here ("2h 30m") — the trailing \b stops "m" matching into "medium".
        let withUnit = pattern + RecipeParser.rangeOrClockTail(wordBreak: true) + #"(?:\s*"#
            + RecipeParser.durationUnit(wordBreak: true) + #")?(?:\s*\d+\s*"# + RecipeParser.minuteUnit(wordBreak: true)
            + ")?" + RecipeParser.unitRangeTail(wordBreak: true)
        guard let regex = try? NSRegularExpression(pattern: withUnit, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)),
              let numRange = Range(match.range(at: 1), in: text),
              let matchRange = Range(match.range, in: text) else { return nil }
        // The label's gap may cross a line break ("Prep:\n20 min"), but a clock there is a video chapter
        // ("02:10 Prep\n05:30 Cooking"), not this label's time, unless it has a unit ("Cook time:\n1:30\nhours"):
        // read its first number only.
        let span = text[numRange.lowerBound..<matchRange.upperBound]
        if text[matchRange.lowerBound..<numRange.lowerBound].contains(where: \.isNewline),
           let colon = span.firstIndex(of: ":"), !startsWithClockAndUnit(text[numRange.lowerBound...]) {
            return TimeExtractor.extractMinutes(from: String(span[..<colon]))
        }
        return RecipeParser.rangeMinutes(from: numRange.lowerBound, in: text, match: match)
    }

    /// "1:30\nhours", "1:30 h". From 9:00 up it is more likely an opening time ("18:00 h").
    /// `NSRegularExpression`, not `range(of:)`: that one didn't see the line break after the unit (red run 51210995191).
    private static func startsWithClockAndUnit(_ text: Substring) -> Bool {
        let pattern = clock + RecipeParser.unitEndingPhrase
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return false }
        let text = String(text)
        return regex.firstMatch(in: text, options: .anchored, range: NSRange(text.startIndex..., in: text)) != nil
    }

    private static func firstIntMatch(_ pattern: String, in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return nil
        }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[valueRange])
    }
}
