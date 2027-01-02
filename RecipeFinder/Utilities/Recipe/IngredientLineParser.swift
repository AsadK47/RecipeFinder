import Foundation

/// Canonical single-source parser for one free-text ingredient line, shared by the import builder and manual wizard so both entry paths match.
/// Units → canonical synonym token for `UnitConversion`; missing quantity is 0 (never a fabricated 1); name keeps commas/prep notes, split at display time.
enum IngredientLineParser {

    struct Parsed: Equatable {
        var quantity: Double      // resolved amount; 0 == unspecified
        var quantityText: String  // human text ("1 1/2", "3/4", "") matching `quantity`
        var unit: String          // canonical token, "" if none
        var name: String          // full name; commas / prep notes retained
    }

    /// Leading list/checkbox glyphs recipe sites prepend to ingredient rows (WordPress Recipe Maker "▢",
    /// ballot boxes, bullets). Stripped so the quantity is seen instead of swallowed into the name.
    private static let leadingMarkers = CharacterSet(charactersIn: RecipeParser.listMarkerCharacters)

    static func parse(_ line: String) -> Parsed {
        // 0. Strip a leading marker/checkbox glyph + whitespace so "▢100 g flour" parses as 100 g, not a bare name.
        // Arabic-Indic / full-width digits as ASCII first, so every rule below sees "2", not "٢" or "２".
        var stripped = Substring(NumberText.asciiDigits(line))
        while let first = stripped.unicodeScalars.first,
              CharacterSet.whitespaces.contains(first) || leadingMarkers.contains(first) {
            stripped = stripped.dropFirst()
        }

        // 1. Unicode fractions → spaced ASCII so a glued "1½" becomes "1 1/2", not "11/2".
        var working = normaliseUnicodeFractions(String(stripped))

        // 1b. ".5 kg" → "0.5 kg", or the rules below find the "5 kg" in it.
        working = addingLeadingZeros(working)

        // 2. Drop parenthetical asides: "1 (14 oz) can ..." → "1  can ...".
        return parseKeepingAsides(droppingAsides(from: working))
    }

    /// The rest of `parse`, for a line whose brackets have been read.
    private static func parseKeepingAsides(_ line: String) -> Parsed {
        var working = line.trimmingCharacters(in: .whitespaces)

        // 2b. "About 2 onions" is 2 onions; "about 70% dark chocolate" says which to buy, and "about 5cm piece ginger" its size.
        working = working.replacingOccurrences(of: "^" + NumberText.about + #"\s*(?=[./]?\d)(?!"# + sizeOrPercentage + ")", with: "", options: [.regularExpression, .caseInsensitive])

        // 2c. "1 scant 1/2 cup" and "a scant 1/2 cup" as "1/2 scant cup", for step 7 to read like "1 scant cup".
        working = withHeapWordAtItsSpoon(working)

        // 3. OCR fix: Vision reads a leading "1" as "I" ("I tablespoon ...").
        working = working.replacingOccurrences(of: #"^I(?=\s)"#, with: "1", options: .regularExpression)

        // 3b. "1 or 2 onions" and "100-150g flour" are 2 onions and 150 g.
        working = AmountRange.takingLargest(opening: working)

        // 4b. UK multipack "2 x 400g tins ..." — lift the leading "N x" off so the pack size parses; the count
        // multiplies it in step 7b (800 g), so "2 x" isn't lost.
        var packCount = 1
        if let m = firstMatch(#"^(\d{1,3})\s*[x×]\s+(?=\d)"#, in: working) {
            packCount = Int(m.group(1)) ?? 1
            working = m.remainder
        } else if let m = firstMatch(#"^(\d{1,2})\s+(?=\#(packSizePattern))"#, in: working, caseInsensitive: true) {
            // "2 400g tins", "1 400ml can": a whole count before a pack size is the same multipack without the "x".
            packCount = Int(m.group(1)) ?? 1
            working = m.remainder
        }

        // 4. A thousands comma ("1,250 g" → "1250 g"), else a European decimal comma (after any pack count):
        // "1,5 dl" → "1.5 dl".
        working = joiningThousands(working)
        working = working.replacingOccurrences(of: #"^(\d+),(\d+)"#, with: "$1.$2", options: .regularExpression)

        // 4b2. "1 and 1/2 cups" is 1½ too.
        working = working.replacingOccurrences(of: #"^(\d{1,2})\s+(?:and|&)\s+(\d+/\d+)(?=[\s\p{L}])"#, with: "$1 $2 ", options: [.regularExpression, .caseInsensitive])

        // 4c. US hyphenated mixed number "1-1/2 teaspoons" is 1½, not the range 1 to ½.
        working = working.replacingOccurrences(of: #"^(\d{1,2})-(\d+/\d+)(?=\s|$)"#, with: "$1 $2", options: .regularExpression)

        // 4d. Japanese puts the amount after the spoon/cup: "醤油 大さじ2" → "2 大さじ 醤油"; "1と1/2" is 1½.
        if working.contains("さじ") || working.contains("カップ") {
            working = working.replacingOccurrences(of: #"(\d+)と(\d+/\d+)"#, with: "$1 $2", options: .regularExpression)
            working = working.replacingOccurrences(of: #"(\d+)\s*[〜~]\s*(\d+)"#, with: "$1-$2", options: .regularExpression)
            working = working.replacingOccurrences(
                of: #"^(.+?)\s*(大さじ|小さじ|カップ)\s*(\d+(?:\.\d+)?(?:-\d+)?(?:\s+\d+/\d+)?|\d+/\d+)$"#,
                with: "$3 $2 $1", options: .regularExpression)
        }

        // 4e. German spoon abbreviations are capitals ("2 EL Olivenöl"); matched case-sensitively so "1 El Paso kit" stays.
        working = working.replacingOccurrences(of: #"^([\d./]+)\s+EL\.?(?=\s)"#, with: "$1 Esslöffel", options: .regularExpression)
        working = working.replacingOccurrences(of: #"^([\d./]+)\s+TL\.?(?=\s)"#, with: "$1 Teelöffel", options: .regularExpression)

        // 5. Split a leading number glued to letters: "200g" → "200 g".
        working = working.replacingOccurrences(of: #"^([0-9][0-9/.]*)([a-zA-Z])"#, with: "$1 $2", options: .regularExpression)

        // Collapse whitespace introduced above.
        working = working.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                         .trimmingCharacters(in: .whitespaces)

        // 6. Resolve quantity once (range upper-bound → mixed → simple) so no later pass clobbers an earlier match.
        var (quantityText, afterQuantity) = extractQuantity(from: working)

        // 6b. Drop a prepended scrape/scale artifact: a bare number immediately followed by ANOTHER number
        // ("750 500 grams", "1.5 1 teaspoon", "0.8421052632 2 cups") is a scaled/garbage value — prefer the real
        // second amount. Only fires number-then-number, so "3 chicken" / "1 1/2 tbsp" / ranges are untouched.
        var hops = 0
        while hops < 4,
              quantityText.range(of: #"^\d+(\.\d+)?$"#, options: .regularExpression) != nil {
            // Re-split a glued "<number><letter>" ("900g") the line-start pass in step 5 couldn't reach.
            let rest = afterQuantity.trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: #"^([0-9][0-9/.]*)([a-zA-Z])"#, with: "$1 $2", options: .regularExpression)
            guard let first = rest.unicodeScalars.first, CharacterSet.decimalDigits.contains(first) else { break }
            let (q2, rem2) = extractQuantity(from: rest)
            guard !q2.isEmpty else { break }
            quantityText = q2
            afterQuantity = rem2
            hops += 1
        }

        // 7. Canonical unit, then drop a slash-separated second measure ("225g/8oz butter", "2 tbsp / 30 ml oil").
        let heaped = heapedMeasure(in: afterQuantity)
        let (parsedUnit, writtenUnit, unitRemainder) = extractUnit(from: heaped?.measure ?? afterQuantity)
        var unit = parsedUnit
        let afterUnit = unit.isEmpty ? unitRemainder : unitRemainder.replacingOccurrences(
            of: alternateMeasurePattern, with: "", options: [.regularExpression, .caseInsensitive])

        // 7b. The multipack count times a measured pack size: "2 x 400g" is 800 g. A size with no unit or in
        // inches is a dimension ("2 x 20cm tins", "4 x 6 inch tortillas"), left as written.
        let packSize = parseQuantity(quantityText)
        if packCount > 1, !unit.isEmpty, unit != "inch", packSize > 0, packSize < 100_000 {
            quantityText = formatted(packSize * Double(packCount))
        }

        // 8. Name = remainder (keep commas/prep notes); drop a leading "of".
        var name = withoutOf(afterUnit.trimmingCharacters(in: .whitespaces))
        // "3 cloves (minced)": nothing but the bracket follows the unit, which is then the food (step 9).
        name = name.replacingOccurrences(of: #"^\([^)]*\)\s*"#, with: "", options: .regularExpression)

        // "1 heaped tsp cumin" is 1 tsp of "cumin, heaped". Last, because a comma may come before the food: "chopped, toasted hazelnuts".
        if let heaped { name += ", " + heaped.word }

        // Name-first fallback: lines like "Minced chicken 500g", "Butter: 60g", "Sugar 3tsp" have no
        // LEADING amount, so lift the first embedded "<number><unit>" out and keep the rest as the name.
        // Only runs when no leading quantity/unit was found, so the common leading-amount lines are untouched.
        if quantityText.isEmpty, unit.isEmpty, !FoodsBesideGarlic.opensWithSizedRoot(working), let embedded = extractEmbeddedAmount(from: working) {
            return Parsed(
                quantity: parseQuantity(embedded.quantityText),
                quantityText: embedded.quantityText,
                unit: embedded.unit,
                name: embedded.name
            )
        }

        if quantityText.isEmpty && unit.isEmpty && name.isEmpty {
            name = working
        }

        // 9. A unit word with nothing after it is the name: "8 cloves" is the spice, not 8 × clove of nothing.
        if name.isEmpty && !unit.isEmpty {
            name = writtenUnit
            unit = ""
        }

        return Parsed(
            quantity: parseQuantity(quantityText),
            quantityText: quantityText,
            unit: unit,
            name: name
        )
    }

    /// The line without its brackets, except one that says how the food is sold, which decides what to buy: after the food it stays
    /// ("peas (frozen)"), and before it the word stays ("1 cup (frozen) peas" → "1 cup frozen peas"). "(or fresh)" stays only
    /// where the line says another form ("frozen peas (or fresh)"), since plain peas are fresh already. "(Homemade)" stays on jam (`keepingMade`).
    private static func droppingAsides(from line: String) -> String {
        guard line.contains("(") else { return line }
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        let bare = withoutBrackets(line)
        if let made = keepingMade(line, bare: bare) {
            // A longer line never splits, and is slow to read twice.
            let (saying, measured) = line.count <= FoodsBesideGarlic.longestLine ? sayingRootsMeasure(line) : (line, line)
            // The jam's bracket stays and the garlic's amount with it: "200g strawberry jam (homemade), garlic (2 cloves)". "Garlic, 2 cloves"
            // has lost none, and another order of its words would make a saved recipe look changed.
            if measured != saying, IngredientWordMatcher.words(in: withoutBrackets(measured)).count > IngredientWordMatcher.words(in: bare).count,
               case let apart = droppingAsides(from: measured), FoodsBesideGarlic.foodsApart(in: readKeepingAsides(apart)) != nil { return apart }
            return SeasoningLine.seasonings(in: bare) == nil ? keepingKindsBesideMade(line, made: made, bare: bare) ?? made : bare
        }
        let kept = keepingKinds(line, bare: bare)
        // A bracket alone names no food, and several foods are told apart only without brackets: "salt, thyme (dried), pepper".
        guard bare.contains(where: \.isLetter) else { return bare }
        let (saying, measured) = sayingRootsMeasure(line)
        // "10g salt and 5g garlic (powder)" splits later, on the name alone.
        let isSplit = SeasoningLine.seasonings(in: bare) != nil || (saying != line && SeasoningLine.seasonings(in: bare, splittingMeasured: true) != nil)
        // Measured, the ginger is the root, and a food of its own beside the others; the garlic keeps how much.
        if measured != saying {
            let line = withoutBrackets(measured)
            // First, a piece of ginger loses its size to the line's amount: "ginger (2cm piece) and 1 onion".
            let opensWithGinger = saying.range(of: #"^\s*(?:\p{L}+\s+){0,2}ginger\b"#, options: options) != nil
            guard SeasoningLine.seasonings(in: line) == nil,
                  opensWithGinger || SeasoningLine.seasonings(in: line, splittingMeasured: true) == nil else { return line }
            // Its other brackets are read as ever: "200g peas (frozen), garlic (10g)".
            if FoodsBesideGarlic.foodsApart(inLine: line) != nil { return droppingAsides(from: measured) }
        }
        return isSplit ? withoutBrackets(saying) : kept
    }

    /// `line` without its brackets, except those that say how a food is sold. `sayingFirst`: one that opens the line stays as a plain word.
    private static func keepingKinds(_ line: String, bare: String, sayingFirst: Bool = true) -> String {
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        let words = Set(IngredientWordMatcher.words(in: bare))
        // Any other food is minced by the cook.
        let minced = words.isDisjoint(with: SoldMinced.meats) ? [] : ["minced"]
        // A spice sold whole lists the same without it; ground ginger is another thing to buy than the root.
        let ground = SoldDried.isGingerGroundByAside(line) ? SoldDried.gingerJarWords.sorted() : []
        // Any other food is fresh already. "Fresh noodles (or 100g dried)" may be the dry pack, but "pasta (dry)" is plain pasta.
        let isFreshPasta = NoLongerDry.namesFreshPasta(bare)
        let fresh = isFreshPasta ? ["fresh", "dry"] : NoLongerDry.namesPasta(bare) ? ["fresh"] : []
        let amount = isFreshPasta ? [#"\d+(?:\.\d+)?\s*(?:"# + unitAlternatives + ")?"] : []
        let forms = soldAs + minced + ground + fresh
        let form = "(?:" + forms.joined(separator: "|") + ")"
        let swaps = words.isDisjoint(with: forms) ? [] : ["fresh", "or"]
        let telling = "(?:" + (forms + swaps).joined(separator: "|") + ")"
        let word = "(?:" + (forms + swaps + soldAsNoteWords + amount).joined(separator: "|") + ")"
        // No "not" or "if" among the words: "frozen peas (not fresh)" and "peas (thawed if frozen)" list right without the bracket.
        let note = #"(?=[^)]*\b"# + telling + #"\b)\s*"# + word + #"(?:[\s,/&]+"# + word + #")*\s*"#
        let beforeFood = #"^(\s*(?:\d[\d\s.,/–-]*(?:(?:"# + unitAlternatives + #")\.?\s+)?)?(?:of\s+)?)\(\s*("# + form + #")\s*\)\s+"#
            + #"(?=\p{L})(?!(?:of|"# + unitAlternatives + #")\b)"#
        let told = fresh.isEmpty ? line : line.replacingOccurrences(of: freshNotDry, with: "(fresh)", options: options)
        let noted = told.replacingOccurrences(of: #"\((?!"# + note + #"\))[^)]*\)"#, with: " ", options: options)
        return (sayingFirst ? noted.replacingOccurrences(of: beforeFood, with: "$1$2 ", options: options) : noted)
            // In the middle of a name it would cut the food short: "chicken (frozen) breasts".
            .replacingOccurrences(of: #"\([^)]*\)(?!\s*(?:[,;]|[-–—:]?\s*\d|$))"#, with: " ", options: options)
    }

    /// `line` with a bracket that says which garlic or ginger to buy as plain words, and the same with a bracket's amount before their name.
    private static func sayingRootsMeasure(_ line: String) -> (kind: String, measured: String) {
        let kind = GarlicClove.sayingKindBesideGarlic(SoldDried.sayingJarBeforeGinger(SeasoningLine.sayingKindOfMeasuredGinger(line)))
        return (kind, SeasoningLine.sayingMeasureBeforeGarlic(SeasoningLine.sayingMeasureBeforeGinger(kind)))
    }

    /// The line with only the brackets that say the cook makes its jam: "lemon curd (homemade)" keeps for days, where the shop's jar
    /// keeps for months. Before the food the words stay without theirs. nil when none does.
    /// `marking`: the other brackets stay as they were, and `madeMarks` stand in for the kept ones.
    private static func keepingMade(_ line: String, bare: String, marking: Bool = false) -> String? {
        var kept = line
        var isMade = false
        var searched = kept.startIndex..<kept.endIndex
        while let bracket = kept.range(of: #"\([^)]*\)"#, options: .regularExpression, range: searched) {
            let aside = String(kept[bracket])
            let before = String(kept[..<bracket.lowerBound])
            let opens = !JarredPreserve.isMade(marking ? unmarked(withoutBrackets(before)) : before, saidBy: aside)
            // "Basil (fresh), for the pesto" is about the basil.
            let startsAnother = kept[bracket.upperBound...].range(of: #"^\s*(?:[,;&/+|]|(?:and|as|for|if|in|or|to|with)\b)"#, options: [.regularExpression, .caseInsensitive]) != nil
            let says = !(opens && startsAnother) && JarredPreserve.isMade(bare, saidBy: aside)
            let said = String(aside.dropFirst().dropLast())
            let replacement = !says ? (marking ? aside : " ") : opens ? said : marking ? madeMarks.open + said + madeMarks.close : aside
            isMade = isMade || says
            let done = kept.distance(from: kept.startIndex, to: bracket.lowerBound) + replacement.count
            kept.replaceSubrange(bracket, with: replacement)
            searched = kept.index(kept.startIndex, offsetBy: done)..<kept.endIndex
        }
        return isMade ? kept : nil
    }

    /// The same where the line lists several foods, with each other food's bracket that says how it's sold: "200g strawberry jam (homemade),
    /// 200g peas (frozen), 2 cloves garlic". nil for any other line, whose brackets would be the jam's, and where a bracket would change
    /// which foods are listed: garlic that's frozen doesn't split a line.
    private static func keepingKindsBesideMade(_ line: String, made: String, bare: String) -> String? {
        // A bracket inside another, or a mark in the line itself, would be read as one of ours.
        guard line.count <= FoodsBesideGarlic.longestLine, line.range(of: #"\([^)]*\(|[\x{E000}\x{E001}]"#, options: .regularExpression) == nil,
              let marked = keepingMade(line, bare: bare, marking: true), marked.contains("(") else { return nil }
        // "(Frozen) peas" opening the line loses its word, as it always did here: a saved name with a new word looks like a changed recipe.
        let kept = unmarked(keepingKinds(marked, bare: bare, sayingFirst: false))
        // A name that still opens with "about" ("about 70% dark chocolate") is parsed again by the list, which would come back here for good.
        let opensWithAbout = parseKeepingAsides(made).name.range(of: #"^\s*"# + NumberText.about, options: [.regularExpression, .caseInsensitive]) != nil
        guard !opensWithAbout, kept.filter({ $0 == "(" }).count > made.filter({ $0 == "(" }).count,
              case let (plain, telling) = (readKeepingAsides(made), readKeepingAsides(kept)),
              // A kept bracket can lift a later food's amount onto the jam: "mango chutney (homemade), butter, 5g garlic (dried), 2 cloves garlic".
              plain.baseQuantity == telling.baseQuantity, plain.unit == telling.unit,
              case let foods = RecipeShoppingList.items(from: plain), foods.count > 1 else { return nil }
        let kinds = RecipeShoppingList.items(from: telling)
        // "Peas" and "Frozen Peas".
        return kinds.count == foods.count && zip(kinds, foods).allSatisfy { $0.name.hasSuffix($1.name) } ? kept : nil
    }

    /// Not `parse`, which would read the brackets again and come back here for good.
    private static func readKeepingAsides(_ line: String) -> Ingredient {
        let read = parseKeepingAsides(line)
        return Ingredient(baseQuantity: read.quantity, unit: read.unit, name: read.name)
    }

    /// Stand in for the brackets of "(homemade)" while the others are read.
    private static let madeMarks = (open: "\u{E000}", close: "\u{E001}")

    private static func unmarked(_ text: String) -> String {
        text.replacingOccurrences(of: madeMarks.open, with: "(").replacingOccurrences(of: madeMarks.close, with: ")")
    }

    /// The text with each bracket and what's in it taken out.
    private static func withoutBrackets(_ text: String) -> String {
        text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
    }

    /// A saved name to compare with another import of the same line, see `comparable`.
    static func comparableName(_ name: String) -> String {
        comparable(Ingredient(baseQuantity: 0, unit: "", name: name)).writtenName
    }

    /// `saved` to compare with another import of the same line: imports once dropped every bracket ("corn (canned), warmed" was saved as
    /// "corn , warmed"), kept a heaped spoon in the name (1 of "scant 1/2 cup sugar", or half a cup of "scant sugar"), and gave the line
    /// the amount after "and" (1 tsp of "salt and paprika").
    static func comparable(_ written: Ingredient) -> Ingredient {
        let saved = withAmountAfterAnd(written)
        let name = saved.writtenName
        guard let word = heapWords.first(where: { name.range(of: #"\b\#($0)\b"#, options: [.regularExpression, .caseInsensitive]) != nil }) else {
            return saved.renamed(withoutBracketsToCompare(name))
        }
        let read = readingHeaped(saved)
        let food = read.writtenName.replacingOccurrences(of: #"(?:\b(?:1|an?|one)\s+)?(?:\bvery\s+)?\b\#(word)\s+(?:of\s+)?"#, with: "", options: [.regularExpression, .caseInsensitive])
        // The word stays, since a page that now says "level" for "heaped" has changed.
        return read.renamed(withoutBracketsToCompare(food) + ", " + word)
    }

    /// 1 tsp of "salt and paprika" for a line kept whole as "salt and 1 tsp paprika". One whose foods a comma parts was never read that way.
    private static func withAmountAfterAnd(_ saved: Ingredient) -> Ingredient {
        let name = saved.writtenName
        guard saved.baseQuantity == 0, saved.unit.trimmed.isEmpty, name.contains(where: \.isNumber),
              SeasoningLine.seasonings(in: name) == nil, SeasoningLine.foodsApart(in: name) != nil,
              let amount = extractEmbeddedAmount(from: name, leavingLaterFoods: false) else { return saved }
        return saved.renamed(amount.name).withAmount(parseQuantity(amount.quantityText), unit: amount.unit)
    }

    private static func withoutBracketsToCompare(_ name: String) -> String {
        withoutBrackets(name).replacingOccurrences(of: #"\s+(?=[,;])"#, with: "", options: .regularExpression).spacingCollapsed
    }

    /// "(fresh, not dried)", which says no more than "(fresh)".
    private static let freshNotDry: String = {
        let not = #"(?:not|never)\s+(?:dried|dry|frozen)(?:\s+or\s+(?:dried|dry|frozen))?"#
        return #"\(\s*(?:fresh[\s,;/–—-]+(?:(?:and|but)\s+)?"# + not + "|" + not + #"[\s,;/–—-]+(?:but\s+)?fresh)\s*\)"#
    }()

    private static let soldAs = ["frozen", "dried", "canned", "tinned", "pickled"]
    /// What a bracket may add and still say how the food is sold.
    private static let soldAsNoteWords = ["and", "finely", "chopped", "thawed", "defrosted", "drained", "rinsed"]

    /// The amount and food of a saved name that opens "about 2 onions": imports once kept that whole line as the name, with no amount.
    /// nil for any other name, when it leaves no food, and when the number says which food or its size ("about 70% dark chocolate").
    static func amountAfterAbout(in name: String) -> Parsed? {
        // Remembered: every row of a recipe asks each time it draws.
        amountsAfterAbout.value(for: name, compute: readingAmountAfterAbout)
    }

    private static let amountsAfterAbout = MemoCache<String, Parsed?>(maxSize: 500)

    private static func readingAmountAfterAbout(in name: String) -> Parsed? {
        let about = #"^\s*"# + NumberText.about
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        // A long name takes seconds to read, and no ingredient is one.
        guard name.count <= 300, let opening = name.range(of: about + #"\s*"#, options: options),
              !numberNamesTheFood(name[opening.upperBound...]) else { return nil }
        let parsed = parse(name.replacingOccurrences(of: #",?\s+or\s+so\b"#, with: "", options: options))
        guard parsed.quantity > 0, !parsed.name.isEmpty, parsed.name.range(of: about, options: options) == nil else { return nil }
        return parsed
    }

    /// "80/20 ground beef" and "12in baguette" say which to buy, not how many; "15/16 oz" is an amount.
    private static func numberNamesTheFood(_ text: Substring) -> Bool {
        if text.range(of: #"^\d+\s*in\b(?!-)"#, options: [.regularExpression, .caseInsensitive]) != nil { return true }
        guard let ratio = text.range(of: #"^\d{2,}/\d+(?=\s)"#, options: .regularExpression) else { return false }
        return parseQuantity(String(text[ratio])) > 1
    }

    /// Whether a saved "about 2 onions" can show another amount: one amount, then a food with no other number, so nothing left in the
    /// line disagrees with it. "About 1 or 2 onions", "about 1 lb 2 oz carrots" and "about 12 inch baguette" can't.
    static func scalesAfterAbout(_ name: String) -> Bool {
        normaliseUnicodeFractions(name).range(of: scalableAboutPattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static let scalableAboutPattern: String = {
        let mixed = #"\d+\s+(?:(?:and|&)\s+)?\d/\d{1,2}(?!\d)"#
        let number = #"(?:\d/\d{1,2}|\d+(?:[.,]\d+)?)(?![\d/])"#
        let another = #"(?!\s*[-–]?\s*(?:or\b(?!\s+so\b)|and\b|&|to\b|in\b|inch(?:es)?\b|spice\b|x\b|(?:degree|day|week|month|year|hour|minute)s?\b))"#
        // After a comma or in brackets, a size is how to cut it: "cut into 1-inch pieces".
        let food = #"[^\d,(]*(?:[,(](?:\D|\d+(?:[./]\d+)?[\s-]*(?:inch(?:es)?|[cm]m)\b)*)?$"#
        return #"^\s*"# + NumberText.about + #"\s*"# + "(?:" + mixed + "|" + number + #"(?:\s*(?:[-–—]|to\b)\s*"# + number + ")?)" + another + food
    }()

    /// "flour" for a saved "about flour", and "tomatoes" for "about 2- tomatoes": the same imports lifted a measured amount and left what
    /// stood before it. "Roughly chopped" is a cut, and a number that no range follows says which food, as in "5-spice".
    static func withoutAbout(_ name: String) -> String {
        // Compiled once: every measured food on a list comes through here.
        guard let match = leftAboutRegex?.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
              let left = Range(match.range, in: name) else { return name }
        return withoutOf(String(name[left.upperBound...]))
    }

    private static let leftAboutRegex: NSRegularExpression? = {
        let cut = #"roughly\s+(?:\p{L}{2,}ed|cut|chop|torn|broken|ground)\b"#
        let lowerOfARange = #"(?:\d[\d./]*\s*(?:[-–—](?!\p{L})|(?:to|or)\b)\s*)?"#
        return try? NSRegularExpression(pattern: #"^\s*(?!"# + cut + ")" + NumberText.about + #"\s*"# + lowerOfARange + #"(?=\p{L})"#,
                                        options: .caseInsensitive)
    }()

    /// The food after an amount, without the "of" that joined them ("de", "di", "d'" in FR/ES/IT/PT).
    private static func withoutOf(_ name: String) -> String {
        name.replacingOccurrences(of: #"^of\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
            // Lower-case only, so brands keep their words: "De Cecco spaghetti", "d'Anjou pears".
            .replacingOccurrences(of: #"^(?:de|di)\s+(?=\p{Ll})|^d['’](?=\p{Ll})"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// "400g tins", "8 oz packages": a measured pack, for the count-before-pack rule in step 4b.
    static let packSizePattern =
        #"\d+(?:\.\d+)?\s*(?:g|grams?|kg|ml|l|oz|lbs?)\.?\s+"# + packWords

    static let packWords = #"(?:tins?|cans?|jars?|packs?|packets?|packages?|pots?|tubs?|cartons?|bottles?|bags?|box(?:es)?|sachets?|blocks?|bars?)(?!\p{L})"#

    /// "1,250 g" → "1250 g", "12,500" → "12500", "1,250.5" → "1250.5": 1–3 digits (not 0) then 3-digit comma groups
    /// are thousands. Left for the decimal-comma rule: "1,5", "1,25", "0,250", and one group before a kg / l / lb
    /// spelling in `UnitConversion.unitSynonyms` ("1,500 kg", "1,500 litros" are a European 1.5, never 1500 at home). `unit` is the amount field's unit; a line's
    /// unit is read from the text after the number.
    static func joiningThousands(_ text: String, unit: String? = nil) -> String {
        guard let range = text.range(of: #"^[1-9]\d{0,2}(?:,\d{3})+(?![\d,])"#, options: .regularExpression) else {
            return text
        }
        let number = text[range]
        let after = unit ?? String(text[range.upperBound...])
        let word = after.trimmingCharacters(in: .whitespaces).prefix { $0.isLetter }.lowercased()
        let largeUnit = ["kg", "l", "lbs"].contains(UnitConversion.unitSynonyms[word] ?? word)
        if largeUnit && number.filter({ $0 == "," }).count == 1 { return text }
        return text.replacingCharacters(in: range, with: number.replacingOccurrences(of: ",", with: ""))
    }

    /// ".5" → "0.5". Left alone: "1.5", "no.5", "1 .5" (may be a split "1.5"), dots that lead to an amount ("flour . . .5 kg"),
    /// sizes and percentages (".5cm piece ginger"), and a dot that strayed there: ".1/2 cup", ".2 x 400g", or ".500 g", since
    /// nobody weighs half a gram to three decimals.
    static func addingLeadingZeros(_ text: String) -> String {
        text.replacingOccurrences(of: missingZeroPattern, with: "0.", options: [.regularExpression, .caseInsensitive])
    }

    /// Whether `line` opens with an amount like ".5 kg". Needs a unit that isn't a length: ".1 Preheat the oven" and
    /// ".5 inch thick" are lines of a method.
    static func startsWithBarePointAmount(_ line: String) -> Bool {
        line.range(of: barePointAmountPattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// A number, with any range or second number, that ends as a size or percentage: "5cm", "70-80%", "5 per cent".
    private static let sizeOrPercentage = #"(?:[\d.,/\s–—-]|to\b)+(?:%|per ?cent\b|[cm]m\b)"#

    private static let missingZeroPattern: String = {
        let notInANumberOrLeader = #"(?<![\p{L}\d./…])(?<!\d,)(?<![\d…]\s{1,9})(?<!(?:^|[^\p{L}])\.\s{1,9})"#
        let strayed = #"(?!\d{3,}\s*(?:"# + spellings { ["g", "ml"].contains($0) } + #")(?!\p{L}))(?!\d+(?:\s+\d+)?\s*[./x×]\s*\d)"#
        return notInANumberOrLeader + #"\.(?=\d)"# + strayed + "(?!" + sizeOrPercentage + ")"
    }()

    private static let barePointAmountPattern =
        #"^[-•*]?\s*\.\d+(?:\s*[-–—]\s*\d*\.?\d+)?\s*(?:"# + spellings { $0 != "inch" } + #")(?!\p{L})"#

    /// Every spelling of the units `isWanted` picks by canonical name, as a regex alternation.
    private static func spellings(where isWanted: (String) -> Bool) -> String {
        UnitConversion.unitSynonyms.filter { isWanted($0.value) }.keys
            .sorted().map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
    }

    /// First embedded "<number><unit>" in a name-first line (e.g. "flour 200g", "butter: 60g", "sugar 3tsp"),
    /// with the amount lifted out and the rest returned as the name. Requires a real unit token (so trailing
    /// scale artifacts like "chopped 50" or bare counts like "eggs 4 2" don't false-match).
    /// `leavingLaterFoods`: an amount that measures a later food ("salt and 1 tsp paprika") stays in the line, which then gives none.
    private static func extractEmbeddedAmount(from line: String, leavingLaterFoods: Bool = true) -> (quantityText: String, unit: String, name: String)? {
        guard let regex = try? NSRegularExpression(pattern: embeddedAmountPattern, options: [.caseInsensitive]),
              let amount = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else { return nil }
        let text = AmountRange.takingLargest(measured: line, by: amount.range.location)
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges >= 3 else { return nil }

        let quantityText = ns.substring(with: m.range(at: 1))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let rawUnit = ns.substring(with: m.range(at: 2)).lowercased()
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let unit = UnitConversion.unitSynonyms[rawUnit] ?? rawUnit

        // "Flour, about 200g" and "paprika 1 tsp/5 ml" keep neither the "about" nor the second measure in the name.
        let before = ns.substring(to: m.range.location)
            .replacingOccurrences(of: NumberText.about + #"\s*(?=(?:\d+\s*(?:[-–—]|to\b|or\b)\s*)?$)"#, with: "", options: [.regularExpression, .caseInsensitive])
        // With the food before the amount, one after the slash is another: "milk 200ml/200g yoghurt".
        let foodFollows = before.range(of: #"(?:^|[,;&+])\s*(?:\d+\s*(?:[-–—]|to\b|or\b)\s*)?$"#, options: .regularExpression) != nil
        let after = ns.substring(from: m.range.location + m.range.length)
            .replacingOccurrences(of: alternateMeasurePattern + (foodFollows ? "" : #"(?=\s*(?:$|[,;]))"#), with: " ",
                                  options: [.regularExpression, .caseInsensitive])
        // "Salt, 1.3kg onions" isn't 1.3 kg of salt; "olive oil 2 tbsp, 200g onions" is 2 tbsp of oil.
        if leavingLaterFoods, SeasoningLine.measuresLaterFood(in: text, after: before, before: after) {
            // "Salt, 1.3-2kg onions" lists its onions only once the range is one amount.
            return text != line && SeasoningLine.foodsApart(in: line) == nil ? ("", "", text) : nil
        }
        // "Rice, 2 cloves garlic" isn't 2 cloves of rice.
        if FoodsBesideGarlic.measuresGarlic(in: text, after: before, before: after)
            || FoodsBesideGarlic.measuresFoodAfterBareRoot(in: text, after: before, from: ns.substring(from: m.range.location)) { return text != line ? ("", "", text) : nil }
        // "Salt and scant 1/2 tsp pepper" ends in its word, as "1 scant tsp pepper" does.
        let heaped = heapedUnits.contains(unit) ? before.range(of: heapedBeforeNumber, options: [.regularExpression, .caseInsensitive]) : nil
        let word = heaped.flatMap { opening in heapWords.first { before[opening].lowercased().contains($0) } }
        var name = ((heaped.map { String(before[..<$0.lowerBound]) } ?? before) + " " + after)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,:;-"))
        name = name.replacingOccurrences(of: #"^of\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
        name = name.trimmingCharacters(in: .whitespaces)

        guard !name.isEmpty else { return nil }
        return (quantityText, unit, word.map { "\(name), \($0)" } ?? name)
    }

    /// Non-anchored "<number> <unit>" for the name-first fallback; units longest-first so "grams" beats "g".
    private static let embeddedAmountPattern: String = {
        let alternatives = UnitConversion.unitSynonyms.keys
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
            .map { NSRegularExpression.escapedPattern(for: $0) }
            .joined(separator: "|")
        // `\p{L}`, not A–Z: "2 ملح" must not read the "مل" (ml) at the start of a longer word as a unit.
        return #"(\d+(?:\.\d+)?(?:\s+\d+/\d+)?|\d*/\d+)\s*("# + alternatives + #")(?!\p{L})"#
    }()

    // MARK: - Quantity

    private static func extractQuantity(from text: String) -> (quantity: String, remaining: String) {
        // Range "3/4 - 1" / "2 to 3": take upper bound (trailing-digit requirement keeps "2 tomatoes" from matching "to").
        if let m = firstMatch(#"^[\d./]+\s*(?:[-–—]|to)\s*([\d./]+)(?:\s+|$)"#, in: text) {
            return (m.group(1), m.remainder)
        }
        // Mixed number "1 1/2" — whole part 1–2 digits; a 3+ digit "whole" before a fraction is a scrape
        // artifact ("4210526316 1/2"), left for the simple rule + artifact loop to split.
        if let m = firstMatch(#"^(\d{1,2}\s+\d+/\d+)(?:\s+|$)"#, in: text) {
            return (m.group(1), m.remainder)
        }
        // Simple integer / decimal / fraction.
        if let m = firstMatch(#"^(\d+(?:\.\d+)?(?:/\d+)?|\d*/\d+)(?:\s+|$)"#, in: text) {
            return (m.group(1), m.remainder)
        }
        return ("", text)
    }

    /// "800", "3", "2.5" — whole numbers without a trailing ".0"; 3 decimals so 3 × 0.1 isn't "0.30000000000000004".
    /// Callers keep `value` under 10^8 (pack size < 100 000, count ≤ 999), so `Int(_:)` can't trap.
    private static func formatted(_ value: Double) -> String {
        let rounded = (value * 1000).rounded() / 1000
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(rounded)
    }

    /// Converts quantity text to Double; returns 0 for missing/unparseable (no stated amount), never a fabricated 1.
    static func parseQuantity(_ s: String) -> Double {
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return 0 }
        if let d = Double(trimmed) { return d }
        // Mixed number "1 1/2".
        let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
        if parts.count == 2, let whole = Double(parts[0]), let frac = parseFraction(parts[1]) {
            return whole + frac
        }
        if let frac = parseFraction(trimmed) { return frac }
        return 0
    }

    private static func parseFraction(_ s: String) -> Double? {
        let parts = s.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let num = Double(parts[0].trimmingCharacters(in: .whitespaces)),
              let den = Double(parts[1].trimmingCharacters(in: .whitespaces)),
              den != 0 else { return nil }
        return num / den
    }

    // MARK: - Unit

    /// Canonical unit, the unit as written ("Cloves"), and the text after it.
    private static func extractUnit(from text: String) -> (unit: String, written: String, remaining: String) {
        guard let m = firstMatch(unitPattern, in: text, caseInsensitive: true) else {
            return ("", "", text)
        }
        let written = m.group(1).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let matched = written.lowercased()
        let canonical = UnitConversion.unitSynonyms[matched] ?? matched
        return (canonical, written, m.remainder)
    }


    /// Every unit spelling, longest-first ("tablespoons" beats "tbsp", "lb" beats "l"), as a regex alternation.
    private static let unitAlternatives: String = UnitConversion.unitSynonyms.keys
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
        .map { NSRegularExpression.escapedPattern(for: $0) }
        .joined(separator: "|")

    /// Anchored unit, optionally abbreviated with a dot ("tbsp."), trailed by \s/end so a unit never eats a name
    /// ("l" vs "lemon") — or by "/" when a second measure follows ("225g/8oz").
    private static let unitPattern = "^(\(unitAlternatives))\\.?(?:\\s+|$|(?=/))"

    /// "/8oz ", "/ 5-10 ml", "/about 200g" or "/1lb 2oz" right after the first unit: the same amount in another system, once or more.
    private static let alternateMeasurePattern = {
        let number = #"[\d.,/]+(?:\s+\d+/\d+|\s*[-–—]\s*[\d.,/]+)?"#
        let measure = #"\s*/\s*(?:"# + NumberText.about + #"\s*)?"# + number + #"\s*(?:"# + unitAlternatives + #")\.?(?:\s+\d+\s*(?:oz|ounces?)\b\.?)?"#
        return #"^\.?(?:"# + measure + #")+(?:\s+|$|(?=[,;]))"#
    }()

    // MARK: - Heaped spoons

    private static let heapWords = ["heaped", "heaping", "rounded", "level", "scant"]
    private static let heapedUnits: Set<String> = ["tsp", "tbsp", "cup", "handful"]
    /// The end of what stands before a number: "scant " in "sugar, scant 1/2 cup".
    private static let heapedBeforeNumber = #"(?:\b(?:1|an?|one)\s+)?(?:\bvery\s+)?\b(?:"# + heapWords.joined(separator: "|") + #")\s+$"#

    /// "heaped" and "tsp cumin" for "heaped tsp cumin": how full a spoon, cup or handful of some food is. nil for any other text.
    private static func heapedMeasure(in text: String) -> (word: String, measure: String)? {
        // Every line comes through here, and hardly any says it.
        guard saysHeaped(text), let match = firstMatch(heapedPattern, in: text, caseInsensitive: true) else { return nil }
        return (match.group(1).lowercased(), match.remainder)
    }

    private static let heapedPattern = "^" + heapedAnywhere
    private static let heapedAnywhere = #"\b(?:very\s+)?("# + heapWords.joined(separator: "|") + #")\s+"# + beforeSpoon
    private static let beforeSpoon = "(?=(?:" + spellings(where: heapedUnits.contains) + #")(?:\.?\s+|/)\S)"#
    private static let heapedNumber: String = {
        let part = #"[\d\#(NumberText.fractionGlyphString)][\d.,/\#(NumberText.fractionGlyphString)]*"#
        // A space matches one way alone, or a row of numbers takes seconds.
        return part + #"(?:(?:\s*(?:[–—&-]|\b(?:to|or|and)\b)\s*|\s+)"# + part + ")*"
    }()
    private static let heapedNumberOrHalf = heapedNumber + #"|half(?:\s+(?:of\s+)?an?)?"#

    /// "1/2 scant cup sugar" for a line that opens "scant 1/2 cup sugar". Not for "scant half a cup", as no step of `parse` reads the half.
    private static func withHeapWordAtItsSpoon(_ line: String) -> String {
        guard saysHeaped(line), let match = firstMatch("^" + heapedAmount(heapedNumber), in: line, caseInsensitive: true) else { return line }
        // "Scant 2 cups to 2 1/2 cups" is one range, which the word would cut.
        let amount = AmountRange.takingLargest(opening: match.group(2) + " " + match.remainder)
        return amount.replacingOccurrences(of: "^(" + heapedNumber + #")\s*"# + beforeSpoon, with: "$1 \(match.group(1)) ", options: [.regularExpression, .caseInsensitive])
    }

    /// The word before the number of its spoon or cup: "scant 1/2 " and "1 scant 1/2 " in "1 scant 1/2 cup sugar". Not in "2 scant 1/2
    /// cups", which are two halves.
    private static func heapedAmount(_ number: String) -> String {
        let counted = #"(?<!(?:[\d\#(NumberText.fractionGlyphString)]|\b(?:two|three|four|five|six|seven|eight|nine|ten))\s)"#
        return #"\b"# + counted + #"(?:(?<![./,])(?:1|an?|one)\s+)?(?:very\s+)?("# + heapWords.joined(separator: "|") + #")\s+("#
            + number + #")\s*"# + beforeSpoon
    }

    /// `saved` without how full its spoon is, which would hide the pepper in "salt, heaped, 1 tsp pepper". It has its unit back when an
    /// older import left the spoon in the name: 1 of "heaped tsp cumin" is 1 tsp of cumin.
    static func readingHeaped(_ saved: Ingredient) -> Ingredient {
        let name = saved.writtenName
        if saved.unit.trimmed.isEmpty, let heaped = heapedMeasure(in: name) {
            let read = parse(heaped.measure)
            return saved.renamed(read.name).withAmount(saved.baseQuantity, unit: read.unit)
        }
        guard saysHeaped(name) else { return saved }
        // 1 of "scant 1/2 cup sugar" is half a cup.
        if saved.unit.trimmed.isEmpty, name.range(of: "^" + heapedAmount(heapedNumber), options: [.regularExpression, .caseInsensitive]) != nil {
            let read = parse(name)
            if read.quantity > 0 {
                return readingHeaped(saved.renamed(read.name).withAmount(read.quantity * (saved.baseQuantity > 0 ? saved.baseQuantity : 1), unit: read.unit))
            }
        }
        return saved.renamed(name.replacingOccurrences(of: heapedNotePattern, with: "", options: [.regularExpression, .caseInsensitive]))
    }

    private static let heapedNotePattern = #"(?<!\s)\s*,\s*(?:"# + heapWords.joined(separator: "|") + #")(?=\s*(?:[,;(]|$))"#

    /// `line` without how full its spoons, cups and handfuls are: "salt, 1 tsp paprika" for "salt, 1 heaped tsp paprika", and
    /// "salt, 1/2 cup sugar" for "salt, 1 scant 1/2 cup sugar".
    static func withoutHeapWords(_ line: String) -> String {
        guard saysHeaped(line) else { return line }
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        return line.replacingOccurrences(of: heapedAmount(heapedNumberOrHalf), with: "$2 ", options: options)
            .replacingOccurrences(of: heapedAnywhere, with: "", options: options)
    }

    private static func saysHeaped(_ text: String) -> Bool {
        heapWords.contains { text.range(of: $0, options: .caseInsensitive) != nil }
    }

    // MARK: - Unicode fractions

    static func normaliseUnicodeFractions(_ s: String) -> String {
        // "1⁄2" (U+2044) and "1‑1/2" (U+2011) as ASCII first, the same reading as timers and recipe times.
        var result = NumberText.joiningDashedFractions(NumberText.plain(s))
        guard result.contains(where: NumberText.fractionGlyphs.contains) else { return result }
        for fraction in NumberText.fractions {
            // Surround with spaces so "1½" → "1 1/2 " rather than "11/2 ".
            result = result.replacingOccurrences(of: String(fraction.glyph), with: " \(fraction.top)/\(fraction.bottom) ")
        }
        return result
    }

    // MARK: - Regex helper

    private struct MatchResult {
        let groups: [String]
        let remainder: String
        func group(_ i: Int) -> String { i < groups.count ? groups[i] : "" }
    }

    private static func firstMatch(_ pattern: String, in text: String, caseInsensitive: Bool = false) -> MatchResult? {
        let options: NSRegularExpression.Options = caseInsensitive ? [.caseInsensitive] : []
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        var groups: [String] = []
        for i in 0..<match.numberOfRanges {
            let r = match.range(at: i)
            groups.append(r.location == NSNotFound ? "" : ns.substring(with: r))
        }
        let remainder = ns.substring(from: match.range.location + match.range.length)
        return MatchResult(groups: groups, remainder: remainder)
    }
}
