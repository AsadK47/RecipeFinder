# Decisions — why things are the way they are

Durable record of choices made while building RecipeFinder: options rejected, tradeoffs accepted, constraints
discovered. Newest first. Each entry moves here from `WORK.md` Decisions when its item lands, so the reasoning
survives after the handoff is cleared. Read the entry for an area before "fixing" something that looks odd there.

## 2027-01-02 · A food's aisle is looked up by its words; the unit suite may take 840 s (6bc7b130)
`CategoryClassifier.mostSpecificMatch` finds keywords by their first word's singular instead of checking all 741. In one process on the CI Mac (53291797959, `agent/unit-suite-time-probe`, old and new side by side) a lookup went from about 3 ms to about 0.005 ms. Main's code at add2cfab and the landed code gave the same aisle and suggestion on 21,729 names (the snapshot's, test strings, every keyword and 5,000 generated). The whole suite isn't shown to be faster: 408 s in the landing run (53305001610) and 374 s in an earlier green one, against 295 to 490 s on 2 Jan. Rejected: remembering each keyword's words in `IngredientWordMatcher.matches` (no gain with 3 threads on its one lock). Test's limit goes from 660 to 840 s: that saves runs cut after their last test (53223124592, and main's 53293774681), not a host as slow to start as 53252208212. Two reviewers on each half. **Pre-mortem:** (1) a tie goes to the wrong aisle → `tiesKeepAisle`, seen failing with the order flipped; (2) a plural is missed → `keepsTheFirstLetter`; (3) a longer limit loses the log → `test_workflow_step_caps.py`.

## 2027-01-02 · Three foods with commas are a list with no oil or sauce needed (Chillies (zz14), 2ea64e0b)
A list no longer needs oil or a sauce, just three foods with an aisle, one of them not meat. Two stay one food, as "rice, cooked, prawns" may be. A list's jar rule is its own (`isPacketSayingItsFoods`), as ketchup or coconut milk beside foods is no jar of them. "Beans, kidney" and "stock, chicken" are asked of `KindOfFood`, but not after noodles or tomatoes, where the meat is as likely a food. Kinds, "such as" and dishes (`meatsAmongFoods`) are asked of lists with no flavour alone: asked of all, "olive oil, stock, prawns" went from 1 day to 360 (both reviews). **Pre-mortem:** (1) raw meat keeps its year → `meatInAListOfFoodsIsTheMeat`, `meatAfterTheOilKeepsNoLonger`; (2) a packet, note or kind goes to the meat → `listOfFoodsNamingNoRawMeatIsNoMeat`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · An amount after "and" is the food's that follows it (Seasoning lines (uu), 5b0bc495)
`SeasoningLine.seasonings(splittingMeasured:)` now asks only that the second of two foods opens with an amount; the first may have none ("salt and 1 tsp paprika"). `measuresLaterFood` asks `foodsApart`, which reads both forms, so the import leaves the line whole with no amount, as it does for "salt, 1 tsp paprika" (681cee26); this replaces the note below that the import doesn't use `splittingMeasured`. So that an unchanged web page or another app's file isn't taken for a changed recipe, `IngredientLineParser.comparable` reads the new form as older imports saved it (1 tsp of "salt and paprika"); comma lines aren't read back, as before. The rows "salt and 1 tsp paprika" (1 tsp), "cumin and 1 tsp paprika" (one line) and "Ginger And 1 Onion" held the bug and now expect two foods. `fruitForJuice` takes the spoonful before the juice with it, or the number of lemons is lost. Accepted: the recipe row doesn't scale. **Pre-mortem:** (1) one food read as two → `anAmountAfterAndThatIsntAnotherFoods`; (2) saved recipes look changed → `anOlderReadingOfAnAmountAfterAndIsNotAChange`, `dedupeIgnoresWhoseAmountFollowsAnd`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Three foods or more with commas are a list, and a list with a flavour is read for its meat (Chillies (zz6), (zz3), 346d18aa)
`CategoryClassifier.foodsListed` turns the commas, "or" and "&" of a line into "and" and asks `meatsBesideFlavour` the same question, so jars and food named after meat follow the rules they had. Two foods stay one, as "salt, beef" may be. A list ends at a note: a part that opens with "in", "on", "served" or "contains", or an unknown word before "with" ("great with prawns"). An unknown word before "and" is food: the first version dropped the whole part, and "olive oil, mixed veg and chicken" kept 360 days. The first food's meat counts too, alone only in a list: counted everywhere, "Sardines With Tomato Sauce" went from a tin's year to a day. "Chicken, beef or vegetable stock" is folded to the stock first. No cap on the number of parts ((zz18)). **Pre-mortem:** (1) raw meat keeps its year → `meatInAListWithAFlavourIsTheMeat`, `meatAfterTheOilKeepsNoLonger`; (2) a note, jar or packet goes to the meat → `listNamingNoRawMeatIsNoMeat`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Any sauce or paste flavours the meat beside it, except a tomato or pasta sauce that comes first (Chillies (zz5), b946643d)
`CategoryClassifier.isFlavourOfMeat` adds every name ending in "sauce" or "paste" to `isCupboardFlavour`, for meat alone: "carrots with oyster sauce" files as before. Sauces that may hold their meat (`saucesSoldWithMeat`) stay a jar when they come first ("tomato sauce and beef"), not after another food. A meat before "in" is the food, not the flavour ("chicken in oyster sauce"). Only chilli oil "with" something stays one jar; sweet chilli sauce with chicken is the chicken. A curry paste "with shrimp" now gets the shrimp's day: too short on a jar, where the old year was too long on raw chicken. **Pre-mortem:** (1) raw meat keeps its year → `meatAfterAnySauceIsTheMeat`, `meatAfterTheOilKeepsNoLonger`; (2) a jar goes to the meat → `sauceOrFoodNamingMeatIsNoMeat`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Meat beside oil or soy sauce is the meat whatever food comes first (Chillies (zz1), (zz2), 7bafd74d)
One-word flavours (salt, honey) already lost to the meat on any line; two-word ones ("olive oil", "soy sauce") won, so the rule that asked for a vegetable first now asks only that the first food isn't sold ready (`isSoldWithItsFlavour`). A word its lists lack gives a date too short, not too long. "Chilli oil with crispy prawns" stays the jar, and "honey on salmon" stays the honey, as "on" says what it goes on. With no joining word, the food after the flavour must have fewer words than the line, or asking its aisle never ends (crashed on a sweep, before landing). A flavour is looked for in six words at most: every length asked made 200 words take 26 s. Rejected: "noodles", "bits", "lettuce" and "mix" as words that end no meat, since "chicken on noodles" and "mushroom mix with olive oil and prawns" went from 1 day to 360. **Pre-mortem:** (1) raw meat keeps its year → `meatAfterTheOilKeepsNoLonger`; (2) a jar goes to the meat → `jarOrFoodNamingMeatIsNoMeat`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Meat is read beside a vegetable only when oil, honey, salt or the like is on the line too (Chillies (tt), 7303b73f)
`CategoryClassifier.meatsBesideFlavour` reads the food's own clause, and a later part only if it opens with "with" or "and". The first version read every comma part with no flavour needed: it moved 11 existing test rows ("onions, pickled, cockles") and filed "garlic, 1 onion, chicken" as meat, so it was narrowed. `ShelfLife` asks it whatever aisle the row is in, except the tins, so a row put away with the oils before is dated by its meat. `madeFromMeat` lists the last words of food that keeps ("goose fat", "chicken rub"); a word it lacks gives a date too short, not too long. **Pre-mortem:** (1) raw meat keeps its year → `meatAfterTheOilKeepsNoLonger`; (2) stock, a seasoning or a jar goes to the meat → `namedAfterMeatAfterTheOilIsNoMeat`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · A seasoning named after a meat is read by its whole line, and by its amount in a recipe (Foods named after an animal (b), (c), 0119bf25)
`AnimalNamedFood` takes "chicken seasoning" for the spice when the line is that name alone, or after spoons or packs: "500g chicken seasoning to taste" is meat that lost its comma. Groceries keeps a typed line as written, but a recipe's buy name drops the amount and the cut, so `meatWithSeasoning` asks there: a count above 1, a piece or slice, 100 g, 4 oz or ¼ lb and up, or a word a seasoning hasn't ("diced") lists it as "Chicken And Seasoning", which every later reader of the name files as meat. Rejected: listing "Chicken", as 100 g may be a big batch of the spice; asking in `CategoryClassifier`, which never sees the amount. Packs stay the seasoning's, as sachets are sold so. **Pre-mortem:** (1) raw meat gets 360 days → `meatThatLostItsCommaBeforeSeasoningIsListedAsMeat`; (2) a real seasoning goes back to the meat → `moreFoodNamedAfterAnAnimalIsTheFood`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Butter among the fats is dated as butter unless a closed list says otherwise (41adaf9d)
`ShelfLife.fridgeSpreads` adds the table's own butter and margarine to the guess for any name under Oils & Fats, and the shortest date wins. The list names what isn't dairy butter ("cocoa", "clarified", "powder"), not what is: a word it lacks gives a date too short, where a list of allowed words would leave brands ("Kerrygold butter") at the oils' year. Left out of the list: "ghee" and "oil", as "ghee, butter" are two foods and the comma is dropped. "Butter or ghee" gets butter's 30 days, as the cook may have bought either.

## 2027-01-02 · Any fruit or vegetable with oil, syrup, salt, vinegar or soy sauce is the produce, and dressed it keeps 3 days at most (Chillies (nn), (oo), (rr), aff26e6b)
`CategoryClassifier.produceFlavoured` is the peppers' rule (0d65d8d3, was `peppersFlavoured`) asked of any food filed under Produce, with garlic, herbs and other produce allowed beside the oil; `ShelfLife` takes what keeps least. Other produce is capped at the category's 3 days, as older tests hold "potatoes roasted with brown sugar" to; peppers keep their own 4 or 7, and raisins and dates, 180 days or more alone, aren't capped. Meat is looked for in the notes alone: "duck fat" and "oyster mushrooms" are neither. A jar named anywhere on the line leaves it as it was. Rejected: one vegetable with "and" ("lemon and olive oil"), as "garlic and salt" is a seasoning. **Pre-mortem:** (1) a jar, spice or meat becomes a vegetable → `produceBesideMoreKeepsThatAisle`; (2) a date gets longer → `produceWithCupboardFlavoursKeepsNoLonger`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Beside garlic, a food with no amount takes the name of its kind (Foods with no aisle (yy2), b53c00eb)
"Garlic, 1 onion, beans, kidney, 400g" lists Kidney Beans 400g (`KindOfFood.named`). Rejected: listing plain "Beans 400g", as the line does without garlic: "milk, coconut" would buy milk. So "cheese, cheddar, grated" beside garlic is now Cheddar Cheese, was Cheese. Two words that may be two foods stay as they were: a seasoning ("pepper, cayenne"), a plural ("tomatoes, cherries"), `boughtAlone`, and beef's cuts after another meat. **Pre-mortem:** (1) two foods become one → `aFoodOfItsOwnIsNoKindOfTheOneBefore`; (2) the amount goes to the wrong food → `aFoodWithNoAmountIsListedByItsKind`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · Peppers with syrup, oil or salt are the peppers, and a stuffing can only shorten a date (Chillies (ee) to (gg), (ii), 0d65d8d3)
`CategoryClassifier.peppersFlavoured` (`produceFlavoured` since aff26e6b) names the peppers before "with", "w/", "+", "&" or "and" when every other part ends in a sweetener, oil or seasoning, and both the aisle and the days use it. It was widened from syrups to oils and salt because the cause is the same: the last word answered for the peppers. With "and" the peppers must be plural, as "chilli and salt" is a seasoning. Any other food on the line leaves it as it was, and meat in a note still wins. Plain "peppers" are the vegetable only when stuffed or to be stuffed, never after "black", "Sichuan" and the like. `ShelfLife` takes the shortest of the line's own days and each stuffed meat's. Rejected: replacing the line's days by the stuffing's, which took "chicken breast stuffed with lamb" from 1 to 3; and doing every vegetable at once, left as (rr). **Pre-mortem:** (1) a jar or spice becomes a vegetable → `pepperBesideMoreKeepsThatAisle`, `spiceForStuffingStaysASpice`; (2) meat beside the peppers gets their days → the "with cod" row there, `stuffedPepperKeepsAsItsMinceInAnyAisle`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-02 · An animal comes off a food's name only when every other word is on a closed list (b1f4106a)
`AnimalNamedFood` reads "duck eggs, beaten" as "eggs, beaten" for the aisle and the days alike, and leaves any line with a word it doesn't list as it was. Rejected: a list of what blocks it (cooked words, dishes, meat beside it; first version, d9a8e3d9): both reviewers found dozens of meats and dishes it lacked, each getting a longer date. Rejected: changing `DietaryInference`, which decides what a diet allows. "Chicken eggs" stay with the poultry, as "whole chicken eggs" is likelier a lost comma. "Goat butter" counts only alone; "goat's butter" may have an amount or a note since 0119bf25. The cost: "goat's cheese with honey" stays with the meat, the shorter date. **Pre-mortem:** (1) meat gets a longer date → `meatBesideAFoodNamedAfterAnAnimalIsTheMeat`; (2) a tin loses "Canned" → `cannedFoodAlsoSoldFreshIsNamedCanned`; (3) the aisle is right and the date isn't → `foodNamedAfterAnAnimalKeepsItsOwnDays`.

## 2027-01-01 · A vegetable stuffed with meat or fish files with the meat or fish (Chillies (z), (aa), f66a077e)
It holds for every vegetable, and for plain "peppers", which file as the spice. The stuffing is read one food at a time with `categorize`. Rejected: `meatBeside`, which reads word by word and put "stuffed with goat's cheese" with the meat; and testing `notMeatWords` on the whole line, which let "chicken and vegetables" keep 3 days. Something still to be stuffed stays a vegetable. `matchNamedLast` calls the "pepper" of a fresh kind Produce, so every sweetener rule gets it at once; the cost is that "piquillo peppers with honey" gets 3 days and not the jar's 360. **Pre-mortem:** (1) peppers to be stuffed later keep a day → `vegetableNotYetStuffedWithMeatIsProduce`; (2) ghost pepper honey or black pepper becomes a vegetable → `cupboardPepperWithHoneyStaysThere`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-01 · Beside garlic, a food may be said with its kind, from a closed list of words (Foods with no aisle (uu2), ee3eb555)
`KindOfFood` takes the words said before a food ("king", "tinned", "stewing") off its front, then asks the lists as before; a meat with its cut ("lamb mince") and a fish with "fillet" count too. Rejected: any phrase whose last word is a food, which would take "size of an egg" (AGENT_LESSONS 138). A preparation between a food and its amount is skipped only for another food, as both reviewers found "garlic, cheese, cheddar, grated, 200g" giving the cheddar the 200 g. Mince after burgers, meatballs or kebabs is their kind, beef too, which main listed: a note lost costs less than a food nobody asked for. "Creme fraiche" and "gruyere" had no aisle without their accents, so both are spelling variants now. **Pre-mortem:** (1) a kind lists as a second food → `aKindSaidWithHowItsSoldIsNoOtherFood`; (2) a preparation hands the amount to the wrong food → `preparationBeforeTheAmountKeepsTheFood`; (3) a bundled line moves → `BundledAisleSnapshotTests`.

## 2027-01-01 · Peppadew and piquillo alone are the jar, pimiento is fresh unless the line says jar (Chillies (s), 515b6a7b)
"corno di toro", "peppadew", "pimiento" and "piquillo" are keywords behind every other food, so "chicken with Peppadew" stays chicken. "Peppadew" and "piquillo" are the jar; "pimiento" is fresh, as in a Spanish recipe, unless the line says jar. "Pimento" alone stays under Other: it's also allspice. "Corno di toro" counts as one word, so it doesn't outweigh the chicken beside it. **Pre-mortem:** (1) food that keeps days gets a jar's year → `peppersByNameAloneGiveWay`, `freshChilliPepperKeepsForDays`; (2) a dish moves to the vegetables → `peppersByNameAloneGiveWay`; (3) a bundled line moves → `BundledAisleSnapshotTests`. Rejected after review: reading "jar" anywhere on the line, which gave "6 pimiento peppers, to fill 2 jars" 360 days where it had 3; it now counts only before "for", "into" or "to". Pickled, these names stay a jar only beside onions and other pickles (`isPepperByNameBesideFreshFood`).

## 2027-01-01 · Beside garlic, only a known food counts as another one after a measured food (Foods with no aisle (jj2), 0840559a)
`KindOfFood` takes as another food what the catalogue or `everydayFoods` has in full, and no kind of the food before. Rejected: taking anything with an aisle and listing the kinds (first version, 4f69e6fa): 164 of the challenger's 1,010 kind and note lines gained a food nobody asked for ("size of an egg", "peeled plum"). The cost: a food neither list has is still dropped, as before. The part before is compared too, as "1 onion, beans, kidney, 400g" dropped the beans and listed kidney. **Pre-mortem:** (1) a kind lists as a second food → `aKindOfAMeasuredFoodIsNoOtherFood`; (2) a food is still dropped → `aFoodWithItsAmountAfterAMeasuredFoodIsAnother`; (3) a bundled recipe's list moves → `BundledAisleSnapshotTests`.

## 2027-01-01 · A long or Turkish pepper is fresh in the plural, and piquillo is a jar only by a closed list (Chillies (n), 420dd95d)
"Long pepper" and "Turkish pepper" are spices too, so `freshInThePlural` takes them only as "peppers"; the spice in the plural then reads as fresh, a date too short. Piquillo and Peppadew peppers are sold in jars, so they file as Canned & Jarred. `isJarOfPeppers` asks every word on the line to be one that leaves it a jar. Rejected: a list of words that take it out of the jar ("stuffed", "opened"), which gave "romano peppers or piquillo peppers" 360 days where it had 3. Cuts are skipped before the kind is read ("mixed sliced peppers"). `answersWithTheSpice` still reads `chilliPeppers` alone, so "pickled long peppers and feta" keeps 3 days. **Pre-mortem:** (1) fresh food gets the jar's year → `jarredPepperKindsOutOfTheJar`; (2) a spice files as fresh → `driedPepperShapesAreSpices`; (3) a pickle's date gets longer → `meatBesideThePickledKeepsItsDate`.

## 2027-01-01 · Beside garlic, a count of pieces measures the food before it (Foods with no aisle (kk2), 3da5d2c7)
`FoodsBesideGarlic.inPieces` names the food as the line would with the piece beside it ("bacon, 6 rashers" → "bacon rashers", 6), so it adds up with other recipes' rashers. Pieces come from a closed list by aisle (`piecesByAisle`): "rice, 4 fillets" counts nothing. Steak and ribs are left out, as they are foods alone ("beef mince, 400g steak"). Only foods sold by the head take one, since a head after any other food may be the garlic's. A knob is butter's and bought as a spoonful; after sesame oil it may be the ginger's. Two foods joined by "and", and a second cut ("chicken thighs, 4 drumsticks"), stay as they were. Rejected: a unit of its own ("Bacon 6 rashers"), which wouldn't add up with "6 bacon rashers". **Pre-mortem:** (1) garlic loses its own amount or gains another's → `aCountOfOtherPiecesMovesNowhere`; (2) a list entry does nothing → a row each in `aFoodIsCountedInThePiecesItComesIn`; (3) a food is lost → the "parsley and mint" and "steak" rows.

## 2027-01-01 · A pepper is fresh when a known kind stands before it (Chillies (h), 96048538)
`CategoryClassifier.freshPepperKinds` is a closed list, because "pepper" alone is the spice and an unknown word before it ("lemon", "Sichuan") more often names one. A kind counts only directly before "pepper"; "long" is left out as a spice too, and "hot" and "Turkish" as either. "Mixed", "rainbow" and "orange" may be peppercorns or a blend, so `driedWords` now has the grinder's and blend's words ("cracked", "milled", "grinder", "rub", "spice"); left bare they read as fresh, as a date too short costs a glance. `answersWithTheSpice` keeps the older, shorter `chilliPeppers`, so pickled peppers with cheese keep 3 days. **Pre-mortem:** (1) a spice files as fresh → `driedPepperKindsAreSpices`; (2) food made with a pepper moves → `foodsWithPepperKindsKeepTheirAisle`; (3) a date gets longer → `meatBesideThePickledKeepsItsDate`.

## 2027-01-01 · Beside garlic, an amount alone between commas measures the food before it (Foods with no aisle (fd2), 01d88593)
`FoodsBesideGarlic.measured(_:by:)` gives "400g", "peeled 400g" or "400g tin" to the food before it when that food has no amount and isn't garlic or ginger. Cloves, heads and inches never move, as they may be the garlic's, and a bare number is a count up to 19. Words beside the amount come from a closed list (`wordsWithAmount`), so a note isn't read as a measure. A bare food before such an amount is a food of its own, except after one with an amount written beside it, where it may be the kind ("1 tin tomatoes, plum, 400g"); that drops the rice of "garlic, 3 eggs, rice, 400g", as before (jj2). "And ginger" splits only off a weighed food: "1 tbsp honey and ginger" may be one jar. "Fat", "large" and other sizes mark garlic's cloves, as nobody sizes the spice. **Pre-mortem:** (1) garlic loses its own amount → `anAmountAloneThatIsNotTheFoodsMovesNowhere`; (2) a note or kind lists as food → the "plum" and "frozen" rows; (3) a food is lost → `anAmountAloneAfterALaterFoodIsThatFoods`.

## 2027-01-01 · After bare garlic, the clause an amount sits in decides whose it is (Foods with no aisle (ex2), 2910d613)
`FoodsBesideGarlic.measuresFoodAfterBareRoot` now reads the whole clause round the amount, so "spaghetti 400g" counts as "400g spaghetti" does. That lets notes in too, so `noteOnBareRoot` keeps what is done with the garlic ("pounded to a paste", "rubbed on bread") as the garlic's. It asks for a verb in -ed or "beaten" before "to" or "on", because any word there would also catch "ready to eat apricots". `isMeasuredRoot` no longer counts the paste of "crushed to a paste" as bought paste. Garlic or ginger alone after another food is a food, never a note on it. Chilli splits from garlic by a closed list, as `SeasoningLine` has no fresh chilli. An amount with a clause to itself ("garlic, spaghetti, 400g") still goes to the garlic (fd2). **Pre-mortem:** (1) a note lists as food → `anAmountAfterANoteOnGarlicStaysItsOwn`; (2) a garlic row doubles → the "15g garlic" and "2 cloves garlic" rows of `anAmountAfterGarlicAloneStaysItsOwn`; (3) the food keeps no amount → `anAmountBesideALaterFoodIsNotBareGarlics`.

## 2027-01-01 · An amount after bare garlic is the next food's only when that food is named (Foods with no aisle (er2), 7ff35fb6)
`FoodsBesideGarlic.measuresFoodAfterBareRoot` stops the import lifting an amount to the front of the line when garlic or ginger opens it with none, the amount opens a later clause, and that clause names another food. `saysMoreOfBareRoot` keeps the garlic's own: any clause naming cloves, or only cuts and kinds ("15g paste", "2 frozen cubes"). The line is then saved with no amount, so the recipe shows it as written. Recipes already saved as 400 g of "garlic, spaghetti" stay: which food the weight was is no longer in them. Kept to garlic and ginger, as other openings ("basil, 400g spaghetti") need their own rule (ez2). **Pre-mortem:** (1) garlic loses its own amount → `anAmountAfterGarlicAloneStaysItsOwn`; (2) a note lists as food → its "2 tiny cloves" row; (3) the name depends on `Set` order → the "ginger and chilli" rows.

## 2027-01-01 · A bare number in garlic's bracket is cloves, and "and" splits only a seasoning off (Foods with no aisle (ef2), c9bec8fe)
`SeasoningLine.garlicThenMeasure` reads "(2)" as cloves up to 19, so "(99)" is no amount, and takes spoonfuls in a bracket alone, because after a comma they may be the next food's. Ginger's "(1)" stays unread: it could be a piece, an inch or a footnote. `FoodsBesideGarlic.splittingFoodAfterRoot` splits "2 cloves garlic and basil" only when the food after "and" is a seasoning `SeasoningLine` knows, so "garlic and herb butter" stays one food; "ginger and cloves" stays whole. At the start of a line the amount must be in cloves, heads, inches or spoons, because the import lifts a later food's weight there ("garlic and ginger, 500g chicken" gave 100 cloves). `PieceSize.removed` counts a hyphened piece as 1 only when the line then splits, so a lone piece doesn't scale. **Pre-mortem:** (1) a food named with garlic splits → `garlicOfAnotherFoodIsNotSplitOff`; (2) garlic takes another food's weight → its "500g chicken" row; (3) a lone piece of ginger starts to scale → `aPieceOfGingerScalesBesideOtherFood`.

## 2027-01-01 · A bracket's kind stays beside homemade jam only when the list is otherwise the same (Foods with no aisle (ec2), 0aced21b)
`IngredientLineParser.keepingKindsBesideMade` reads the line twice, with and without the other foods' "(frozen)", "(canned)" or "(dried)", and keeps them only when both readings list the same foods in the same order and give the line the same amount; else the brackets go, as before. Saved names gain a bracket, which `comparable` ignores, so a saved recipe doesn't look changed. It calls `parseKeepingAsides`, never `parse`, and skips lines whose name opens with "about", because the list parses those again and the first version went round for good. Cost: one awkward bracket drops every kind on the line, and such lines take 1.5 to 4 times as long to read. **Pre-mortem:** (1) a kept bracket takes a food off the list → the thyme row; (2) the parser reads its own result for good → the "about 70%" row; (3) a saved recipe looks changed → old and new `comparable` names compared on generated lines.

## 2027-01-01 · A pickle called homemade or opened has days by default (Pickled food (z), cd2c7fad)
`CategoryClassifier.isPickleKeptForDays` runs last, on the aisle every other rule answered (`firstAisle`), and only when that aisle keeps food for months. So meat, dairy, frozen food and cooked rice (`NoLongerDry`) keep their own shorter date, and no date can grow. Words nobody listed don't matter, unlike in `pickledVegetable`, whose closed lists a new word always got past. Other food before the pickle, or a singular vegetable before an unknown word ("pickled pepper crisps"), keeps its aisle. Family names are a closed list, because "Sainsbury's pickled peppers" are the shop's. Rejected: replacing `pickledVegetable`, which also reads lines that say neither ("pickled peppers, cockles"); calling `firstAisle` on each word, which took 9.8 s on a 2,000-word line (1.6 s before). Accepted: a word said of another food on the line can cut a shop jar to 3 days.

## 2027-01-01 · Peppers named with another pickle answer as that pickle, never as the spice (Pickled food (w), ab2fdaf2)
`CategoryClassifier.isPickledJar` leaves "peppers" out of the match only when the whole name would answer with the spice (`answersWithTheSpice`), whose year a jar keeps anyway, so no date can grow. Two wider rules were tried and dropped: reading the last food alone gave "pickled onions with cucumber" 360 days (was 3), and always leaving the peppers out did the same to "pickled red peppers and roasted potatoes". Eggs and cheese beside homemade pickled peppers are Produce, 3 days, not Dairy & Eggs, because that lengthened red peppers with feta to 7. "Spicy" and spoon measures count only once the line says it's the cook's, so "spicy pickled peppers" keeps its year.

## 2027-01-01 · Pickles the cook made or opened are a vegetable with days to go (Pickled food (o), dff989ad)
`CategoryClassifier.pickledVegetable` names the vegetable in either word order, jar or not, and `categorize` files it under Produce once the jar checks have said no. The words before "pickled" are a closed list, so "stuffed pickled gherkins" stays out. Meat or fish on the line (`meatBeside`) wins for peppers, gherkins, samphire and vegetables, which have no vegetable aisle of their own; only a note that starts "to serve" or "for" is left out, because stopping at any "to" hid the prawns in "ready to eat, prawns". Cockles and eel count as Seafood there. Rejected: reading "homemade" anywhere on the line, which would catch "homemade pickled peppers and onions" but also dishes; it stays as edge (w). Accepted: a shop jar typed "peppers, pickled, shop-bought" gets 3 days, a date too short rather than too long.

## 2027-01-01 · Every note after "pickled onions" must be one a jar can have (Pickled food (k), c1adda1d)
`CategoryClassifier.isPickledJarWithItsNotes` reads the notes the food clause leaves out. Each word must be in a closed list (cuts, amounts, brine, "shop-bought"), and the whole line may hold no time and no word for opened, chilled or the cook's own. After "to", "for" or "if" any other word passes, because what it's served with doesn't matter. A pickled vegetable whose note ends the jar is Produce, 3 days: gherkins alone have no aisle, so no date, and peppers are a spice with a year. Meat or fish in the note skips that and files as it did. Accepted: a brand in brackets gives 3 days. Rejected: refusing "leftover" and "cockles" by name, which the next word gets past; sharing the list with "onions, pickled", where "in vinegar" is the cook's work.

## 2027-01-01 · Garlic's bracket is read beside homemade jam, but words already kept aren't reordered (Foods with no aisle (dr2), bfd70ba5)
`IngredientLineParser.droppingAsides` returned early for "(homemade)", dropping every other bracket. It now puts a bracketed garlic or ginger amount before the name first, only when the amount would be lost with its bracket and the line then splits. "Garlic, 2 cloves" keeps its order, because a new order makes a saved recipe look changed (AGENT_LESSONS 124). A recipe saved without the cloves does look changed once; accepted, as the refresh brings the garlic back. Lines over `FoodsBesideGarlic.longestLine` skip it. Rejected: keeping every kind of bracket there too ("peas (frozen)"), a separate change, queued as (ec2).

## 2027-01-01 · "Onions, pickled" is a jar only when nothing else is on the line (Pickled food (g), c2138719)
`CategoryClassifier.isPickledInItsNote` takes closed lists on both sides: before the vegetable only `wordsBeforePickled` and amounts, after "pickled" only `SoldPickled.noteWords`, amounts, or a use ("to serve", "for the burgers") that names no time. An unknown word keeps the fresh date, because a wrong 3 days costs a glance and a wrong year may cost a stomach. Rejected: lists of words to refuse ("fresh", "leftover"), the first version, which both reviewers got past.

## 2027-01-01 · "Or" keeps a line whole only where the choice is unclear (Foods with no aisle (dp2), 7688d37c)
`FoodsBesideGarlic` reads "each" and "or" one comma part at a time. "Each" passes only as a size or cut of a measured food before it (`noteOnEach`); any other shares one amount, so the line stays whole. "Or" stays whole when its part names garlic or ginger, says powder or paste right after them, or reaches past its commas ("tofu, or prawns", "chicken, beef or vegetable stock"); elsewhere the food lists as it does alone ("Butter Or Oil"). Rejected: picking one side of a choice, since the line doesn't say which to buy.

## 2027-01-01 · A pickled jar holds only vegetables, and isn't homemade (Pickled food (a), 0fd4c36a)
A jar keeps 360 days, so `CategoryClassifier.joinsOnlyVegetables` refuses one when any word names meat or fish, or when a food before "and", "with", "on" and the like isn't a vegetable, herb, spice or listed word ("olives", "hot"). Words with no joiner stay free, so "pickled dill gherkins" is still a jar. "Homemade" anywhere on the line means the cook's own, unless it says "not homemade". Rejected: checking every word between "pickled" and the last one, which took the jar from dill, sandwich and mini gherkins (reviewer).

## 2027-01-01 · Garlic or ginger with its own amount splits any line (dd2, cfc29ebd)
`SeasoningLine` stays a closed list; `FoodsBesideGarlic` runs last, after it and `SoldDried`, when one part is fresh garlic or ginger with an amount and another is a food neither list knows. The amount is the proof: garlic that flavours something has none of its own. The first food may be anything, as it listed alone before. A later part is a food when it has an amount and an aisle, or is a seasoning; anything else stays a note on the food before it, so nothing that listed before is lost. With no amount it may be a kind ("500g pasta, penne"), so only after the garlic does a catalogue food count bare. "Or", "each" and "instead" keep the line whole. Lines over 400 characters aren't read: the patterns are slow on a pasted page. Rejected: adding every food to `SeasoningLine.foods`, whose rules for "salt, pepper and lemon crisps" depend on it being closed.

## 2027-01-01 · A bracket's cloves beat its weight (dh2, 59aad6c4)
A garlic or ginger bracket may open with cuts ("crushed, 2 cloves") and say the amount twice ("2 cloves, 10g"). The first amount is kept, except that cloves beat a weight before them: 5 g a clove is an average, and the cook wrote the count. A second measure is a weight or cloves alone, so "(2 cloves, or 1 tsp powder)" stays as it was: that's another thing to buy. "Fat", "plump" and "big" are sizes of a clove alone (`cloveSizes`), since "duck fat" is a food. A few grams of ginger after ground spices stay the jar in two measures too ("5g / 0.2oz").

## 2026-12-31 · Garlic's amount after its name is moved before it, unless the cloves may be the spice (cw, cx, 34847cd6)
`SeasoningLine.garlicThenMeasure` puts the measure first, as `gingerThenMeasure` does, so the rules for "2 cloves garlic" do the rest. In a bracket the cloves are always the garlic's. Between commas they are when a cut, an amount, "and" or nothing follows, and no whole spice (cinnamon, cardamom, star anise) is in the line: "salt, garlic, 2 cloves, pepper" stays unsplit, as an older test holds. A cut after the measure counts only when the clause ends there, or it's the next food's: "garlic, 10g chopped parsley". Rejected: adding bay leaf to the whole spices, since garlic and bay are in many of the same dishes; and a cap on garlic's weight.

## 2026-12-31 · An amount after ginger's name is moved before it (cs, cl, 58c69f2c)
Only the root is measured by the inch, piece or weight, and the rules for "15g ginger" already said so, so `SeasoningLine.gingerThenMeasure` puts the measure first and those rules do the rest. The measure must end its clause: in "ginger, 15g garlic" it's the garlic's. The import drops brackets once a line splits, so "ginger (15g)" is saved as "15g ginger" and "ginger 15g (ground)" as "15g ginger ground". "Each" gives the amount to every food, so such a line stays as it was. A bracket of 1 to 9 g after ground spices with no other number between is what the spoonful weighs ("1 tsp ground cinnamon, nutmeg and ginger (5g)"), so the jar stays. Rejected: moving the kind of a ginger that opens the line, as "ginger paste, 2 cloves garlic" then lists the paste alone.

## 2026-12-31 · Garlic and spices by weight list beside other foods, each as it lists alone (cn, 0f41bb98)
`SeasoningLine.units` had no weights for garlic, the spices or the jars, so a line with one stayed one food. They have them now, and garlic takes the inch, as `GarlicClove` counts it; this replaces "weights still leave the line as it was" in the entry on garlic and bay leaves below, written before garlic by weight had a reading in cloves (e20d2ffd). Black, frozen and pickled garlic are foods of their own. The import drops brackets once a line splits, so `GarlicClove.sayingKindBesideGarlic` turns "5g garlic (powder)" into "5g garlic powder" first, by weight or spoonful alone: cloves are fresh, however they're cut. Rejected: passing "ground" on to a weighed spice, which made "5g cumin (whole)" Ground Cumin; and rewriting the bracket on any garlic, which dropped every food beside "2 cloves garlic (black)" (both found by the challenger).

## 2026-12-31 · Ginger measured as only the root is has "fresh" said for it (ca, 164495e8)
An inch, piece, slice, weight, centimetre, thumb or knob is how the root is measured, so `SeasoningLine.rootMeasures` puts "fresh" before that ginger and the rules of (bu) do the rest; no second rule tells root from jar. Amounts match what each lists as alone: "1 inch piece" is 1 inch, "1-inch piece" and "2cm piece" are 1. A line that opens with the ginger has lost its size by then, so `PieceSize.isRootGinger` reads it from the saved name. The import drops brackets once a line splits, so `SoldDried.sayingJarBeforeGinger` turns "ginger (dried)" into "dried ginger" first. Rejected: reading any uncut "ginger" as the root ("1 tsp cumin, ginger" may be the jar), and a lower limit in grams for baking spices (cq).

## 2026-12-31 · A cut says a herb or ginger is fresh, whatever "dried" came before (bu, 556937c9)
`SeasoningLine` passes "dried" and "ground" on to the foods after them. Chopped, grated, minced, sliced or peeled now stops that, because nobody does it to a jar; "crushed" stops it for ginger alone, as dried rosemary is crushed too. A cut herb also ends a "dried" for the herbs after it, but not a "ground" for the spices: plain "thyme" may be either, and plain "coriander" after ground cumin is the jar. Ginger with no such word, and no "ground" before it, still leaves the line whole, since it may be a flavour. A cut after a comma counts only when the food has an amount of its own; without one it may be of the whole list ("dried basil, oregano and thyme, chopped"). It's joined to the food before `withoutUse` runs, which drops it as a note. Rejected: leaving "1 tsp dried oregano, 1 tsp thyme" to list plain Thyme, as the "and" form does: with no cut, the dried one is the likelier.

## 2026-12-31 · A dried food with a plain name says "Dried" only beside its fresh one (au, bl, d5a6fe7b)
Dried oregano alone still lists as "Oregano", because recipes write the plain name for the jar. `SoldDried.namedApart` puts "Dried" before it when the same line also names the fresh one, comparing the names without size, cut or plural. `RecipeShoppingList.linesApart` tries this last (`withPlainNamed`), after `SeasoningLine`: tried first, it turned "ground coriander and 1 tsp ginger" from Ground Ginger into fresh Ginger. Last, it can only change a line that listed one food. The foods are a closed list (coriander, oregano, turmeric, chillies of a named kind) whose "Dried" name already files with the dried spices; bay, curry and lime leaves, chives, cilantro and marjoram don't (Inbox (bw)). "Either", "whichever", "choice" and "pick" now keep a line whole whichever food comes first. Accepted: with "Oregano" at home, such a line still asks for Dried Oregano, since the plain name may be the fresh leaf, as for Basil. Rejected: naming every dried oregano "Dried Oregano", which would list it twice across recipes.

## 2026-12-31 · Two foods joined by "and" are two lines when each has an amount (ao, 26b86b1d)
"And" alone may join the flavours of one food, so `SeasoningLine.seasonings` still keeps such a pair whole; `splittingMeasured` takes it apart when both parts open with an amount, for any spoon, weight or count, not heaped ones alone. `RecipeShoppingList.linesApart` asks for it last, after `SoldDried.foodsApart`, whose readings ("ground ginger and 1 tsp cinnamon" is plain Cinnamon) stay as they were; the import's own calls don't use it, so no saved recipe reads as changed. With its own amount a herb doesn't take "dried" from the first, nor a chopped or grated food "ground". Exactly two parts, or a food measured twice loses an amount. "200g pepper" keeps the line whole, as it's the vegetable. The test row "2 tbsp fresh mint plus 1 tsp dried thyme" moved from "one line" to "Mint 1, Dried Thyme 1", the reading its comma form already had. Rejected: splitting a line that opens with a juice, since "juice of 1 lemon and 1 lime" may be the juice of both.

## 2026-12-31 · "Dried" with an amount goes back to the food before it (at, 1016e5fb)
`SoldDried.freshThenDried` splits "fresh mint plus 1 tsp dried" when the dried part has an amount and names the same food or none, then hands the rest of the line to `foodsApart`, so a third food is read as after any dried one. A bare comma counts as "and": a food too many is seen on the list, a missing one isn't. Any swap word after the fresh food ("or", "if", "instead"), a dried amount in brackets, "/" between foods, or a joined part the catalogue lacks keeps the line whole. Rejected: carrying "chestnut" over to "20g dried mushrooms", which names its own food; splitting foods `SoldDried` doesn't name (Inbox (bl)).

## 2026-12-31 · "Scant 1/2 cup" is read as "1/2 scant cup" (an, 01e36054)
`IngredientLineParser.withHeapWordAtItsSpoon` moves the word to its spoon before the number is read, so the rule for "1 scant cup" does the rest, and `withoutHeapWords` drops it where a line is split. "2 scant 1/2 cups" is left alone: two halves, which the list multiplies (`readingHeaped`). Replaces the rejection in the entry below: `IngredientLineParser.comparable` now reads a saved line as today's import would, so `RecipeDiff` and `OtherAppImportPlanner.key` don't take the new reading for a change; the word stays in the comparison, since "level" for "heaped" is one. Rejected: hiding the change for "salt, scant 1/2 cup sugar" too, as the older copy gave the sugar's half cup to the salt and the review sheet corrects it; reading "scant half cup", since the import reads no "half".

## 2026-12-31 · A joined food is split off only when none would be lost (ah, 5247953b)
`SoldDried.foodsApart` reads ";" and "plus" as a comma, and "and", "&" and "+" when an amount follows, since "dried fruit and nut mix" is one food. If any joined part isn't a food the catalogue knows, or is a kind of the dried one ("dried fruit; 50g walnuts; sultanas"), the line is read as before: a long name still shows every food, a split would drop one. "Extra to serve" and "chopped" don't count as parts. Rejected: splitting at every "and"; letting any part that opens with "extra" through, which lost "extra Parmesan".

## 2026-12-31 · How full a spoon is goes before a line is split (pp, e0621d3c)
`IngredientLineParser.withoutHeapWords` takes "heaped" and its kind out where `SeasoningLine` and the salt and pepper pair look for several foods, so a heaped line splits as a plain one does. That includes a plain line's gap: once it splits, "thyme (dried)" lists as Thyme (a test holds it for "salt, thyme (dried), pepper"); accepted, since the second food was lost before. Rejected: reading "scant 1/2 cup" too, as the import then stores such a line differently and a saved recipe could look changed (AGENT_LESSONS 124), Inbox (an).

## 2026-12-31 · Another food beside a dried one is its own line (6b248524)
`SoldDried.foodsApart` runs after `SeasoningLine`, for the page and a collection, and splits a line only when a note is made of catalogue foods, amounts and a few known words; a word it can't place leaves the note as preparation. A kind or form isn't another food, so `nameKeepingKind` keeps the line's words ("dried mushrooms such as porcini"), and `ShelfLife` reads the name without the kind. A note after the second food is about that one. Replaces the entry below where a collection kept "dried ginger, garlic powder" as one name. Rejected: keeping the words for a second food too, which filed "Ground Ginger, 100ml Milk" under Dairy & Eggs; carrying "dried" over to a second fruit, since "dried apricots, strawberries" may mean fresh ones (Inbox (al)).

## 2026-12-31 · A collection uses the page's dried name when it drops nothing (17d90631)
A collection keeps a line's own words because the page's shorter names can drop a food. `SoldDried.nameOfOnlyFood` therefore gives the page's name only when every note is made of words known to be about the same food; an unknown word keeps the line as written, which lists it apart but loses nothing. "Or 1 tbsp fresh" is the same food again, "and 1 tbsp fresh" is one more to buy. Ground and crushed count only for a herb, or ginger already named as ground. Rejected: calling `SoldDried.name` as the page does, which lost "garlic powder" from "dried ginger, garlic powder"; one word list for every food, which lost "crushed" from a chilli.

## 2026-12-31 · "Fresh" covers a choice of pasta, and a packet only when it's the fresh one (0b7b66ee)
`NoLongerDry.namesPasta` takes "X or Y" when both are pasta, and "fresh" before the first covers both: the name keeps the recipe's words, and a date that errs short is the safe side. "Egg noodles or fresh udon" gets no Fresh in front. `offersDryPack` tells "packet or fresh noodles", which may be the dry packet and keeps its months, from "fresh packet noodles". The import turns "(fresh, not dried)" into "(fresh)", which says the same, so the recipe page shows that. "Not frozen or dried" now means neither, where an older test row held it to plain Pasta. Rejected: letting "egg" or "thin" alone stand for a pasta in "fresh egg or rice noodles", as "egg" may be the egg (Inbox (xx)).

## 2026-12-31 · A heaped spoon is a unit and a note (377780b2)
`IngredientLineParser.heapedMeasure` takes heaped, heaping, rounded, level or scant from before a tsp, tbsp, cup or handful, and puts it last in the name: "cumin, heaped". Last, because a comma may come before the food ("chopped, toasted hazelnuts") and a bracket must stay beside it ("ginger (ground)"). Groceries drops the note first (`readingHeaped`), or it hides the second food of "salt and pepper, heaped", and gives older saved lines their unit back. Rejected: dropping the word, since the cook needs it; "large" or "generous", as "basil, large" would read as the leaves. "Dry ginger" is the spice by the spoon, weight or piece and the mixer by the cup, ml, can or with a note such as "to serve"; typed alone it stays under Other, as it may be either.

## 2026-12-31 · Fresh pasta is another thing to buy than dry (34132b31)
`NoLongerDry.freshPastaName` puts "Fresh" back on a buy name when the food's last word is a known pasta or noodle, and the plain name stays when the line offers dried, dry, frozen or instant. The list of shapes is closed: an unlisted one lists as before. `CategoryClassifier` files fresh pasta with the pasta before its egg or cheese can claim it, but not when it names fish or poultry, which keep 1 day. Words after "for", "to", "in", "on" or "if" aren't read, or "prawns for the noodles" would be pasta. Vegetable noodles keep their plain name. Rejected: leaving "Fresh" on every food, since most is fresh already and would list twice.

## 2026-12-31 · Ginger powder is ground ginger by its key, not its name (fe892280)
Closes the "Ginger Powder" left open in the entry below. "ground ginger" and "powdered ginger" are `FoodsList.synonyms` of the catalogue's "Ginger Powder", so both food keys fold them and each name still shows as written, as Courgette and Zucchini do. Rejected: renaming the catalogue's entry, which gains nothing the key doesn't; listing "ginger powder" as Ground Ginger, which changes a recipe's own words. Accepted: a cook who already holds a row of each keeps both until they remove one.

## 2026-12-31 · A spoonful of dried ginger is the ground jar (de989fdd)
`SoldDried.gingerName` lists "ginger, ground" and a spoonful of "dried ginger" as Ground Ginger, since that is what the jar says, and slices or a weight as Dried Ginger. A note after the name counts only on a spoonful or no amount, and not when a later word (fresh, paste, peeled, piece, inch) or a cut before the name says it's the root: "50 g ginger, ground" is a paste. "Freshly ground ginger" stays as written, as it may be either. The import keeps "(ground)" for ginger alone, and only when it's the line's one bracket, or "cumin (ground), ginger, grated" turned the grated root into the jar. Rejected: "Dried Ginger" for every line, which wouldn't add up with "ground ginger"; folding in "Ginger Powder", a catalogue name of its own (Inbox (z)).

## 2026-12-31 · A word for cooked or fresh caps the dry food's date (654a6437)
`NoLongerDry` only shortens: `ShelfLife.days` takes the smaller of it and the ordinary answer. Rice is 1 day in every aisle but the tins, because the FSA says so and "egg fried rice" files with the eggs; the rest is 3, the low end of FoodKeeper's cooked pasta. Rejected: more rows in the FoodKeeper table, which matches whole names and missed "cooked brown rice"; "salt" or "pepper" alone as a packet's flavour, because "black pepper fried rice" is a dish. Accepted: a shop's cooked rice or lentils with no pack word gets the short date, since too short is the safe side.

## 2026-12-31 · A size isn't part of a food's name, a percentage and a tin are (23dc399e)
`RecipeShoppingList.readingAsBought` reads them for Groceries alone; recipe pages keep the line as written. Ginger loses its "piece" so its lines add up; other cut food becomes "Piece Of …", because a piece of pumpkin named Pumpkin would keep 90 days, not 3. A percentage stays in the shown name (which milk to buy) but not in `sameFoodKey` or `ShelfLife`, so 1% milk at home still covers 2%. The import saves "5cm piece" as an amount of 5, so the number goes back in the name and one is bought. A line that opens with its tin says Canned where the plain name would file wrongly, else Tinned: "canned" is dropped from buy names, and plain Black Beans may be dried and plain Condensed Milk has an open tin's 7 days. Rejected: dropping the tin to add up with the plain food; reading a can of biscuits, rolls or dough as a tin, since they're chilled. Accepted: "Can Black Beans" already At home no longer covers the recipe's line.

## 2026-12-31 · Chocolate is known by its words, not a list of names (efafdf72)
Replaces the chocolate names in the entry on common foods (70b67b8b). A name is chocolate when every word is a kind, a cut or a shape of it, and it is asked before the dairy, whose "milk" claimed milk chocolate. Only the food clause is read, so "milk, chocolate" stays milk. "Milk and dark chocolate" is two foods and takes the milk's shorter date; "milk or dark chocolate" is a choice of chocolate, unless a cut or "chocolate" itself follows the "or" ("milk or grated chocolate"). Rejected: adding each missing name to the list, which had missed 9 bundled lines.

## 2026-12-31 · A second edited copy leaves its marks, not its text (8529b1f5)
Replaces "a flagged one goes first" in the 2026-12-30 entry on unflagged built-ins: it now holds among copies of one name. A restore adds one recipe a name and the bundled recipe has room for one text, so of two edited copies the second was dropped with its cooks, favourite, rating and plans. A copy whose name is taken (by the library, the cook's own recipe in the backup, or a copy that stays) now folds its marks into the bundled recipe; one whose name is free stays with its text. When the library holds the bundled recipe, the copy with a taken name brings its text first, since the other can stay; when it doesn't, the copy with a free name does, or every copy would be refused. `movedLegacyBuiltInMarksOnlyIDs` lists the ids that left marks alone: plans still follow them, but a later restore can bring the text back once the name is free. Rejected: renaming the second copy "(2)", which adds recipes the cook didn't make; putting the copies that stay last, so the cook's own recipe wins the name, because on 2,500 random backups it lost plans in 52 and text in 4 where the old code kept them (0 and 0 without it). The launch pass passes no `taken` and is unchanged. Pre-mortem (written after the first push): (1) the cook's text is lost → `editsUnderTwoNames`, `marksAloneDontCountAsMoved`; (2) cooks count twice on a second restore → `editsUnderTwoNames`, `editBesideOneThatStays`; (3) the cook's own recipe is absorbed → `ownRecipeLeavesNoMarks`, `ownRecipeKeepsItsNameOverACopy`.

## 2026-12-31 · A common food with no keyword is matched on its whole name (70b67b8b)
`PlainFoodAisle` is asked last, after every keyword, so it can only move food out of Other. Rejected: adding "ginger" or "chocolate" as keywords, because each would claim food it flavours (ginger biscuits, chocolate mousse); Produce for ginger, because "fresh ginger" was already with the herbs; "piece" and "thumb" as `ShelfLife` stop words, because a piece of pumpkin then keeps as long as a whole one, so the measures are read for ginger alone. Left under Other: food whose list name may be the tin, the homemade or the fresh kind (sweetcorn, salsa, mixed herbs). Its tins keep "Canned" as before. Accepted: a cooked dal lists as the dry one, as cooked lentils do.

## 2026-12-31 · Meat bouillon takes the wet stock's week (1e816edb)
Replaces "Bouillon stays out" in the 2026-12-30 broth entry. "Chicken bouillon" may be the powder or the liquid, and it was filed as chicken with 1 day; 7 days is the shorter of its two honest dates. Vegetable bouillon was already with the sauces at 365 and is mostly the powder, so it stays there. "Reserved" counts as the cook's own for stock alone: reserved jam may be the shop's. Only a slash between two stocks is read as "or", since "chicken/broth" may be the meat. "Preferably homemade" is taken out before the line is read, so "fresh beef stock, preferably homemade" is still fresh. Accepted: a jar of stock gets a carton's 7 days, though it keeps for months unopened.

## 2026-12-30 · An unflagged old built-in is known by the text it still shares (59d6c92c)
A restore drops a recipe whose name is taken, so an edited copy no build had flagged was lost with its cooks. `LegacyBackupCopies` now counts it as a built-in when the phone holds the bundled recipe under that name and the copy still has one step of 40 characters or more, or 4 in 5 of the ingredients' words, of any shipped version. The cook's text then replaces the bundled one. Rejected: the name alone (takes the cook's own recipe); a 20-character step, because "Serve straight away." matched another cook's cod, while 40 finds as many old copies (237 of 246); acting when only the backup holds the bundled recipe, because it changed which copy survives; following `movedLegacyBuiltInIDs` after a rename, because a copy recorded as moved may have given up its text, and a second copy is better than a lost one. Of several edited copies the most cooked wins, and a flagged one goes first. **Pre-mortem** (written after the first push): (1) the cook's text is lost → `unflaggedEditIsKept`, `textThatGaveWayIsntLost`; (2) the cook's own recipe replaces ours → `ownRecipeOfATakenNameReplacesNothing`, `stepsTellTheCopy`; (3) the wrong copy wins → `mostCookedEditIsKept`, `flaggedEditComesFirst`.

## 2026-12-30 · Broth is read by a closed list, like stock cubes (6e11c00a..d4bdc8de)
`LiquidStock.isNamed` answers for the aisle, `ShelfLife` and the "Homemade" on the list. Rejected: adding "chicken broth" as a two-word keyword, because it would outrank the meat in "diced chicken in chicken broth" and give it a week. "Beef or chicken broth" is broth, but a first choice with a weight, a "leftover" or the same meat as the stock is the meat. Bouillon stays out, as it is as often the powder that keeps a year. Fresh stock gets the homemade 3 days, the cautious side. Accepted: Chicken Stock At home doesn't cover a homemade or fresh one, as with pesto.

## 2026-12-30 · An old backup is rekeyed before it's restored, not by running the launch pass again (21a120a6)
`LegacyBackupCopies` runs `LegacyBuiltIns.moves` on the backup's own recipes, then the ordinary merge does the rest, so a second restore adds no cooks (`max`). Rejected: clearing `legacyBuiltInsRekeyed_v1` on restore, because the merge drops a copy whose name is taken before the pass could see it, and the pass waits for the next launch. A copy still held under its old id stays there for the pass. The cook's text stays under its old id when the bundled recipe holds other text of theirs, as in the pass, except when (1) its name is taken, since a restore adds one recipe a name and would drop it with its cooks, or (2) this install moved that same copy before (`movedLegacyBuiltInIDs`), so the stored text is its later edit. A copy with an unreadable amount isn't moved: its 0 reads as an edit and would replace good text. "Last cooked at the same moment" now means the same whole second, as a backup has no fractions. Moved recipes go first in the list, so a leftover of the same name can't push one out. **Pre-mortem** (written after the reviews): (1) the cook's text is lost → `twoEditsBothStay`, `addedToMyRecipesTakesNoText`; (2) cooks doubled → `copiesInTheBackupFoldTogether`, `foldedCooksCountOnce`; (3) plans or collections left on a dead id → `copyBecomesTheBundledRecipe`, `earlierRestoreIsRepaired`.

## 2026-12-30 · The What to Test wait is an hour, and only uploads queue (fde964b7..50c00a7d)
Apple listed build 714 between 20 and 39 min after its upload, so 20 min was too short. The `testflight` concurrency group moved from the workflow to the `upload` job, because an hour's wait would hold up the next build; it dates from when `upload` was the only job (fc35ad03). Each run writes to its own build, so overlapping waits only repeat lines. The app lookup gets 4 tries, not an hour, so a bad key fails within 2 min. `WorkflowTests` keeps the job's cap above `WAIT_SECONDS`. Rejected: setting an earlier build's notes from the next run, since the next build's notes already cover those commits.

## 2026-12-30 · Old built-ins move to their bundled ids, and only text we seeded is replaced (4c023ca2..bbc5558a)
Owner #47 named `editedSampleIDs` as the test for the cook's text, but it began on 16 Dec and never leaves the device, so an older edit, or one made on an iPad, would have been overwritten and its only copy deleted. `LegacySeedText` compares with what each build of 16 Sept to 3 Nov really seeded; a miss keeps the text and counts as edited, so it never hides. The same match finds copies the November repair never flagged, without taking a recipe the cook wrote under a shipped name. Rejected: names alone (takes the cook's own recipes); one save for recipes, plans and collections (with sync off `MirroredSnapshot` replaces the rows with its kept copy), so an id map is written first and kept, and also catches lists that arrive later; clearing the map when done; running while a recipe can be open (Made it on the old id would be lost), so with sync on it may wait for the next launch. Accepted: cooks of two copies are summed, unless both were last cooked at the same moment. Pre-mortem: (1) the cook's text is lost → `unrecordedEditKeepsItsText`, `twoEditsBothStay`; (2) placeholders stay → `launchMovesARealCopy`, `launchHidesAndDrawsLegacyCopies`; (3) closed midway → `nextLaunchFinishesThePlans`.

## 2026-12-30 · Dry stock is a closed pattern, and pasta sauce is the shop's until a word says otherwise (f7de08aa..25f764fa)
`DryStock.isNamed` answers for both the aisle and `ShelfLife`. It takes describing words, then what it's made from, then the stock and its form, with nothing between: a number or a brand after the meat means a comma was left out ("500g chicken 1 stock cube"), and any sign but a hyphen joins two foods. "Stock pot", concentrate and plain bouillon are out, since they may be liquid or a tub of fresh stock. Its 365 days are FoodKeeper's "Soup mixes, dry bouillon". Pasta sauce isn't a `JarredPreserve` kind, because one shelf-life name for all would lengthen tomato sauce's 180 days; `namesPastaSauce` only joins the "homemade" rules. Shop names are a closed list, so "mum's own" stays short. Rejected: banning joining signs one by one, which let "•", "=" and an en dash through. **Pre-mortem** (written after the reviews): (1) meat beside a cube gets a year → `foodBesideDryStockKeepsForDays`; (2) a shop's jar gets 3 days → `aBoughtPastaSauceKeepsForMonths`; (3) homemade cubes lose the word that keeps them short → `madeStockCubesKeepForDays`.

## 2026-12-30 · Yogurt and milk are filed by their last word, not their flavour (a3cf87ca..c0801235)
`namesFlavouredDairy` answers before the longest-keyword rule, which let the fruit, spice or nut win. One flavour needs no list, but a plural ("strawberries milk") or any meat or fish turns it down. Before "and" or "or" the flavour must be a singular fruit, spice, nut or drink, because a cucumber, rice or hummus there is a second food, and a wrong guess would lengthen its date. Goat counts as milk only with words such as "whole" or "organic", since "curried goat yogurt" is meat. Coconut milk is out: it's a tin. A saved row is re-dated only in its flavour's own aisle (`isFlavouredDairy(_:filedByItsFlavourIn:)`). Rejected: re-dating it in any aisle, which took months off condensed and UHT milk the cook had moved.

## 2026-12-30 · More dishes named for their fruit, and "made with" (f36909f6..b69a0c91)
15 dishes join `dishesWithNoAisle`. "Crisp", "drizzle" and "topping" count before "with" alone (`dishesBeforeWith`), because "drizzle - honey" and "topping, brown sugar" say what the sweetener is for, and "crisps" are a packet. Before "with" a single fruit is the fruit ("apple and quince"), since no honey is named there. `aisleOfFoodBeforeWith` drops "made" and a dash's "and" before it asks whether the words end in a sweetener. Rejected: "made" in `sweeteningWords`, which is dropped after that question and filed "coconut sugar made with coconut" as fresh fruit. "Blondie" and "clafoutis" went into `EnglishPlural`, which folded them to "blondy" and "clafouti". **Pre-mortem** (written after the code): (1) a sweetener loses its aisle → `aSweetenerWithAnotherStaysOne`; (2) a packet files as fresh → `cupboardFoodBeforeItsSweetenerIsNotFresh`; (3) a bundled line moves → the aisle snapshot.

## 2026-12-30 · A dish named for its fruit is known by its last word (6c21c13f..4805b9bd)
"Apple crumble" files under Produce by its apple, and `aisleOfFoodBeforeWith` turned that down because the last word, "crumble", has no aisle. It now takes the food's aisle when the last word is on the closed lists (`hasNoAisle`, shared with `aisleOfDishBeforeSweetener`). Rejected: taking the aisle for any last word, which files cake mix, corn flakes and mints as fresh (the challenger's mutation, 9 issues). **Pre-mortem** (written after the code): (1) a sweetener loses its aisle → `aSweetenerWithAnotherStaysOne`; (2) cupboard food files as fresh → `cupboardFoodBeforeItsSweetenerIsNotFresh`; (3) a bundled line moves → the aisle snapshot.

## 2026-12-30 · Food with no aisle is known by name before its sweetener (17d8e8b1..c8a1ffa8)
`CategoryClassifier.aisleOfDishBeforeSweetener` answers for "rhubarb, brown sugar" and "pancakes and honey". It works from two closed lists, because "acacia - honey" and "silver spoon, brown sugar" also start with a word that has no aisle; fruit on the list must be plural, since "clementine - honey" is a honey. Every sweetener in the line has to be plain ("dark brown sugar"), so "waffle & pancake maple syrup" and "rhubarb & ginger honey" stay as they were, and a line with a colon or starting "for" is a recipe's heading. The rest of the line is filed without the sweetener, so bacon beside pancakes is still meat. It's asked in two places: when a sweetener wins the food's own words, and when it wins only the words after a comma. Rejected: treating any unknown food as food, which would take honeys and brands from Sweeteners; keywords for these foods, which would move the plain food too. **Pre-mortem** (written after the code): (1) a real sweetener loses its aisle → `aSweetenerWithAnotherStaysOne`; (2) meat gets no date → `meatBesideFoodWithNoAisleKeepsItsDays`; (3) food after a comma loses its aisle → `foodWithNoAisleLeavesOtherFoodItsAisle`.

## 2026-12-30 · A failed pull to refresh says so in a toast (15615b00..5a337644)
`RecipeStore.refresh()` returns false when the library can't be read, with no `@discardableResult`, so a new caller that ignores it gets a warning. `refreshesLibrary()` is the one way to add pull to refresh (`ScreenRulesTests.pullToRefreshSaysWhenItFails`). It says nothing unless the library has been read: at launch the load is still trying and has its own screen. A toast already up leaves for 0.4 s first, because the same text set twice doesn't redraw, restart its timer or speak again. Rejected: `UnreadLibraryView`, which would hide recipes that are still good; an alert, which needs a tap to dismiss. This closes what 2175856d left out. **Pre-mortem** (written at landing, not at the start): (1) the toast never shows, (2) Try again does nothing → `testCaptureFailedRefresh`; (3) the recipes vanish → `failedRefreshKeepsRecipes`.

## 2026-12-30 · Food before its sweetener files as the food alone (6a1f78b3..23ca2cd8)
`CategoryClassifier.aisleOfFoodBeforeSweetener` runs only when a sweetener has won and `freshFoodSweetened` has no answer. "With" is strong: what's with a sweetener isn't one, so food with no aisle (pancakes) goes to Other, as it does alone. "And", a dash, a colon or a semicolon is weak: the food must name an aisle by its last word, and a singular fruit, herb or nut stays honey, because "thyme - honey" is one and "apples - honey" isn't. Spices stay with the sugar after "and", since "cinnamon and caster sugar" is a bundled line that's mostly sugar. `ShelfLife` dates every aisle but Sweeteners without the sweetener; when the food alone has no date, neither has the line. "Topped" and "roasted" are dropped to find the aisle, never to date it: dropping them took roast potatoes from 3 days to 30. Rejected: keywords for rhubarb, pancakes, brioche and custard, which move plain food too (Inbox vvvvvv). **Pre-mortem** (written after the code): (1) a real sweetener loses its aisle → `aSweetenerWithAnotherStaysOne`; (2) cooked food keeps as long as raw → `foodCookedWithItsSweetenerKeepsForDays`; (3) cupboard food files as fresh → `cupboardFoodBeforeItsSweetenerIsNotFresh`.

## 2026-12-30 · Fresh food is dated without its sweetener, and the shorter date wins (442f616e..3a549bfb)
`ShelfLife.unfrozenDays` dates a name in a fresh aisle twice, as written and by `CategoryClassifier.withoutSweetenerParts`, and keeps the shorter: the last word answers for a name, so "yogurt with brown sugar" kept the sugar's 3650 days. Taking the shorter means no name can get a longer date than before. An unknown part counts as food, so its date is short; only a closed list of notes ("organic", "dark") doesn't, because "brown sugar, organic" put in a fresh aisle fell to 3 days. A part must end in the sweetener, so "honey yogurt with brown sugar" keeps its yogurt. Aisles don't change. Rejected: using the food's date alone, which would lengthen some dates. **Pre-mortem** (written after the code): (1) sugar in a fresh aisle loses its years → `aSweetenerAloneKeepsItsYears`; (2) raw meat keeps the sugar's years → the chicken, pork, ham and salmon rows of `foodEndingWithItsSweetenerKeepsAsLongAsTheFood`; (3) dried fruit loses its months → `sweetenedDriedFruitKeepsForMonths`.

## 2026-12-30 · A sweetened food is named by its last word, less its pack (21f23128..d16e94a7)
`CategoryClassifier.matchNamedLast` asks the whole name, then its last word, so "strawberry yogurt" is the yogurt though its fruit wins the name. `withoutPack` drops sizes and cuts first; a size by volume can't mean fruit, since "honey and lemon 500 ml" is a drink. Honey right before "to", "on" or "over" is what's bought (`saysWhatSweetenerIsFor`), asked before the match because "crumpet" and "scone" beat "honey". Pigs in blankets are read from the whole name, not as a keyword: three words would beat the "mayo" of "pigs in blankets mayo". Soup and coleslaw file under Produce, as plain "carrot soup" does. Rejected: "no sugar" as a sugar-free word, because "no-sugar-added peaches" went from 3 days to 360. **Pre-mortem** (written after the code): (1) real honey files as fresh → `aSweetenerStaysOne`; (2) drinks and dry food file as fresh → `sweetenedCupboardFoodIsNotFresh`; (3) a bundled line moves → the aisle snapshot.

## 2026-12-30 · A sweetener that only flavours gives way to the fresh food (229ed70e..c071f95e)
`CategoryClassifier.freshFoodSweetened` runs only when a sweetener has won the match. Any meat or fish beats it, since no honey is named for one. Other fresh food must be the last word of its part, because honey, sugar and molasses are named for flowers and fruit ("orange blossom honey", "date molasses") and cupboard food for fresh food ("honey nut corn flakes"). Herbs are left out: "sugar free mints" are sweets. `ShelfLife` re-dates a row saved under Sweeteners when its name holds a sweetener and fresh food; "Date Syrup" and "Dates" there keep their months. Rejected: moving the Sweeteners rule last, as golden syrup is, because "orange blossom honey" would file with the oranges and "maple syrup" is two words, so it would still beat "bacon". **Pre-mortem** (written before the code, not in WORK.md): (1) honey named for a fruit files as fresh → `aSweetenerStaysOne`; (2) "honey to glaze the ham" files as ham → same test; (3) cupboard food gets days → `sweetenedCupboardFoodIsNotFresh`.

## 2026-12-30 · Two units make a range only within one family (ce00b372..78b0531d)
`AmountRange.unitFamilies` lists the units a cook would write one range in: grams and kilos, ounces and pounds, metric volumes, and spoons to gallons. Across families the line is one amount said twice: 1 lb is 453.6 g, so "450g or 1 lb" would pass as a range by size alone. The larger end and its own unit are kept ("1 kg", not "1000 g"), and the limit of 10 times still holds. Rejected: a tolerance for amounts that are nearly equal, since within a family either end buys the same. **Pre-mortem** (written after the code): (1) one amount in two measures loses its first → the "450g or 1 lb", "1 tbsp or 15ml" and "1 oz or 30g" rows of `aRangeInTwoUnitsIsItsLargestAmount`; (2) a wrong scale picks the smaller end → its "1kg or 500g" and "50g to 1kg" rows; (3) a bundled line moves → the aisle snapshot.

## 2026-12-30 · Salsa, pickles and mincemeat are the shop's only when the line says "jar" (bf25c2f4..48366255)
`JarredPreserve.needsItsJar` keeps "Jar Salsa" as the name: plain salsa keeps 4 days in FoodKeeper, pickles may be the cook's, and "mincemeat" is minced meat in many recipes, so dropping the word would lose what makes the long date safe. Jelly needs a flavour off a closed list (redcurrant, mint, quince, cranberry, crab apple), because strawberry or orange jelly is as likely the pudding. Tomato purée is read here, not by folding "purée" to "puree" in `CategoryClassifier`: the fold gave "homemade tomato purée" and "tomatoes and tomato purée" 365 days. Golden syrup and treacle are the last classifier rule and count as one word, so the food they flavour ("treacle cured salmon") wins; honey and maple syrup give way since c071f95e.

## 2026-12-30 · Pesto and passata are read like jam, but an old row keeps its short date (b4a50952..f1fd2645)
`FruitPreserve` became `JarredPreserve`, with pesto and passata beside jam, so aisle, use-by, list name and import agree. Flavours are closed lists: coriander, kale and wild garlic pesto are mostly the cook's own, so they stay short. "Basil and tomato passata", "tomato and red pesto" and anything joined by + / ; is two foods. Pesto and passata count as the jar only under Sauces & Condiments or Canned & Jarred: before this the list dropped "homemade", so a Basil Pesto under the herbs could be either, and `UseByDate` works the date out live. The cost is that jars put away before keep 3 days. In a note, "fresh" counts unless the next word is a food, because an unknown word must mean the short date. Rejected: a list of words that may follow "fresh", which lost "freshly prepared"; moving old rows to the sauces. **Pre-mortem** (written after the code): (1) fresh or homemade gets months → `aMadePestoOrPassataKeepsForDays`, `pestoFiledByItsFlavourKeepsForDays`; (2) a second food is swallowed → `freshFoodBesidePestoKeepsForDays`; (3) a jar is called homemade → `aBoughtPestoOrPassataKeepsItsPlainName`.

## 2026-12-30 · A fruit preserve is a shop's jar only when every word says so (d518fa5b..daedc408)
`JarredPreserve.named` answers for both the aisle and `ShelfLife`, so they can't disagree. Flavours, describing words and note words are closed lists: anything unknown leaves the fruit's own aisle and its 3 days, because a wrong long date is the danger. The cost is that brands ("Bonne Maman strawberry jam") keep the short date. A chutney needs a fruit, or "red onion", "green tomato" or "caramelised onion": plain onion or tomato chutney may be the fresh one for a dosa, and lemon, lime or tamarind only sour it. Curd and fruit butter have no FoodKeeper row, so they take jam's 180 days. A row under Dairy & Eggs keeps the dairy's date, since a cook may keep their own lemon curd there. `madeName` puts "Homemade" or "Fresh" back in the list name, and the import keeps a bracket that says so, because the name is all `ShelfLife` reads later. Rejected: a list of words that mean homemade as the only guard, which missed "see recipe", "leftovers" and "no-cook". **Pre-mortem** (written after the code): (1) fresh or homemade food gets months → `freshPreservesKeepForDays`, `aMadePreserveSaysSoOnTheList`; (2) a second food is swallowed → `notAJarredPreserve`; (3) a bundled line moves → the snapshot. It missed what the buy name and the import drop, which the reviews found.

## 2026-12-30 · A jar is dropped only where the food is the same without it (25b37d5c..68df3c5f)
`SoldInPacks.isTheSameWithout` decides for jars, pouches and cartons, because the At home match and `ShelfLife` read the name alone. The food must file in a cupboard aisle or be a preserve (cartons: dairy too), and closed word lists keep the pack where the plain name is fresh or keeps for days. "Dried" keeps it, since the main name drops that word and milk at home would cover dried milk. Passata joins the sauces, but `CategoryClassifier.spellingVariants` keeps "onion and tomato passata" with the vegetables, and homemade passata there too, for its 3 days. Accepted: some jars get a shorter date than before (olive oil 360 to 180 days), and an old "Jar Honey" row is asked for once more. Not tried: comparing `ShelfLife` days with and without the pack, which could replace several lists but needs a tolerance, or olive oil would keep its jar.

## 2026-12-30 · Which packs keep their word, and what they cover (f16a878c..1bb841b5)
Tuna in a pack or packet and olives in any pack keep the word, for the reason jars do: the plain name is the fresh food's. The list is closed (`SoldInPacks.freshWithoutPack`), so another such food needs a row. "N pack" counts pieces from 4 up (`fewestInAPack`), because "2 pack bacon" is far more often two packs. Packs count as a covering amount in `SpoonfulCover`, but a sachet holds a spoonful or two, so it doesn't. A bracket after the pack is its size when it has a number, else it belongs to the food. Rejected: covering by a row with no unit, since "Vegetable Oil 1" may itself be a spoonful.

## 2026-12-29 · A pack is an amount, but a jar is a kind of food (e3507045..34a8d973)
`SoldInPacks` turns a pack word that opens a name into the line's unit, or drops it when the line has a weight. It runs when a line is listed (`RecipeShoppingList.readingAsBought`), so saved recipes gain too and no recipe reads as changed. Jars, pouches and cartons are left out: the At home match and `ShelfLife` read the name alone, so without the word fresh olives at home would cover a jar of them and its use-by would fall from 365 days to 14. "8 pack" is one pack of eight, "8 packs" are eight. Spoons and cups are left alone, since "2 tbsp bottle masala" is a spice mix. Rejected: adding the packs to `UnitConversion.unitSynonyms`, which would change every import, nutrition lookup and name cleanup. **Pre-mortem** (written after the code): (1) a food that opens with a pack word is cut → `aPackWordInTheFoodStays`; (2) a line loses a food → the comparison; (3) a bundled line moves → the snapshot, which caught "full-fat yoghurt". It missed the readers of the finished name, which the reviews found.

## 2026-12-29 · An import keeps a bracket only where it changes what to buy (ff6d07e9..645d4616)
The grocery list already read "peas (frozen)" in a saved name; the import dropped the bracket first. `IngredientLineParser.droppingAsides` keeps one made only of a form ("frozen", "canned") and words that leave it so ("thawed", "drained"). "Fresh" and "or" count only where the line outside the bracket names a form, since "onion (or frozen)" is an onion and lost its whole count. "Minced" counts only beside `SoldMinced.meats`. Before the food the word stays without its bracket, or the name would open with one. In the middle of a name, or in a line of several foods, all go: they would cut the food short or stop the split. `comparableName` leaves brackets out when a saved recipe is compared with a fresh import, or every older recipe would read as changed; the cost is that Re-import from original won't offer the bracket. Rejected: keeping every bracket, since `extractMainName` and the amount rules read the line without them. **Pre-mortem** (written after the code): (1) a line loses a food → the comparison, which caught "salt, thyme (dried), pepper"; (2) a choice reads as one form → `anImportedBracketThatAllowsFreshKeepsThePlainName`; (3) a bundled line moves → the snapshot. It missed the saved-against-fresh comparisons, which the review found.

## 2026-12-29 · Dried fruit keeps as FoodKeeper's one dried-fruit row (3eecc164..1e36b2db)
The table has one row for dried fruit (180 days) and one for dried mushrooms (365), so `ShelfLife.driedFoods` sends any dried fruit or mushroom it knows there; it shares its words with `SoldDried`. A wrong long date is the danger, so it reads each food in a name on its own: "dried cranberries and strawberries" keeps the short date, and so does "dried cranberries and apricots", which got 180 before. "Dried" after the name counts straight after it, not after a cut ("mushrooms, sliced, dried"), as on the grocery list. When a name may be fresh, `undried` also asks the table without "dried" and takes the shorter. Rejected: adding the names as keywords in `tools/shelf-life.py`, which gives "apples and dried pears" 180 days. **Pre-mortem** (written after the code): (1) fresh food gets months → `maybeFreshBesideDriedKeepsForDays`; (2) a pack word hides the dried food → the "whole", "pitted" and "soft" rows of `driedFruitAndMushroomsKeepForMonths`; (3) fresh fruit's own date moves → `freshFruitAndMushroomsKeepTheirDate`.

## 2026-12-29 · Frozen and dried foods are their own thing to buy (98efd3ae..f33ada75)
The ticket was "chopped frozen spinach" alone, but plain "frozen spinach" lost its "frozen" too, and fixing one would have split the two. `SoldFrozen` puts "Frozen" before whatever name the line gets, so "frozen minced beef" is the catalogue's "Frozen Ground Beef". It covers any food but butter and oils, which the cook freezes. `SoldDried` gained a closed list of 17 fruits and mushrooms: oregano, noodles and dates mean the dried one when written plain. A note counts only straight after the name, and when it adds no work of the cook's: "partially frozen", "peeled and frozen" and "dried and sliced" stay fresh. "Fresh" anywhere keeps the plain name. `foodKey` folds behind "frozen " as it does behind "pickled ". Not in `extractMainName`, which nutrition and Kitchen read. Rejected: asking `CategoryClassifier` whether the line is Frozen, which missed "frozen or thawed". **Pre-mortem:** (1) a food the cook freezes lists as frozen → `foodNotSoldFrozenKeepsItsName`, whose first version missed "partially frozen"; (2) the plan asks again for what was put away → `frozenAndDriedFoodAtHome`; (3) a bundled line moves aisle → the snapshot.

## 2026-12-29 · Minced meat is its own thing to buy (cb135806..00bc5f6a)
`SoldMinced` names it "Ground Beef", the catalogue's name. It sits with the grocery list's other buy names, not in `extractMainName`: Kitchen matches on those words, so "minced beef" at home would meet "minced chicken". The meats are a closed list, since the cook minces prawns, bacon and a chicken breast; rabbit is out because "Ground Rabbit" gets a longer use-by than Rabbit. A note counts only straight after the meat: "chicken, cooked, minced" is leftover roast. "Ground" joined "leaf" in `KitchenRecipeMatcher.formWords`: it says how a food comes, not which. Rejected: `isSold`'s wider meat list, which would give "Ground Anchovies". **Pre-mortem:** (1) a food the cook minces lists as mince → `aFoodTheCookMincesKeepsItsName`; (2) "minced beef or pork" loses a choice → its rows in `mincedMeatListsAsMince`; (3) a bundled line moves aisle → the snapshot. It missed what the new name does once it's put away in Kitchen, which the review found.

## 2026-12-29 · How finely a food is cut isn't its name (8a3d0781..01c4f58f)
`IngredientDescriptors.degrees` is the one home for "finely", "roughly", "very" and the packing degrees. A degree goes only with a prep word the name already drops ("finely chopped", "lightly beaten"), so "finely ground almonds" and "lightly salted butter" stay. Matching the line without the "finely" is the aim, except where that line lists another product: minced meat keeps its whole phrase through `isSold`, and "dried" or "frozen" after the cut stays. Those two lines without a "finely" are still wrong and wait as Seasoning lines (uuu), (vvv). Rejected: dropping any adverb. **Pre-mortem:** (1) a dried herb lists as fresh, (2) a cup of cut onion stops counting whole ones, (3) a word that names the product goes → the rows of `aDescribedCutListsAsTheFood` and `howFinelyIsNotTheName`; the review found the mince, which the pre-mortem missed.

## 2026-12-29 · How a food is packed isn't its name (417f54ac..07367019)
`IngredientDescriptors.packing` is the one home for "packed", "softened" and the degrees before them ("firmly", "well"), read by the name cleanup, `SeasoningLine`, `SoldDried`, `FreshCut`, `FreshHerb` and `SpoonfulCover`. A degree goes only with "packed" or "softened": "lightly salted butter" is a product. The words stay when what follows would stand for the food ("packed in oil", "packed cup"). Rejected: dropping any adverb before any cut ("finely chopped"), a wider change left as Seasoning lines (ee). **Pre-mortem:** (1) a word that names the product goes → the lightly salted and oil-packed rows of `packingIsNotTheName`; (2) a reader of the raw name misses the kind, which the review found for dried herbs → the dried rows of `aPackedFoodListsAsTheFood`; (3) a bundled line moves → the aisle snapshot.

## 2026-12-29 · A described later food is listed by its whole phrase (7c014716..b6834e0a)
`SeasoningLine.foods` stays a closed list, so honeys, syrups and sugars go in as phrases ("runny honey", "golden caster sugar"): "golden" or "clear" as a describing word would let in foods nobody checked. `packingWords` ("packed", "firmly", "softened") say how a food fills its cup, so a split line drops them, but only beside "packed" or "softened": "lightly salted butter" is a product. "Basil leaves" is a food beside "basil", as a line alone lists it, and takes no "dried" from the food before it, since leaves are mostly bought fresh; it still passes its own on. "Softened" is also a vegetable's cut, or "pepper, softened, onion, salt" would list Black Pepper. Rejected: leaves as `.other`, which fails 6 existing rows. **Pre-mortem:** (1) a flavoured food is split ("honey mustard", "mint leaves tea") → `aFoodNamedAfterADescribedOneIsntSplit`; (2) the same food gets two names → the names in `aDescribedLaterFoodKeepsItsMeasure` match a line alone, "packed" aside (Inbox (ppp)); (3) a bundled line moves → the aisle snapshot.

## 2026-12-29 · A later food keeps a measure only when it's on the list (9ed2d53d..90351a1d)
`SeasoningLine.units` says which measures each food keeps: onions, lemons and limes a weight or bunch, as before; sugars, butter, oils, soy sauce, juices, herbs and coriander also a cup, volume, stick, handful or sprig. A bare number ("2 sugar") isn't one. Moving an amount off the first food is safe only when the later food is then listed, so foods off the closed list ("salt, 1/2 cup plain flour") keep the old reading. An amount alone in its clause belongs to the food before it ("butter, 2 cups, 100g sugar"). "Dried" and "ground" don't pass to a food with a measure of its own: "dried thyme, 1 bunch mint" is a fresh bunch. When only the range stops a line from splitting ("salt, 1.3-2kg onions"), the parser keeps the line with the largest amount in place of the range. Rejected: any food after a comma, since it may be a flavour or a note.

## 2026-12-29 · An amount range is read as its largest (60ee3794..79816d58)
`AmountRange` drops the lower end before `IngredientLineParser` counts packs, so every later rule sees one amount: "1 or 2 x 400g tins" is 800 g. The largest, as "3-4 tablespoons" already was, so there's enough to buy; the cost is the cook's "1 or", which isn't kept. A spaced dash after a whole number is a count and a size when the unit is oz or lb, or when g or ml is over 3 times the count or a pack is named: "4 - 6oz fillets", "2 - 7g sachets", but "100 - 150g". Over 10 times isn't a range at all. Lines of seasonings keep their range, since `SeasoningLine` reads those itself. Rejected: widening the range rule in `extractQuantity`, which runs after the packs and can't see units; reading "1 cup or 125g" as a range. **Pre-mortem:** (1) a count before a pack is lost, which reviews found 3 times, (2) a number in the food's name goes ("Type 405-500g"), (3) one amount in two measures loses its first → rows of `aRangeIsItsLargestAmount`.

## 2026-12-29 · A saved "about" line scales only when its amount is the one number in it (a71d97e0..1933dc1d)
At the recipe's own servings the line stays as saved, so the cook's words ("about", a range, a note) aren't lost. Scaled, `IngredientLineText.shown` reads it as Groceries does, but only for a line `IngredientLineParser.scalesAfterAbout` allows: "about", one amount, then a food with no other number except a cut's size after a comma or in brackets. Anything else stays as saved, which is what it did before. Rejected: naming the exceptions one by one (80/20, 12 inch); both reviewers found more, and one fix cost "about 1 inch ginger" its inch in Groceries. Accepted: "about 2 (14 oz) cans tomatoes" doesn't scale on screen though Groceries does. `amountAfterAbout` is memoised, since rows ask on every draw. **Pre-mortem:** (1) a number that names the food is multiplied, (2) a note in brackets is lost → `savedAboutLineScales`; (3) "didn't list most amounts" shows above lines that have one → `savedAboutLineIsNotMissing`.

## 2026-12-29 · A saved "about" is read when it's listed, not rewritten (44d86a31..d64ba4eb)
`RecipeShoppingList.readingAbout` reads a saved ingredient as the import would now, at the three places a line is made (`linesApart`, `item`, the collection's `groceryLines`). With no amount, a name that opens with "about" goes through `IngredientLineParser.amountAfterAbout`; with one, `withoutAbout` drops the "about", the start of a range and an "of". Rejected: rewriting saved recipes, which would change the cook's own words and sync to every device. "Roughly" before a cut stays, since "roughly chopped" is no amount. Accepted: rows listed as "About 2 Onions" before no longer count toward the plan. **Pre-mortem:** (1) a line vanishes → the "about 2" row of `aSavedApproximateAmountIsRead`; (2) a number that names the food goes → the 70% and 5-spice rows; (3) a path is missed → `aCollectionReadsASavedApproximateAmount`.

## 2026-12-29 · A bare point means a missing zero, unless it strayed there (063f7838..0e79abbe)
`IngredientLineParser.addingLeadingZeros` writes ".5" as "0.5" before any other rule, so every later rule reads one form and the amount shows as "0.5". A point is left alone after a digit, letter or dot leader, before a size or percentage, and where nobody would mean it: 3 or more digits of grams or millilitres (".500 g"), a fraction (".1/2"), a pack count (".2 x 400g"). ".25 g saffron" is real, so 2 digits count as written. In a recipe pasted without headings such a line is an ingredient only with a unit that isn't a length, or ".1 Preheat the oven" would be one. **Pre-mortem:** (1) a point that isn't a decimal changes → `aPointWithNoDigitBeforeIt`; (2) the half reaches the parser but not the list → `anAmountWithNoDigitBeforeItsPoint`; (3) a pasted recipe puts the line in the method → `aLeadingPointIsAnAmount`.

## 2026-12-29 · Plan's one button follows the library (57d87d68..1d7151dd)
`PlanWeek.action` takes `RecipeStoring.reading`, with no default, so a caller can't forget it. The week isn't wrapped in `LibraryContent`: planned meals have their names without the library, and hiding them would lose the plan. Loading keeps Fill the week for me in place, disabled, only where it would show; unread offers Try again on every week and in Month, since planned meals can't open there either. `triedAgain` keeps that button in place while a tapped Try again loads; a launch load doesn't set it, or a full week would flash a button at every start. **Pre-mortem:** (1) the button waits for ever → `anEmptyNightAheadOffersFillTheWeek`; (2) Try again shows on a read library → `tryAgainShowsItsLoading`; (3) one of the two meal layouts still calls a dish gone → `aMealBeforeItsRecipeLoadsIsNotGone`.

## 2026-12-29 · A screen says "No recipes" once the library has been read (067c1295)
`LibraryContent` wraps what Plan's picker and the collections show, so loading, unread and read are decided in one place from `RecipeStoring.reading`. Unread wins over a recipe added meanwhile, which would pass for the whole library. `load()` marks the store loading when it was unread, or Try again after an empty load would show "No recipes" until the read landed. Recipes keeps its own check (`RecipeSearchView.recipeContentArea`). **Pre-mortem:** (1) Try again flashes "No recipes" → the reload checks in `RecipeStoreUnreadLibraryTests`; (2) a library really empty loses its Add a recipe → `testEmptyLibraryPlanPickerOffersAddARecipe`, `testEmptyLibraryCollectionPickerOffersAddARecipe`; (3) the list stays on loading once read → `readingFollowsTheLoad`, `testCollectionRecipeRemovesWithoutALongPress`.

## 2026-12-29 · "About" and a second measure aren't part of a food's name (45026b89..79895423)
`IngredientLineParser.parse` drops "about", "approx.", "~" and the foreign words `TextRecipeParser` already knew (now `NumberText.about` and `foreignAbout`) when an amount follows, so the amount loses its "about" on the recipe page too: an amount that scales and adds up is worth more than the word. Kept where the number says which to buy ("about 70% dark chocolate") or its size ("about 5cm piece ginger"). A measure after a slash is the same amount again only when the food comes after both, or nothing does: "milk 200ml/200g yoghurt" is two foods. `SeasoningLine` does both for itself, because saved lines reach it unparsed. Rejected: a rule for lines of seasonings alone, since "about 2 onions" listed as "About 2 Onions"; rewriting recipes already saved. **Pre-mortem:** (1) the first food loses its own amount, (2) a slash between foods read as a measure → `anApproximateOrDoubledAmountStaysWithItsFood`; (3) "about 150g each" after a count changes → `approximateAndDoubledAmounts`.

## 2026-12-29 · Plan's week title never shows a year (ebdaf65f)
Foundation's interval style adds both years when they differ and has no option to leave them out, so `BritishDate.range` joins the two days itself for that week alone, with the style's own thin spaces. Weeks reach 52 either way and no two share a title, so nothing is ambiguous; Month still shows its year. The year that turns is the caller's calendar's, as in the rest of Plan. Rejected: joining the days for every week, which would turn "23–29 Nov" into "23 Nov – 29 Nov"; shrinking the title, which leaves this one week in smaller type. **Pre-mortem:** (1) "Month" still wraps → 70-plan-week, looked at; (2) other weeks change → `americanRange`, `oneMonthRange`; (3) the days swap or change calendar → `newYearRange`, `islamicNewYearRange`.

## 2026-12-29 · A spoonful or clove in the middle of a line belongs to the food after it (45b59753..1efc717b)
Extends 07d64fcc below from weights and bunches to every unit. `SeasoningLine.measuresLaterFood` also says yes when nothing but the start of a range stands between a joiner and the amount, and the words after it name a food other than the first: not a note ("butter, 60g melted, salt"), a use ("olive oil, 2 tbsp to serve, salt") or the first food again ("garlic, 3 cloves garlic, salt"). The cost is 07d64fcc's: the line has no amount of its own, so its row doesn't scale and the page offers "Add amount" (Inbox (qq)). Lines `seasonings` doesn't split keep the old reading, wrong as it is ("butter, 100g sugar"), because moving the amount there would drop the later food from Groceries. Rejected: splitting the line into two ingredients at import, as before. **Pre-mortem:** (1) the first food loses its own amount → `theFirstFoodKeepsItsTrailingAmount`; (2) an unsplit line loses its later food → its "butter, 100g sugar" rows; (3) a bundled line changes → `BundledAisleSnapshotTests`. (1) happened twice, found in review: the use and the repeated food had no rows.

## 2026-12-29 · A weight in the middle of a line belongs to the food beside it (07d64fcc)
`IngredientLineParser` lifts the first amount out of a line that doesn't start with one, which gave "salt, 1.3kg onions" 1.3 kg of salt. It now leaves the line as written when `SeasoningLine.measuresLaterFood` finds that the amount comes after a joiner and a later food is weighed or bunched. Accepted: such a line has no amount of its own, so its row on the recipe page doesn't scale and nutrition counts nothing for it (it counted 1.3 kg of salt); Groceries scales it. A recipe saved before keeps the amount it was given. A weight after a counted food is what they come to ("2 onions (1 pound)" is 2 onions), one before it is each ("2 8-ounce onions" is 16 oz): `Food.leads`. Only weights take any decimal; "1.3 onions" and "1.200 g" (1200 g on the continent) list as before. Rejected: splitting such a line into two ingredients at import (changes what the cook wrote). **Pre-mortem** (written at landing, not at the start): (1) the first food loses its own amount → `theFirstFoodKeepsItsTrailingAmount`; (2) a food that isn't weighed is split → `anUnclearWeightIsntSplit`; (3) a bundled line changes → `BundledAisleSnapshotTests`. Missed by it, found in review: the import (all tests skipped it).

## 2026-12-29 · The plan card counts weekly meals it doesn't store (7cd09e2d)
`weekShoppingSummary` adds the copies `propagateRecurring` would make (`weeklyCopiesToCome`, one rule for both) without storing them, so Groceries can refresh while an iCloud import runs and can't rebuild a weekly meal taken off elsewhere. Groceries watches `weekShoppingPlans`, the week's plans and every weekly one. Made it ticks stored plans, so a copy still to come asks its recipe whether it was cooked that day; a stored plan doesn't, or a dish cooked at lunch and planned again for tonight would lose its ingredients. Rejected: calling `propagateRecurring` from Groceries (it writes); skipping every plan whose recipe was cooked that day (the lunch case, found by the challenger). **Pre-mortem** (written at landing, not at the start): (1) a copied dinner counts twice → `aCopiedWeeklyDinnerCountsOnce`, `aWeekStartingOnADayWithoutMidnightDoublesNoNight`; (2) looking plans a meal → `lookingStoresNothing`; (3) the screen stops hearing plans → `anArrivingPlanIsHeard` and `groceriesFollowsThePlan` (the second reads the source, so it doesn't prove a redraw).

## 2026-12-29 · Groceries follows the day (594b27d7)
Discover, Plan and the Plan deck each had the same two hooks (the app comes to the front; `NSCalendarDayChanged`), so they became one modifier, `onReturnOrNewDay`, and Groceries uses it instead of a fourth copy. Rows are given the day (`today`, Plan's `lastToday`) rather than asking the clock: SwiftUI redraws a row when what it's given changes, not when midnight passes. `today` holds the moment of the last look, not midnight, so a flight west can't turn "Use today" into "Use tomorrow". Rejected: a new `.id` for the list each day (loses the scroll position and an open sheet). **Pre-mortem** (written at landing, not at the start): (1) the hook is dropped from a screen → `aScreenKeepingTodayLooksAgain`; (2) the hook stops hearing the app or the day → `ReturnOrNewDayTests`; (3) a row asks the clock again → `todayIsDrawnFromTheLastLook` (reads the source, so it doesn't prove a redraw).

## 2026-12-28 · A lemon's juice on its own lists the lemon (d43051ab)
`SeasoningLine` answers for one food as well as several when the line is a juice or zest, so the recipe page, the plan and a collection agree without a second reader. It lists the fruit only when the line gives a number and every fruit in it is juiced (`juiceMark` stands where each juice was); otherwise the line as written tells the cook more. A measure ("about 6 tbsp") is dropped from any line, because it says how much a food gives, not what to buy; not after a pepper, cut or not, where the measure tells the seasoning from the vegetable. Accepted: zest and juice of one lemon on two lines count as two lemons (Inbox (gg)). Rejected: oranges, which would join the closed list and change lines that don't mention juice. **Pre-mortem:** (1) the number is lost or is the juice's → `aMeasureOfJuiceKeepsTheFruitsNumber`; (2) a product or a choice lists as a lemon → `anUnclearJuiceListsAsBefore`; (3) a bundled line changes → `BundledAisleSnapshotTests`. Missed by it, found in review: a measure the pattern didn't know left the fruit with no number.

## 2026-12-28 · Measured onions and juiced lemons list among seasonings (6cda3331)
Reverses one choice of 94bb750b: the juice or zest of a number of lemons or limes now lists as that many, because the cook has to buy the fruit; with no number ("juice of lemon") it may be bottled, so the line stays whole, as do wedges. An amount the recipe gives the whole line stays with its first food, except before a juice, where the words count the fruit. One amount for two colours of onion isn't split: how much of each isn't said. A fruit named twice takes the larger number, for the zest of one and the juice of two. A pepper followed by a vegetable's cut alone between commas ("pepper, sliced, butter") keeps the line whole; "chopped", and a cut at the line's end, stay as the old code had them, so no line lists fewer foods than before. Rejected: a pattern over the written line for the cut pepper, which took "pepper, chopped parsley" for one. **Pre-mortem:** (1) a bottle or product lists as fruit → `anUnclearMeasureIsntSplit`; (2) an amount lands on the wrong food → `theLinesAmountStaysWithItsFood`; (3) a bundled line changes → an old-against-new run and `BundledAisleSnapshotTests`. Missed by it, found in review: the shared amount and the cut pepper.

## 2026-12-28 · Onions, lemons and limes list among seasonings (94bb750b)
They join `SeasoningLine`'s closed list as `produce` and are counted, because a line of seasonings with one of them loses a food the cook needs. The list stays closed: any other food leaves the line whole. A bare "pepper" beside a fresh onion, with no salt in the line, may be the vegetable, so that line stays whole too. Decimals that start with a point become fractions before the split drops the point. Rejected: refusing any line with ".5" in it, which lost "olive oil, .5 tsp salt" (both reviewers); juice, zest and wedges of a lemon, which are not a lemon to count (Inbox (y)). **Pre-mortem:** (1) a flavour or a part of the fruit lists as a whole one → the zest, juice, wedges, gravy and pickled rows of `anUnclearOnionOrLemonIsntSplit`; (2) the vegetable pepper turns into black pepper → its "onion, pepper" rows; (3) a bundled line changes → an old-against-new run and `BundledAisleSnapshotTests`. Missed by it, found in review: the ".5" refusal, and onion powder taken for an onion.

## 2026-12-28 · Garlic and bay leaves count however the number is written (4ce9c67b)
`withAmountsAsOneWord` rewrites a line's amounts before it is split into words ("1 1/2" → "1½", "two" → "2", "2-3" → "3"), because the split would leave two numbers and the line would stay whole. A range is its upper number, as `IngredientLineParser` reads it. Fractions are read before words, or "one/two" would be a half. Heads stay heads, as they do in a line of their own. Rejected: running `IngredientLineParser` on each part, which reads no number words and would take "cloves" the spice for a unit; decimals, whose point the split drops (Inbox (u)). **Pre-mortem:** (1) an amount beside another food changes it → the onion, pepper and "2 and ½ tsp paprika" rows; (2) a fraction is rounded before it is scaled → `aWrittenAmountScalesBeforeRounding`; (3) a bundled line changes → an old-against-new run and `BundledAisleSnapshotTests`. Missed by it, found in review: "one half" as 1½, and amounts beside a comma → `anAmountStaysWithItsFood`.

## 2026-12-28 · The week plan's suite runs on Linux with the real kitchen (36262ccb)
`KitchenInventoryManager` is copied whole, not stubbed, so what counts as At home and what Put away merges are the app's own rules; its store, iCloud, reminders and `UseSoon` are stand-ins, and the suite reads none of them. The stand-in `MirroredSnapshot` asks for `Codable & Equatable` as the real one does, or a type the app can't save would pass. A suite is looked for under its display name, read from its file, so a renamed suite needs no second edit. Rejected: copying `UseSoon`, which brings in recipe matching for one number. **Pre-mortem:** (1) a stand-in hides a broken rule → planted faults, each failing its own tests; (2) the suite quietly stops running → `test_fails_when_a_list_suite_never_ran`; (3) a renamed file breaks the script unseen → `test_every_file_it_copies_is_in_the_repo`.

## 2026-12-28 · The files every run reads have a size cap (4dbf2aa3)
Without its Log, BACKLOG.md was 172 KB, so the owner's 160 KB could not be met by rotating the Log alone: the 21 Inbox lines listing edges of landed work (54 KB) went to `docs/INBOX-EDGES.md` unchanged, with their titles left in the Inbox because user-visible ones block launch. The Log keeps 3 days at most and fewer over 140 KB, since 3 days of hourly runs is 102 KB. Days count from today, not from the newest line, so one mistyped date can't empty it. WORK.md is pruned by hand: what is still open needs judgement. Rejected: cutting struck-out letters from the lines (14 KB saved, and the history of each edge lost). A full split of BACKLOG.md stays parked for the owner.

## 2026-12-28 · Garlic and bay leaves count among seasonings (c08bb226)
Garlic and bay leaves join `SeasoningLine`'s closed list and are the only foods whose own number counts, because a number beside any other may mean the vegetable ("salt, paprika, 1 pepper"). "Garlic, cloves" stays one food. Garlic keeps its cloves, so it adds up with another recipe's ("Garlic 2 clove"). "Garlic and onion powder" shares the powder, as "black and white pepper" shares the pepper; a comma or a cut ("minced garlic and onion powder") makes the garlic fresh. Heads, ranges ("2-3 cloves") and weights still leave the line as it was. **Pre-mortem:** (1) garlic as a flavour or a jar is split off → the garlic bread, butter and paste rows; (2) "garlic, cloves, minced" lists the spice → `oneSeasoningSaidTwiceIsntSplit`; (3) the number goes to the wrong food or isn't scaled → `aCountedSeasoningScales`. Missed by it, found in review: cloves losing their unit, and cloves the spice lost beside garlic powder.

## 2026-12-28 · The list suites run on Linux against stand-ins for saving (99974afe)
The real `ShoppingListManager` compiles against a stand-in `SwiftUI` (its environment key) and in-memory stand-ins for `LocalStore`, `MirroredSnapshot`, badges and haptics, so every naming, adding-up and ticking rule under test is the app's own. `BackupMerge.merged` is the one rule copied by hand: its file needs the whole recipe and badge model. A moved snapshot beside any other failure is exit 2 and never written. Rejected: copying the real `MirroredSnapshot`, which brings in iCloud merging that these suites don't check. **Pre-mortem:** (1) a stand-in hides a broken rule → the challenger's mutations; (2) a suite quietly stops running → `test_fails_when_a_list_suite_never_ran`; (3) a renamed file breaks the script unseen → `test_every_file_it_copies_is_in_the_repo` in Script tests.

## 2026-12-28 · Two seasonings list apart when a comma parts them (3b67f559)
A buy name cuts a line at its first comma, so "salt, paprika" lost the paprika. `SeasoningLine` takes two foods from its closed list when no "and", "&" or "+" comes before the first comma or semicolon: joined by "and" alone the name keeps both, and they may be the flavours of one food. If one food's words hold all the other's, it says which to buy ("oil, vegetable oil"), so it stays one line; accepted: "salt, garlic salt" still lists Salt. A pepper with any amount but a spoonful or pinch is the vegetable, unless the line says black. `RecipeShoppingList.linesApart` answers "is it several?" and "which?" together, because a collection asking the two apart lost a food. Rejected: folding "chili" with "chilli" here (Inbox (l)), a job for the name map. **Pre-mortem:** (1) a kind or a note is taken for a second food → `oneSeasoningSaidTwiceIsntSplit`; (2) the amount goes to the wrong food → `twoSeasoningsKeepAmountAndKind`; (3) a bundled line changes that shouldn't → a dump of the bundled names and `BundledAisleSnapshotTests`. Missed by it, found in review: `aMeasuredPepperIsTheVegetable`.

## 2026-12-28 · The aisle snapshot runs on Linux through copies, not links (a2a7b774)
`tools/aisle-snapshot.py` copies the app files into a package in `~/.cache/recipefinder`, because a link let a reviewer's test edit reach the repo (AGENT_LESSONS 85) and because the suite rewrites its own snapshot. The real `ShoppingListModel`, `AppLogger` and `BackupAmountDecoding` compile against a stand-in `OSLog`; only `RecipeModel` and `ShoppingListManaging` are stubs, and no aisle goes through them. The file list is by hand: a missing one stops the build with its type named (exit 2). `--accept` still exits 1, so a script can't commit unread moves. Rejected: running it in Script tests, a 784 MB download per push for what Build & Test already checks.

## 2026-12-28 · An unreadable collection list is repaired, never saved as empty (f26f67de)
A damaged or missing list reads as nil, not as empty: the app always writes a list, even for an empty collection. `unreadableListIDs` carries that beside `RecipeCollection`, which stays as it is because it is also the backup and kept-copy format. A readable second row (a sync duplicate) decides the list, even when it's empty; then the kept copy; then an imported backup, for the list alone. The repair has its own store call that never adds or deletes a row, because after a failed load the app runs on the kept copy, which can lack other devices' collections. Export leaves the collection out: written empty, it would pass for whole and stop an older backup bringing it back. Rejected: repairing through `MirroredSnapshot.save` (a failed save marks the whole kept copy as newer) or `replaceCollections` (deletes what the list lacks); reading ids out of the damaged bytes. Accepted: two devices with different kept copies end on the last one written. **Pre-mortem:** (1) a collection the cook emptied fills up again → `aRestoreLeavesACollectionTheCookEmptied`; (2) a later save still writes the loss, and iCloud sends it on → `savingAnotherCollectionLeavesAnUnreadableListAsItIs`; (3) the backup's older name or colour replaces the cook's → `aRestoreOntoAnUnreadableListKeepsTheNameAndColour`. Missed by it, found in review: `aRepairAfterAFailedLoadKeepsCollectionsTheKeptCopyLacks`.

## 2026-12-28 · Three seasonings or more in one line are each a thing to buy (45178313)
A buy name keeps the first food of a line, so "olive oil, salt and pepper" lost two. `SeasoningLine` splits a line only when every part is on a closed list, since any other word may be a food or make the rest its flavours. The first keeps the line's amount, as it did alone. "Dried" and "ground" hold for later herbs and spices, across other foods too. Rejected: splitting names At home or on the list, as "Salt And Pepper" rows are, because "Butter, Garlic Powder & Parsley" is one butter and hid the butter a plan needs; so an old collection row of three herbs doesn't count for them and they are asked for again, the safe way round. Rejected: splitting two seasonings here ("salt and vinegar" is a flavour); the comma case is Inbox (g). **Pre-mortem:** (1) a flavour or note is split → `aLineWithAnotherFoodIsntSplit`; (2) flavoured food At home hides the plain food → `flavouredButterAtHomeLeavesTheButter`; (3) a bundled line changes that shouldn't → an old-against-new dump and `BundledAisleSnapshotTests`.

## 2026-12-28 · Cheddar and its kind are dated as cheese, with their own snack words (b73b42c2)
`keepingCheeses` holds the 15 cheeses added to `chilledFoods`, because they differ from halloumi and feta in three ways: snacks and jarred sauces are named after them, so "twist", "straw" or "risotto" after one is a cupboard food (`cheeseSnackWords`) and "parmesan & tomato sauce" is the jar; and "grated parmesan" and "vegan cheddar" have a date of their own, so words that name no food aren't read as a flavour. Each chilled food in a name is tried in turn, or the cheddar of "honey cheddar and scrambled eggs" hides the eggs. **Pre-mortem:** (1) cheddar snacks lose their months → `snackFlavouredWithHardCheeseKeepsItsMonths`; (2) a bundled line moves → the old-against-new sweep and `BundledAisleSnapshotTests`; (3) "cream cheese" is dated as cream → `creamCheeseKeepsItsDate`. Rejected: adding the snack words for every cheese, which gave "honey halloumi twists" 360 days. Accepted: a snack word on no list gives 7 days.

## 2026-12-28 · Salt and pepper in one line are two things to buy (73e9f728)
A buy name holds one food, so "salt and freshly ground black pepper" lost the salt. `SaltAndPepper.names` splits a line only when every word is salt, pepper, or a listed word for their kind, amount or use; any other word may be a food, so that line stays as it was. Each lists as one with no unit whatever the line's amount, because "6 peppercorns and salt" isn't 6 salts. A bare "pepper" beside salt is black, but "1 small pepper" is the vegetable and isn't split. Collections split too, replacing the "as written" rule of 6b35c12e for this pair. Rejected: splitting every "and" ("mac and cheese", "chilli and garlic sauce"). **Pre-mortem:** (1) crisps, halloumi or a third seasoning is split → `aLineWithMoreThanSaltAndPepperIsntSplit`; (2) an old "Salt And Pepper" row stops counting → `anOldSaltAndPepperRowAtHomeCoversBoth`, `anOldSaltAndPepperRowOnTheListCoversBoth`, `anOldSaltAndPepperRowIsAskedAbout`; (3) another bundled line changes → an old-against-new dump and `BundledAisleSnapshotTests`. Accepted: the recipe page and a collection add both beside an old "Salt And Pepper" row still to buy, and their toast counts two ingredients for the one line.

## 2026-12-28 · What follows the cheese or eggs is a cut unless it's a cupboard food (e122d8cc)
A list of cuts and packs kept missing some ("kebabs", "family size"), and each miss gave the honey's 360 days. `namesCupboardFood` lists the cupboard foods instead, so a word on no list gives the short date. A short list of cuts stays (`chilledFoodCuts`, replacing `chilledFoodForms`) and is asked first, because a flavour can stand before the cut ("halloumi pesto marinated"). Sizes and packs left it, since they say nothing of the food. **Pre-mortem:** (1) egg noodles, crackers or a dressing lose their months → `cupboardFoodNamedAfterChilledFoodKeepsItsMonths`; (2) a date gets longer → `flavourBeforeTheCutKeepsTheFoodsDate`, added after both reviews found it, and an old-against-new dump; (3) a bundled recipe's food moves → the same dump and `BundledAisleSnapshotTests`. Accepted: "halloumi pesto large" gets the pesto's months, as "halloumi pesto" already did with a flavour before it. "Chips" isn't a cupboard word here, because halloumi chips are the cheese.

## 2026-12-28 · A damaged recipe is counted, and repaired from a backup (07d656f1)
Export doesn't throw on a damaged row, or one would block every backup. Restore keeps each field the row still holds and takes the rest from the backup; the backup's ingredients bring their servings, because the amounts are for them. Damaged rows of one recipe are folded into one. A built-in that matches today's text with today's ingredients is treated as never edited, or its steps beside an older version's ingredients would pass for the cook's edit and never be refreshed. Photos come from the rows alone: backups don't carry the files. Rejected: exporting a damaged recipe without its ingredients, because a later restore would take it for whole. Accepted: a cleared cuisine comes back, since nil also means lost. **Pre-mortem:** (1) the backup's older notes replace the cook's → `restore_ontoDamagedIngredients_takesOnlyThoseFromTheBackup`; (2) a repair that changes no rating or cooks is never written → `restore_ontoADamagedRow_doesNotDoubleIt`; (3) one recipe with two rows is counted as missing → `export_countsARecipeWithTwoRowsOnce`.

## 2026-12-28 · A restore saves all its recipes or none (8616ca6d)
`mergeRecipes` writes on the main context and saves once, as the other lists do, so a disk that fills part-way can't leave part of a backup. It rolls back before it reads too: a recipe whose own save failed is still in the context and would pass for stored. Rejected: a background context, because the main one shows its changes later than the reload that follows; rolling back inside `saveRecipe` and `updateRecipe`, which changes every edit (Inbox 🟡 (d)). **Pre-mortem:** (1) half a backup is left behind → `restore_savesEveryRecipeTogether`; (2) the cook retries and nothing is written → `restore_thatCantSave_saysSoAndChangesNothing_thenWorksWithSpaceAgain`; (3) a damaged row is doubled → `restore_ontoADamagedRow_doesNotDoubleIt`. Missed by it, found in review: the earlier failed save → `restore_writesARecipeWhoseOwnSaveFailedEarlier`.

## 2026-12-28 · A backup needs a library that was read (0c991d3c)
`wholeLibrary()` throws where `fetchRecipes()` returns `[]`, and backup uses only the first; Siri's two intents keep `fetchRecipes()`, since an empty answer there loses nothing. Recipes are restored before every other list, so a throw leaves them all untouched. One message serves export and restore. Rejected: retrying as `RecipeStore` does, because the cook is on the screen and can press again. **Pre-mortem:** (1) an empty library can no longer be backed up → `export_ofAnEmptyLibrary_stillMakesABackup`; (2) groceries are merged before the recipes throw → `restore_ontoAnUnreadLibrary_changesNothing`; (3) the message never reaches the screen → `testCaptureExportOfUnreadLibrary`.

## 2026-12-28 · Whatever comes before cheese or eggs is their flavour (0d3f9e7e)
"honey halloumi" no longer needs an "and" to read as the halloumi. A joining word ("and", "or", "without") directly before the food still makes them two foods. Cuts, sizes and packs stay a closed list (`chilledFoodForms`), so a cut it misses keeps the flavour's date. **Pre-mortem:** (1) egg noodles, a jar, pickled eggs or noodles without egg lose their months → `cupboardFoodThatNamesChilledFoodKeepsItsMonths`; (2) a date gets longer → old-against-new dump, which both reviews used to catch "olive oil and 1 or 2 eggs" at 360 → `choiceOfFlavourKeepsTheFoodsDate`; (3) a bundled recipe's food moves → the same dump and `BundledAisleSnapshotTests`. Accepted: milk chocolate eggs with hazelnuts get 7 days (were 180), as "Chocolate Eggs With Hazelnuts" already did, and "olive oil to fry the eggs" 7 (was 360): a short date is the safe mistake.

## 2026-12-28 · An unread library isn't an empty one (2175856d)
`readLibrary()` returns nil when the read fails, so a caller can't take it for `[]`. A load tries 5 more times, 0.5 s apart, as it did for a store not yet open; then recipes already shown stay, and with none Discover and Recipes offer Try again. The flag alone decides that screen: a recipe added meanwhile would otherwise pass for the whole library. A retry stands down once a newer load has started, or it would discard one that is seeding. **Pre-mortem:** (1) an unread library is seeded as if new → `unreadLibraryIsNotEmpty`; (2) a late retry discards a newer load → `retryStandsDownForANewerLoad`; (3) a library the cook emptied shows the error → `readEmptyLibraryIsEmpty`, `testCaptureRecipesEmptyLibrary`. Missed by it, found in review: a Reset whose reload fails kept the erased recipes on screen → `erasedRecipesLeaveTheScreen`. Left out: a failed pull to refresh says nothing. Test flags live in `InMemoryDefaults`, because some CI simulators refuse UserDefaults writes.

## 2026-12-28 · Flavoured cheese or eggs named last (3f796b52)
"salt & pepper halloumi" now reads as the halloumi by the rule (mmm) added, a word between the "and" and the cheese. Tofu stays out, because it already has its week in any aisle. **Pre-mortem:** (1) pickled or dried eggs, a jar, egg noodles or "olive oil & feta" lose their months → `cupboardFoodBeforeChilledFoodNamedLastKeepsItsMonths`; (2) a date gets longer → old-against-new dump; (3) a bundled recipe's food moves → the same dump and `BundledAisleSnapshotTests`. Accepted: "olive oil and goat feta" gets feta's 7 days, because an adjective looks like a flavour and a short date is the safe mistake. So does a chocolate egg with an "and" in its flavour, as plain "Chocolate Eggs" already did.

## 2026-12-28 · A flavour or brand before the cheese is no food (0aa9b63d)
"Salt & pepper halloumi with chilli sauce" was read as salt. A word between the "and" and the cheese or eggs now makes what's before it a flavour or a brand, so there is no list of flavours to keep; with no word between ("tomato ketchup and eggs in soy sauce") it is two foods, as before. **Pre-mortem:** (1) a jar, pickled eggs or egg noodles lose their months → `cupboardFoodWithAnAndKeepsItsMonths`; (2) herbs before the cheese get a longer date → `herbsBeforeFlavouredCheeseKeepTheirDate`; (3) a bundled recipe's food moves → old-against-new dump (0 of them). Accepted: "ketchup and free range eggs in soy sauce" gets 7 days, because an adjective looks like a flavour and a short date is the safe mistake; "honey & garlic halloumi with mayonnaise" gets halloumi's 7 days, not the 3 it borrowed from aioli.

## 2026-12-28 · Garlic worded another way, and bulbs as heads (df20f0e9)
Still a closed list of words, because a kind ("roasted", "green") must keep its own row. "and" or "or" may stand in the name only outside garlic and its cloves or bulb ("peeled and chopped"), and any sign ("&", ";", " - ") counts as one, so the spice in "garlic bulb & cloves" stays. A bulb is listed as a "head", the unit garlic already had. "12 garlic bulb cloves" may be cloves or heads, so it stays as written; only "head of garlic cloves" is a head. Accepted: a "Garlic Bulb 1" line saved before the update no longer counts toward the plan, so its card asks once more. **Pre-mortem:** (1) the spice is taken for garlic → `otherCountedGarlicKeepsItsName`; (2) a roasted or black bulb at home hides fresh garlic → `garlicWordedAnotherWayIsOneRow`; (3) a bundled recipe's line moves → `BundledAisleSnapshotTests` (3 did, as meant).

## 2026-12-28 · A shop's name before the cheese is no food (fe4e2233)
an "and" joins two foods when a food comes before it, so the one in "M&S" or "Marks & Spencer" is skipped; no list of shops to keep. **Pre-mortem:** (1) a jar or sauce from the shop loses its months → `shopNameWithAnAndKeepsTheCupboardDate`; (2) vegetables before the cheese are lost → `shopNameBeforeVegetablesAndCheeseKeepsForDays`; (3) a bundled recipe's food moves → old-against-new dump (0 of 2,194 names got a longer date).

## 2026-12-28 · Garlic, not the powder to use without it (e6311d6d)
"3 garlic cloves or 1 tsp garlic powder" listed Garlic Powder 3. `GarlicSwap` takes the swap out before `RecipeShoppingList.item` names the food, when garlic comes before it. The swaps, their amounts and the notes that may go with them are closed lists: a tail read "up to the next comma", then "up to the next and/or/plus", lost a second food twice in review. "Dried garlic or garlic powder" stays Garlic Powder, because the buy name drops "dried" and garlic At home would hide it. **Pre-mortem:** (1) powder that is the first choice turns into garlic → `otherSwapsKeepTheirName`; (2) garlic powder At home hides the garlic → `garlicOrPowderIsOneRowWithGarlic`; (3) a bundled recipe's name moves → 7,225 lines on old and new code, 1 change, in the history. Rejected: reading "garlic or ginger" the same way (another food); changing `SpoonfulCover.namesItsKind`'s bracket rule, which collections still need.

## 2026-12-27 · Eggs and soft cheese with nuts, seeds, pulses, grains or cocoa are dated by the food (81562ad3)
`CategoryClassifier.dryFoodAisles` counts beside eggs and soft cheese as `cupboardAisles` does; after "and" the dry food must be all that's named, so "mozzarella & lentil soup" stays the soup (`isPlainFood`, `dryFoodForms`). **Pre-mortem:** (1) a jar or a pickled egg beside nuts gets a week → `foodSoldToKeepWithNutsKeepsForMonths`; (2) a date grows longer → 0 of 2,356 made-up names on old and new code; (3) a bundled ingredient changes aisle → 0 of 3,687 names, `BundledAisleSnapshotTests`. Rejected: tofu too, as its dates are already short in any aisle and existing tests expect those aisles (17f41b31). Accepted: chocolate eggs with nuts get 7 days; food already At home under Nuts & Seeds keeps its old aisle and date.

## 2026-12-27 · Ricotta, feta, brie, camembert, mascarpone and cooked eggs are dated by the food (17cdcc15)
five cheeses join `CategoryClassifier.chilledFoods`, and a cooking or cutting word may follow the food (`isCookedOrCut`, any word ending "ed", so an unknown one errs short). **Pre-mortem:** (1) a jar of pasta sauce gets a week → `saucesNamedAfterSoftCheeseKeepForMonths`; (2) a date grows longer (ricotta or fried eggs in oil keep 3 days today) → `chilledFoodInOilKeepsForDays`, and made-up names on old and new code; (3) bundled aisles move → `BundledAisleSnapshotTests`. Rejected: dating "Paneer And Curry Sauce" by the paneer, as it's as likely the jar. "Ricotta & tomato sauce" stays the jar, but "ricotta and spinach in tomato sauce" doesn't. Accepted: plain "Feta In Olive Oil" stays with the oils at three days, while feta cubes in oil file with the dairy.

## 2026-12-27 · Garlic named by the clove is garlic (cf5c26e5)
Imports write "3 garlic cloves" with no unit and the bundled recipes "3 cloves" of "garlic", so the two listed apart. `GarlicClove.name` lists both as Garlic. **Pre-mortem:** (1) a head, black, frozen or jarred garlic, or the spice, becomes cloves → `otherCountedGarlicKeepsItsName`, `otherWeighedGarlicKeepsItsWeight`; (2) "Garlic Cloves" already At home stops covering the plan → `garlicNamedByTheCloveIsOneRow`; (3) a bundled recipe's line changes → every bundled ingredient on old and new code. Rejected: a "garlic clove" → "Garlic" entry in `FoodsList.synonyms`; the buy name drops "frozen" and "roasted", so garlic At home hid those cloves and they were never listed. `GarlicClove.withGarlic` folds one way instead: "Garlic Cloves" At home covers garlic, never the reverse. Accepted: a "Garlic Cloves 6" line saved before the update no longer counts toward the plan, as with garlic by weight.

## 2026-12-27 · Garlic by weight or by the inch is counted in cloves (e20d2ffd)
508 pairs of bundled recipes listed Garlic twice, from 4 recipes. `GarlicClove.count` turns a weight into cloves at 5 g (`NutritionDatabase`) and an inch into one, for ordinary fresh garlic alone (`SpoonfulCover.isOrdinaryGarlic`). **Pre-mortem:** (1) powder, paste, smoked, pickled or jarred garlic becomes cloves → `otherWeighedGarlicKeepsItsWeight`; (2) scaling adds a clove → the 6.25 g rows in `garlicByWeightOrLength`; (3) other bundled plans change → all 11,935 plans of one or two bundled recipes, garlic lines alone, on old and new code. Accepted: a "Garlic 250 g" line saved before the update no longer counts toward the plan, nor does one typed in grams, as with bell peppers; Halal Kimchi asks for 50 cloves. Rejected: heads for large amounts, which would list beside cloves again; correcting "2 inch" in the bundled recipes, which leaves imported ones. Also accepted: a recipe's own count is not read, so 10 g "garlic (3 cloves)" asks for 2.

## 2026-12-27 · Garlic with a swap in brackets is ordinary garlic (eaa96cdb)
"garlic (or 1 tsp garlic powder)" is ordinary garlic, because the bracket is what to use without it; `SpoonfulCover.namesItsKind` drops a bracket that starts with "or", for garlic alone, as every other garlic note is read there. A bracket that never closes stays as written, so "garlic (or fresh, dried" still lists apart. **Pre-mortem:** (1) smoked or dried garlic with a swap hides fresh garlic → 5 rows in `aSpoonfulOfAnotherKindListsApart`; (2) the older test loses its other kind, now that this line is ordinary → `anOrdinaryAmountCoversASpoonfulBesideAnotherKind` uses "garlic, smoked"; (3) other bundled plans change → every pair of the 352 bundled recipes on old and new code. Accepted: "garlic (or more, smoked)" now covers a spoonful. Rejected: every food's "(or …)", which could change 30 other bundled lines ("palm sugar (or brown or coconut sugar)").

## 2026-12-27 · Garlic once in the plan (acbefa92)
Two amounts added up name a kind only when both do (`WeekShoppingSummary.Item.combined`): one "garlic (or 1 tsp garlic powder)" had turned every clove in the plan into another kind, so a spoonful of garlic got its own row. Two spoonfuls keep the old rule (either one), because "sugar, brown" by the spoon must still list. "Per bowl" is a serving note, for garlic alone. **Pre-mortem:** (1) a spoonful of another kind goes missing → `anotherKindNeverCoversASpoonful`, `aSpoonfulOfAnotherKindListsApart`; (2) the order of the meals decides → `anOrdinaryAmountCoversASpoonfulBesideAnotherKind` runs both; (3) other bundled plans change → every affected pair of bundled recipes on old and new code. Accepted: 10 g of plain sugar beside 200 g of brown now covers a spoonful of sugar. Rejected: reading "(or …)" as a note, because it would change every food.

## 2026-12-27 · Eggs, soft cheese and bean curd are dated by the food (77b384fc)
"Eggs and … sauce" is eggs, because a sauce named after them says "egg"; "mozzarella & tomato pasta sauce" stays the sauce, so cheese joined by "and" is still read as the jar. "Cheese" is dropped before the food is looked up, so "mozzarella cheese" is mozzarella. A vegetable named first picks the aisle, as "spinach and paneer" alone does, and both foods go into the date. Bean curd is renamed tofu before anything reads it, so tofu's rules cover it; red and stinky (fermented) and sheets, sticks, skins, knots and rolls (dried) are left out. **Pre-mortem:** (1) a sauce or jar gets days → `saucesNamedAfterChilledFoodKeepForMonths`; (2) dried or fermented bean curd does → `beanCurdSoldToKeepKeepsForMonths`; (3) a date grows longer → 6,292 made-up names on old and new code. Accepted, because short is the safe mistake: white, chilli and salted bean curd, and chocolate eggs with a sauce, get 7 days.

## 2026-12-27 · Tofu keeps a week whatever word follows it (f80f6dde)
`namesTofu` now lists the cupboard foods named after tofu ("sauce", "crackers", "soup") instead of tofu's cuts, so a word nobody listed gives a date that's too short, not too long. "Or" now parts two foods as "and" does. "Canned or jarred" after tofu is its pack, but in "canned or cooked chickpeas" the tin is the chickpeas'. "Crisps" and "chips" match only as plurals, because "honey tofu crisp" is tofu. **Pre-mortem:** (1) a sauce or cracker gets 7 days, or (2) tinned or dried tofu strips do → `cupboardFoodWithAnyWordAfterTofuKeepsForMonths`; (3) "or" lets a tin's year reach fresh tofu → `tofuWithAnyWordAfterItKeepsAWeek`. Accepted: "tofu rice noodles" gets 7 days. Left out: "Rice Noodles, Tofu" (180), because the name stops at its first comma. Replaces the cuts rule in the entry below.

## 2026-12-27 · Tofu keeps a week under any aisle (17f41b31)
A flavour picks the aisle ("sesame tofu" files with the seeds), so tofu's rule no longer asks for the pulses' aisle but whether tofu is the food: after "tofu" may come only a cut ("pieces") or "in", "with" or "and". The date is still the shortest found. Under Canned & Jarred it applies only when the name itself picks that aisle, because "Fried Tofu" filed there otherwise was bought by the can. "Tinned", "canned" and "jarred" count as the tofu's only in its own part of the line. **Pre-mortem:** (1) a sauce or tin loses its months → `cupboardFoodNamedAfterTofuKeepsForMonths`, `tofuByTheCanKeepsForMonths`; (2) a date grows longer → `everyKindOfTofuKeepsAWeek`; (3) an aisle changes → `BundledAisleSnapshotTests`. Accepted, because the short date is the safe mistake: "tinned tomato soup with tofu" gets 7 days. Rejected: moving flavoured tofu to the pulses' aisle, which would move food the cook already has in Groceries.

## 2026-12-27 · Every kind of tofu keeps a week (c0a2e1f3)
FoodKeeper lists plain "Tofu", so any other word sent the line to the pulses' 180 days. `ShelfLife` now takes the shortest of the old answer, tofu's 7 days and the date of each food beside it; a minimum, so no date can grow longer. What follows "in", "with" or "and" counts only when an aisle knows it, because "cubes" got fresh food's 3 days. **Pre-mortem:** (1) tofu sold to keep loses its months → `tofuSoldToKeepKeepsForMonths`; (2) food beside it that spoils sooner is ignored → `tofuTakesTheShorterDate`; (3) frozen tofu gets a date → `frozenTofuGetsNoDate`. Accepted, because the short date is the safe mistake: silken tofu gets 7 days unless the line says UHT, long life or a pack, though UK cartons are often long-life. Rejected: a list of tofu kinds ("firm", "smoked"), which would miss the next one.

## 2026-12-27 · Eggs, soft cheese and tofu with a sauce keep as long as the food (eb731b48)
`chilledFoodInPacking` runs after the meat and fish rule and reads only the food before the first "in", "with" or "and", which must end in one of a closed list (egg, mozzarella, burrata, paneer, halloumi, tofu) or a form of it ("puffs", "chunks"). The date is always the shorter of the food's and the whole name's. A line that files under a fresh aisle anyway is left alone, so "tofu with garlic sauce and prawns" keeps the prawns' 1 day. After "and" the rest must be a plain condiment ("soy sauce"), because "mozzarella & tomato pasta sauce" is a jar. "UHT" and "shelf stable" count only in the food's own words: in `longLifePacks` they gave "chicken in UHT coconut milk sauce" a year. **Pre-mortem:** (1) a date grows longer → `eggsCheeseAndTofuKeepTheShorterDate`, `fishOrMeatWithBeansKeepsForDays`; (2) a sauce or noodles file as the food → `foodNamedAfterEggsCheeseOrTofuKeepsItsAisle`; (3) food sold to keep loses its date → `foodSoldToKeepKeepsItsDate`. Accepted, because the short date is the safe mistake: a jar of "mozzarella & tomato sauce" gets 7 days, and eggs with a sauce 7, not 21. Rejected: feta, which stays with the oils when sold in oil (Inbox (y)).

## 2026-12-27 · Fish and meat the aisles didn't know keep as long as the food (3fbf01e7)
Fish names are plain Seafood keywords. Burger, kebab, rib, kidney and haggis aren't keywords, because "burger relish", "celery ribs" and "kidney beans" would follow them: they count only as the name's last word, when neither the name nor its note has an aisle, so "burgers (chicken)" stays Poultry with 1 day. Before "and" they must be plural, because the "burger" of "burger and sandwich sauce" is half a name. "Meat ball" counts as one word, so "turkey meat balls" is turkey. **Pre-mortem:** (1) tinned kippers lose their year → `tinnedKippersKeepForMonths`; (2) a date grows longer → `burgersOfPoultryOrFishKeepTheirDate`; (3) other food becomes meat → `borrowedMeatWordsKeepTheirAisle`, `BundledAisleSnapshotTests`. Accepted: "burgers (with cheese)" files under Dairy, as before, and "scampi fries" under Seafood. Rejected: any unknown food before a sauce taking no date, because jars of vegetables would lose theirs.

## 2026-12-27 · Fresh fish or meat with a sauce keeps as long as the food (6eab9a92)
`freshFoodInPacking` also reads "with", "and", "&", "+" and "/": the first one with fresh food before it, so "salt and pepper chicken with hot sauce" keeps its chicken. What follows may be food too, so a joined name takes the shorter of two dates, the food's and the whole name's, and the aisle of the longest part that is fresh: "ham and chicken" is Poultry with 1 day. Beans make it a tin only when the name before "in" is sausages and beans and nothing else, in tomato sauce, or main's older bean dishes. **Pre-mortem:** (1) a tin loses its year → `packagedFoodInASauceKeepsForMonths`; (2) a date grows longer → `joinedFoodKeepsTheShorterDate`, `meatWithPoultryOrFishKeepsTheirDate`, `fishOrMeatWithBeansKeepsForDays`; (3) bundled lines move → `BundledAisleSnapshotTests`. Accepted, because the short date is the safe mistake: "crab apples and brown sugar" gets 1 day, "sardines and tomato sauce" too (with "with" it stays the tin), and a home-cooked "sausages and beans in tomato sauce" gets the tin's year. Rejected: a list of sauces, which would miss "salmon with brown rice".

## 2026-12-27 · Fresh fish or meat in a sauce keeps as long as the food (5a481357)
`freshFoodInPacking` reads the food before the last "in"; when that is meat, poultry or fish, the food decides both the aisle and the use-by. The aisle alone wasn't enough: "chicken in black bean sauce" under Poultry still shared two words with the sauce's jar (540 days). It covers any packing, not a list of sauces, because the short date is the safe mistake. The sauce keeps its say for a bake ("beef in ale pie"), a line that says can, tin, jar, pouch or long life, and beans with sausages or pork. A jar in oil still files with the fish, as before. This replaces the 3 days fish in oil borrowed from FoodKeeper's marinated vegetables (5b176583): salmon in oil now gets salmon's 1 day. **Pre-mortem:** (1) a tin loses its year → `packagedFoodInASauceKeepsForMonths`, `tinnedFishKeepsAsATin`; (2) frozen food gets a date → `frozenFoodInASauceGetsNoDate`; (3) bundled lines move → `BundledAisleSnapshotTests`. Accepted: plain "Herring In Tomato Sauce" gets 1 day, because herring is often sold chilled; bacon in oil goes from 3 days to bacon's 7. Rejected: correcting only the date and leaving the food with the sauces, because the cook shops for the fish.

## 2026-12-27 · Food in a named oil lists as the food (a1067931)
`normalize` looks for a mapped name anywhere in a line, so the oil in "feta in extra virgin olive oil" won and the feta was never bought. It now looks before the "in" when an oil, sauce, salt or milk from the map (or plain olive oil) follows it. Limited to those four because "bone in chicken thigh fillets" also has an "in". Fish in oil that isn't a tin files under Seafood, which gives days rather than a cupboard's year; other foods in oil keep Oils & Fats, because artichokes in oil may be a jar or chilled. **Pre-mortem:** (1) the oil itself stops listing → `otherInKeepsTheMatch`; (2) a tin becomes fresh fish → `fishPackedInOilOrWaterIsATin`; (3) bundled lines move → `BundledAisleSnapshotTests`. Accepted: a line with no food ("lightly toasted in vegetable oil") lists as written. Rejected: dropping the oil from the name, because the cook chooses by it.

## 2026-12-27 · Fish packed in oil or water is a tin however the line says it (84930090)
One parser, `tinnedFish(in:)`, reads the fish and its packing whether the packing follows ("tuna, in oil"), sits in brackets or comes first ("oil-packed tuna"); the lists stay closed. The buy name now carries the packing ("Tuna In Oil"), because the note is dropped before filing and plain "Tuna" is fresh. **Fresh always wins:** a word in `freshOrCookedWords` anywhere in the line means no tin, and the buy name drops the oil ("tuna in oil, chilled" → "Tuna"). That list backs up the closed ones rather than replacing them: it exists because "for frying" and dropped notes are gone by the time those are read. A packing note with a " for " or " if " after it is the cook's oil. Sizes are weights alone; a length ("2cm tuna chunks") means fresh fish was cut. **Pre-mortem:** (1) fresh fish gets a year → `fishBesideItsOilIsNotATin`, `fishBesideItsOilKeepsItsName`; (2) equal lines don't add up → `packedFishListsWithTheTins`; (3) bundled lines move → `BundledAisleSnapshotTests`. Accepted: "Tuna" At home no longer covers "tuna (in spring water)", as it never covered "tuna in spring water". Rejected: brand names first, because any word could be a brand.

## 2026-12-27 · Fish in oil keeps as long as a tin (5b176583)
`ShelfLife` asks `CategoryClassifier.isTinnedFish`, the closed list that already files the fish, and gives the aisle's 360 days. Both the aisle and the name must say tin, so fish the cook keeps with the seafood stays at 3 days. Rejected: a 360-day rule for the whole aisle, or for anything "in oil" (artichokes and sun-dried tomatoes in oil are also sold chilled). **Pre-mortem:** (1) fresh fish gets a year → `freshFishKeepsForDays`; (2) fish moved to Seafood gets a year → `fishInOilMovedToSeafoodStaysShort`; (3) other food in the tins aisle gets a year → `otherFoodWithTheTinsKeepsItsDate`. Accepted: a recipe line's note is dropped before filing, so "mackerel fillets in oil, chilled" lists as "Mackerel Fillets In Oil" and gets the year too, as "tuna in water, fresh" already did.

## 2026-12-27 · A lost seed flag doesn't bring deleted built-ins back (8390af5c)
Seeding ran whenever `bundledRecipesSeeded_v1` was missing, so losing that one key would have returned every built-in the cook deleted. Two other signs now stand in for it: the offer record (`offeredBundledRecipeIDs`), written only after a seed, and any bundled recipe in the library. Both stay: the record is the only cover for an emptied library, the library the only cover when every key is lost. Because a pass still running can write the record after Reset clears it, Reset sets its own key (`seedInFullAfterReset`); without it Reset could leave an empty library. Accepted: with every record lost, a library with no bundled recipe is seeded in full, because it looks the same as an install from before the bundle, and the 20 breakfasts of 14 Dec can return. Rejected: counting the 6 starters as a sign, because installs from before the bundle have them and must still get the 352.

## 2026-12-27 · A boot without the wallpaper (4b0f5447)
PosterBoard starts 16 wallpaper extensions at every simulator boot; `boot-simulator.sh` now boots it out with the other services. Measured on boot-only jobs (52034827633), 6 each way, side by side: load at the end of "Host settle" 9, 12, 12, 21, 24, 24 without it; 77, 93, 153, 324 with it, and 2 more cut at the 24-min cap with their logs lost. The home screen looks the same. Claimed: a lower load. Not claimed: a cure. Stalled jobs were 0 of 6 against 4 of 7 (p = 0.07), one UI shard has died with it (160920379783), and a stalled control was held by `passd`, `nsurlsessiond` and `cloudd`, not by PosterBoard. In stalled probe 160882237293 `backboardd` (18:49) and `SpringBoard` (10:07) used the most CPU time, the extensions about 3 s each. Rejected: deleting the wallpaper store, because the simulator would redraw every wallpaper; Reduce Motion, because it changes what the app's tests see. A new device still draws them on its first boot, because it is quieted after that.

## 2026-12-27 · Fish in oil or brine is a tin without saying so (649749ca)
The tins aisle can mean 360 days At home, so `isTinnedFish` is closed on every side: five fish (anchovy, mackerel, pilchard, sardine, tuna), the words before them, the cuts, the packing (`SoldInTins.packingWords`) and what the rest of the line may say (a size, "drained", "chopped"). Any other word leaves the fish with the seafood. Rejected: a list of words that mean fresh, because a missed one ("sushi grade") gives fresh fish a year; herring and white anchovies, often sold chilled in brine or oil; "steak", as often fresh; adding "Canned" to the name, which would split it from lines already on a list. Accepted: a recipe line's note can be dropped before filing, so "tuna in water, fresh" may still list as "Tuna In Water", a tin; items already saved keep their old aisle. Pre-mortem: (1) fresh fish gets a tin's date → `freshFishKeepsItsAisle`; (2) names change → the "Tuna In Olive Oil" row in `RecipeShoppingListTests`; (3) other bundled foods move → `BundledAisleSnapshotTests`.

## 2026-12-27 · A tin is a tin whatever it's packed in (930d4a65)
`SoldInTins` asks for the aisle of the food as well as of the whole name, because "Tuna In Olive Oil" files with the oils. A note may say how the food is cut and, after "in", what it's packed in; both lists are closed, since "beef, canned in red wine" and "chicken, in canned tomato sauce" are something else. When a cut comes before the tin ("tomatoes, chopped, canned") every later note has to fit too, or the tin is the next food's. The name keeps the packing when the recipe names it there ("Canned Tuna In Olive Oil") and drops it from a note ("Canned Tuna"), so those two list apart (accepted). Rejected: treating fish "in olive oil" with no "canned" as a tin in the same change; it needs its own closed list.

## 2026-12-27 · A date alone isn't food (12d0142c)
One rule, `UseByDate.inventoryAtHome`, says which inventory rows count as food for the plan's card, "Still got the …?" and To buy's "In kitchen". A date-only row counts beside its food or while it is in Use soon, where the cook sees it. Rejected: never counting it (the plan would ask for cream that Use soon still shows); deleting it as it syncs in (its food may be the next row to arrive). Pre-mortem: (1) a food At home is asked for again → `aDateBesideItsFoodCounts`; (2) a row the cook tracks stops counting → `aTrackedRowCounts`; (3) the App Store seed leaves a plan card → it uses the same rule. Accepted: an old backup's undated "Rice, 2 kg" with no food At home stops counting too, because it shows nowhere.

## 2026-12-27 · Recipes with an empty library offers Add a recipe (665eabe0)
an empty library shows "No recipes yet" and Add a recipe, whatever is typed or picked, as a collection's picker does. Rejected: Clear search there, which leaves the list as empty as before. Pre-mortem: (1) it shows for a moment at launch, before the library loads → the `isLoading` skeleton comes first; (2) it covers a search that found nothing → it reads the library, not the results, and `testCaptureRecipesFitsYou` still finds Show all; (3) the button opens nothing → `testCaptureRecipesEmptyLibrary` waits for the add sheet. After review: the button clears the search, filters and collection first, because they could hide the recipe about to be added; Sort and Fits you stay (a recipe Fits you hides is named in the toast). The tip for "+" hides on this screen, where it would repeat the button.

## 2026-12-26 · A row is in reach once it is above the tab bar (0b03c51c)
- **A row is in reach once it is above the tab bar** (2026-12-26): the failure's own screenshots (51923350124, ui-test-results-1) show the row across the tab bar's top edge, then Discover. With 11 pt showing (row at 780, bar at 791) XCUITest calls the row hittable, while the swipe starts from its middle, lands on the bar and changes tab (Screenshots 52010194773 at 18944d0f, old check and new on one row); a row wholly behind the bar is not hittable and was always scrolled (52007931882); and "the row is gone" passed because the whole screen had gone. The Inbox guess (To buy scrolled off) is wrong: that switch does not scroll, and the log has no scroll in it. The fix is in `scrollClearOfTabBar` (the stores test now uses it too) and `removeRow`, test code only. Rejected: scrolling back up, or a longer wait. Pre-mortem: (1) a row that can't get above the bar costs 10 drags → the proof run's time; (2) another swipe changes tab unseen → `removeRow` checks Groceries is still selected; (3) the reproduction misses the bar → it did at first, so the proof test places the row on the edge.

## 2026-12-27 · Dried sage, dill and tarragon keep their name (e9d564e5)
Sage, dill and tarragon join `SoldDried.herbs`, and words that only say how a dried herb is cut ("flakes", "weed", "crushed", "rubbed") are left out of its name, so "dill weed, dried" and "dried dill" are one line. Chillies also take "chile" and "green"; they keep their cut, because flakes are another jar than whole ones. Rejected: chives and marjoram (neither has a dried aisle yet). Pre-mortem: (1) a fresh herb is named dried → `everythingElseKeepsItsName`; (2) dried chilli flakes become whole chillies → its "dried chilli flakes" row; (3) other bundled foods move → both versions run over every bundled line: only "dill weed, dried" changes (`BundledAisleSnapshotTests` files names without a unit, so it can't see that one).

## 2026-12-26 · Log how the host's load falls before moving SETTLE_LOAD (5b9fcca5)
Every one of 123 test jobs waited the full 300 s of "Host settle" for a 1-min load under 8, and only its last value was logged. `boot-simulator.sh` now leaves the whole curve in one notice, which outlives a lost log. Rejected: raising the limit at once, because no log showed when a healthy host and a stalled one part. The first 5 curves show they look alike for about 2 min, and that a host levelled off near 250 can still pass every test, so a high load alone is no reason to give up on a job. The curves only suggest a limit; a trial run with it decides. Limits on a loaded host go by the clock: 120 `sleep 1`s took 476 s at load 335. The prepare step is at GitHub's 10 notices: a new one must replace an old one.

## 2026-12-26 · Clear kitchen takes every set date (20d66236)
`clearAll` dropped the dates of the foods it was clearing, so one synced in from an offline phone after its food had gone stayed in Use soon, and with no food left the menu hid Clear kitchen. It now drops every date-only row, and the menu offers it whenever it would take a row off the screen (`UseByDate.offersClear`). Rejected: deleting a date with no food as it syncs in (its food may be the next row to arrive); clearing rows the cook tracks with a note or restock level (`isDateOnly` keeps them everywhere else). Pre-mortem: (1) a tracked row is lost → `keepsATrackedRow`; (2) a cleared date still rings → `takesADateWithNoFood`; (3) the menu offers Clear kitchen over an empty screen → `notOfferedForNothing`, and `testCaptureClearKitchen` on the UI run.

## 2026-12-26 · Name what holds an overloaded CI host; quieting more services dropped (f011f219)
Of 123 test jobs of 24 to 26 Dec, 13 never started a test, all at load 230 to 441 after "Host settle"; busiest were `cloudd` (7), `ind` and `financed` (5 each), `managedassetsd` (4), `familycircled` (2). Booting those five out was tried and dropped: 6 of 14 jobs died with them out, against about 50 of 215 on other branches since 25 Dec, and the next service took their place (`generativeexperiencesd` in 160728609885; with that out too, `KaleidoscopePoster` and `EmojiPosterExtension` in 160750135066). Kept: `busiest.sh`, one copy for three scripts, with `sim:` before the simulator's own processes, and one annotation when a host leaves "Host settle" at load 200 or more. Rejected: sampling every minute there (`ps` takes minutes on such a host: 305 s became 829 s). The one sample is cut at 120 s, because `ps` can hang.

## 2026-12-26 · One egg or several is one food (96fa4d71)
Over the 352 bundled recipes, "egg" (27 lines) and "eggs" (35) list apart, as do lemon, potato, green chilli, chicken breast and carrot, and "Eggs" At home doesn't cover a recipe's "egg". `IngredientNormalizer.foodKey` folds the number of a closed list of foods sold by the piece; carrots lose their size too, as onions do. Rejected: folding every plural ("Peppers" is not black "Pepper", "Tomatoes" may be the tins, "Jalapeños" may be a jar, "Chilli" and "Red Chilli" may be the powder). Sizes of eggs stay apart. Pre-mortem: (1) two foods merge → `strictFoodKeyKeepsDifferentFoodsApart`, `sameFoodKeyKeepsDifferentFoodsApart`; (2) the plan still asks for eggs that are At home → `eggsAtHomeCoverOneEgg`; (3) baby carrots lose their name → `otherSizesStayInTheName`. Accepted: "Small Carrots" saved before the update no longer counts, so the plan asks once more, as for onions; "Large Eggs" and "Eggs" stay two rows. Jalapeño and red chilli were in the first version and came out after the review.

## 2026-12-26 · The seeded soup keeps its plan card (343d56ab)
- **The seeded soup keeps its plan card** (2026-12-26): the soup gets the 3 ingredients its own original text lists (was tomatoes alone), so with one At home the plan still has 2 to offer. Rejected: a seed that skips a plan with one food (the test would then find no question to ask). Pre-mortem: (1) another test counts on a soup with one ingredient → all 4 UI shards on the branch; (2) the unit test passes on the old soup → `-red` branch; (3) other plan foods left At home hide the card again → the same UI run, whose shard 4 has the order that failed.

## 2026-12-26 · Sentence case on every screen (813f3786)
`ScreenRulesTests` scans the whole of `Views/` and `Components/` in place of a hand-kept list, so a new screen is covered from its first build. "Recipes" and "Groceries" no longer pass as tab names anywhere, only in "to Recipes", "to Groceries" and "Discover, Recipes and Plan", because the free pass hid "Add Recipes" and "Share Groceries". Built-in collection names changed too: they are display text, and the id is the case's raw value. Left as they are: badge names, Siri and Shortcuts titles, tag and cuisine names saved with recipes. Pre-mortem: (1) a UI test looks up an old label, and a "has gone" check on one passes silently → all old labels replaced in `RecipeFinderUITests`, grep finds none, plus a UI run; (2) a saved key changes → none of the strings is stored (review); (3) the scan can't fail → 44 issues on main's screens.

## 2026-12-26 · Cups of carrot are whole carrots (a204bd77)
`CutOnion` became `CutVegetable`, one table of kinds, and carrot is in it at 1.6 a cup (128 g chopped, USDA; 80 g each in `NutritionDatabase`), with ¼ of one to spare. Rejected: tomatoes (3 bundled cup lines; plain "tomatoes" may be the tin), cabbage and celery (one head or bunch serves any recipe, so a count per cup misleads). Accepted: a "Carrot 1 cup" line saved before the update no longer counts, so the plan asks once more, as for onions; large carrots (120 g) count as ordinary ones, so a cup of them can buy one too many, never one short. "Carrot strips" and "onion slices" keep their cups, because the name lists the pieces (both reviews). Pre-mortem: (1) baby carrots, juice, a bag or a second food count as whole ones → `otherCupsStayCups`; (2) onions change → `cupsOfOnionAreBoughtWhole`; (3) the frame still shows a cup → `groceriesListACarrotNotACup` and the appstore-4 shot.

## 2026-12-26 · A chilli called a pepper is fresh unless it says dried (293a7c31)
"Serrano Pepper" matched both "serrano" (Produce) and "pepper" (the spice), and the spice came first, so 22 bundled lines went to the wrong aisle and a fresh pepper At home got 360 days. When the winning keyword names a chilli, `CategoryClassifier` now decides in three steps: a food named last wins ("jalapeño cheddar" is a cheese), then a dried word or note means spices, else Produce. Rejected: two-word keywords ("serrano pepper"), which would beat the food they flavour ("chicken with jalapeño peppers") and pull "crushed red chilli pepper" into Produce; reading the whole line for dried words, which breaks "red chilli, or chilli flakes". "Crushed jalapeños" stays Produce, because "crushed" is also prep. Food already saved keeps its aisle and date.

## 2026-12-26 · Sentence case on every recipe screen (7446d632)
`ScreenRulesTests` now scans all of `Views/Recipes`, `PhotoSourcePicker` and `RecipeDiff`, and more kinds of copy (VoiceOver labels, fields, chips, ternaries, `case …: "…"`, the word after a hyphen). "Pre-Prep" became "Pre-prep" in cooking mode and print too, because the editor already said so. The first two cook badges said "tap Mark as Cooked", but the button reads "Made it", so they name that. Left as they are: tag and cuisine names, which are saved with recipes. Pre-mortem: (1) a UI test looks up an old label → grep of `RecipeFinderUITests` plus a UI dispatch; (2) `expandedSections` still keyed "Pre-Prep" folds the section → all 3 uses changed together, look at the recipe page; (3) the scan can't fail → at least 40 issues on main's screens.

## 2026-12-26 · UI shards dealt by fresh times (ab2fe2dc)
`SECONDS` is each test's median pass over 14 Build & Test runs (12-20 to 12-26, 75 tests, 3,846 s in all; the Inbox line's 4,500 s was too high). Dealt evenly a shard is 951–966 s, but the slowest shard measured ran 1.18 times its medians and starting up took it 190 s (47–82 s on a healthy host), so 1,140 s could still cut one: the limit is now 1,500 s, room for 5 untimed tests too. A host that never starts its tests (6 of about 55 shards) still fails: its own Inbox line. Rejected: a 5th shard (the free plan has 5 macOS slots, 4 shards + the unit job use them); trimming `testCaptureThemes` (224 s) and `testZZCaptureCookbook` (162 s), since they fit and trimming loses shots. Pre-mortem: (1) times go stale again → `test_shard_ui_tests.py` fails on a gone test, on over 5 untimed ones, or when the longest shard × 1.2 + 190 s passes the limit (a test that only got slower goes unseen); (2) the new deal puts a test after one that leaves data behind → a UI dispatch; (3) a hung shard now holds its slot 6 min longer → step caps still sum under the job cap (`test_workflow_step_caps.py`).

## 2026-12-26 · Kilos and grams of one food are one line (efaa112b)
kg/g, l/ml and lb/oz add up in `ShoppingListEdits.adding`, and `WeekGroceryPlan` counts them together, because a plan that didn't would ask again for the kilos a merged line holds. A "2 kg" line that takes 500 g becomes a new "2500 g" line with a new id: iCloud merges field by field, so changing the unit in place could leave another phone's "3" beside "g". Kept apart: when a ticked or hidden line already has the smaller unit (sync would fold the two and keep the larger), when the sum is over the smaller unit's limit, and when the line is a staple (the recipe's grams would come back every week; challenger). Past that limit the plan asks in whole kilos or pounds, rounded up, so nothing falls short (both reviewers). Accepted, with two phones offline: one turning 2 kg into 2500 g while the other ticks or edits the 2 kg row loses the other's change; a phone still on the older build asks for the 2 kg again until it updates; and restoring a backup made before the merge lists "2 kg" beside "2500 g". Rejected: always listing kilos as grams ("2000 g" for potatoes). Pre-mortem: (1) an amount is lost in a merge → `kilosAndGramsOfOneFoodAddUp`, `aLineTooBigForGramsStaysInKilos`; (2) the plan asks twice or sticks → `thePlanAsksOnceForKilosAndGrams`, `addingThePlanLeavesNothingToAsk`; (3) a bought line is unticked or two lines share a sync key → `boughtKilosStayBought`, `gramsAlreadyBoughtKeepTheKilosApart`, `aStapleKeepsItsAmountWhenARecipeAddsGrams`.

## 2026-12-26 · A cooking timer's menu lies over its control (62a71909)
`CookingTimerMenu` draws the ticking control and lays `CookingTimerActions` over it: a clear, `Equatable` Menu that updates only when the timer changes or finishes. With the control as the Menu's label, each second's redraw rebuilt the open menu: its buttons read (inf, inf) in Screenshots 51922941445, 51922945189 and 51924663064, and a tap was lost in 51922943329. Rejected: a `TimelineView` inside the Menu's label (not tried; the menu would still have to learn when the timer finishes). Accepted: pressed dimming probably goes (Inbox 🟡). `-seed-done-timer` (DEBUG) seeds a finished "Rice", because the shortest real timer takes a minute. Pre-mortem: (1) Clear removes the wrong timer → the test clears Rice and expects the other to stay; (2) the taller target pushes the step down → looked at 81; (3) a tap above the pill does nothing → the test taps 2 pt from the top.

## 2026-12-26 · A filter chip is one 44 pt button (8af6665d)
The whole chip removes its filter, where the ✕ alone did: a 44 pt target around its small glyph would cover most of the chip anyway, and VoiceOver now hears the filter's name. The pill keeps its 26 pt look inside a 44 pt target, and the bar takes 8 pt back from the header's 12 pt padding, except at accessibility sizes, where the pill nearly fills the target. Accepted: a double tap can take the next chip too, because it moves into the same place. Pre-mortem: (1) the bar looks loose → screenshot 79; (2) UI tests can't find a chip by its label → `accessibilityLabel(label)`, `testCuisineChipOpensRecipesFilteredToThatCuisine` passes; (3) the check can't fail → two red runs.

## 2026-12-26 · Pickled food is a jar of its own (adf6fc34)
`SoldPickled` names "onions, pickled" "Pickled Onions", as "pickled onions" already listed, beside `SoldDried` and `SoldInTins`. The note has to open with "pickled": "sliced and pickled", "pickled in vinegar", "(or fresh)" and "(see recipe below)" are the cook's own work or a choice, so they buy the fresh food. `foodKey` folds what follows "pickled", so one onion and several are one line. A pickled vegetable files under Canned & Jarred, because under Produce it got 3 days at home where "Onions" had 30. That aisle means 360 days, so `isPickledJar` is a closed list: a Produce food at the end of the name, or gherkins and cornichons, with a colour, size, cut or "arabic" before it. Rejected: moving every name that says "pickled" (two versions), which gave chicken & pickled onion, pickled cockles and a pickled sandwich 360 days. Accepted: a pickled vegetable the keywords miss gets a short date or none; "Onions" listed for pickled ones before the update no longer counts, so the plan asks once more.

## 2026-12-26 · Screenshots tries its status bar again (ca568ebf..4981f5ac)
- **The status bar gets 3 tries of 3 min** (2026-12-26): `simctl status_bar` isn't waiting on the boot, the host is overloaded. 1-min load at the end of "Host settle" was 220 to 448 in the 8 cut runs, and under 100 in every run that set it in 2 to 5 s; 51885164286 (load 273) took 45 s and 51862203324 (load 371) 11 s, so it can still answer. Tries, not one long wait: whether a cut call is slow or stuck is not known. Rejected: carrying on without it (App Store frames would show the real clock) and a longer "Host settle" (every job pays; 51759565014 was at load 375 after 652 s). Pre-mortem: (1) a stuck call eats the whole step → `test_a_stuck_try_is_cut_and_the_next_one_sets_it`; (2) every try fails and Capture runs with the wrong clock → `test_the_step_fails_when_no_try_works`; (3) the longer step pushes publishing past the job cap → `test_step_caps_leave_the_job_time_to_publish`.

## 2026-12-26 · Save and Done sit below the content (e8382726)
`RecipeWizardView` and `MadeItSheet` put their button under the ScrollView in a `VStack`, as shop mode does (010dd159). Rejected: keeping the `safeAreaInset`, which let ingredient lines and chips show around the button. Pre-mortem: (1) Save falls off the screen or jumps → `draft.save` must be hittable; looked at 21, 09 and appstore-1; (2) a focused edit gains an empty bar → drawn when `focus == nil`; looked at 22; (3) the check can't fail → red runs 51903943649 (Made it) and 51913006988 (New Recipe).

## 2026-12-26 · Recipes' no-results screen, one slice of sentence case (f0f87baa)
The hint said "tap Clear All" while the button reads "Clear all"; the title and Clear search follow Screen rule 9 too. The other Title Case strings in Views/Recipes wait (Inbox 🟡), because UI tests that another run was editing look some of them up.

## 2026-12-26 · The delete sheet's gap is checked both ways (15e6007f)
Where nothing scrolls, the UI tests want 24 to 32 pt between "Don't ask me again" and Remove Recipe. The layout gives 28 (16 + 12), about 27 on screen because iOS draws a part-height sheet at 96%. The upper limit is what catches a missing measurement at the default size (39.7 pt, Screenshots 51885164393). Rejected: a lower limit alone (first version), which that sheet passes. Pre-mortem: (1) the check can't fail → the red run; (2) rounding fails the right layout → about 3 pt of room below and 4 above; (3) it trips at accessibility sizes, where the message scrolls → skipped under `scrollsToCheckbox`.

## 2026-12-26 · At home keeps foods outside the catalogue (5945ed5d)
The one-time launch pass that removed foods outside `FoodsList` (5b3bdc8e1, 2025-10-30, when Kitchen had been filled from recipe ingredient names) is deleted, not skipped after a Reset: phones Reset before this build have its flag cleared too. No list it was written for is still read, because storage moved to `rf.` keys with no copy across (58b893b9f, 2026-11-04) before the first TestFlight upload. `launched` still sets its flag, `kitchenItemsMigrationCompleted_v1`, because an older build installed later would run the pass; don't remove that line as dead code. Rejected: keeping the flag through Reset (`keptThroughReset`), which leaves already-Reset phones losing foods. Pre-mortem: (1) own foods still go → `aFoodOfYourOwnAddedAfterAResetIsThereNextLaunch` and the restore case; (2) already-Reset phones → `anInstallResetBeforeTheUpdateKeepsAFoodOfYourOwn`; (3) launch stops clearing old sample dates → `launchRunsTheRepair`.

## 2026-12-26 · The delete sheet is as tall as its message (b8ab3721)
`RecipeDeleteConfirmationSheet` measures its message and answers and asks for that height; the system caps it at the screen, where the message scrolls above the pinned answers. Rejected: a fixed 480 pt with a scroll (hid "Don't ask me again" at xxxLarge and under long names, both reviews) and `.large` at big sizes only (long names still clipped). The badge goes at accessibility sizes to give the words its room. The checkbox row is 48 pt because iOS draws a part-height sheet at 96%. Pre-mortem: (1) answers off screen at big text → `testCaptureDeleteRecipeAtLargeTextSizes`; (2) delete leaves the page or row behind → `testCaptureDeleteRecipe`; (3) the test deletes a recipe others need → it uses the soup every seeded launch puts back.

## 2026-12-25 · Onions of any size are one food (447d6971)
A size before onion (plain, red, white, yellow, brown), tomato or bay leaf is dropped from the grocery name (`IngredientNormalizer.withoutSize`) and from the food key, where onions fold their plural too, so "Medium Onion" on a saved list and "Onions" At home still cover the plan. "Tomatoes" stays apart from "Tomato": a tin put away is "Tomatoes" At home and would hide a fresh one (reviewer; `tinsAtHomeLeaveAFreshTomatoToBuy`). Closed list: eggs are sold by size. Colours stay apart, and so do 10 or more small ones in a recipe (Chicken Kothu Roti's 40 small red onions are 3 medium; challenger, `manySmallOnionsKeepTheirSize`); a "Small Onion" line saved before the update therefore no longer counts. Cups of fresh onion list as whole ones, 1 per cup with ¼ cup to spare (`CutOnion`); weighed onions keep their weight, because shops sell them by the kilo. Accepted: an "Onion 1 cup" line saved before the update no longer counts, so the plan asks once more. Pre-mortem: (1) another food loses its size or merges → `otherSizesStayInTheName`, `strictFoodKeyKeepsDifferentFoodsApart`; (2) a jar, a frozen bag or onion rings count as whole onions → `otherCupsStayCups`; (3) the frame still shows more than one onion row → `groceriesListOnionsAndTomatoesWithoutTheirSize` and the appstore-4 shot.

## 2026-12-25 · Herb leaves by the handful are the herb (ed8bb984)
"coriander leaves" or "leaves and stems" by the handful or bunch lists as "Coriander" (`FreshHerb.name`), on the recipe page, in the plan and from a collection. Only those two units: a cup or spoonful keeps "Leaves", because plain "coriander" by the spoon may be the seed. Rejected: folding "leaves" in `IngredientNormalizer.foodKey` (a jar of basil At home would hide every line of leaves). Accepted: a jar saved At home as plain "Coriander" or "Mint" hides a handful of its leaves from the plan, as it already hid "a handful of coriander", and a bunch put away hides a spoonful of plain coriander (both reviews). Rejected: matching At home by the leaf name, because a bunch bought and put away as "Coriander" would be asked for again. Accepted: "Coriander Leaves" At home or listed before the update no longer covers the handful, so the plan asks once more. Pre-mortem: (1) dried, frozen, Thai or curry leaves lose their name → `otherLeavesKeepTheirName`; (2) page and collection disagree → `herbLeavesAddUpWithTheHerb`; (3) the plan asks again for a bunch just put away → `aBunchPutAwayCoversTheLeavesItWasBoughtFor`. `BundledAisleSnapshotTests` has no units, so it can't see these names; the reviewer's port of the 34 bundled handful and bunch lines changed 4.

## 2026-12-25 · Bay leaves of any size are one food (fcaae800)
"small", "medium" and "large" before "bay leaf" fold away in `IngredientNormalizer.foodKey`, a key only, so names shown stay as written; "dried" stays: the buy name drops "fresh", so dried bay At home would have hidden a recipe's fresh bay from the plan (challenger, by running it; `driedBayAtHomeLeavesBayToBuy`). Accepted: "small dried bay leaves" (1 bundled line, Pakistani Haleem) lists beside "Bay Leaf". "N at home" counts foods, not lines, so olive oil by the spoon and by the ml is 1. Rejected: folding sizes off every leaf (2 bundled lines, cabbage and mint, nothing gained). Pre-mortem: (1) another food reads as bay → `strictFoodKeyKeepsDifferentFoodsApart`; (2) leaves don't add up → `bayLeavesOfAnySizeAddUp`; (3) the count hides a food → `aFoodAtHomeCountsOnce` and the count of 2 in `matchesUKAndUSNames`.

## 2026-12-25 · A tin beside a second food (cc6f9d85)
"and", "or", "with", "plus", "in", "not", "&", "+" or "/" before the tin means the tin is another food's, so the line keeps the name it had before `SoldInTins`. After the tin, the line is named canned when a word of the tinned food is in the buy name ("canned peas and carrots" yes, "canned tomatoes and beef mince" no, its buy name is "Ground Beef"). Rejected: no "Canned" for any name with one of those words (first version, e1cdba84): it sent "canned peas and carrots" and "1/2 cup canned corn" back to Produce (challenger). Accepted, as before 3c329aae: "canned chopped/diced tomatoes" files as fresh. Pre-mortem: (1) a one-food tin loses its name → `cannedFoodAlsoSoldFreshIsNamedCanned`; (2) a second food's tin still renames the first → `otherCannedLinesKeepTheirName`; (3) bundled foods move → `BundledAisleSnapshotTests`.

## 2026-12-25 · Canned food keeps its name (3c329aae)
The buy name drops "canned", so a weighed tin read as the fresh food. `SoldInTins` puts the word back when the plain name files with fresh fruit, vegetables, fish or meat, or nowhere ("Grass Jelly"); chickpeas, tomato sauce and coconut milk keep their plain name, and so does a line counted in cans (its unit says it). `IngredientDescriptors` stays, because nutrition, kitchen and step matching read it. Pre-mortem: (1) a line that takes fresh or canned gets named canned → `otherCannedLinesKeepTheirName`; (2) other bundled foods move → `BundledAisleSnapshotTests`; (3) the ragu's tomatoes still show under Produce → `groceriesListCannedTomatoesWithTheTins` and the appstore-4 shot. Accepted: "Tomatoes" At home or on a list saved before the update no longer covers "Canned Tomatoes"; the plan asks once more. Also accepted (reviewer): "Canned Tomatoes" At home doesn't cover a recipe's "canned tomatoes" counted in cans, still listed as "Tomatoes", and "Canned Corn" and "Canned Sweetcorn" list apart. Always "Canned", never the recipe's "tinned", so "tomatoes, tinned" adds up with "canned tomatoes".

## 2026-12-25 · Dried herbs keep their name (7444aeb6)
The buy name drops "dried", so a jar of basil read as "Basil" under the fresh herbs, and a spoonful of dried mint folded into "mint, to garnish". Only the grocery name changes (`SoldDried` in `RecipeShoppingList.swift`); `extractMainName` stays, because nutrition, kitchen and step matching read it. Pre-mortem: (1) fresh herbs that mention dried ("fresh thyme (or 1 tsp dried)") get renamed → `everythingElseKeepsItsName`; (2) other bundled foods move → `BundledAisleSnapshotTests`; (3) a food flavoured with dried herbs moves to the spices → `foodsWithDriedHerbsKeepTheirAisle`. Oregano keeps its plain name: 4 of the bundled recipes' lines say "oregano" by the teaspoon and mean the jar, so renaming would list it twice. Accepted: "Basil" At home or on a list saved before the update no longer covers "Dried Basil", since it may be the fresh leaf; the plan asks once more. Also accepted (challenger): plain "thyme" by the teaspoon (2 bundled recipes) and "parsley" (1) list beside the dried ones, because they may be either.

## 2026-12-25 · Dried chillies are spices (10e9c1a2)
"chili" is a Produce keyword and only "dried chili", "chili powder" and "red pepper flake" named the dried kind, so 13 dried kinds are added (`driedChillies`), each weighing one word so the food they flavour wins (challenger: "crushed chilli oil" and "kashmiri chilli chicken" had moved to the spices). Pre-mortem: (1) fresh chillies move too → `otherChilliesKeepTheirAisle`; (2) another bundled food moves → `BundledAisleSnapshotTests` (17 of 2,466 lines move, all dried chilli); (3) a sauce, oil or frozen bag moves → same guard. Their rule sits just ahead of Produce, so nuts and pulses win too. Rejected: a last-word rule on "flakes", because oat, tuna and coconut flakes aren't spices.

## 2026-12-25 · Shop mode's Done sits below the list (010dd159)
One screenshot run showed the last row 6 pt under Done; it never happened again, on the old layout or the new, so the cause is unconfirmed. Done moved out of a `safeAreaInset` and into the `VStack` under the list: the list's frame ends 8 pt above the button, so an overlap is impossible whatever the cause. Rejected: calling the test flaky and leaving the layout. Accepted: rows cut off in a straight line above Done while scrolling, as they do under the header. Pre-mortem: (1) the last row is covered again → the frame check in `testZZZZGroceriesFromPlan`; (2) a long list ends short → `testZZZZZZZShopModeEndsAboveDone`; (3) Done moves → its frame is unchanged, 870 to 914 pt, in 51808347004 and 51808351650.

## 2026-12-25 · One leaf or several is one food (f3bb5016)
`IngredientNormalizer.foodKey` folds a last word "leaves" to "leaf", so "Bay Leaf" and "Bay Leaves" are one food in the plan, a collection, the recipe page and At home; the name shown stays the first one written. Basil is not a duplicate: Classic Beef Ragu needs dried basil (½ tsp) and fresh leaves to garnish, so both stay. Rejected: a `normalizationMap` entry (its whole-word fallback would turn "thyme sprigs and bay leaves" into bay alone); a `FoodsList.synonyms` entry (bay alone, and curry, pandan and lime leaves have the same fault). Accepted: "Small Bay Leaves" and "Medium Bay Leaf" list apart. Pre-mortem: (1) fresh basil goes missing → `groceriesListDriedAndFreshBasil`; (2) two leaves become one food → `strictFoodKeyKeepsDifferentFoodsApart`; (3) the frame still shows two → `groceriesListBayLeavesOnce`. With both spellings At home from before, Put away refreshes the one named as bought (`putAway_refreshesTheLineNamedExactlySo`).

## 2026-12-25 · Weighed bell peppers are bought whole (c2f297c1)
Two dinners counted red bell peppers and one weighed them, so Groceries showed two rows. A weighed fresh bell pepper lists as whole ones at 120 g each (`NutritionDatabase`), each ingredient line rounded up past a quarter of a pepper, so 125 g is one and 151 g is two; a line can fall at most 30 g short. The words a line may use are a closed list: jars, frozen bags, minis and a second food keep their weight. Rejected: rounding every line up (five dinners of 125 g listed 10 peppers, needing 5). Accepted: a line saved in grams by an older build no longer counts toward the plan, so the plan asks for those peppers once more until that line is cleared.

## 2026-12-25 · Drinks and dishes in cans (eea362ca)
A name that ends in a drink word ("Goose Island Ale") is a drink unless "and" or "&" joins it to a meat, poultry or fish word ("stewed steak and ale"); a brand elsewhere in the name ("Coke Zero") counts only when the rest names no food but fruit or vegetables ("Pepsi Baked Beans" stays with the tins). Soup, stew, chowder, bisque, gravy and macaroni stay with the tins whatever they're made of. Rejected: a meat word always blocking a drink (it moved "Oyster Stout"), and brands matching anywhere (it moved "Guinness Gravy"). Left for later: Put away dropping the unit, and typed "can of chickpeas".

## 2026-12-25 · Fresh herbs are bought by the bunch (ac5beb8b)
Coriander took three rows because recipes count it in bunches, handfuls and spoonfuls or "to serve". A handful of a fresh herb (coriander, cilantro, parsley, mint, basil, dill, chives) lists as half a bunch, each ingredient line rounded up to whole bunches (15 g and 30 g of coriander in `NutritionDatabase`), so the recipe page and the plan add it to the bunch line; a collection does too when the name matches as written ("Fresh Coriander" lists apart); a bunch covers a spoonful only when every word of the line, its use included, fits the fresh leaf and one names it ("fresh", "chopped", "to garnish"), so ground coriander still lists. The use is read because both reviews found "coriander, crushed, to serve" (the seed) and "for the chopped salad" hidden by a bunch when it was cut first; a word the list doesn't know lists the spoonful apart. Rejected: adding handfuls up across the plan first (the recipe page and a collection would still list two rows). Accepted: three recipes with one handful each list 3 bunches, not 2; a "Coriander 2 handful" line saved before the update no longer counts toward the plan; "Coriander Leaves" stays its own name (lifted for handfuls and bunches by ed8bb984). Pre-mortem: (1) ground coriander or dried mint goes missing → `aSpoonfulOfAnotherKindListsApart`; (2) spinach or raisins turn into bunches → `handfulsOfAnythingElseStayHandfuls`; (3) the frame still shows two → `groceriesListFreshCorianderOnce`.

## 2026-12-25 · Garlic by the clove covers a spoonful of garlic (e231217b)
The second row came from Tarka Dhal, Mapo Tofu and Seafood Paella (tsp, tbsp) beside Beef Ragu, Harissa Salmon and Chicken Skewers (9 cloves). Lifts the limit accepted in 1328e582, for garlic alone: a clove or head is always the fresh food, so there is no second product as with coriander. Garlic has its own preparation words ("minced", "large", "about 3 cloves"), so "dried" or "pickled" garlic still lists apart. Rejected: counting every count unit as cover (a bunch of coriander would hide ground coriander). Accepted: a spoonful listed on an earlier add stays beside later cloves (needs a model version). Pre-mortem: (1) garlic powder or pickled garlic goes missing → `aSpoonfulIsCoveredByAnAmount`, `aSpoonfulOfAnotherKindListsApart`; (2) the frame still shows two → `groceriesListGarlicOnce`; (3) other foods change → the bundle run before and after.

## 2026-12-25 · Food counted in tins lists under Canned & Jarred (4e41a741)
A recipe line keeps "can" in its unit, so `CategoryClassifier.categorize(_:unit:)` reads it where a grocery line gets its aisle. Everything moves but drinks, dairy, oils, baking supplies and frozen food; the name is cut at its first clause, " in " or " with " first, so the liquid isn't read as the food. Jars keep the food's aisle (pasta sauce, honey). Rejected: re-filing saved lines, because an aisle the cook chose can't be told from ours, so a line already listed keeps its aisle, even when more is added to it, until it leaves the list. Pre-mortem: (1) a can of drink lands with the tins → `notTinnedFood`; (2) fresh tomatoes follow the tin → `aTinListsInTheTinsAisle`; (3) the classifier is right but the list never passes the unit → same test, and frame 4.
Sweeteners aren't an exception: in a tin they flavour the food ("Brown Sugar Baked Beans"), found by both reviews. A trailing "frozen" is read before the cut, because the cut dropped it.

## 2026-12-25 · A collection buys for the saved servings (97839e87)
Collections scale by `RecipeModel.scaleFactor`, as the page and the plan do. Servings chosen with the page's stepper belong to that page: `RecipeStore.sync` and `save` keep the library's (`keepingServings(of:)`), else a photo or rating while cooking for 8 would make every collection and plan buy for 8. So the new scaling acts on scales that older builds saved with a photo or an accepted refresh; a recipe stepped to 8 and left still adds its own amounts from a collection. Rejected: saving the stepper (one big dinner would double every later shop). An edit still writes the recipe's own servings, which clears an old scale. 0 saved servings (the Core Data default) read as the recipe's own at the fetch. Accepted: an open page keeps its servings when iCloud brings another scale, until it is opened again. Pre-mortem: (1) favouriting at 8 snaps the page back to 4 → `pageKeepsItsServingsOnRefresh` (the two view lines that call it have no test); (2) an edit from 4 to 6 people is lost → `saveTakesNewBaseServings`; (3) a row with 0 servings buys 1 g → `zeroServingsReadAsBase`.

## 2026-12-25 · App Store frames show a full week (e360eaec)
The seed fills the days already gone this week with cooked dinners (names wrap round), rather than waiting for a Monday run or planning the week from Monday: tonight stays Thai Green Curry (frames 2 and 5) and Groceries still buys for 7 nights. Picture-less recipes are left out in `RecipeStore.libraryForUITesting`, so a reload mid-test keeps them out too; the app itself still shows starters. "Maya" is made up. (4) is left (BACKLOG Inbox). Pre-mortem: (1) a past dinner is planned but Plan hides it → `theWeekOnScreenIsFullWhateverTheDay` reads `isShown`; (2) cooked dinners add to Groceries or change tonight → same test, and frame 4's ticks in the shot; (3) the filter hides a recipe a frame needs → `showcaseLaunchLeavesOutPicturelessRecipes` and the frames.

## 2026-12-25 · A missed use-by reminder is set when the app next opens (b63e7d3f)
Each time the app comes to the front it reads what iOS holds and makes the `expiry-` requests match the dates here, with no prompt; with notifications off it does nothing. Past iOS's 64 per app the soonest dates get the room meals and timers leave, and a later one is set again once there's room and the app opens. Rejected: rescheduling every row each time (up to 64 adds per open); holding back spare room for timers (it would cancel reminders that fit today). A replaced date's reminder is neither set nor cancelled, because At home shows that row and a date set on it there must ring (challenger). Accepted: a restore, an iCloud reload or a date set by hand can still go past 64 until the app next comes to the front, and a meal or timer iOS drops meanwhile isn't put back (Inbox (aa)); opened in a zone further west, a reminder moves to the evening before the day the app shows there (dates are stored as midnight where they were set); no test sees `ContentView` call it. Pre-mortem: (1) a list that failed to load reads as empty and clears every reminder → `aKitchenThatCannotBeReadKeepsItsReminders`; (2) every open rewrites every reminder → `remindersThatAreRightAreLeftAlone`; (3) meals or timers are cancelled → `aReminderWithNoFoodGoesAndOthersStay`, `theSoonestDatesRingWhenThereAreTooMany`.

## 2026-12-25 · A weighed or measured amount covers a spoonful (1328e582)
500 ml olive oil covers 1 tbsp, whichever is added first, on the recipe page, in a collection and in the plan (`SpoonfulCover`). Closed to cupboard and dairy aisles, weights and volumes, and lines whose buy name lost nothing but preparation (`samePurchaseWords`), so "dried mint" and "sugar, brown" list apart, because a food left off is worse than one listed twice. Rejected: the first version, any unit of any food (600258b7): two reviews showed it dropped dried mint beside a bunch of mint from another bundled recipe, and ground coriander beside a bunch. The second (31fabeb3) knew seven kind words and lost "sugar, brown". My first check had looked inside one recipe at a time. Accepted: garlic 1 tsp and 4 cloves still list apart (lifted by e231217b); a spoonful listed on an earlier add stays beside a later 500 ml (the line doesn't say it came from a spoon; needs a model version); a line the page listed under a shortened name covers that name on a later add ("avocado oil mayonnaise" lists as "Avocado Oil", then covers a spoonful of avocado oil; the misleading name is older). Pre-mortem: (1) a food goes missing → `aSpoonfulOfAnotherKindListsApart`, `driedAndFreshAreBothToBuy`, `aSpoonfulNeedsAnAmountThatEndsUpListed`; (2) page, collection and plan disagree → one case table on page and collection, plan tests; (3) the plan's card comes back after Not now → `aDismissedSpoonfulStaysDismissed`.

## 2026-12-25 · Use-by reminders follow iCloud (8da86f3a)
`KitchenInventoryManager.reload` compares the rows that ring before and after (`UseByDate.withoutReplacedDates`): gone rows are cancelled, new, re-dated or renamed ones scheduled. No permission prompt, because nobody tapped anything on this phone (meal plans do the same). A changed row is re-added under its own identifier, never cancelled first: iOS doesn't promise the order. Rejected: rescheduling every row on every reload (iCloud reloads often); comparing at launch too (the list is empty before, so every launch would reschedule). Pre-mortem: (1) a food eaten on another phone still rings → `aFoodRemovedOnAnotherDeviceLosesItsReminder`; (2) a prompt appears from nowhere → `aDateSetOnAnotherDeviceRingsHereWithoutAPrompt`; (3) a replaced date rings beside the new one → `aDateChangedOnAnotherDeviceMovesTheReminder`, `aDateFromAnEarlierPurchaseStopsRinging`. Two rows with one id: the first sets the reminder, as in `SyncMerge` (`aSecondRowWithTheSameIDLeavesTheReminderAlone`). A reminder missed once is set when the app next comes to the front (b63e7d3f, above). Accepted: which of two dates set offline wins stays as decided on 2026-12-22 (823adaed).

## 2026-12-25 · Screenshots boots every device through prepare (0e29a363)
One boot path; the inline boot is gone. main caches the first iPhone alone, so a Pro Max or iPad is always new, and a new device writes its home screen, 7 or 8 widgets included, during its first boot: it restarts once so they can be stripped. Rejected: caching a booted Pro Max and iPad (two more 0.7 GB devices seeded by main); restarting every uncached device (Build & Test's prepare cap is 22 min). A missing Pro Max fails, because another iPhone is the wrong App Store size. Accepted: the stage caps add up to 56 min against a 40-min step cap (16 min measured), so a boot that is slow throughout ends without a named stage.

## 2026-12-25 · An empty store still asks To buy's questions (f458d805)
One empty screen (`KitchenShoppingView.emptyScreen`) serves All and a store, so the two can't drift again. The plan's card stands alone at a store too (Screen rule 1, one filled button); "Choose items" stays in the store row's ⋯ and comes back on Not now. "Still got…?" sits above the store's message. Accepted: docs/CHALLENGES.md 2026-12-24. Pre-mortem: (1) the card's answer lands at another store → `testZZZZZGroceriesCardsAtAnEmptyStore`, in part (it can't tell a store from none); (2) two filled buttons → shots `58b`, `60b`; (3) All's empty screen changes → `testZZZZGroceriesFromPlan`, `testZZZZZGroceriesStillGot`.
**Screenshots `device=check`**: boots main's cached first iPhone through the prepare action, for a look at a branch. Rejected: another re-dispatch of the Pro Max boot (none of 20 runs green since 18 Dec; fixed later that day, see above); a cached Pro Max now, because it needs a second 0.7 GB device seeded by main. `check` never writes the shared `screenshots` release, whose README and App Store shots are Pro Max size.

## 2026-12-24 · The plan adds where the cook is looking (f2bbb65f)
The plan card's Add and "Still got…?" No pass the store on screen to `topUp`, which follows the typed-add rule: a line on screen, else a new one with no store. `at:` has no default there, so a caller can't leave the store out unseen. Accepted: with Onion 2 to buy at Tesco, 5 needed and two devices offline, A adding with Lidl showing and B with All gives 8 to buy after sync (5 before); nothing is lost. Also accepted: under All and in shared text the food is two lines, 2 and 3. Pre-mortem: (1) a hidden line still takes the amount → `addingThePlanAtAStoreShowsWhatsMissingThere`; (2) the plan then asks again or over-buys → the same test's second plan; (3) sync folds the new line into the hidden one → `withSyncOnAPlanAddedWhereTheLineIsHiddenStaysOnScreen`.

## 2026-12-24 · A shop row shows what's left, whatever the unit (f6dc385c)
While a row holds anything to buy, `ShopTrip.Row.amount` counts the unticked items alone; ticked whole, it counts them all. Rejected: keeping bought amounts in other units on the row, because "454 g + 2 cups" reads as both still to get. Accepted: the amount grows on the tick ("2 cups" → "454 g + 2 cups"), as same-unit rows did since 5a05ac6b; with a lone 1 left to buy the row is the name alone, as on To buy. Pre-mortem: (1) the amount to buy goes missing → `partlyBoughtInAnotherUnitShowsWhatsLeft`; (2) a finished row loses its bought half → the same test's `after`; (3) the row's id moves as it's ticked → `mergedRowKeepsIdentityAsTicked`.

## 2026-12-24 · A food hidden by the store filter gets a line on screen (d59f87d6)
With every line of the food at other stores, `ShoppingListModel.adding` starts another line with no store and leaves the hidden ones alone. No store, so the total at the hidden line's store stays what it was. Its id is a top-up's (`topUpID`), because iCloud sync folds two ordinary lines of one food into one. Rejected: adding the shown store to the hidden line (docs/DECISIONS.md); setting the new line to the shown store, a choice the cook didn't make. Pre-mortem: (1) the hidden line still changes → `addingAFoodListedAtAnotherStoreShowsItHere`; (2) sync folds the new line away → `withSyncOnAFoodAddedWhereItsLineIsHiddenStaysOnScreen`; (3) each add starts one more line → `addingAFoodListedAtAnotherStoreAgainAddsToTheLineHere`. To buy's suggestions and Quick add tick only foods on screen (`GroceriesMode.listedNames`). Accepted: with two devices offline, that line and a plan top-up of the same food can share a number and fold into one, losing the smaller amount (Inbox (ttt)). This replaces the "still tops up the hidden one" accepted below.

## 2026-12-24 · A food goes on its line on screen first (fc074c66)
`ShoppingListEdits.lineIndex` looks at the lines shown at the chosen store first, then at all of them. Typing and Quick add pass the store; recipes, the plan and Siri don't. Rejected: a second line for a food ticked on screen, because `addingATickedFoodStartsAFreshAmountToBuy` puts it back to buy on purpose; adding the shown store to a hidden line, a change to the cook's own store choice. Accepted: a ticked line on screen comes back to buy though a hidden one is to buy, so its bought amount is forgotten; a full line on screen refuses the add; a food with no line on screen still tops up the hidden one; Inbox (ttt). Pre-mortem: (1) a hidden line takes the food → `addingAtAStoreChangesALineOnScreen`; (2) a bought line is unticked though one to buy is on screen → same test; (3) All changes → its `showing: nil` case.

## 2026-12-24 · The plan keeps what's bought (5a05ac6b)
`topUp` leaves a ticked line and starts another to buy, at its stores and aisle. The new line's id says which top-up it is (`topUpNumber`, UUID version 8), so iCloud sync folds it only with the same top-up from another device. A shop-mode row with some bought shows what's left, and undoing a tick there leaves earlier ticks. Rejected: a bought amount stored on the line (needs a model version, guardrail); never folding ticked lines (first version, 82d733a7), because the key changed with a tick, so one arriving late could delete the top-up, and "Eggs 6" ticked on two devices counted 12; one shared id for a top-up on two devices, because two rows with equal rank could each be deleted by the other device; changing typed and recipe adds, because `addingATickedFoodStartsAFreshAmountToBuy` sets that on purpose. Accepted: a device on an older build still folds the pair. Also accepted (challenger, 12:35 run): two devices adding for the same plan while one is offline can list too much, because an ordinary line never folds with a top-up (A: 2 bought + top-up 3; B offline adds 5 → 8 to buy, 3 needed; `main` gave 5); nothing is lost and the cook sees both lines. Pre-mortem: (1) the plan asks again → `topUpOfATickedLineIsToBuy`; (2) sync folds the bought line away → `withSyncOnEachTopUpOfABoughtFoodStaysItsOwnLine`; (3) shop mode shows 5 when 3 are left → `partlyBoughtRowShowsWhatsLeft`.

## 2026-12-24 · More of a food goes on its line to buy (a9b44db4)
`ShoppingListEdits.lineIndex` takes the first line not ticked, then the first ticked one. Rejected: preferring the line with the same name, because a "Zucchini" top-up would untick a bought Zucchini beside a "Courgette" to buy. Accepted: when the line to buy is full (999), more is refused although a ticked line exists, as with a single full line; Inbox (ttt). Pre-mortem: (1) a bought line is unticked → `aSpoonfulLeavesTheBoughtLineTicked`, `moreOfAFoodJoinsTheLineToBuy`; (2) the plan's top-up falls short → `thePlanTopsUpTheLineToBuy`; (3) a food with every line bought can't be added again → `withEveryLineBoughtTheFirstIsBackToBuy`.

## 2026-12-24 · Packing words in a row are packing, except known foods (e438fd9d)
`IngredientNameFormatter.foodInPackingClause` reads every packing word in a row as packing and stops at a second one that opens a known food (`foodsOpeningWithPacking`: water chestnuts, sugar snaps, salt cod). Rejected: ending the note at its first packing word (first version, 12e01ec3), because "in water salt tuna" gave "salt tuna" and "in water salt and vinegar" was named as a food; salt beef, pork and fish and water spinach in the list, because "in salt water spinach" gave "water spinach". Accepted: "in salt water chestnuts" gives "water chestnuts". Pre-mortem: (1) "in salt water tuna" gives "water tuna" → `foodBehindAPackingNoteIsFound`; (2) a note's ending is named as a food → `aPackingNoteIsNoFood`; (3) two joined notes lose their food → the "oil or brine" and "skin or bones" cases.

## 2026-12-24 · A collection drops only closing notes it knows (9ab99512)
`IngredientNameFormatter.withoutUseNotes` removes clauses from the end of a name while each is a known prep or use note, so an unknown phrase stays and costs an extra line, never a food. After "and", "or", "plus" or "with" only prep words or one more use (`useVerbs`, a closed list) may follow. Rejected: the recipe page's `extractMainName`, because it drops "Butter, or ghee" and "Salt, black pepper"; limiting a use phrase by its word count alone (first version), because "Butter, for greasing or oil" lost its oil; any "-ing" word after "and", because "dressing" and "icing" are foods. Accepted: Inbox (rrr). Pre-mortem: (1) a food named after a comma is lost; (2) which kind to buy is lost; (3) a line vanishes ("Frozen, chopped") → all three `aCollectionKeepsWhatAClauseSaysToBuy`.

## 2026-12-24 · Food behind a packing note is read last (6f2f67cd)
`IngredientNameFormatter.extractMainName` looks behind "in juice" or "without added salt" only when no clause and no bracket names a food, so "in oil flaked, tuna" and "in water solid (5 oz) tuna" give "Tuna". The packing words are a closed list: a missing one gives no name, and the line is listed as written. Rejected: taking whatever follows "in" or "without", because "in light coconut milk" and "without stems" would be named as foods; reading each clause's note as it comes (first version), because "in oil flaked, tuna" gave "flaked". Accepted: Inbox (qqq). Pre-mortem: (1) a leftover word is listed as the food → `aPackingNoteIsNoFood`; (2) a food named after a liquid is cut ("light coconut milk") → `aPackingNoteIsNoFood`, and "water chestnuts" behind "in water" since e438fd9d; (3) a bundled name changes → `BundledAisleSnapshotTests`.

## 2026-12-24 · A bracket ends the name only after a food (8a7e6ded)
`IngredientNameFormatter.extractMainName` looks behind a bracket when no food stands before it. After descriptors it does so only if the bracket holds a digit or a note, because "fresh (coriander) leaves" must be listed as written, not as "Leaves"; the cost is that "fresh (flat-leaf) parsley" still has no name. After the amount alone, the text behind the last bracket wins when it holds a food, as before ("(250g) all-purpose (plain) flour"). A comma replaces the bracket, so a note behind it stays a note. Rejected: always looking behind the first bracket (first version), because both of those lines got worse. Accepted: Inbox (ppp). Pre-mortem: (1) a food before a bracket is lost → `aBracketAfterTheFoodEndsTheName`; (2) a leftover word is listed as the food → `aFoodInsideABracketGivesNoName`, `aNoteBehindABracketIsNoFood`; (3) a bundled name changes → `BundledAisleSnapshotTests`.

## 2026-12-24 · A cut alone is a note, a cut before the food stays (8322e6d5)
`IngredientNameFormatter.noteWords` holds "bone-in" and "skin-on", so either alone before a comma is skipped, but `preparationKeywords` doesn't, so "Bone-In Chicken Thigh" keeps its cut. Rejected: stripping them as "boneless" is stripped, because 8 bundled names would change and Groceries would lose which cut to buy; "up" as a note word (first version), because "7 Up" and "up to 2 lbs chicken" lost their names. Pre-mortem: (1) "bone-in" goes missing from bundled names → `aCutBeforeAFoodStays`, `BundledAisleSnapshotTests`; (2) a food joined by a symbol is lost → `joinedFoodsStayWhole`; (3) a cut alone is taken for the food → `foodPastANoteIsFound`.

## 2026-12-24 · A line with no food is named as written (59980c88)
The Add amount label falls back to `displayName` in `IngredientRowView.addAmountLabel`, not in `mainIngredientName`, because Groceries, kitchen match and nutrition rely on that being empty when a line names no food. Descriptors split on "/" only: splitting on "-" could break a food such as "dry-cured ham"; notes split on both, since every part must be a note word. "Find substitute for" is unchanged: no food means no substitutes, so its button isn't shown. Pre-mortem: (1) a food joined by a symbol is lost → `joinedFoodsStayWhole`; (2) a bundled name changes → `BundledAisleSnapshotTests`; (3) the label is still empty → `addAmountLabelNamesTheLine`.

## 2026-12-24 · A full grocery line warns and keeps the typed text (ae605d34)
`addItem(name:)` and the plan's `add(to:)` return whether the list changed, and `HapticManager.added(_:)` picks the haptic. The typed text stays, as At home does for a food already there, so the suggestion's ✓ explains it. The plan's card nearly always has room, because it subtracts what's listed; it is covered for a list that fills up between reading and tapping. Pre-mortem: (1) a normal add warns → `addingByNameSaysWhetherTheListChanged`; (2) the card warns although some items joined → `addingThePlanSaysWhetherAnythingJoined`; (3) the field still clears at the limit → by reading, no test sees the view. Accepted: Inbox (mmm).

## 2026-12-24 · Dark soy sauce is its own bottle (bdac7601)
Dark keeps its name, light stays "Soy Sauce". Rejected: Inbox's idea of keeping "Light" too, because plain "soy sauce" is the light one and two recipes would list two bottles of it; having no map entry for dark (first version), because longer names stopped folding. Accepted: a "Soy Sauce" already At home that was really dark no longer covers it. Pre-mortem: (1) the two merge again → `lightAndDarkSoyListApart`; (2) soy At home hides dark in the plan → `soySaucesAtHome`; (3) another bundled name moves → `BundledAisleSnapshotTests`. Also accepted: Inbox (lll), including a 365-day use-by guess where soy sauce has 1,095.

## 2026-12-23 · A leftover note is not the food (ac404c25)
`IngredientNameFormatter.extractMainName` takes the first comma clause that isn't a note: note words alone, or after a comma, note words and a phrase opening with a word like "to" or "into". With no such clause the name is empty and Groceries lists the line as written. Rejected: stripping note words from the front of every name ("crushed tomatoes" and "dry sherry" would lose a word); treating "about" as opening a note (first version: "fresh, about 200 g spinach" lost its spinach). Accepted: Inbox (kkk). Pre-mortem: (1) a food opening with a note word is lost → `noteWordsInAFoodStay`; (2) a line vanishes from Groceries → `aNoteIsNotListedAsTheFood`; (3) a bundled name changes → `BundledAisleSnapshotTests`.

## 2026-12-23 · A cupboard measure asks for one, whatever else needs it (95083d4f)
Spoons and pinches mean "have it", so they never add to a line. Rejected: saving on the line that it came from a spoon (needs a model version, guardrail), so 1 tbsp Garlic listed first and Garlic 3 added later still reads 4. Pre-mortem: (1) counts stop adding up → `addIngredients_sameIngredientTwoRecipes_merges`; (2) bought (ticked) salt isn't put back to buy → a ticked-line test; (3) the plan's card keeps asking for oil that's listed → a plan test.

## 2026-12-23 · A collection adds the recipe page's amounts, not its names (6b35c12e)
`ShoppingListManager.addIngredients(from:)` takes its amounts from `RecipeShoppingList.amount`, the rule the recipe page uses, and keeps ingredient names as written. Rejected: sharing the whole `RecipeShoppingList.item` line (first tried on `agent/collection-buy-lines`), because the shorter buy names can drop a food ("Salt And Ground Black Pepper" → "Black Pepper"). Accepted: the page and a collection can still list "Soy Sauce" and "Dark Soy Sauce" apart, and cupboard measures from several recipes add up with no unit, as on the page (Inbox (ddd)). Pre-mortem: (1) an ingredient vanishes → `descriptorFirstNamesKeepTheirFood`, `aNameOfDescriptorsAloneIsStillListed`; (2) the two paths drift apart again → `aCollectionAddsAmountsAsTheRecipePageDoes`; (3) a collection loses a food through its name → `aCollectionKeepsNamesAsWritten`.

## 2026-12-23 · A full line isn't "added" from a collection or Siri (8b367c42)
`ShoppingListManager.addIngredients(from: [RecipeModel])` returns one `AddResult` per recipe, so the toast counts the ingredients and the recipes that changed the list. Rejected: sharing `RecipeShoppingList.add`'s loop, because its item mapping normalises names and drops cupboard measures, a change of behaviour (Inbox (ccc)). Accepted: counts are ingredient entries, so Onion at 999 in two recipes reads "2 ingredients already at the limit". Pre-mortem: (1) a full line still counts → `aCollectionCountsOnlyWhatChangedTheList`; (2) an unnamed ingredient reads as at the limit → `aCollectionSkipsUnnamedIngredients`; (3) the everyday toast changes → `collectionToastKeepsItsWording`.

## 2026-12-23 · A full grocery line isn't "added" (d59b6201)
`ShoppingListManager.addItem` returns false when the list is unchanged, found by comparing the lines before and after, so a ticked line put back to buy still counts. It plays no haptic then: the caller knows whether anything else was added. Accepted: a part top-up (998 + 5 = 999) counts as added. Rejected: a warning haptic inside `addItem`, because Groceries' own add plays success right after it. Pre-mortem: (1) a line below its limit reads as full → `aLineToppedUpToItsLimitCountsAsAdded`, `scaledGramsAreAddedUpToTheirOwnLimit`; (2) a ticked line reads as full → `aTickedFullLineCountsAsAdded`; (3) moving the loop loses the servings or the unit → `scaledGramsAreAddedUpToTheirOwnLimit`.

## 2026-12-23 · Converted pounds are rounded once (fcdd9591)
`UnitConversion.tidy` passes converted pounds through and `IngredientLineText.prettyQuantity` alone rounds them (eighths or thirds, quarters from 10 lb), as for written pounds. Up to 1.11 lb (503 g) stays "1 lb", because half a kilo is what a cook buys as a pound. Rejected: eighths in `tidy` (a second rounding from 10 lb shifts the result); no exception for 500 g ("1⅛ lb" is nearer, but the pin is on purpose). Accepted: 482 to 503 g reads "1 lb" while a written 17 oz reads "1⅛ lb", an error of up to 9.7%. Pre-mortem: (1) 500 g stops reading "1 lb" → `convertedPoundsKeepRoundWeights`; (2) heavy weights are rounded twice again → the 46,450 g row; (3) a bundled line shows a decimal → `everyRecipeReadsCleanly`.

## 2026-12-23 · Part tablespoons in teaspoons, part pinches as a pinch (de21419a)
`UnitConversion.inSmallSpoons` turns a tablespoon under 7/16 (the point where it starts to read "½ tbsp") into teaspoons, and any part of a pinch into "1 pinch", as a tiny teaspoon already was. Applies at the recipe's own servings too, so a written ¼ tbsp shows "¾ tsp" on the page while share and print keep the recipe's wording. Accepted: ⅜ tbsp reads "1¼ tsp", 11% over; half a pinch reads "1 pinch". Pre-mortem: (1) ½ tbsp turns into teaspoons → `wholeSpoonsKeepTheirUnit`; (2) a damaged amount becomes a pinch → `damagedPartSpoonHasNoAmount`; (3) a bundled line shows a decimal → `everyRecipeReadsCleanly`, `oneServingReadsInSpoons`.

## 2026-12-23 · Kilos and litres to the nearest eighth or third (6cc50904)
From 1 to 10, `IngredientLineText.prettyQuantity` steps kilos and litres in eighths, like pounds: a quarter of a kilo is 250 g, so 1.1 kg read "1 kg". The largest error falls from 11.1% to 5.8%. Rejected: "1.1 kg", because `everyRecipeReadsCleanly` bans decimals in bundled amounts; "1100 g", because `servingsChangeUnitOnce` keeps 1.125 kg in kilos. Accepted: 1.05 kg reads "1 kg". Pre-mortem: (1) grams or counts start showing eighths → `smallMeasuresStepInQuarters`; (2) a bundled line shows a decimal → `everyRecipeReadsCleanly`; (3) an amount flips between g and kg as servings change → `servingsChangeUnitOnce`.

## 2026-12-23 · Amounts read as the nearest measure (52ef38f0)
`IngredientLineText.prettyQuantity` takes the unit: from 10, ounces, cups, spoons, kilos and litres keep halves, pounds keep quarters, and grams, millilitres and counts are whole. Pounds step in eighths, because ⅛ lb is 2 oz. Written ounces from 15.75 become pounds without `tidy`'s quarter step; converted cups may read in thirds. "1 tbsp" starts at 15/16. Accepted: 13.87 to 14.17 ml reads "1 tbsp", up to 4 points further out than "2¾ tsp"; converted grams still step in quarter pounds (since changed in fcdd9591, above). Pre-mortem: (1) grams, millilitres or cloves start showing halves → `wholeFromTen`; (2) 500 g or 450 g stops reading "1 lb" → `nearestMeasureIsShown`, `convertedAmountsStillRound`; (3) a bundled line shows a decimal → `everyRecipeReadsCleanly`, `oneServingReadsInSpoons`.

## 2026-12-23 · Tiny scaled amounts step down to a pinch (e1e99ac6)
`UnitConversion.inSmallSpoons`: a teaspoon under 0.05 reads "1 pinch", liquids too (rejected "1 dash" for liquids: a dash is ⅛ tsp, so it fell to "1/16 tsp" as servings rose, and "cream of tartar" matched "cream"; accepted: a pinch is up to 9 times the true share of vanilla in Mini Vanilla Cupcakes at 1 serving), a cup or tablespoon under 0.094 steps down to smaller spoons, a count from 1/32 to 0.05 reads 1/16. Counts under 1/32 and grams keep their decimal: rounding them up would at least double them. Pre-mortem: (1) a corrupt 1e-9 tsp turns into a pinch → `damagedAmountIsNoPinch`; (2) a written ¼ tsp or 1/16 tsp turns into a pinch → `tinyAmountsStillRead`; (3) a bundled recipe still shows a spoon or cup decimal at some serving count → `oneServingReadsInSpoons`.

## 2026-12-23 · Amounts already in the chosen system skip `tidy` (66ee0fe5)
`tidy` rounds converted amounts to what people measure, but it also ran on amounts that needed no conversion, so ⅓ cup of milk read "¼ cup". `UnitConversion.keptAsWritten` now returns those first; `prettyQuantity` still snaps them to a cooking fraction. Under 0.24 lb or cup they step down to ounces or spoons (0.24, not 0.25, so 0.33 cup × ¾ stays "¼ cup"). Ounces from 15.75 still read in pounds. The unit's plural follows the number shown. Rejected: finer steps in `tidy` (would change every converted amount); stepping down liquids alone (⅛ cup is 2 tbsp for any food). Pre-mortem: (1) a converted amount loses its rounding → `convertedAmountsStillRound`; (2) a measure nobody owns → `smallPoundsAndCupsStepDown`; (3) a bundled line shows a decimal or zero → `everyRecipeReadsCleanly`.

## 2026-12-23 · Numbered lines with no full stop are judged as a run (6eef17fd)
"2 Zwiebeln" and "2 Drain" have the same shape, so `TextRecipeParser.numberedStepIndices` groups them into runs of rising numbers. A run is steps if one line has a step marker or reads as a sentence; if it counts 1, 2, 3 below an amount like "200 g rice" (1, 2 is enough when no prose follows), unless a later step run starts again at 1; or if it is the last run, no prose follows and it isn't one more food. Rejected: a verb or food word list (needs every language); "last run only" (first version: "Enjoy your meal!" turned 3 steps into ingredients); 1, 2 below an amount whatever follows ("200 g Mehl / 1 Ei / 2 Zwiebeln" is common). Accepted: the leftovers in Inbox (vv). Pre-mortem: (1) steps land in the ingredients → `shortStepsBeforeAClosingLine`; (2) foods land in the steps → `capitalisedFoodIsAnIngredient`, `countedFoodsBeforeNumberedSteps`; (3) wrapped steps split → `wrappedUnpunctuatedStepsStayWhole`.

## 2026-12-23 · Small amounts keep their size on the recipe page (09029cd0)
`IngredientLineText.amount` shows every kg or l amount under 1 in g or ml (`UnitConversion.inSmallUnits`, shared with Estimate Amounts). Imperial keeps grams under 0.4 oz, because `tidy` rounds up to at least ½ oz (14 g). `prettyQuantity` gives 1/16 from 0.05 to 0.094, and under 0.05 leaves the number as it is. "1/16" is matched in `format`, not `toFraction`, where "1" + "1/16" would read 11/16. Share and print stay as written. Rejected: stepping down only when a cooking fraction is over 2% out (first version: units flipped "190 g, ⅜ kg, 565 g" as servings changed, and amounts under 0.05 kg were missed); finer ounce steps (few scales show ⅛ oz). Accepted: "½ kg" now reads "500 g"; decimals under 0.05 (spoons, cups and counts since fixed in e1e99ac6, above). Pre-mortem: (1) a bundled line reads zero or a decimal → `everyRecipeReadsCleanly`; (2) units flip with servings → `servingsChangeUnitOnce`; (3) an edit loses the amount → `editedRowKeepsAmount`.

## 2026-12-23 · A foreign label's time knows clocks, "about", rests and times of day (7ebe944a)
`TextRecipeParser.foreignTimeRegex` finds the time; a range with a unit on each side keeps its first time when the second is shorter. "About" words count only after a colon or a label that starts its line, and only before a real time, because they also open sentences. `notAnotherTime` keeps out a rest or a head start ("de repos", "vorher") unless a colon makes the word the next label. A clock is a duration up to 8:59, as for English labels. A line with "about" is a label only when nothing follows the time; otherwise it is a step. The patterns are static: compiled for every pasted line, they stalled the test run. Rejected: an end-of-phrase check after "and" (loses "3 ore e 30 minuti a fuoco lento"); "or" between two times with units ("30 min ou 1 h au bain-marie" is another way to cook). Accepted: Inbox (qq). Pre-mortem: (1) a rest joins the time → `restingTimeStaysOut`; (2) a step disappears → `aboutSentenceIsAStep`; (3) prose hides the real time → `aboutNeedsALabelledTime`.

## 2026-12-23 · Estimated amounts read and show like the recipe editor's (b6dedda2)
The Estimate Amounts sheet reads typed amounts with `RecipeWizardBuilder.parseAmount`, so both screens share one comma rule. Suggestions in kg or l under 1 become g or ml, because `IngredientLineText.prettyQuantity` rounds below 0.0625 to 0 and the page would show "0 kg". Under 0.1 of its unit a suggestion is passed over; accepted cost: 0.09 lb or 1/16 cup leaves the row blank. Rejected: three decimals below 0.1 (first version: the field showed 0.004, the page "0 kg").

## 2026-12-23 · A labelled time split over several lines reads whole (efc7e231)
On web text an hour's minutes join from later lines only when the hour's number and unit are on separate lines too (`RecipeParser.splitDuration`), and the minutes are under 60 and end their line; "1 hour\n30 minutes" may be two fields, so it stays 60. A "between" range takes a next-line unit only when nothing but a bracket or punctuation follows it (`unitEndingPhrase`), so a heading stays out. A pasted clock under its label counts with a unit and below 9:00; later ones are more likely opening times. Rejected: `\s*` before the unit of "between" (first version: "2 and 3\nHour 1: …" read as 3); a web clock taking a next-line unit ("0:45\nMinutes" went from 45 to 1). `String.range(of:)` missed a line break that `NSRegularExpression` finds with the same `[\r\n…]` class (red 51210995191; why is *unconfirmed*). Accepted: "1\nhour\n30\nminutes\nresting" reads 90 (Inbox (ll)). Pre-mortem: (1) the next box's minutes join an hour → `otherMinutesStayOut`; (2) a video chapter reads as hours → `chapterIsNoClock`, `chapterTimestampsAreNotClockTimes`; (3) a word starting with a unit scales a clock → `clockKeepsHoursBeforeOtherLine`.

## 2026-12-23 · Another language's label reads one whole duration (e1c83fbd)
`TextRecipeParser.foreignDuration` matches an amount or range with its unit, else a bare first number. Points follow these languages: "1.440 Minuten" is thousands, "1.30 Std." is 1 h 30, and 25, 50 and 75 are decimals. After an hour, a number is its minutes unless degrees, a serving count or an amount ("1 h 1/2", "1 h 1,5 kg") claims it; "30 Personen: 4" and "30 Portions 4" are minutes and a label. "Stunden", "heures" and "horas" need no word end, so glued capitals still read. A span over `TimeExtractor.maxTextBytes` gives 0 before any replacement runs. Rejected: reusing the English `timeAmount` patterns (they don't know "bis", "à" or the point rules); a word end on every unit (first version: "2 STUNDENRUHEZEIT" read as 2). Accepted: "45 - 10 Min. Ruhezeit" reads 10 and "2 OREPORZIONI" 2 (Inbox (kk)). Pre-mortem: (1) an oven temperature or serving count joins the time → `otherNumbersStayOut`; (2) an hour loses its real minutes → `hoursAndMinutesReadWhole`, `hourKeepsItsMinutes`; (3) the next line's words scale the time → `otherNextLineIsNoUnit`.

## 2026-12-22 · A labelled time takes its unit from the next line (fca08df9)
The line break becomes a space in `RecipeParser.rangeMinutes`, where the label's regex has already found a time unit there. Rejected: `TimeExtractor` skipping line breaks for every caller, because a bare time field "30\nHands-on" would read 1,800 minutes; the first version, which took "Hour 1: brown the beef" after "Cook time: 45" as 45 hours (`hourHeadingRest` keeps that out). Accepted: a heading alone on its line ("45\nHour 1") still scales the time (Inbox (ii)); "2\nhours 4 - 6 servings" stays 2, as before. Pre-mortem: (1) a next line that isn't a unit scales the time → `otherNextLineIsNoUnit`, `noteOnNextLineIsNoUnit`, `hourHeadingIsNoUnit`; (2) a comma joins an ingredient's number → `LabelledTimeCommaTests`; (3) a time that already read right changes → the import and bundled-recipe suites.

## 2026-12-22 · A list comma before a time gets its missing space (326dfe09)
`NumberText.listComma` marks the commas that can't belong to the time's amount and adds a space, so the joining rules after it stay as they were: after a gas mark, or "gas" and 2–9; between oven degrees (100–500, ending in 0 or 5) and 100–399 minutes; before "1 hour" or "1 hr"; and from 20 hours up, any decimal but ",0", ",5" and quarters. Rejected: conditions inside the two joining regexes (harder to read, and each reader would still see "4,1"); splitting ",5" from 20 hours up (first version: "24,5 hours" lost 24 hours); any three-digit pair as degrees (first version: "525,600 minutes" read as 600). Accepted: "medium gas 2,5 hours" reads as 5 hours, "36,8 hours" as 8, and "200,160 minutes" as 160, because the list is the likelier text. Pre-mortem: (1) a real decimal or thousands comma stops joining → `commasInAmounts`, `foreignAmountReadsWhole`; (2) an oven setting still joins → `ovenSettingStaysApart`; (3) pasted text and timers differ → `listCommaLeavesTheLabelledTime`.

## 2026-12-22 · A comma after a time label joins only before a time unit (3bb12efd)
`RecipeParser.joiningCommasBeforeTimeUnits` joins commas only in a number with a time unit after it, before the label regexes run; other languages' labels join inside their own span, because units such as "Stunden" are known only there, and only with a unit after the number. Rejected: joining over the whole text ("Prep 1,500 g beef" would read as 1500 minutes); adding a comma to `timeAmountPattern` (6 regexes share it). Accepted: "Prep 30,1 hour" reads as 30.1 hours, the list comma queued as (cc). Pre-mortem: (1) an amount or oven temperature after a label reads as minutes → `otherCommasKeepTheFirstNumber`; (2) web and pasted text differ → both use `amounts`; (3) a list comma changes the time → `otherCommasKeepTheFirstNumber`.

## 2026-12-22 · A new use-by is always its own row, and clears the date it replaces (823adaed)
A row the cook tracks with more than a date (restock level, low-stock mark, note) outlives a new date. `UseByDate.setRow` prefers a date-only row, and `UseByDate.setting` clears the date on a tracked row that counted until then, so one date is left and one reminder. A tracked row counts only with a date: "No date" on an At home item is always a date-only row, so an undated tracked row leaves the estimate. Rejected: preferring the date-only row alone (first version: the old date still rang, and "Used it" on it left the food At home); writing the new date on the tracked row (second version: removing or buying the food again keeps tracked rows, so the date outlived the food); the latest bought date wins (a damaged one reads as a day past the use-by). Accepted: two date-only rows of one name still resolve by order (docs/CHALLENGES.md); a tracked row from an earlier purchase keeps its date. Pre-mortem: (1) the new date loses to a tracked row → `cooksDateWinsOverATrackedRow`, `setDateBeatsATrackedRow`; (2) its reminder is missing after a restore → `kitchen_mergeRemindsForTheCooksDateBesideATrackedRow`; (3) a tracked row alone stops counting → `trackedRowAloneStillCounts`.

## 2026-12-22 · A comma inside a time belongs to its amount (3f402461)
`NumberText.joiningTimeCommas` runs for step timers and recipe times alike. Three digits after the comma are thousands, one is a decimal, and two count only as 25, 50 or 75 before an hour, because "gas mark 4,25 minutes" is two numbers. Rejected: reusing `IngredientLineParser.joiningThousands` (reads the start of a line and weighs kg and litres); any two decimals (turns that oven line into 4 minutes). Accepted: a one-digit list with no space reads as a decimal ("Fry 2,3 minutes" → 2 minutes, was 3), because "1,5 hours" is the more likely text; "1,30 hours" still reads as 30 hours. Pre-mortem: (1) a list comma joins → `listCommasStayPunctuation`; (2) timers and recipe times differ → `commasInAmounts` in both suites; (3) a range loses its lower bound → its range cases.

## 2026-12-22 · A restore schedules use-by reminders, but not for replaced dates (c3568a72)
`KitchenInventoryManager.merge` schedules every row the backup and this device now share, from the date kept here, so restoring again gives back a lost reminder; the identifier is the row's id, so none rings twice. Setting a new date writes a new row with a new id, so an old backup brings the replaced row back beside it: `UseByDate.withoutReplacedDates` leaves that one silent, and one from an earlier purchase. The requests are added after the permission answer, whatever it is, because a restore is often a new phone's first ask. `NotificationManager.shared` is still read on first use, not in the manager's `init`: building it makes it the notification delegate, and a tap that launched the app could then arrive before ContentView listens. Rejected: scheduling only added rows, as meal plans do (a second restore couldn't repair reminders lost to this bug); dropping replaced rows from the merge (a restore never removes data; At home shows the row, so the cook can change it); a limit on how many are scheduled (meal plans need the same one, Inbox (aa)). Pre-mortem: (1) a restored use-by still gets no reminder → `kitchen_mergeSchedulesTheUseByReminders_askingOnce`; (2) an old date rings → `kitchen_mergeRemindsForTheDateOnThisDevice`, `kitchen_mergeLeavesAReplacedDateSilent`, `kitchen_mergeLeavesAnEarlierPurchasesDateSilent`; (3) a restore with nothing due prompts for notifications → `kitchen_mergeWithNothingDueAsksForNoPermission`.

## 2026-12-22 · A use-by row comes back around its unreadable fields (28582a5f)
In a backup alone, `KitchenInventoryModel` needs just its id and name; the other defaults are `CoreDataKitchenStore`'s, apart from the bought date. An unreadable use-by also makes the bought date unknown (`UseByDate.undated`), so the row can't pass as the cook's own "No date" and hide the estimate. An unreadable bought date reads as a day past the use-by, so the cook's date still counts for the At home item, even one set for today. Rejected: an unreadable low-stock mark as true (first version: At home showed "Low stock", and the row outlived a new date); an unknown bought date with a good use-by (first version: At home went back to its estimate). Accepted: an unreadable note reads as none, so the row can go with its date (no app code writes notes here); a use-by lost in one restore isn't repaired by restoring a good file later, because `BackupMerge` keeps rows already on the device. Pre-mortem: (1) one bad field still stops a restore → `decode_damagedUseByField_stillRestoresEverything`; (2) a lost field reads as "No date" or strands the row → `oddUseBy`, `oddLowStock`, `oddBoughtDate`, `aRestoredRowTakesANewDate`; (3) a saved list turns tolerant or a good row changes → `savedListsStayStrict`, `aGoodRowIsUnchanged`.

## 2026-12-22 · A backup's unreadable recipe amount reads as 0, and the stored one wins (b842e63b)
`Ingredient` has a hand-written decoder, tolerant under `readingBackup` alone. 0, not 1 as in groceries: a recipe may give no amount, and 1 would be a number it never gave. But 0 counted as the cook's edit, so restoring onto an untouched bundled recipe replaced its good amount. `BackupCodec.unreadableAmounts(in:)` lists the damaged lines beside the archive, and `BackupMerge` fills them from the stored line of the same food and unit. Rejected: a flag on `Ingredient` (`BackupGoldenContractTests` holds every stored property to the backup file; exempting one weakens it); treating every 0 as damage (undoes an amount the cook removed). Accepted: with other servings, a renamed food or a changed unit, the line stays 0, because the stored amount may be wrong for it. Pre-mortem: (1) one text amount still stops a restore → `decode_damagedRecipeAmount_stillRestoresEverything`; (2) a good amount, group or id changes → `oddBackupIngredientAmountsStillDecode`, `ingredientsRoundTripUnchanged`; (3) a saved recipe turns tolerant → `savedIngredientsStayStrict`.

## 2026-12-22 · A recipe time over 200 bytes reads as none (302fc40a)
`TimeExtractor.extractMinutes` returns 0 past `maxTextBytes`, as its first line, so every caller is covered. The range rule reads each part inside the last, and an endless range filled the stack. Rejected: reading the first 200 bytes (can cut a number in half and give a wrong time); rewriting the recursion as a loop (more change to a rule with many cases, and the regexes would still be slow on long digits); 500 bytes (first version: 166 levels deep, about 66 at 200). Accepted: the limit is checked again on text whose fractions were written out, so a range ending in dozens of ⅓ can read its first half. Pre-mortem: (1) an endless range crashes → `endlessRangeReadsAsNone`; (2) the longest allowed one still overflows an import's background thread → `longestRangeStillReads`; (3) a time with a note loses its value → `longNoteReadsUpToTheLimit`.

## 2026-12-22 · A use-by row's damaged amount reads as 1, its restock level as 0 (6613effa)
`KitchenInventoryModel` has a hand-written decoder, tolerant under the `readingBackup` flag alone, and both inits replace an infinite or not-a-number amount, because `JSONEncoder` throws on one and every backup would fail. Rejected: capping at 99 as `KitchenItem` does (a row can hold 500 g); a damaged restock level as nil (first version: `UseByDate.isDateOnly` reads nil as a row that may be deleted with its date). Accepted: with level 0, `needsRestock` ignores a set `isLowStock`; no app code sets either field. Pre-mortem: (1) one odd amount still stops a restore → `decode_damagedAmount_stillRestoresEverything`; (2) an infinite row still stops a backup → `aDamagedStoredRowCanBeBackedUp`; (3) a saved list turns tolerant or a good amount changes → `savedListsStayStrict`, `oddBackupAmountsStillDecode`.

## 2026-12-22 · An impossible recipe time reads as none (ea4523d8)
`TimeExtractor.extractMinutes` returns 0 unless the total is above zero, then caps it at `maxMinutes`; both checks come before `Int(_:)`. One `> 0` covers negative, zero, no number found and not-a-number. Rejected: clamping with `max(0, …)` before `Int(_:)` (a not-a-number total depends on argument order). Accepted: a range written high to low adds its amounts and can pass `maxMinutes`; nothing traps on that sum. Pre-mortem: (1) an enormous negative time traps, (2) opposite enormous hours sum to not-a-number → `impossibleTimeReadsAsNone`; (3) a very long time changes → `enormousTimeStopsAtTheLimit`.

## 2026-12-22 · A backup's odd amount reads as 1; a saved list's is refused (c78fe153)
`BackupCodec.makeDecoder()` sets a `readingBackup` flag, and `KitchenItem` and `ShoppingListModel` read amounts tolerantly under it. Rejected: tolerant everywhere (first version). `LocalStore` relies on the throw to set a damaged saved list aside as `.corrupt`; a default of 1 would decode, differ from the Core Data row and overwrite its good amount (`MirroredSnapshot`). Restore can't overwrite: `BackupMerge` keeps rows already on the device. Part grocery amounts round as recipe amounts do (1.5 → 2). Pre-mortem: (1) one odd amount still stops the restore → `decode_damagedAmount_stillRestoresEverything`; (2) a good amount changes → existing round-trip and range tests; (3) a saved list turns tolerant → the two "refuses" tests.

## 2026-12-22 · An impossible suggested amount leaves the row blank (b2d95274)
`AmountEstimateDraft.rows` uses a model suggestion only up to `ShoppingListModel.maxQuantity(unit:)` (99,999 g or ml, 999 otherwise), and the next usable one for that food takes its place. Rejected: clamping (it would offer the cook 99,999 g of flour as a real suggestion); a limit of its own (a second number to keep in step). What the cook types is left alone: nothing after the sheet traps on it. Accepted: a gram word outside `UnitConversion.unitSynonyms` ("Gramm") counts as 999, as groceries already do. Pre-mortem: (1) a real large amount goes → `largeSuggestionsAreKept`; (2) an absurd first suggestion hides a good second → `rowsSkipAnImpossibleSuggestion`; (3) 1e20 or infinity reaches `Int(_:)` → `impossibleSuggestionsLeaveTheRowBlank`.

## 2026-12-22 · A step time past any recipe gets no timer (09e3c4c8)
`CookingPlan.timerMinutes(in:)` returns nil past 1,000,000 minutes (about 694 days), the limit `TimeExtractor` already had, now `TimeExtractor.maxMinutes`. Rejected: clamping as recipe times do (the step would offer a "16666 hr 40 min" timer); a lower limit such as 30 days (a real long cure could lose its timer, and nothing under the limit can crash). The check sits before `Int(_:)` as `<=`, so infinity and not-a-number fail it too. Pre-mortem: (1) a long wait loses its timer → `longWaitsKeepTheirTimer`; (2) hours, a 400-digit number or a not-a-number fraction gets past → `anImpossibleTimeOffersNoTimer`; (3) recipe times change → `TimeExtractorTests`.

## 2026-12-22 · At home amounts stay within 99 (e1d5e15e)
`KitchenItem`'s two inits clamp, so backups, the kept copy and iCloud rows are all covered and the kept copy still matches the rows. Above 99 → 99; zero, negative or not-a-number → 1; part amounts stay. Safe for real data: the stepper has stopped at 99 since quantities arrived (5a0efd4c) and no caller adds more. Rejected: guarding only `KitchenItemRow` (an infinite amount would still break JSON saving). Pre-mortem: (1) a part amount is rounded → `partAmountsAreKept`; (2) one way in stays uncapped → init, backup JSON and Core Data row tests; (3) zero, negative or not-a-number reaches the row → same tests expect 1.

## 2026-12-22 · Nutrition holds each line to 1,000,000 g (f838adb3)
Capped per line in `NutritionCalculator`, before the sum, so calories, macros, % RI and Whole recipe are all safe from one place. Rejected: clamping `Ingredient.baseQuantity` (rewrites the cook's own text on save); hiding the card (one typo hides every other line's figures). Pre-mortem: (1) a real big batch loses calories → `bigBatchIsCountedInFull` (50 kg); (2) the label still traps on the macros → `hugeAmountsStillGiveALabel` builds the rows, per serving and whole recipe; (3) a not-a-number amount poisons the total → `unreadableAmountAddsNothing`.

## 2026-12-22 · At home's use-by rules, Batch G slice 7 (e9369d35)
`UseByDate.setting` and `dropping` return the new rows plus the ones taken out; `KitchenInventoryManager` still saves first and moves reminders after, in the same order. `loadItems` compares categories, not whole items, to decide on a save: a stored amount that isn't a number never equals itself and would re-save on every launch. The two at-home models stay separate: merging them changes persisted fields and waits for the owner.

## 2026-12-22 · A grocery line's amount is clamped where it's built (ec343cdd)
`ShoppingListModel`'s two inits clamp to 1…`maxQuantity(unit:)`, not `ShoppingListManager.merge` alone: backups, old blobs and iCloud rows all pass through them, so no sum of lines can overflow. A recipe amount over the limit joins at the limit, as the plan's card already did, because refusing it dropped the food while the toast said it was added. Amounts passed straight to `addItem` and the amount sheet are still refused past the limit. Accepted: 100.5 lbs steps down to oz and lists 999 oz.

## 2026-12-22 · Plan's twin and recipe-link rules, Batch G slice 6 (8cfa9f3a)
`PlanRecipeLinks` is a value rebuilt from each recipe list, so titles and the title → id map can't come from different lists. `relinking` stays an argument of `following`: weekly copies may relink from the last list, a plan reloaded from iCloud may not (its own recipe may not have loaded yet). `twinRank` and `foldingIn` sit on `MealPlanModel`; the slot key stays in `MealPlanningManager+Series` with the weekly rules that share it. Kept: `toggleCompletion` and `clearOldMealPlans` have no app caller, but 14 test calls use them to check reminders and past-plan clearing.

## 2026-12-22 · A grocery line's cap depends on its unit (295550b6)
Grams and millilitres stop at 99,999; counts and every other unit (kg, tins, cups) stay at 999, where a bigger number is a typo. One function, `ShoppingListModel.maxQuantity(unit:)`, feeds the list, the plan's card and the amount sheet: if the card could ask for more than a line holds, it would never go away. The unit goes through `canonicalUnitKey`, so "grams" and "g." count as g. No model change: the stored quantity is Integer 64.

## 2026-12-22 · Groceries' screen in parts, Batch G slice 5 (ff8a5a66)
The rules went to `GroceriesMode` and `ShoppingListGrouping`, which already held their siblings, so no new rule type. The menus take closures instead of the managers, so the screen still owns every sheet and dialog flag. `GroceriesShareSheet` keeps the UIKit share sheet: a `ShareLink` would build the list's text on every render. `finishesList` dropped the empty-list check because a count that rose to the total can't be zero. The file stops at 319 lines: what is left is the screen's own state and layout, and splitting further would only pass bindings around.

## 2026-12-21 · Groceries' list rules leave their manager, Batch G slice 4 (ae4e0671)
Each rule takes the lines and returns new ones, as static functions on `ShoppingListModel` in `ShoppingListEdits.swift`; the manager keeps input checks, saving, haptics and the badge. `adding` returns `isNew` because only a new line gives the medium haptic and the badge. Deleting a store reuses `settingStore(assigned: false)` over every item instead of a third copy of the untag. The index-based edits (`toggleItem`, `updateQuantity`, `deleteItem`…) stay: each is one line plus its haptic. Pre-mortem catches: `addingATickedFoodStartsAFreshAmountToBuy`, `clearingNamedItemsRemovesTickedOneOffsUnticksStaplesAndLeavesTheRest`, `deletingAStoreKeepsEachItemsOtherStores`.

## 2026-12-21 · KitchenItem leaves its manager, Batch G slice 3 (c5fe7f2a)
`KitchenItem` was a Domain model declared in a Persistence file. It now sits in Models with the two rules that read only a list of items; `puttingAway` also returns the names it touched, because the manager must drop those lines' older use-by dates after saving. The manager keeps the "nothing changed, don't save" check. Uncalled members were deleted rather than moved; tracked rows are still edited through `setUseBy(_:forTracked:)`. Rejected: one shared grouping with `ShoppingListManager.groupedItems`, which leaves names unsorted. Pre-mortem: (1) sections or names change order, (2) bought food adds a second line or keeps its old date → `KitchenItemTests`, `KitchenUseByTests`; (3) a saved kitchen stops decoding → `KitchenMigrationTests`.

## 2026-12-21 · A day's meal order moves to MealTime, Batch G slice 2 (2b2f1089)
The order depends on meal times alone, so it is `MealTime.dayOrder(existing:selected:minuteOfDay:)` beside the enum; views no longer name a Persistence type for it. `nonisolated` went because the enum has no actor. `isToday`/`isPast` went with `isUpcoming`, their only app caller; `PlanDay` cells and `WeekDinners` nights have their own. Rejected: folding it into `MealTimeReorder`, which lives in a SwiftUI file. Pre-mortem: (1) a dragged order is lost or (2) reminder times stop ordering the day → `MealTimeDayOrderTests`; (3) a hidden caller of a deleted property → the compile.

## 2026-12-21 · Week shopping sums leave MealPlanningManager, Batch G slice 1 (fd62c178)
The sums read nothing but the week's plans and the library, so they are `WeekShoppingSummary(meals:recipes:)` in Models; the manager keeps the seven-day window. The init sits in an extension, so the memberwise init other code and tests use survives. Cooked meals are skipped inside the init, not by the caller, so no caller can shop for one. Pre-mortem: (1) amounts stop merging or change order, (2) a cooked meal is shopped for → `WeekShoppingSummaryTests`; (3) planned servings ignored → that suite and `WeekShoppingSummaryServingsTests`. Left as found: each meal's amount is rounded before adding (1.5 + 1.5 cups → 4).

## 2026-12-21 · Wizard empty photo tile, Large wizard slice (a093af7b)
One private `WizardPhotoPlaceholder(style: .main/.gallery)` in RecipeNameStepView.swift (private: no other caller; no new file → no pbxproj). Pre-mortem: (1) tile size/spacing drifts — values copied 1:1, reviewer checked each token; (2) "Add photo" stops localising — ternary of literals still picks `Text(LocalizedStringKey)` (reviewer); (3) gallery tile loses 80 pt width — `.frame(width: 80…)` kept. No test: pure view glue, no logic (same as WizardField slice).

## 2026-12-21 · Malformed JSON-LD block logs, Batch F slice 4c (5d198c70)
Pages often carry broken JSON-LD beside the good Recipe block, so the parser still skips it and tries the next; the skip is a `.debug` line (block index + count `.public`, error `<private>`) — never page text, and `.debug` because the in-app browser runs this on every page for its "Recipe found" badge. `RecipeParser+StructuredData.swift` is also compiled into the share extension, which has no `AppLogger`, so the file builds its own `Logger` like `SharedImportInbox` (first push failed on exactly this). Rejected: adding `AppLogger.swift` to the extension target (target change for one log line).

## 2026-12-21 · Other-app import swallowed errors, Batch F slice 4b (ee356d66)
Unreadable Paprika/Mela entries already reach the user as the `unreadable` count, so the change only logs the reason (format name `.public`, error `<private>`; never recipe JSON). One shared `OtherAppFields.logger` (category `OtherAppImport`) — the files are app-target only, so `AppLogger` is fine. Kept silent: constant-pattern regexes (can't fail), `Task.sleep` (throws only on cancel), read-only FileHandle close, `.link` NSDataDetector, EOCD bounds probe (caller throws `.damaged`), HTML-entity decode (raw text stays visible). Tests can't see log lines — accepted; they pin the count.

## 2026-12-21 · Wizard field labels, Large wizard slice (01b6d2c4)
`WizardField(title, spacing: = 8)` holds the headline-title stack; Recipe Photo passes 10 pt to keep its spacing. Title is `LocalizedStringKey`, not `String` (a `String` takes `Text`'s verbatim init and would drop the titles from a future String Catalog). Left out on purpose: Additional Photos (title shares an HStack with "Up to 4") and Tags (12 pt, no `.primary`) — different shapes. Rejected: splitting files (moves lines, doesn't cut them).

## 2026-12-21 · Share inbox + photo store swallowed errors, Batch F slice 4a (05ec3a60)
`SharedImportInbox` (compiled into the share extension, where `AppLogger` isn't) builds its own `Logger`; encode/queue-decode/recipe-decode misses log and keep the old fallback (drop entry / link → text). `RecipeImageStore.removeFile` ignores `CocoaError.fileNoSuchFile` (a race after the `isLocalReference` existence check) and logs other failures (orphaned file). Rejected: a log-spy seam to test the log lines (cost > value for `.error` logs).

## 2026-12-21 · Models swallowed errors, Batch F slice 3 (d367b778)
13 optional-field decodes in `RecipeModel`/`ShoppingListModel` → local `tolerant` func (logs a present-but-malformed field, same default; absent/null still silent). Kept: 6 `NSRegularExpression` `try?` (constant or escaped patterns can't fail on user data) and the migration-only `preferredStore` read. Rejected: a shared `KeyedDecodingContainer` helper (slice 2 hit synthesized `CodingKeys` visibility limits; two 8-line copies are cheaper than the risk); log de-duplication (a bad value stays until the record is re-saved — acceptable at `.error`).

## 2026-12-21 · Persistence swallowed errors, Batch F slice 2 (fbc4c69a)
6 sites → do/catch logging the error (dietary decode/encode, ingredients decode/encode with the cause, `BackupArchive` collections/cookDates via `tolerantDecode`); behaviour unchanged (corrupt dietary → `DietaryInfo()`, malformed backup field → empty, recipes restore). Kept 2: `RecipePhotoSync` `modified` (nil file = usual case) and `upload`'s read (skips unreadable/non-photo files, next sync retries). Rejected: throwing on a malformed backup field (would fail a whole restore for streak dates). Pre-mortem: (1) malformed `collections` now fails restore → `decode_malformedOptionalField_stillRestoresRecipes`; (2) corrupt dietary drops the recipe → `corruptDietaryDataLoadsWithDefaults`; (3) absent keys start logging/throwing → `decode_oldArchiveWithoutCollectionsKey_decodesAsEmpty`.
Synthesized `CodingKeys` can't be named in a member's signature (CI 50771871156) — the helper is a local func inside `init(from:)`.

## 2026-12-21 · Website renderers curl `"…"` (e955d0b2)
One `text_html` in `website-behind-the-build.py`; `website-whats-new.py` loads it with importlib (dash-named files can't be imported normally) rather than a new shared module — one fewer file. Opening-quote rule is "start or after space/bracket/dash", deliberately simple; edge cases accepted in CHALLENGES 2026-12-21. Single quotes still all → ’ (unchanged; out of scope).

## 2026-12-21 · Notification publishers → async sequences, slice 1 (f015438c)
- Split by payload: the 3 payload-free sites first; ContentView's 6 carry `userInfo` (non-Sendable) and post from AppIntents near cold start, so they need their own check. Used the repo's `.map({ _ in () })` form (MealPlanningView.swift:147) for Swift 6. `continue`, not `return`, inside the loop. Trap `notification-publisher` matches `.publisher(for:` (KVO publishers too — also Combine); the ContentView ×6 allowlist only shrinks. `DayCell` dropped: Today's strip no longer exists.

## 2026-12-21 · RecipeBrowseRequest in its own file (6a1deeee)
- Put in `Utilities/Recipe/` beside `RecipeFilterCriteria` (what it builds), not `Views/Main/`: it is pure Foundation. Tests left in `AppNavigationTests.swift` (WIP=1). Took this sub-item ahead of Batch H (5): moving `updateRecipesInBackground` now would conflict with `agent/recently-deleted-v2`, a must-ship branch that edits it.

## 2026-12-21 · updateRecipe goes through populate (bcb2aa3b)
- Kept two differences as explicit overrides after `populate` rather than changing it: cook history is read before and restored unless `includingCookHistory` (same pattern as `updateRecipesInBackground`); `imageName` is re-written as the model's optional, because `populate` stores a new recipe's missing photo as "" and `RecipeRefreshSheet` reads `imageName != nil` (a removed photo would show "Current image"). Rejected: making `populate` write nil — changes what `saveRecipe` stores for new recipes. `populate` also re-writes `id` with the same value; `readHistory` checks only the entity, so harmless.

## 2026-12-20 · RecipeSaveParameters has one init (91d5fe6e)
- Kept `init(from: RecipeModel)` inside the struct body so Swift synthesizes no memberwise init in place of the deleted one. Found the 21:35 run already owned Batch H (2) on `agent/scroll-fade-dead-layer` (same slug, CI running) — left it to that run instead of a duplicate branch.

## 2026-12-20 · One list of ingredient descriptors (47bc9287..c37b8220)
- **Share card blank guard** (2026-12-21, CHALLENGES 2026-12-21 [Break]): aa7ca743 dropped the retry loop *and* the corner guard; only the loop was the smell. `render` draws once and returns `drawnOrNil` (alpha 255 at (2,2), card background black) → nil → "Try again". Test-side retry kept for CI stalls. `render(draw:)` seam so a test proves a blank bitmap through `render` is nil (challenger F1). Pre-mortem: blank shared → `blankRenderIsNil`; real card rejected → `solidBitmapIsACard` + render tests `#require`; "Try again" unreachable → nil path sets `renderFailed`.
- **Share card plain render** (2026-12-21, CHALLENGES 2026-11-24 [Simplify]): `CookbookShareCard.render` draws once and
  returns `ImageRenderer.uiImage`; `isDrawn` + the 2-attempt loop go (only evidence was CI stalls 45101329693/45135500689,
  no device report). The retry moves to the tests: a helper renders up to 3× with a 200 ms sleep between, accepting the
  first card whose (2,2) corner is opaque. Kept: the sheet's "Try again" for a nil renderer. **Pre-mortem:** (1) a real
  device draws a blank card → no app check now; accepted (no device evidence; CHALLENGES says the probe also passed a
  card whose picture failed); (2) the tests stop catching a card that never draws → helper returns the last bitmap after 3 tries, so a
  consistently blank render fails `placeholderCardIsOpaque` (corner alpha) and `cardShowsPhoto` (`cardPixelSize` alone
  would pass a blank bitmap of the right size — challenger); (3) size/photo regressions hidden
  by the retry → `cardPixelSize` and `cardShowsPhoto` assert on the returned card unchanged.
- **IngredientDescriptors (2026-12-20 19:35):** the four lists differ by purpose, so one merged list would change behaviour; instead two shared sets — `common` (7 words all four use) and `preparation` (+ shredded, frozen, canned; three use) — and each reader unions its own extras. Word sets checked identical to before by script (25/52/75/45). `NutritionDatabase.normalize` widened private → internal so its list is testable. **Pre-mortem:** (1) a word drops out of a reader → `IngredientDescriptorsTests` per-reader cases; (2) Discovery starts ignoring frozen/canned/shredded → `similarRecipeWords` expects them kept; (3) importer's substring test changes → `importerLine` + `importerSkipsMethodLine`.

## 2026-12-20 · Milestones share the streak's week rules (069a58dd..88e61949)
- One rule for "in a row": `CookingStreak.week(before:)` = start of the week holding the instant before `week`, not `date(byAdding: -1 week)` — in zones whose clocks skip midnight the week start is 01:00 and "minus a week" lands an hour late, so the streak reset (reviewer counterexample, America/Santiago 6 Sep 2026; confirmed with zoneinfo). Rejected: keep Milestones' own `+1 week` check (the same bug in reverse).

## 2026-12-20 · One empty-state view (2e9b329f)
- Recipes no-results takes the shared `EmptyStateView` look (16 pt gaps not 24, message `adaptiveSecondary` centred with 32 pt sides) rather than a `spacing` parameter: the point of the Smell is one look; both reviewers flagged it, accepted as the unification.
- Plan's day card keeps its header and `.appCard()` outside `EmptyStateView`; `.padding([.horizontal, .bottom], 40)` plus `EmptyStateView`'s own 40 pt top keeps the old all-round 40 pt.

## 2026-12-20 · Simulator boot-out: modelcatalogd + 240 s cap (4c9ec76a..6fccb451)
- `modelcatalogd` (Apple Intelligence model catalogue) is booted out though the app imports with FoundationModels: the
  import asks `SystemLanguageModel` availability and falls back to manual review; the one UI test on the real router
  (`testPastedTextGoesStraightToReview`) accepts either path and passed with it out (dispatches 50567314245, 50570620281).
- `quiet` runs under within.sh (240 s): one `launchctl bootout` hung 18 min in job 156031051308; normal is 78–161 s.
  A cut warns and boots on, since a partly quieted device still tests. Rejected: per-label timeouts (no `timeout` on
  macOS runners; within.sh already kills the whole process group).

## 2026-12-19 · Shopping-line units via canonicalUnit (94887d00..d5c681f2)
- **Smell (10) slice 2** (2026-12-20): `IngredientNormalizer.cleaned` strips every `UnitConversion.unitSynonyms` spelling (most words, then longest first, so "fluid ounces" goes whole). Unit words that are also inside food names (stick, tin, bunch, fetta + plurals) go only straight after a leading amount — the reviewer found "cinnamon stick (inch piece)" folding into ground Cinnamon and "small tin evaporated milk" losing "tin". Rejected: amount-anchored stripping for every unit (bigger behaviour change to plan/kitchen keys). Cost: ~375 replacements per uncached name (was ~140), behind `MemoCache`.
- **Smell (10) slice 1** (2026-12-19): `RecipeShoppingList` kept its own spelling lists for cupboard measures and
  kg/l/lb step-down; now keyed by `UnitConversion.canonicalUnit` tokens, so every synonym (incl. FR/ES/IT/DE/PT/JA/AR)
  counts. Trailing "." retried only when the raw unit isn't a known spelling, since "c. à s." carries dots. Non-unit
  cupboard words (splash, drizzle, sprinkle, to taste) pass through `canonicalUnit` lowercased, so still match.
  Pre-mortem: (1) an old spelling stops matching → reviewer enumerated every old key; (2) step-down unit text changes →
  bulk cases assert unit; (3) "tbsp." lost → parameterised case. `canonicalUnitKey` stays internal (testable).

## 2026-12-19 · One countdown clock (78659836..c9261c9b)
- **Smell (8) one countdown format** (2026-12-19): `DurationFormatter.clock` ("00:12:00") had no app caller — only
  `TimeExtractorTests`; the cooking timers show `CookingTimerBoard.clock` ("12:00"). Keep the shown format, move it into
  `DurationFormatter.clock`, delete the board copy. Every board test case (720, 45, 3900, 0, −3) moves to the formatter
  test, so nothing is weakened. Pre-mortem: (1) strip/control shows a different string → same body, same 5 cases;
  (2) negative left shows "-1:59" → −3 case; (3) hours drop → 3900 "1:05:00" case. Rejected: a new trap for Smell (7) —
  `screen-surfaces-check.py` already fails on a Material in Views/Components (replace-don't-append).

## 2026-12-19 · PreferenceKey (05defd4d..0e9a467e)
- **PreferenceKey** (2026-12-19, 0e9a467e): enum lives in LocalStore.swift (no new file to register); raw values are the old on-disk keys, pinned literally. Retired `recipes.mode`/`today.eatAt`/`appearanceMode` moved from Reset's list to `retiredKeys` (cleared every launch — stronger than Reset-only). `GroceriesMode.modeKey` kept as an alias of `PreferenceKey.groceriesMode`. Rejected: a source trap for literal keys (the `LocalStoreTests` scan already does it).

## 2026-12-19 · Plan match whole names (6f12db12..92655498)
- **Plan match whole names** (2026-12-19, 92655498): `sameFoodKey` folds only an exact `normalizationMap` hit on the cleaned name (or with its last word singular — reviewer + challenger: kitchen "Salmon fillets" vs plan Salmon), never `normalize`'s word fallback (kitchen "Sea salt and vinegar crisps" counted as Salt at home). Accepted: kitchen "Sea salt flakes", "Maldon sea salt", "Mature grated cheddar cheese" now show as to buy against plan Salt / Cheddar Cheese — a visible extra line beats a silently missing one. Left: plan side still runs `normalize` (recipe line "salt and vinegar crisps" → plan Salt) → CHALLENGES.

## 2026-12-19 · Strict food key (48166254..f7670b50)
- **Groceries add check** (2026-12-19, f7670b50): `strictFoodKey` = `sameFoodKey` minus `normalize` — its whole-word fallback folded Dark/Light soy sauce, sea salt crisps→Salt, 00 flour→Flour (parked attempt 954aea8e). Plurals fold only for catalogue names (Carrots ≠ carrot, as the merge always kept them). Synonyms that are their own product (caster/castor sugar, streaky bacon, ground chuck/sirloin) stay apart for adding only; `sameFoodKey` (plan↔kitchen) unchanged. iCloud fold `ShoppingListModel.sameItemKey` stays `nameKey`: the fold keeps the larger quantity, so a food key would silently collapse saved Zucchini + Courgette lines (challenger). Kitchen Quick add left on `nameKey` because its tap toggles by name — a synonym ✓ would add, not remove.

## 2026-12-19 · Kitchen match UK/US (8c99b76b..8ac966fb)
- **Kitchen match UK/US** (2026-12-19, 8ac966fb): fold at the word level inside `KitchenRecipeMatcher.words`, not via `IngredientNormalizer.sameFoodKey` (its `normalize` folds different foods — Smells (11)). One word → one word only (aubergine, courgette, rocket, beetroot, swede, garbanzo); "mince" → "ground beef" skipped (would match every beef); "sweetcorn" → "corn" dropped (reviewer + challenger: kitchen Sweetcorn would meet corn starch/oil/tortillas in 6+ bundled recipes). Pre-mortem: (1) a fold joins different foods → `differentFoodsStayApart`; (2) only one direction folds → tests check both orders + prepared terms; (3) Use soon still misses → `aCatalogueUSNamePairsWithAUKRecipe`.

## 2026-12-19 · Same food key (22c99930..39af5fc3)
- **UK/US names plan↔kitchen** (2026-12-19, 39af5fc3): a match-only key (`IngredientNormalizer.sameFoodKey`) instead of folding names in `normalize`, which would have shown "Zucchini" on a British list (F10). Rejected: singularising every last word (challenger: "Peppers" at home matched black "Pepper", "Cloves" ≠ "Clove") — only synonym keys and the catalogue's own names fold plurals; bare "mince" stays itself (lamb/turkey mince in UK use) though autocomplete still maps it to Ground Beef. Accepted: caster sugar counts as white sugar at home. `ShoppingListManager.addItem` still merges by `nameKey`, so a top-up beside a "Zucchini" line gets its own "Courgette" line (amount right).

## 2026-12-18 · Recovery extract (71b9cdfc..f25df0ab)
- **Recovery extract** (2026-12-18, f25df0ab): moving recovery to another file meant Swift's file-scoped `private` no longer reached it. Rejected: plain internal setters on `isStoreLoaded`/`loadError` (any app file could mark the store open and skip `ensureStoreIsReady`; challenger). Chosen: keep `private(set)` and route every write through `recordStoreOpen(_:error:)`. `loadStores` became an internal `let` (read-only), `syncRequested` `private(set)`.

## 2026-12-18 · CI widget strip (91bdca61..835bfa8a)
- **CI widget strip** (2026-12-18, 835bfa8a): widget renderers have no launchd label, so instead of booting more services out, the widgets are removed from the cached device's IconState.plist before each boot. Rejected: killing SpringBoard (app launch needs it), pluginkit-disabling extensions (unverified in the sim runtime). Stripping per job, not in the cached image, so a bad edit never gets saved; write is atomic so a failed dump can't leave an empty layout. Tests use a hand-made plist, so the run's "Widgets stripped: N" notice is the real check of the format (iOS 27: keys buttonBar, iconLists, today, ignored…).

## 2026-12-18 · Photos in external storage (c028b22c..e0ac3ceb)
- **Photos in external storage** (2026-12-18): recovery *moves* the support folder (same suffix as the main copy), not
  copies it — the fresh store must not share a photo folder with the set-aside one, and renaming both back is the
  rescue path the test runs. Upgrade path not tested separately: current model is v17, so nothing migrates until v18.
  Pre-mortem: (1) folder name wrong → `largePhotoIsKeptOutsideTheDatabase` pins `.RecipeModel_SUPPORT/_EXTERNAL_DATA`;
  (2) copy opens without photos → backup test opens the copy with the live store deleted; (3) fresh store loses or
  shares photos → recovery test checks the fresh store has no rows and the rescued copy has the bytes.
- Review fix: a failed photo-folder copy is logged and the database copy kept (it used to delete the whole copy).

## 2026-12-18 · Kaizen (b) corpus snapshot (agent/kaizen-aisle-snapshot-v2)
- **Kaizen (b) aisle snapshot** (2026-12-18; 13:55 rework 82e168cd after reviewer + challenger both found the raw
  name isn't what "Add to Groceries" files): each line = seed name, `RecipeShoppingList.item` buy name, its aisle, and
  the raw `Ingredient.name` aisle (`addIngredients(from:)` path), both via `normalizedCategory(nil, for:)` like
  `addItem`. Accepted: a parser-driven `recipes_seed.json` rewrite also changes the TSV (challenger #3) — the diff is
  reviewable and seed edits are rare. `.gitattributes` `*.tsv text eol=lf` (CRLF would read as one line). Rejected:
  a Python generator (drifts from Swift). Earlier text: snapshot = distinct lower-cased ingredient *names* of recipes_seed.json
  (what the shopping list classifies), not the full lines; TSV, not JSON, so a move is a one-line git diff. On a diff the
  test rewrites the TSV (local convenience, like `committedCatalogMatchesGenerator`) and prints only the changed lines
  between markers, so CI logs stay short. Rejected: Python re-implementation of the classifier (would drift).
  **Pre-mortem:** (1) the file path doesn't resolve on the simulator → `#require` seed + count > 1,000 fails loudly;
  (2) a diff isn't caught → planted wrong line on `agent/kaizen-aisle-snapshot-red` must go red; (3) the test is
  order-sensitive (Set) → lines sorted, helper tests pin sort + pairing.

## 2026-12-18 · Recovery keeps sync (agent/recovery-keeps-sync)
- **Recovery keeps sync** (2026-12-18): evidence (deductive) — `loadStore()` → `.openWithoutSync` → `retryWithoutSync`
  sets `cloudKitContainerOptions = nil`, then the local open fails → `attemptStoreRecovery` reused that description, so
  the fresh store opened unmirrored and `isSyncing` stayed false until relaunch. Fix re-applies the launch switch
  (`syncRequested`, set in `configureStore`) to the fresh open only; the healthy-store `retryWithoutSync` path is
  unchanged. CloudKit can't run in the unsigned test host, so a `loadStores` seam lets a `FakeMirror` open the file
  as-is (works) or refuse (refuses). Rejected: a pure-function-only test (wouldn't prove `attemptStoreRecovery` uses it).
  **Pre-mortem:** (1) fresh open with mirror fails in production → library stuck closed: caught by `.refuses` case
  (falls back to local). (2) fix re-attaches the mirror for a healthy store the mirror refused → `retryWithoutSync`
  path untouched, `failedOpenTakesTheSafestNextStep` + sync-on matrix. (3) sync off still recovers locally →
  `syncOffUnreadableStoreStartsFreshWithoutTheMirror` (`opensWithMirror == [false, false]`, `!isSyncing`; reviewer 1).

## 2026-12-18 · Kaizen (d) slice 3 recovery matrix (agent/kaizen-recovery-matrix)
- **Recovery matrix** (2026-12-18): the sync/account dimension is tested through the pure `StoreOpenFallback` decision
  (locked → wait for unlock; sync attached → open without sync; else move aside `.corrupt-<time>` and start fresh) because
  CI has no iCloud account; sync-on cells still run the real `loadStore()` path. Account yes/no cells dropped from the doc
  (not reachable without CloudKit). Known gap (challenger premortem, next item): sync on × unlocked × corrupt store —
  `retryWithoutSync` clears the mirror before recovery's fresh store opens, so the fresh library pulls nothing from iCloud
  until relaunch.

## 2026-12-18 · Kaizen (d) slice 2 committed v17 store (agent/kaizen-store-fixture)
- **v17 store fixture** (2026-12-18): the store was written by the test itself on CI (no Mac here), then the write branch was
  deleted and the files pinned by SHA-256 — challenger: a write-if-missing branch lets an agent delete + regenerate after an
  in-place model edit, and the bundled v17 `.mom` would agree. Failure messages say "never rewrite Fixtures/CoreData".
  Fixed from review: recovery copy (`.corrupt-*`) check, app read path (`fetchRecipes`), a save after upgrade (read-only
  store), renames via `renamingIdentifier`, attribute types, sparse row's object values nil, manifest ↔ v17 check, metadata
  read on a temp copy, store closed before cleanup. Accepted (→ CHALLENGES on landing): fixture is DELETE-journal, not WAL;
  no CloudKit mirror tables; 1 history transaction; external binary storage not exercised (`_EXTERNAL_DATA` folder is also
  not copied by StoreBackup/recovery — Inbox candidate); every Boolean is true; sparse scalars unchecked; protects only once
  model 18 exists (today v17 opens v17).
  Red plant: adding an attribute to v17 in place kept every row (Core Data migrates via the store's Z_MODELCACHE), so
  only the metadata/manifest check goes red — that check is the in-place-edit alarm; the row checks guard real loss.

## 2026-12-18 · Kaizen (d) slice 1 backup golden contract (4ef580cb..1a584807)
- **Backup golden contract** (2026-12-18): goldens are hand-written dated JSON (`Fixtures/Backup/golden-<date>`),
  compared as JSON objects (minus `exportedAt`), not bytes — bytes would need a red bootstrap run on flaky CI hosts and
  fail on formatting. Restore runs on an in-memory `PersistenceController` with every Core Data store, then a second set
  of managers on a fresh `LocalStore` exports (store alone, no blob fallback) — reviewer + challenger both found the
  first draft only exercised in-memory fakes. Every golden must survive restore (subset); only the newest must match
  exactly and name every stored property (Mirror — catches new optional fields, which encode as nothing). Values differ
  from decode fallbacks (`isSampleRecipe` true, `isCompleted` ≠ `isChecked`, recurring plan). Badge display fields are
  the `BadgeType` catalog's (the store keeps only id + date). Accepted: one item per store (order not in the contract);
  NSNumber equates true/1; `mergeRecipes` touches `BadgeManager.shared` (production code). **Pre-mortem:** (1) a field
  renamed/dropped → exact + Mirror tests; (2) a `try?` decode silently defaulting → non-default golden values; (3) a
  Core Data mapping drops a field → restore → relaunch → export test.
  Found on the first green host: kitchen items' legacy aisle "Condiments & Sauces" is renamed "Sauces & Condiments"
  on load (`CategoryClassifier` alias, intended) — the golden holds the current name.

## 2026-12-18 · Kaizen (c) churn alarm (0b9410cb..8d8afe06)
- **Kaizen (c) churn alarm** (2026-12-18): push-time gate in Script tests instead of the spec's nightly → Inbox line —
  an Inbox line lands after the 3rd fix and waits for a reader; the gate stops the untested 3rd fix on its branch. Gate
  fires only when the branch's own `fix(<scope>)` brings main+branch to ≥3 in 7 days **and** the branch touches no test
  file (RecipeFinderTests/, RecipeFinderUITests/, `test_*.py`): main had 15 hot scopes on 2026-12-18 (import 17, cook 16,
  plan 16 …; review-fix commits inside items), so "hot" alone would block nearly every branch. Hot scopes on main print as
  one warning (annotation cap 10/step). Shallow fetch 9 days (full history is large), 60 if the fork is older; still no
  merge base → warning, pass. Review fixes (reviewer + challenger, verified): main counted at `origin/main` not the fork
  and with merged lanes (`--no-merges`, not `--first-parent`); branch = its first-parent line (so `agent/batch` isn't
  double-gated); an app fix needs a Swift test, not any `test_*.py`; `ci` warns only (workflow fixes are proven by run
  ids; 11 `fix(ci)` this week); `git diff -z`; `main()` tested on a temp repo. Not fixed → CHALLENGES: fixes touching
  only files outside Script tests' paths filter (plist, xcdatamodeld) skip the gate; rebased commits get new dates.

## 2026-12-18 · Badge reveal waits for every open sheet (b4424c4d)
  **Pre-mortem:** (1) false fail on a fix branch that does have tests → `test_third_fix_with_a_test_passes`; (2) gate
  never fires because CI history is shallow → first CI run prints the main warning (proves 7 days of history arrived);
  (3) `$GITHUB_SHA` fetch refused → step fails red on the first run, visible.
- reuse `isAnySheetUp()` (UIKit presented-controller walk) + `waitUntilClear` rather than adding Quick add to `isHeld` — every tab has its own sheets, naming them one by one keeps missing some. Gate is per run of celebrations (`task(id: pending != nil)`) so a queued badge still swaps in under the open cover (.id(badge) fix kept). Cost: reveal shows ≥600 ms after it's due (2 looks × 300 ms). **Pre-mortem:** (1) reveal never shows (cleared stuck false) → `revealWaitsUntilNothingElseIsPresented` + UI tests that dismiss a badge after cooking; (2) badge still drops Quick add → shard 2 `testEmptyGroceriesOffersAddItems` on a dispatch; (3) queued second badge lost → unchanged swap path, `BadgeShelf` queue tests.

## 2026-12-18 · CI: stop the simulator after a failed test step (e9cee780)
- Kill by pid from one `ps` listing, not `pkill -f` ×3 (hung past the 1-min cap at load 335, 50226344715 attempt 2)
  nor `simctl shutdown` (polite shutdown can take minutes on a wedged host). Ancestors are spared because any shell
  whose command line holds `RuntimeRoot/` or the UDID would match. The step is a probe as well as a fix (challenger:
  one sample, and shard 2 failed with a live sim yet finished fast — so it targets *cut* runs); its before/after
  notices are the evidence. Job caps +1 (41/49) so the log upload keeps its minute of slack. Rejected: putting the
  step after Keep logs (the upload itself took 2m44s on the busy host).

## 2026-12-17 · CI sim seed for a new runner image (d4f15ed7..a49e0bb8)
- xcode-27 runners are moving to Xcode 27.3 (27C47, new device UDID 60A4A74A…); 49 of 50 jobs since 12-16 18:00 ran
  27B52 and restored `simulator-27B52-24A434-D8FA6D74…-v1`, the one 27C47 job (154023602523) missed and hung in
  bootstatus >600 s. main saved the simulator only when its gate ran tests, which it skips for already-tested commits,
  so no 27C47 key would ever be saved. Seeding runs after `Save build cache` in its own `continue-on-error` step (both
  reviewers: inside prepare's 22-min step a hung seed plus a cold build turned main red and lost the build cache);
  main's job cap is 40 min. Uncached boots run bootstatus before booting services out — a hypothesis
  (challenger); with it a forced miss (49985581234) was ready in 381 s and a real 27C47 miss (49990264451) in 427 s
  (bootstatus 64 s, was >600). An uncached device boots after Build: beside a first boot the 27C47 build took 865 s vs
  119 s with none (main 49987003102). Rejected: pinning 27B52 in select-xcode (the
  UDID differs per image, so the key misses anyway, and it breaks when the image drops 27B52). Open: seeding needs
  main's own job to land on a 27C47 runner; until then 27C47 shards cold-boot (now expected to finish).

## 2026-12-17 · F4 collection row ⋯ (f2707990..69e6f6da)
- **F4 collection row ⋯** (2026-12-17, landed 69e6f6da): ⋯ laid over the `RecipeLink` (`.overlay(alignment: .trailing)`), not inside
  `RecipeRow`'s label — a Menu inside a NavigationLink label can lose its tap to the link. `RecipeRow.trailingReserve`
  (32 pt = 44 − card padding 12) keeps the heart/text clear of it; other RecipeRow users unchanged (default 0). Long-press
  + VoiceOver action kept. Picker cells get `collectionPicker.recipe` (test hook). Red by construction
  (`collection.recipe.more` absent on main) — no `-red` dispatch while CI is congested (5+ macOS jobs queued 04:3x).
  Pre-mortem: (1) ⋯ under 44 pt → `assertHitTarget`; (2) tap opens the recipe instead of the menu → test waits for
  Remove from Collection; (3) remove leaves a blank row → `.disappears(more)` + `.appears("No Recipes Yet")`.

## 2026-12-17 · F4 collections ⋯ (c8737bb4..98126fdc)
- the ⋯ goes in the collection screen's toolbar (Recipe page's
  `ellipsis.circle` pattern), not on each grid card — a ⋯ on a 2-column card competes with the name and the card is
  one big NavigationLink. Long-press on the card kept. One `deleteCollectionAlert` serves both so the copy can't drift;
  delete from the screen dismisses it (`currentCollection` would otherwise fall back to the stale copy). Red by
  construction (`collection.more` doesn't exist on main) — no `-red` dispatch, saves 5 macOS jobs while another lane
  runs. Pre-mortem: (1) ⋯ under 44 pt in the toolbar HStack → `assertHitTarget`; (2) rename leaves the ⋯/title on the
  old name → test checks the title and `More for <new>`; (3) delete leaves a blank/stale screen or the card stays →
  `.disappears(more)` + card gone check. Screenshot: no capture shows a collection's screen — none to look at.
  Nav bar items measure 36 pt tall (49952660316) and a tap 3 pt above missed (49960229453): the test holds the ⋯ to
  44 pt wide only; the height is an app-wide bar question (BACKLOG Inbox).

## 2026-12-16 · CI prepare time limits (99a87f5c..849b4c22)
- evidence — Build & Test 49911258351 prepare 21:38:52→22:10:48 (32 min) and
  49911250300 prepare 22:15:10→22:43:36 (28 min), both killed at the 30-min job cap with logs lost (jobs API 404
  BlobNotFound), so the stalled stage is unknown. Fix: step `timeout-minutes` on the prepare call (composite inner steps
  can't take one; screenshots.yml:59 precedent) fails the step, so the log and `Keep logs if it fails` survive;
  within.sh names the stage. Stage limits ≥1.4× the slowest measured (cached boot 403–419 s, cold build 8m41s).
  Rejected: guessing the cause and changing boot/cache logic blind; raising the job cap. **Pre-mortem:** (1) a limit
  cuts a slow-but-healthy stage → limits ≥1.4× measured, the stage name and seconds print every run so a near-miss shows;
  (2) within.sh leaves a hung child alive → `test_hung_pipeline_child_is_stopped_too`; (3) the bash -c loses `$SIM`/
  `$COVERAGE` → both are exported env (GITHUB_ENV / step env); the branch's own Build & Test run proves it.

## 2026-12-17 · Swipes slice 3: Plan ⋯ menus (097bb242..194d07c5)
- Week's dinner card and meal rows and Month's planned-meal rows get the same
  `RowMenuButton` ⋯ as Groceries, holding the long-press menu (`PlanDay.actions` / Repeat + reminders); long-press
  and swipe kept. Month's trash became the ⋯ with Take off as its last item (challenger: card + bin + ⋯ + bell + handle left 75 pt of text on a 375 pt phone, Screen rule 3). Pre-mortem: (1) ⋯ inside the row's open Button
  would open the recipe instead → ⋯ sits beside the Button, `testPlannedDinnerMenuWithoutALongPress` taps it and
  expects the menu; (2) ⋯ under 44 pt or unnamed → `assertHitTarget` + "More for" label check; (3) a past (cooked)
  day shows an empty ⋯ → hidden when `PlanDay.actions` is empty; screenshot 70-plan-week looked at.
  Supersedes 2026-12-07 "⋯ gone" on Plan's week (PlanDayView): SHIP_BAR F4 (owner 2026-12-13) needs a visible twin for
  every long-press action.

## 2026-12-16 · Swipes slice 2: row ⋯ menus (5978444f..5e8ebf38)
- one `RowMenuButton` for the three row ⋯ (DRY; Pantry alerts' copy was
  already 44 pt, Kitchen/Groceries were 18 × 36). Hit area grows by negative padding (−4 vertical and leading, −8 trailing):
  row height unchanged, names give up 14 pt (18 → 32 layout); only 4 pt leading because In kitchen's tag already takes 8 of
  the 12 pt gap (challenger); Pantry alerts opts out (`bleedsIntoPadding: false`) — its ⋯ sits at the
  card edge with no padding to bleed into. Menu Pin uses outline `pin`/`pin.slash` (menus use outline glyphs; the swipe
  keeps its filled ones). **Pre-mortem:** (1) Pin missing from menu → UI test taps "Pin" then expects "Unpin"; (2) hit
  area still < 44 or label missing → `assertHitTarget` on To buy and At home ⋯; (3) ⋯ hit area steals taps from the
  + stepper → 4 pt bleed into a 12 pt gap leaves 8 pt; F8 audit (`.hitRegion`) on Groceries.

## 2026-12-16 · Your diet: FSA allergen table (7bf0eb31..3c19ecdb)
- Your diet's last "done when" gap was "allergen table tested against FSA's list
  with ≥200 ingredient cases" (had ~85). New `FSAAllergenTableTests` (306 lines, all 14 allergens, FSA "found in"
  examples + our conservative additions). Cases pre-checked with a Python port of `allergens(in:)` (verified against
  every existing case): misses were all sulphites → added pickled, prune, dried fig/mango/cranberry/cherry/apple/pear/
  peach/pineapple/banana/blueberry, "dried mixed fruit", sausage/sausagemeat/chipolata (FSA "meat products such as
  sausages"); sausagemeat + chipolata also gluten (rusk). Over-flagging (amchur "dried mango powder", vegan sausages,
  sun-dried cherry tomatoes) accepted — safe direction per the matcher's policy. Rejected: chorizo/salami/burger
  (cured meats use nitrites; "burger buns" would flag). Pre-mortem: (1) a line that should match doesn't → per-line
  test; (2) a new term hides fresh fruit → `freshIsNotSulphites`; (3) a new term breaks an exact allergen-list test →
  grep found only `RecipeDietNoticeTests:31,47`, unaffected.

## 2026-12-16 · F4 visible remove (38460aed..f461b0f7)
- Stores delete and Use soon's tracked/low-stock remove were swipe-only (GroceryStoreViews.swift:131, PantryAlertsSectionContent.swift:28-37). Twins: a trash button per store row that asks first (challenger B1, verified ShoppingListManager.swift:273: delete also forgets item picks + learned aisle order, and a tap is easier to make by mistake than a swipe; the swipe stays direct as before); a ⋯ menu (Use-by date, Remove) on Use soon rows, KitchenItemRow's ⋯ look. Past rows keep their Used it / Still good / Bin it answers (already visible). Swipes kept. **Pre-mortem:** (1) the row's two buttons in a Form row both fire on one tap → plain styles + UI test taps rename (existing) and delete separately; (2) the ⋯ steals the row's use-by tap → screenshot 65 still opens via `useBy.row`; (3) layout overflows at AX sizes → At home isn't in the F8 audit; look at 47-kitchen-at-home.

## 2026-12-16 · Kaizen (a) trap grep + pbxproj gate (6de16707..a6de0070)
- One Python script on ubuntu (Script tests, ~10 s), not a SwiftLint dependency (guardrail: no new third-party
dependency) and not a Swift test (needs macOS minutes). Traps live only in `tools/source-traps.json`, each with a
planted `example` the unit test proves is caught. Baseline is counted per file (`×N`) — a whole-file excuse let new
violations in (challenger); a lower count or empty line fails so it only shrinks. Untracked files are listed too, so a
local run before `git add` catches an unregistered file. A small Swift lexer (nested comments, raw/multi-line strings,
interpolation as code) instead of plain grep — a regex in `RecipeTextCleanup` contains `print(`. `print` is banned in
app code only (tests print diagnostics). `expect-keypath` flags only a key-path call that *is* the whole expectation
(`#expect(xs.allSatisfy(\.y))`); `xs.map(\.y) == …` compiles and is common. Rejected: matching pbxproj by full path
(group-relative path resolution; file names are unique per target today). **Pre-mortem:** (1) false positive on valid
code blocks every push → whole repo passes + escaped/raw/interpolated string tests; (2) a regex silently stops matching
→ every trap's `example` test; (3) workflow doesn't run on Swift pushes → trigger paths + red run 49899775419.

## 2026-12-16 · Calmer cooking motion (19787efe..f29374b5)
- steps keyed by `.id(currentIndex)` in a ZStack so old/new overlap while they
fade (a VStack would stack both for 0.45 s). Removal fades only — SwiftUI removes a view with the transition it last
rendered, so a direction-aware removal slides the wrong way after Back. Curve is an enum, not a stored `Animation`,
so tests don't rely on `Animation ==`. Kept out: the "Get ready" step 0 (own item). **Pre-mortem:** (1) both steps'
ids exist mid-fade and a UI query hits the old one → UI dispatch of the cooking UI tests; (2) iPad centred step jumps
because layoutPriority moved to the ZStack → Screenshots `appstore-5-cooking` + iPad cooking shot looked at;
(3) Reduce Motion still slides → `reduceMotionCrossFades` test. Review (reviewer + challenger): fixed a fading step's timer button keying the new step (key/name now passed in); `appSpring` reads `AppTheme.springResponse` so the slower-than test can fail. Accepted: unit tests can't see the view wiring (`.id`/transition) — screenshots + UI run are the check; VoiceOver focus on the step text resets on a Siri next-step.

## 2026-12-16 · Owner #46 picture-less built-ins on old installs (b0dc03dd..cdb7c59f)
- edits recorded explicitly on the editor's save (`saveEdit`), not
inferred from text — a pre-9 Nov seed matches no shipped version. Recorded in LocalStore, not Core Data (model change
needs the owner). Cost: an edit made on another device (iCloud) or restored from a backup isn't in this device's set,
so that copy hides here until opened from Settings › Recipes without pictures and edited/added — reachable, never
deleted. Same for a picture-less built-in edited before this build (no record exists to migrate; owner's #46 spec
accepts it). Amount estimates/source refresh (`applyRefresh`) also go through `saveEdit` (reviewer). Not dairy-free: the bundle is tagged Vegetarian/Vegan only (`shippedCollectionIsDietTagged`, allergen rule);
vegan already rules dairy out. Jackfruit fixed in `DietaryInference` + curated name, not by hand-editing the seed
(the generator drift test would revert it). History regenerated on a full clone: +2 jackfruit versions, +12
never-shipped breakfast versions (harmless: more versions to match). Privacy: the id list is app bookkeeping like
the seed/refresh flags (no new user data; the edits themselves are 4.1 recipes); Reset clears it (`rf.` key).
**Pre-mortem:** (1) a cook's edited built-in vanishes → `copySavedFromTheEditorStaysVisible`,
`savingABuiltInFromTheEditorShowsItAndSurvivesARelaunch`; (2) a meat dish turns Vegan from a quote → 
`apostropheKeepsTheMeatWord`, `quotedStandInWithRealMeatIsNotVegetarian`, catalog meat-word scan; (3) Settings list
wrong after Reset → `resetForgetsEditedBuiltIns`, `freshLibraryListsEveryPicturelessBuiltInInSettings`.
- Reviewers: `DietaryInference` qualifier is "vegan" only ("vegetarian parmesan" can hold rennet/milk); quoted title words count as stand-ins only when the title names one (jackfruit, tofu…), so “Beef” Wellington keeps its beef. Privacy: both reviewers found no PrivacyPolicyView sentence made untrue (bookkeeping ids, on device, not in backups, Reset clears).

## 2026-12-16 · F8 tab audit at AX XXXL (661fe565..fc727429)
- Apple's own `performAccessibilityAudit` (`.hitRegion`, `.textClipped`, `.dynamicType`) instead of a hand-written
  frame walk: same checks as Accessibility Inspector, no thresholds of ours to get wrong. XXXL only (clipping is worst
  there; hit regions don't shrink with text). Contrast skipped as in the existing audits (frosted cards).
- `AppSearchField` at AX sizes uses `TextField(prompt:, axis: .vertical)`, not an overlay placeholder `Text`: the
  overlay read as clipped (staticText, 269×181 pt) at every size, line limit and width tried (7 attempts, dispatches
  49772118801..49798121941). Default size keeps the one-line overlay (owner 2026-11-23: cursor beside a wrapped
  placeholder). A vertical field types a newline on Return: `takingReturn` strips a trailing one and submits; an inner
  one (paste) becomes a space and does not submit (reviewer: Groceries added "eggsmilk"). Rejected: filtering the
  element out of the audit (kept as last resort, not needed).

## 2026-12-16 · Workflow `.p8` cleanup on failure (5546a92b..52ea8c8f)
- `trap 'rm -f "$KEY_PATH"' EXIT` set before the key is written, not an `rm` at the end of the step (skipped when an
  earlier command fails) and not a separate `if: always()` step (the key path lives only in that step's shell).
- Mistake-proofed with `tools/workflow-key-cleanup-check.py` in Script tests rather than a lesson. It counts every
  `AuthKey_*.p8` line under `jobs:` and fails if its line-based parser saw fewer (challenger: a parser that finds
  nothing must not pass). Kept despite low threat on ephemeral hosted runners (challenger note): it's 10 s of CI and
  covers a future self-hosted runner. `if: ${{ always() }}` / `success() || failure()` cleanup steps are rejected —
  fails safe; widen the regex if a workflow needs them.

## 2026-12-16 · Empty-library UI test (F11, 38558790..6ff24cc0)
- **`-ui-empty-library`** hides the library in `RecipeStore.loadRecipes`/`refresh()` (DEBUG) instead of deleting it — UI
  tests share one simulator per shard and later tests/screenshots need the bundled recipes (shard 4 ran 1 more test
  after it, green). Checked side effects of an empty `recipes`: `followRecipeNames` returns early on an empty name map;
  `tidyPastPlans` removes only plans whose recipe is found. Red proof = test-only branch (no hook) fails at :485.

## 2026-12-15 · Empty collection picker (F11 slice 3, 0b6003a2)
- **F11 slice 3** (`agent/collection-picker-add-recipe`): `CollectionDetailView` is pushed inside Recipes' Filters sheet
  (FilterSheet.swift:75), so posting `.openAddRecipe` straight away would be dropped by SwiftUI and leave ContentView's
  `addRecipeBusy` stuck true (badges held). Chosen: picker onDismiss → `\.openAddRecipe` env action, which Filters
  overrides to close itself and call `onAddRecipe` in its onDismiss. Rejected: own `ImportView` from the collection
  (slice 2 reviewer: loses the badge hold). Accepted: the new recipe isn't auto-added to the collection; the cook lands
  on Recipes. **Pre-mortem:** (1) button missing → `onAddRecipe` required, `EmptyAction(libraryIsEmpty:)` tests;
  (2) add sheet never opens (dropped mid-dismissal) → both hops run in onDismiss; no UI test reaches an empty library
  (accepted, same as slice 2); (3) "No results" offers add when library has recipes → `…ClearSearchWhenTheSearchEmptiedIt`.

## 2026-12-15 · Empty recipe pickers (F11 slice 2, 8cc629f0)
- **F11 slice 2 (empty recipe pickers):** Plan's picker routes Add a recipe through ContentView's `openAddRecipe` (`.openAddRecipe` posted from the picker sheet's `onDismiss`) instead of presenting its own `ImportView`: ContentView's `addRecipeBusy` holds a first-import badge until the add sheet has closed (reviewer; ContentView.swift:27-29, 189-196). Smart collection empty state → "Back to collections" (dismiss), not Add a recipe: the grid hides empty smart collections, so the state is reached only when the last match leaves while open, and a new recipe can never fill Highly Rated / Recently Cooked (challenger). `onAddRecipe` required so the button can't silently vanish. **Pre-mortem:** (1) wrong action → `RecipePicker.EmptyAction` tests; (2) add sheet switches tab → `.openAddRecipe` maps to no tab (AppNavigationTests); (3) add sheet dropped mid-dismissal → posted from `onDismiss`; no automated catch (no launch arg empties the library).

## 2026-12-15 · Groceries empty → Add items (F11 slice 1, 25020232)
- **Groceries empty → Add items** (F11): button opens the existing Quick add sheet (same as More › Quick add, like At home's empty "Add ingredient" mirrors its menu) rather than focusing the header field — a focus-only button would duplicate the visible field. **Pre-mortem:** (1) button shows but sheet doesn't open → UI test `assertVisibleChange` on "Quick add"; (2) picked item not on the list (F2) → test asserts "Apples" row; (3) plan card replaces the empty message so no button → test taps Not now first; plan card has its own Add button anyway; Quick add stays in the menu while the plan card shows (2 reviewers 2026-12-15).

## 2026-12-15 · Import times still short (Inbox 🟡, 65151cd8)
- **Import times still short** (`agent/import-times-short`): `nextLabel` also takes a label word + its number with no
  colon ("Serves 4", OCR "Cook 30"); "Rest"/"Active" need "time" (alone they are a step, as glued); `lineEnd` takes
  `|•·`; `rangeEndLabels` takes section headings (Ingredients, Method…), so "2 hrsIngredients" → 120 and an unknown
  glued word ("2 hrsChilling") still keeps the hour; `trailingMinutes` refuses a digit glued to a minute word.
  Rejected: any lowercase→capital glue as an end (turns "2 hrsChilling" into a range). Not changed: "1 hour - 10
  minutes Active time: 5" → 70 — `unitRangeMinutes` adds a high-to-low pair everywhere ("25 min - 15 min" → 40); the
  text names no reading that is clearly right. **Pre-mortem:** (1) a step "Cook 2 trays"/"Serves 4 with rice" after a
  range now ends it → capitalised whole words only after review (reviewer: "cooking 2 batches" ended a range), rows "serving suggestion", "cooking 2 batches"; (2) lookbehind not
  ICU-bounded → whole suite fails at regex build (CI); (3) "1hr30min" loses its glued minutes → row 90.

## 2026-12-15 · Siri What's for Dinner reads the live title (builder)
- Read-only lookup by id in the intent, not `followRecipeNames` from a background launch: that would rewrite/sync plan rows and could relink by title before iCloud finished (2026-12-09 reviewers). Falls back to the plan's title when the recipe is gone, blank or the store isn't open. Accepted: plan list itself may be stale while suspended (pre-existing); both titles blank → "Nothing is planned". When Recently deleted lands, skip binned recipes here.

## 2026-12-15 · Discover follows today's plans (Inbox 🟡 Today refresh, e4ae5975)
- **Discover watches today's plans** (`agent/discover-watches-plan`): watch `mealPlanning.mealPlans(for: today)` (Hashable
  `[MealPlanModel]`, read via Observation through the protocol existential), not `plannedRecipeIDs` — ids miss a
  cooked tick or a swap to a recipe already planned elsewhere. The hook recomputes `TonightDinner.toCook` only, no
  `propagateRecurring` (reviewer: mid-import it could rebuild a weekly copy taken off elsewhere; Series.swift:60). Rejected: a manager callback/notification (new API for
  one view). *Unconfirmed*: no test can deliver an iCloud import into a live Discover (same class as #36/#37).
  **Pre-mortem:** (1) loop → hook doesn't write plans; (2) Observation not tracked
  through `any MealPlanningManaging` → same pattern as ContentView:347 `plannedRecipeIDs`; (3) tonight line flickers
  on unrelated plan edits → value only changes when today's plans change.

## 2026-12-15 · Recipes empty state Show all icon (Inbox 🟡, 15c31eef)
- **Show all icon** (`agent/empty-state-show-all`): icon is a `RecipeEmptyStateView.clearActionIcon` parameter (default
  ✕ for Clear Search, which does clear); Fits you's Show all passes `eye` (reveals). Tip: `HStack(alignment: .center)`
  so the one-line text sits mid-card beside the 44 pt dismiss. Pre-mortem: (1) init order breaks a caller → CI build;
  (2) eye reads wrong → shot 77 look; (3) multi-line tip at XXXL loses top alignment → acceptable, icon centres too.

## 2026-12-15 · Food preferences in screenshots (Inbox 🟡, eaa8dd0f..63041034)
- **Food preferences in screenshots** (`agent/food-prefs-screenshots`): seed via a DEBUG launch arg folded into the
existing UI-test reset (one tested function `prepareForUITesting`, not a second write in App.init). Only milk avoided:
the commonest clash in the bundle, gives both shots. Discover's chip is already shot (49c) — not repeated; the empty
state's Show all is shot via a search the filter hides (77). Privacy 4.2: "used to choose suggestions"
was untrue since Diet B (Recipes list filter + card/page marks) → reworded, open-ended. **Pre-mortem:** (1) seed
leaks into later UI tests → every other launch clears it (unit test `…WithoutTheArgumentStartsWithNone`); (2) chip's
✕ not tappable by id → coordinate fallback + `assertVisibleChange` fails visibly; (3) wording still untrue → two
reviewers grep every `foodPreferences` reader.
- Test rewrite (both reviewers): cards carry no mark while Fits you is on, so "no Has milk" couldn't fail; a named milk recipe hidden → Show all → marked proves the filter.

## 2026-12-15 · Plan deck past midnight (Inbox 🟡, 9444b453..28454de4)
- drop past nights inside the deck (pure, tested) rather than reopen the deck — picks and
  passes made before midnight stay; the counter keeps the original night count ("3 of 4"), so it reads honestly that
  nights were skipped. Also guarded inside Plan it, since a suspended app may not have had the day-change notice yet.
  **F10 `Text("\(Int)")` sites closed with no change** (deductive): the app target ships no `.lproj`/`.xcstrings`
  (`knownRegions` en, Base), so `Locale.current` resolves to `en_<region>` — Latin digits; the six values are counts
  < 1000, so no grouping separator appears. **Pre-mortem:** (1) notice not delivered while suspended → guard in
  Plan it + scene active; (2) every night over leaves an empty finished card → `everyNightOverFinishesTheDeck`;
  (3) dropping loses a pick → `picksMadeBeforeMidnightAreKept`. View wiring has no test (unconfirmed on device).
- Review round 1 (reviewer + challenger agreed): the old card flew off as if planned while nothing saved → `send` fades a night that ended and acts on nothing; closing copy "It's a new day" only when every night ended (round 2: not when nights remain).

## 2026-12-15 · Thousands comma and count before a pack (Inbox 🐞, 1d4f0def..9a0a4345)
- `IngredientLineParser.joiningThousands`: 1–3 digits (not 0) + 3-digit comma groups = thousands ("1,250 g" → 1250);
  one group before a kg/l/lb spelling in `UnitConversion.unitSynonyms` stays a decimal comma ("1,500 kg", "1,500
  litros" = 1.5), "0,250" stays 0.25. Used by the line parser and `RecipeWizardBuilder.parseAmount(_:unit:)`.
  Rejected: device-locale decimal separator (a pasted UK recipe on a German phone must read the same).
- A whole count 1–99 before "<size><unit> <pack word>" is the multipack rule without the "x": "2 400g tins" → 800 g
  "tins …", "1 400ml can" → 400 ml. Rejected (first fix, challenger): stopping the artifact hop for any number before
  a pack — "800.0 400g can" became 800 cans and "1 400ml can" lost its 400 ml (nutrition, conversion). Accepted gap:
  a decimal count ("2.4 400g tins") still hops, indistinguishable from a scaled artifact.
- **Pre-mortem:** (1) European "1,500 kg" → `thousandsComma`; (2) scrape artifacts "5 900g", "800.0 400g can" still
  hop → `countBeforePackSize`; (3) amount field ignores its unit → `typedThousandsComma` row cases.

## 2026-12-15 · Quantities without grouping on every device (Inbox 🐞 F10, b4f8bdc0..0a288018)
- `FractionFormatter.format` uses a fixed en_GB locale + `.grouping(.never)`, not a device-locale seam — the editor
  parses this text back (`IngredientLineText.editorLine`, `RecipeWizardBuilder.item(for:)`), so a grouping comma
  ("1,250.3" → parser's decimal-comma rule) lost the amount on an edited row. Locale spelled inline: the share
  extension builds RecipeFormatters.swift without BritishDate.swift. Known gap: on the en_US CI simulator a deleted
  `.locale(...)` isn't caught (en_DE's "1250,3" still parses back). **Pre-mortem:** (1) 1250.3 g re-saved wrong →
  `editPrefillRoundTrips`; (2) grouping/locale digits → `decimalAmountDigits`; (3) fraction glyphs regress →
  `thirdsStayThirds`.

## 2026-12-15 · Stores rename says a store changed elsewhere (Inbox 🟡, 410694ae..71b5b8f3)
- `renameStore` returns `StoreRenameResult` (renamed/blankName/
  nameTaken/storeGone) instead of Bool, message from `failureMessage` (pure, tested) — the view had to guess the reason
  from the text. Rejected: re-check `stores.contains` in the view (logic in Presentation). **Pre-mortem:** (1) gone
  store still says "already have" → `renameGoneStoreSaysGone`; (2) blank/taken swapped → `renameBlankOrTakenSaysWhy`;
  (3) rename succeeds but an alert shows → `renamedHasNoMessage`.
  Copy covers delete *and* rename on another device (both make the old name vanish; challenger).

## 2026-12-15 · Import keeps a "2 x" multipack count (Inbox 🐞, 82e9bace..26c5ce9b)
- multiply into one amount (800 g, name "tins chopped tomatoes") rather than keep "2 × 400 g"
  — an ingredient is one quantity + unit, so 800 g scales with servings, sums on the shopping list and converts.
  Multiplied only when a real unit other than inch follows ("2 x 20cm tins", "4 x 6 inch tortillas" are sizes);
  fractions count ("2 x 1/2 cup" → 1 cup); the decimal comma rule runs after the count ("2 x 1,5 kg" → 3 kg).
  Accepted: "4 x 150g salmon fillets" → 600 g loses the fillet count (owner taste if it matters). **Pre-mortem:** (1) a dimension line "7.5 x 20 cm"
  read as 150 cm → 4b only fires at line start before a digit, unit test; (2) a count >1 multiplied twice by the
  6b artifact loop → corpus case; (3) quantityText disagrees with quantity → corpus checks quantity, fixture checks
  the import path.

## 2026-12-15 · iPad cooking layout (owner #31, f78fb37e..f9f444f9)
- readable column (760 pt, ~40 chars/line at 34 pt) + larger type, not ingredients beside the
  step — one column keeps the iPhone order and code path; iPhone values pinned by a test so frame 5 on iPhone can't
  drift. Rejected: a side-by-side split (two scroll regions, more code). **Pre-mortem:** (1) long step can't scroll on
  iPad → `ViewThatFits` falls back to ScrollView; (2) iPhone layout changes → `compactWidthIsUnchanged`; (3) iPad still
  looks empty → look at `ipad-appstore-5-cooking` from Screenshots `device=ipad`. Challenger: Max iPhone landscape is
  regular width → gate on both size classes (table test). Accepted: checklist keeps `.body` on iPad (next 🟡).

## 2026-12-14 · Launch kit frame 1, import (owner #31, af0a0afa..37413d32)
- a DEBUG `-import-fixture` fetcher answers any link with a local
  JSON-LD page read by the real parser — the frame can't depend on (or show) someone else's blog; link on
  `example.com` (reserved). Picture = Meat Lasagne's bundled art (`bundled-art:` reference), name "Weeknight Lasagne"
  (no bundled clash → no duplicate alert). Captured last, on a relaunch, and not saved, so frames 2–6 and later runs
  never see it. Rejected: live fetch of a real blog (flaky, someone else's content). **Pre-mortem:** (1) parser misses
  times/yield → banner on frame → `reviewOpensWithoutTheLowConfidenceBanner` + UI assert; (2) picture missing →
  `pictureIsABundledIllustration` + `draft.photo` "Change photo"; (3) fixture reaches release → `#if DEBUG` around the
  enum + factory branch, release path is `RecipeImporter()`.
- Every check gates the snap (challenger): Screenshots publishes on failure with `--clobber`, so an error card
  must never replace the good frame. Fixture says 800g, not "2 x 400g tins" — the parser drops the "2 x" (Inbox 🐞).

## 2026-12-14 · Launch kit frame 5, cooking mode (owner #31, 9aa069b8..b99aec8b)
- taken last in `testZZZZZZShowcaseFrames` so the running
  timer can't show on frames 2/3/4/6; reached by Discover's tonight Cook (the loop's own path), not Recipes. Step 5 of 8
  (the 10–15 min simmer), pinned by `ShowcaseSeed.cookingFrameStep` + a unit test. Pre-mortem: (1) recipe text changes
  → step 5 has no timer → `cookingFrameStepIsATimedMidRecipeStep`; (2) a prompt or "Notifications are off" card covers the timer (both reviewers) → `-timerNotifications <false/>` + assert no `notificationsOff.note`; (3) wrong step
  → asserts the position; look at `appstore-5-cooking`.
  Timer alerts off via `<false/>` ("NO" arrives as a String, lesson 63), not by changing `CookingTimers`.

## 2026-12-14 · Stores sheet swipe-delete (owner #45, 0ce6df15..8d03cf22)
- Section stays mounted with a "No stores yet" row (owner's option 1) and delete runs `withAnimation`. Rejected: deferring the delete until the swipe ends (timing hack). The row is an owner exception to DesignSystem rule 6 (the add field above is the invitation).
- `deleteStore` skips the list write when no item carries the store. Not a #45 cause: @Observable changes made in one call are one SwiftUI transaction and the sheet reads `stores` only — it saves a write and a sync.
- The blank cell didn't reproduce in UI tests (animations off under `-ui-testing`); the test checks every cell has a label after each delete and the empty row after the last, so #45 stays open until a device check.
- **Pre-mortem:** (1) blank cell after the last delete → UI test cell check; (2) items keep a deleted store → `deleteUntagsItems`; (3) empty sheet looks dead → "No stores yet" under the add field, shots looked at.

## 2026-12-14 · Filters + Appearance — eager `ColumnsLayout` (2c5840a5..f65841dd)
- **Preventative, said so:** no red run proved FilterSheet's lazy grids hid a row, and Appearance's passed nightly 49059398830; landed anyway so every short chip set uses one eager layout (cost ~2N measurements per pass, fine for hundreds of tags). Rejected SwiftUI `Grid` (can't pick its own column count) and a second layout type (DRY: `count` on `ColumnsLayout`).
- **Swatch spacing kept:** old `GridItem(.flexible())` columns were ~8 pt apart, rows 12 → `rowSpacing` added rather than accept a 12 pt column gap (both reviewers).
- **Open:** `.fixed` in an unbounded width measures 0 pt columns — no caller does that today (CHALLENGES).

## 2026-12-14 · Showcase seed for App Store frames (edfc7fa7..c11be8bb)
- **Hand-picked names, not a picker:** bundled recipes carry no cuisine, so "varied" is 7 named dinners + 5 cooks, all
  with bundled art; `ShowcaseSeedTests` fails if one is renamed or loses its picture.
- **Screenshots-only test:** the seed replaces a week of meals, the grocery list and every other recipe's cooks, which
  Build & Test's UI shards share with other tests, so `testZZZZZZShowcaseFrames` returns unless `SCREENSHOT_DIR` is set.
- **List via the plan's own add** (`WeekGroceryPlan.add`): filling it from recipes left a "76 items" plan card above
  the list (plan servings differ from recipe servings). Rejected: ticking rows on screen — ticked lines sink to their
  aisle's end (`ShoppingListGrouping.usualOrder`), so the progress bar shows the ticks.
- **CI:** Capture cap 45 min and a `tests` input, not shards: the class ran past 36 min three times; sharding the
  release publish is a bigger change.

## 2026-12-14 · Food preferences chips — eager `ColumnsLayout` (01bb7d2a..d7c21d7d)
- **Root cause from the tree, not the scroll:** two test-side scroll fixes (short held drags) still failed; a
  diagnostic `XCTFail` with `app.debugDescription` (run 49272649002) showed "Foods you'd rather skip" on screen at
  y=421 but no Mushrooms/Coriander element, while the failure shot drew them. Adaptive `LazyVGrid` left its first row
  out of the accessibility tree, so VoiceOver users couldn't reach those chips either.
- **Fix:** `ColumnsLayout` (eager `Layout`, same adaptive 120–200 pt / 8 pt maths, centred) for the 3 grids on that
  screen. Rejected: SwiftUI `Grid` (fixed column count, can't adapt to width), `FlowLayout` (uneven chip widths —
  changes the look), test-only scrolling (hides a real VoiceOver bug). Other 8 `LazyVGrid`s → Inbox 🐞, not this item (WIP=1).

## 2026-12-14 · Groceries F3 Return timing (4d6a65c4..93b7786b)
- **Groceries F3 1.4 s = CI typing backlog, not the add**: in jobs 151575156942,
  151614852501, 151610907394, 151540666195 the first look after `typeText("Saffron threads\n")` took 1.4–2.6 s vs
  ~0.04 s for looks earlier in the test — the app was still handling 16 machine-speed keystrokes (suggestions per key)
  when the clock started. `KitchenShoppingView.add` → `toggleItem` is synchronous, no delay. Fix: type, wait for the
  final `Add "Saffron threads"` row (proves every key was handled), time Return alone; budget stays 1 s. Rejected:
  raising the budget (hides a real regression), changing `assertVisibleChange` (other 5 call sites are single taps).
  **Pre-mortem:** (1) Return alone still >1 s → stays red, then it's the add path (Core Data replace on main) → profile;
  (2) the free-text row's label differs → waitForExistence fails with its own message, checkpoint shows it;
  (3) typing without Return leaves focus such that `\n` goes elsewhere → `.appears` fails within 5 s.

## 2026-12-14 · F3/F2 `assertVisibleChange` (fda2748d..cc9f42b4)
- **F3 `assertVisibleChange`**: budget is SHIP_BAR's 1 s, clock starts when the tap
  returns (XCUITest waits for app idle) and stops at the *start* of the look that sees the change, so a slow
  accessibility snapshot on CI isn't billed to the app; 5 s hard limit splits "slow" from "missing". `.appears` /
  `.disappears` fail if already in that state before — no before/after, no change. Rejected: XCTNSPredicateExpectation
  (polls ~1 s, can't measure a 1 s budget). Second "Saffron threads" add on To buy not wrapped: its row can sit below
  the fold (lazy list), so `.appears` would be false-red. **Pre-mortem:** (1) a lingering toast makes `.appears(undo)`
  red on the precondition → checkpoint shot shows it; (2) CI slowness flakes the 1 s budget → message gives seconds,
  re-run once per SHIP_BAR before changing the budget; (3) helper passes on the wrong element → each call also keeps
  the test's existing label assertions (dinner label, empty list).
  Review: failed looks were billed to the app → each change keeps the start of its own first successful look; Plan card under the picker sheet dropped from the before-check.

## 2026-12-14 · F10 en_GB dates (88a69f66..31162f24)
- Plan and import dates go through `BritishDate` (en_GB locale) like Profile's, so a US-region phone reads "Monday 30 Nov",
  "23–29 Nov". The Plan/import helpers (`full`, `weekdayDay`, `month`, `range`) keep the **caller's calendar**, unlike
  Profile's `day`/`spoken` (Gregorian): Plan's grid is built from `Calendar.current`, so on an Islamic/Hebrew calendar a
  Gregorian header would name a different month from the grid (challenger). `Date.FormatStyle`, not `DateFormatter`, because
  Plan views read them from `body` and Foundation caches format styles. Range separators are ICU's (en dash, spacing varies
  by iOS), so tests pin order, not exact strings. Weekday-only labels left on the device format (language, not order).
  Tests seen red first (49245938359). **Pre-mortem:** (1) en_GB template adds a comma → exact-string tests; (2) header and
  grid disagree on a lunar calendar → `planHeadersKeepTheCalendar`; (3) old notes in US format stop parsing → only
  `hasPrefix("Imported ·")` reads them (RecipeModel.swift:204).

## 2026-12-14 · F1 screen-surface lint (d96bd50e..89de33eb)
- a Python script in `script-tests.yml` (~10 s, runs on `Views/**`/`Components/**`
  pushes), not another `ScreenRulesTests` case — that file is 486 lines and needs a full Xcode build to say red. Rules: any
  SwiftUI Material, UIKit system background colour or `Color.x.ignoresSafeArea()` in Views/Components; allowlist with a reason
  per line (photo viewer's black). Fixed the 14 hits instead of baselining them: SHIP_BAR says open F-codes block launch, and
  `.appCard()` adds the Reduce Transparency solid card they all lacked. Left out: chip fills (`Color(.systemGray5)` tags) —
  not a card/backdrop. **Pre-mortem:** (1) `.appCard()` corners are `.continuous` and Onboarding's circle loses nothing but
  a hand shadow → Screenshots look at onboarding, cook, collections, web search; (2) a bar background via `.appCard(in:
  Rectangle())` stops short of the home indicator → keep `ignoresSafeArea` behaviour, look at web search + Add snack shots;
  (3) the lint misses a split chain → test pins what it can't see.

## 2026-12-14 · New bundled recipes on existing installs
- record the ids each install was offered (LocalStore
  `offeredBundledRecipeIDs`) instead of a v2 flag per batch, so future additions need no code. Installs from before
  the record: offered = bundle − the 20 breakfasts (hand list, never grows; ids diffed from fca8c017's seed), unless
  any breakfast is already there (a 14 Dec fresh install took all 20; a missing one was deleted). Sync on: waits for
  `holdsWholeLibrary` (another device may have seeded them → no second copy), seeds anyway with no iCloud account.
  Accepted risk: a breakfast deleted on device A before device B ever catches up on this build comes back once via B
  (no tombstones until Recently deleted lands); and a 14 Dec TestFlight fresh install that deleted all 20 breakfasts
  gets them back once (nothing on the device tells it apart; ~1-day TestFlight window). Rejected: skipping sync-on installs entirely (most real users would
  never get them). **Pre-mortem:** (1) deleted recipe returns → `deletedAdditionStaysDeleted`,
  `firstSeedFromTheBreakfastBuildIsNotRefilled`; (2) duplicate copies with sync → `syncingWaitsForTheWholeLibrary`,
  `syncedCopyIsNotSeededAgain` (+ `mergeSyncedRecipeCopies`); (3) pass never wired into launch →
  `launchLoadAddsTheBreakfasts`.

## 2026-12-14 · Shared file through first run (#44)
- a bookmark in LocalStore, not the
  path (open-in-place URLs need the access a bookmark carries) and not a copy of the bytes (an iCloud placeholder can't
  be read synchronously in `onOpenURL`). Kept until the import sheet closes (saved or cancelled) or the read fails —
  "until imported", not "until shown". `forget` matches the path so an older sheet closing can't drop a newer file;
  `restore` re-keeps the resolved path. **Pre-mortem:** (1) a gone file resurrects every launch → `aFileThatIsGoneIsForgotten`;
  (2) a newer file lost when the older sheet closes → `forgettingAnOlderFileKeepsTheNewerOne`; (3) kept file leaks into
  other UI tests → `-ui-testing` clears the key unless `-ui-onboarding`; first-run path → `testSharedFileSurvivesClosingTheAppDuringOnboarding` (nightly UI).

## 2026-12-14 · More starter breakfasts (#43)
- Original recipes (no outside source) go through the normal pipeline — a source entry
holding only title + ingredients (so the 7-word own-words gate has nothing to match), a curated `keep` entry with the
full recipe, `ownWords: true`. No `sampleRefreshVersion` bump: additions have no older copy, history unchanged.
They ship without art, so #24 hides them (Settings › Recipes without pictures 30 → 50) until the owner draws them
with `tools/RecipeArt/run.sh` (Mac only). Existing installs don't get new bundled recipes at all
(`bundledRecipesSeeded_v1` seeds once) — follow-up slice, data path, own branch. **Pre-mortem:** (1) a wrong or
unsafe fact in a method → fact-checker review; (2) a seed-wide gate breaks (render audit, step matcher, vegan
method, editor round-trip) → full Build & Test; (3) the cook never sees them (no art / old install) → recorded
as follow-ups, stated in the Log and issue.
- Seed `recipes_seed.json` written by a Python port of the Swift generator (`stableUUID`, `apply`, `DietaryInference`, JSONEncoder pretty/sorted output incl. `[\n\n    ]` for empty arrays) — byte-identical on the 332-recipe file before adding; CI drift test confirmed. Frozen-berry "boil first" advice not added (couldn't verify FSA says it); note dropped instead. Art descriptions avoid eggs per descriptions.json rule (model draws them on top).

## 2026-12-14 · Rename starter recipes that name brands (#42)
- Titles only, per the issue: 43 method steps still say "Instant Pot" (descriptive appliance use, not endorsement); ingredient lines keep "Nutella"/"Biscoff spread" (that's what you buy). Only "into the Ninja" was reworded, because its title no longer names the cooker.
- "Pressure Cooker" for Instant Pot/Ninja; "Multicooker" for the idli batter (it ferments on the Yogurt programme). Frappe avoids "biscuit": `TasteFingerprint.bakedGoods` would tag a drink as baking (challenger).
- Brand list test, not a possessive regex: no "'s" to catch. "Lotus" dropped from the list (lotus root/seed are food); brands regex-escaped.
- The intermediate "Caramelised Biscuit Frappe" and 64-char Keema title were branch-only commits but sit in the history; harmless (a copy matching them just refreshes).

## 2026-12-14 · How cheese is counted (#41)
- One `RecipeFilterCriteria.dietaryFootnote` string feeds the filter sheet and Food preferences: both read `DietaryInference`, so both state its cheese rule (challenger). Owner's wording kept although parmesan/pecorino/grana are excluded (safe side); changing the inference to drop rennet cheeses was rejected — it would empty most cheesy vegetarian recipes on a guess.

## 2026-12-14 · Imported cuisine words (#40)
- diet words go to the recipe's free `tags` (DietaryInfo spelling), **not**
  `dietaryInfo` flags — a site's unverified "Gluten Free" must not drive the safety-relevant diet filters
  (`DietaryInference` never guesses allergen flags). Blocklist of occasions/descriptors, not a cuisine allowlist: an
  allowlist would drop real but unlisted cuisines ("Sri Lankan"). Saved imports: read-time `isNonCuisineOnly` widens
  `isCourseOnly`, no write. Pre-mortem: (1) real cuisine dropped → `realCuisinesAreKept` + Tex-Mex/Soul Food rows;
  (2) site category overwritten by a cuisine course word → `pageCategoryWinsOverACuisineCourseWord`; (3) old App Group
  payload fails to decode → `extractedDataDecodesWithoutDietTags`.
  Review: "plant based" ≠ Vegan (both reviewers) → now dropped; joined diets ("Vegan & Gluten Free") split like courses;
  tags spelt as the editor's suggestions ("Gluten Free") so one diet is one tag facet. Accepted: a descriptor typed on
  an import's cuisine reads as none; old "Vegetarian" cuisines read as none without becoming tags (no write).

## 2026-12-14 · Lists after a late store open (#37)
- **Retry on `didBecomeActive` as well as the unlock notification:** the unlock notification can be missed (it fires
  once per unlock, before or without the observer), so the app returning unlocked opens a waiting store too. Both kept
  (challenger, Chesterton): unlock alone was the bug; active alone misses background work after unlock. Both observers
  removed together before the open, so late actions run once.
- **Sync switch read again at the late open** (`syncOnWhenOpenedLate` = `SyncPreference.applyAtLaunch`): before first
  unlock UserDefaults reads empty, so the launch read said "off" (both reviewers; platform premise not seen on device).
  Safe because nothing has read or written the store yet — same as launch. Rejected: leaving sync off for the session.
- **One `listReloads` list** shared by the iCloud reloader and the late open; `RecipeStore` keeps its own late-open
  load (f1b15a8), so it isn't in the list (no double load).

## 2026-12-13 · Plan deck swipe-up dropped (#38)
- **Plan deck up = tonight (slice 3):** built as "plan this dish for tonight while tonight is open" (pre-mortem and
  tests on the branch's WORK.md). Challenger showed tonight's card deals first, so up is reachable only after *Leave
  tonight open* → parked for the owner rather than landed. Rejected: up *replacing* a planned tonight (drops the cook's
  choice) — a swap that moves the old dish keeps it (option a).
  **Outcome (owner #38, option b):** no swipe-up on the week deck; up = tonight stays for a future Inspire me deck;
  branch closed unmerged.

## 2026-12-13 · Plans relink with iCloud (#36)
- **Plans relink with iCloud (owner #36):** `RecipeStore.holdsWholeLibrary` with sync on = a load *started after* a
  succeeded `.import` end event (`ICloudImportPhase`) has landed, and no import has started since
  (`isImportingFromICloud`; both reviewers: imports save in batches). Plans relink by title only inside
  `followRecipeNames` with the fresh list — not on plan reload/merge/restore (reviewer 1: plans reload before recipes,
  the stale map bound them to a same-titled dish). Rejected: flipping on the event itself — `recipes` in memory is still the pre-import fetch, so
  a plan could bind to a same-titled sample. Weekly copies run through `followingRecipe` (same rule as
  `applyRecipeNames`) so a past template's dead id/old title isn't copied. **Pre-mortem:** (1) event never arrives
  (no account, observer late) → no relink, same as before (safe); (2) flag flips on a stale list → `importFinishedCatchesUp`
  + `launchLoadIsNotCaughtUp`; (3) copy keeps dead id / old title → `aWeeklyCopyOfAGoneRecipeTakesTheLiveId`,
  `aWeeklyCopyTakesTheRenamedTitle`, partial library guard `aWeeklyCopyKeepsItsIdWhileTheLibraryIsPartial`.

## 2026-12-13 · Notifications are off (#34)
- **Notifications off note (#34):** Settings switches already show off while iOS denies (`shownIsOn`, landed
  earlier), so this slice covers the places a reminder is *set*: meal reminder sheet, use-by sheet, cooking timers.
  Shown on `.denied` only (before the first ask iOS still prompts on save). Status read via a new
  `NotificationCenterClient.authorizationStatus` (default `.notDetermined` keeps old fakes compiling). Rejected:
  stop scheduling while denied (iOS delivers already-pending ones if the cook allows later). **Pre-mortem:** (1) note
  shows when allowed → `staysAwayWhenAReminderCanStillArrive`; (2) status read prompts the cook →
  `managerReportsIOSAnswerWithoutAsking` (asks == 0); (3) note clips in the medium reminder sheet → detent adds
  `.large`, screenshot check.
  **Review round 1:** note became a modifier (an empty VStack still took parent spacing); meal sheet scrolls with the note above the wheel; Settings banner only on `.denied`; `authorizationStatus` required on the client.

## 2026-12-13 · Show what Discover hides (Diet D, #30)
- **App Store listing** (owner #31, builder 2026-12-13): `docs/APP-STORE.md` is the single home of listing text; claims are checked against code with file:line and Apple limits by `tools/app-store-check.py` (Script tests on listing edits). Rejected: naming other apps in keywords (`keeper` → Recipe Keeper, guideline 2.3.7), "332" (302 show with pictures), Siri phrases without the app name. Age rating 16+ comes from the open in-app web search; owner either/or (keep it, or limit to recipe sites → 13+). Privacy label Data Not Collected: every off-device path is the cook's own request or their own iCloud.
- **Diet D — show what Discover hides (owner #30):** the chip itself shows "· 12 hidden ›" and opens a sheet "Hidden
  for you" (RecipeCards with the Recipes tab's clash mark, sorted by name, "Show everything" secondary at the end);
  ✕ became its own 44 pt button beside the chip (was: whole chip = show everything). Built on
  `RecipeDietNotice.cardNotices` so list == what `fits` leaves out (one home). Rows push the recipe inside the sheet
  (`RecipeLink`) rather than dismiss + push on Discover. **Pre-mortem:** (1) count disagrees with the feed → test
  `listsExactlyTheLeftOut` compares against `FoodPreferenceMatcher.suggestions`; (2) long summary truncates the count
  → count `fixedSize` + layoutPriority, shot 49c; (3) chip with nothing hidden opens an empty sheet → not a button
  when `countLabel` is nil, test `countLabel`. **Review round 1** (reviewer + challenger): sheet list froze at tap
  time (both) → sheet builds its list in `onAppear` via a `load` closure; count now `DiscoveryFeedModel.leftOutCount`
  from the feed's own pass (challenger: extra full matcher pass on every pantry change) and the reasons are built only
  when the sheet opens; Show everything moved under the intro (was below hundreds of cards); count no longer
  `fixedSize` (AX overflow); PRODUCT.md chip line. Not taken: open the Recipes tab instead of a sheet (owner asked
  "tapping shows them"); "Show everything" can't be undone in-visit (pre-existing, same as old ✕).

## 2026-12-13 · One-tap common dislikes (Diet C, #29)
- **Common dislikes (#29):** chips save their title into the same `dislikes` array (no new stored field → no
  migration, iCloud/prefs blob unchanged); a typed "mushroom" lights the Mushrooms chip and isn't listed twice. Each
  chip also skips its other names (cilantro, eggplant, Stilton, chillies — Spicy reuses `TasteFingerprint.spicyIngredients`,
  DRY) and leaves in near-misses ("olive oil", "ground coriander", "sweet chilli"), else the Olives chip would hide
  every olive-oil recipe. Spicy also leaves in whole lines the taste profile doesn't count as hot (`notHotLineWords`:
  optional, to serve, garnish, Kashmiri…); near-misses never span a comma (`CommonDislike.clauses`). Accepted: dislikes
  typed before now act like their chip (challenger's port over 332 seed recipes: typed "spicy" 7 → 120 hidden, "olive"
  34 → 0, "coriander" 55 → 61). Rejected: a separate Set<CommonDislike> field (needs decode/migration, two homes for one fact).
  **Pre-mortem:** (1) Olives chip empties Discover via olive oil → `CommonDislikeTests.nearMisses/matcher`; (2) Spicy
  chip does nothing because recipes say "chillies" not "spicy" → `otherNames`; (3) feed rebuild slows with 7 chips ×
  ~25 keywords → `PerformanceBudgetTests.foodPreferencesBudget` now has all 7 (tokens cached).

## 2026-12-13 · Fits you filter in Recipes (Diet B)
- **Diet B Fits you (#28):** `RecipeFilterCriteria.fitsYouOnly` (default true) + `foodPreferences` supplied by the
  view; filters with `FoodPreferenceMatcher.suggestions` (one rule with Discover/Plan/recipe page). Off via chip ✕,
  Clear all (bar or sheet, `RecipeFilterCriteria.cleared`) or the empty state's Show all; back on via the filter-sheet
  toggle or any preferences change (as Discover's chip). Card mark = `RecipeDietNotice.cardMark`, nil exactly when
  `warning` is nil (tested over the bundled catalog × 7 preference sets); VoiceOver reads `spokenCardMark`. Diet clash
  reads "Not vegetarian" on a card. Browse requests keep the cook's choice. Save toast adds "· hidden by Fits you".
  **Pre-mortem:** (1) own recipe vanishes from search → empty state "N recipes don't fit your food preferences" + Show
  all (`hiddenByFitsYou`); (2) filter and mark disagree → `cardMarksAgreeWithFits`; (3) chip with no preferences →
  `fitsYouWithoutPreferences`.

## 2026-12-13 · Recipe page food card (Diet A)
- **Diet A (#27) recipe-page food card:** `RecipeDietNotice` is built only from `FoodPreferenceMatcher` helpers
  (`fits` split into `allergens(in:recipe)`, `avoidedAllergens`, `dislikes`, `unmetDiets`, `hasKnownIngredients`,
  behaviour unchanged) so the page warns exactly when Discover/Plan hide the recipe — tested over all bundled recipes ×
  8 preference sets. Diet clashes say "non-vegetarian ingredients", not "meat": the diet words count parmesan
  (rennet), gelatine and plain stock (both reviewers). Unreadable ingredients + a diet/allergen → "Ingredients not
  listed – we can't check this"; checked + nothing found → "Nothing you avoid spotted in the ingredients." — never
  "free from"; caption "Read from the ingredients. Always check labels." always. "egg" singular per owner's example.
  Rejected: hiding the card when nothing found (silence reads as safe — challenger). **Pre-mortem:** (1) warning shown
  where Discover shows the recipe → `agreesWithFits`; (2) untrue diet wording → parmesan case; (3) allergic cook
  reads silence as safe → `noneSpotted` / `noIngredientsCannotCheck`.

## 2026-12-13 · Built-ins without pictures hide until added
- **Hide built-ins without pictures (#24):** hidden = sample recipe whose id is a bundled recipe with no bundled art
  (`BundledRecipeArt.availableIDs`, which `bundle-recipe-art.py` builds from rejected.txt — so a recipe shows again
  when its picture ships) AND untouched (no hero/photos/favourite/cooks/rating/tags, same text as shipped). *Add to my
  recipes* clears `isSampleRecipe` (no model change; syncs; counts as a collected recipe — intended, the cook added
  it). Starters (5EED… ids) aren't in the catalogue → never hidden (spec says the 30). Filter lives in `RecipeStore`
  (`recipes.didSet` → split) so lookups by id, plans, collections, backups and badges keep the whole library.
  Planned = `MealPlanningManaging.plannedRecipeIDs` → `RecipeStore.plannedRecipeIDs` (app root `PlanNamesFollowRecipes`)
  keeps one visible; "listed" can't apply (list items carry no recipe id). Review round 1 (reviewer + challenger):
  smart collections leaked (fixed), planned (fixed), row vanishing under a pushed page could pop it (fixed: Settings
  row and list read on appear), hard-coded 30/302 (now counted from the bundle). Round 1 let an unflagged backup or
  iCloud copy clear the flag (shipped in 64a8cb41); round 2 (reviewer, verified at `RecipeModel.swift:107` +
  `RecipeStore.swift:145`): older builds saved built-ins unflagged, so an old backup or copy un-hid all 30 and counted
  them as collected (the badge bug the one-time legacy repair fixed) → reverted, the stored/kept flag wins. Tradeoff:
  an added built-in merged with a flagged copy hides again but stays one tap away in Settings. Round 2 also: the
  collection picker listed hidden ones (fixed: `browsableRecipes`). Not fixed (nits): Discover/Plan picker refresh on
  `recipes`, so an add or plan change from another tab shows on their next appear.
  Accepted: adding counts toward collected-recipe badges/stats — the cook chose to add it.
  **Pre-mortem:** (1) a hidden one leaks into a browse surface → store split test + shipped 302/30 test; (2) Add to my
  recipes doesn't stick after relaunch → persistence reload test; (3) Settings row shows 0/missing → screenshot of
  Settings + the list.

## 2026-12-13 · Profile wears the app background
- **Profile background (owner 2026-12-13, taste final):** Profile, My Cookbook, Milestones → `AppBackground()` +
  `.appCard()` + `appNavigationTitle` + `NavigationBarScrollFade` (the pattern `SettingsScreen`/Badges use);
  `groupedCard`/`groupedBackground` deleted, source scan guards it. **Pre-mortem:** (1) a screen keeps grey/black →
  noGroupedSurfaces + profileScreensUseAppBackground; (2) scrolled content shows through the clear bar → scroll fade,
  screenshots 17/48/49; (3) frosted cards unreadable over photos/gradient → look at 17/43/48/49 light+dark.
  Reduce Transparency's `AppTheme.solidCard` (`secondarySystemGroupedBackground`) is allowed by the scan on purpose.

## 2026-12-13 · What to Test: drop test-worded subjects whole
- **Whole subject, not a clause cut** (`.github/scripts/testflight_notes.py`): the first version cut ", "/" and "
  clauses naming tests; the reviewer showed it garbles real subjects ("sharpen, darken and test the card" → "Sharpen,
  darken"; "salt and pepper tests" → "Show salt") and lets test-first commits through as features. Accepted cost: an
  app fix whose subject also mentions tests/screenshots/Xcode/main actor gets no line (testers see fewer, never
  broken, lines). Scope filter drops a subject only when *all* its scopes are internal (`debug,import` stays).
  Landing the script triggers a TestFlight upload (its path is in testflight.yml's filter, on purpose).

## 2026-12-13 · Split-line ingredients: purpose word beside the name
- **Purpose word beside the name** (`StepIngredientMatcher.rowsNamedBeside`): local evidence ("the drizzle sugar",
  "the oil for the rice", "the red-sauce salt") overrides the whole-step rule only when *every* mention of the shared
  name has one; a bare mention anywhere falls back to the old rule (Clay Pot "their own oyster sauce" stays as it was).
  Rejected: per-mention mix of local + global (guesses on bare mentions). Python sketch over the 332 recipes: ~90 steps
  get local evidence, every pick read right. Challenger: a "for" naming two purposes ("for the marinade and batter")
  or a sentence's opening verb ("Drizzle olive oil…") isn't evidence → fall back (tests added). **Pre-mortem:** (1) a step's bare "the sugar" really is the other row →
  fallback keeps both (test `purposeBesideTheName` case 5); (2) "dark soy sauce" read as a soy-sauce mention →
  excluded (test `mentionInsideLongerName`); (3) "for the egg wash" read as an egg mention → excluded (test
  `nameInsidePurposeIsNotAMention`).

## 2026-11-28 · Design pass (2) Groceries
- **Design pass (2) Groceries** (`agent/design-groceries`, builder 2026-11-28): Shop is a compact pill beside the
  To buy / At home switch, filling the switch's height (`PrimaryButton(fillHeight:)` + the row's vertical
  `fixedSize`), secondary while the plan card asks. Brief said `ShopTrip.amount` already hid a lone "1" — it didn't
  (premise checked); it now does, and only the To buy row uses it (shop mode's merged `Row.amount` unchanged). Amount
  changes in a small `ShoppingAmountSheet` (`.sheet(item:)`, reads the live item), opened by tapping the name or
  amount, or ⋯ › Change Amount (VoiceOver also gets a "Change amount" action). One context card, plan before Still
  got (`GroceriesMode.contextCard`) — reverses slice 4's "Still got above the plan card" (owner-approved brief).
  At home: Add More + count row gone, so `GroceriesMode.atHomeCount` and its test went with them (owner OK
  2026-11-28, the brief removes the row); ⋯ "Add Ingredient" **kept** — not a duplicate: it browses `FoodsList` by
  category, which the header field (search) and Quick Add (a fixed grid) don't (challenger, verified). Review fixes:
  compact pills hit 44 pt (`contentShape` inset), one VoiceOver stop per row (tick carries name/amount/Change
  amount), the sheet steps by item id, `.medium` detent for big text, Settings copy "shop mode". Left: Privacy §4.2/4.3
  still say "I'm in the shop" — legal text mirrored on the website, so owner + two reviewers, both repos. "Pantry Alerts"
  → "Use soon", the shared aisle header (collapsible, `clock` icon, no count) and `KitchenItemRow`'s look with the
  status in neutral words; expiry capture is item (5). **Pre-mortem:** (1) Shop can't be found → UI
  `testZZZZGroceriesFromPlan` taps `groceries.shopMode` + shot 58; (2) amount can't be changed → same test opens
  the sheet from a row name; (3) Still got never shows behind the plan card → `testZZZZZGroceriesStillGot` puts the
  plan off first + `showsOneContextCardPlanFirst`.

## 2026-11-19 · Plan week photos (slice 2)
- **Plan week photos (slice 2):** photos sit *under* the week strip + day list for now (strip still picks a day for
  breakfast/lunch); trimming the strip waits for *Groceries writes itself* (deletes duplicated views). Hold = context
  menu (Cook / Move to <day> / Swap with <day> (dish) / Take off the plan), not drag-and-drop — a drag across a
  2-column grid inside a ScrollView fights scrolling. Moving onto a planned night swaps, so a night never has two
  dinners; nothing moves into the past. Tap = open the recipe (owner 2026-11-20; was push into cooking), hold menu Cook = cooking like Today's "Cook this" (needs a NavigationStack on
  Plan, same pattern as Today). **Pre-mortem:** (1) swap leaves two dinners on one night → `moveOntoAPlannedNight…`;
  (2) a move across the October clock change lands on the wrong day → `moveKeepsTheTimeAcrossAClockChange`;
  (3) tap does nothing / doesn't reach cooking → UI test asserts `cooking.stepPosition`.

## 2026-11-16 · Docs refresh (5) CHANGELOG per change
- **Docs refresh (5) CHANGELOG** : entries are per shipped *change*, not per build number — batch landing puts several
  items in one build and the number isn't known at landing. Item name + commit stay in the heading for the team but
  off the page. Parser is strict (stray line = error) so a typo can't silently drop an entry. Log archive moved to
  `docs/LOG.md` so CHANGELOG stays readable. No CI job for `--check` (workflow change → owner, CHALLENGES 16 Nov).

## 2026-12-12 · Branch cleanup keeps edited merges, not every merge
- `git cherry` skips merges, so a batch whose only unlanded change is a conflict fix inside its merge read as merged. Rejected the Inbox's `git diff origin/main...ref` (non-empty for every rebased branch → nothing deleted) and "any merge not on main" (challenger: catch-up and FETCH_HEAD merges then keep landed branches forever); kept: a merge whose `git show --remerge-diff` is non-empty (git ≥2.36).
- Loop moved into `.github/scripts/cleanup-agent-branches.sh` so Script tests can run it against a local bare origin.

## 2026-12-12 · Late-open signal test rewritten, not dropped
- rewrote rather than dropped — the launch-open case can't fail alone (no observer is ever registered), so it rides along in a test that also posts unlock 3× after a real late open and expects one signal. Pre-mortem: (1) lists reload on every unlock (double load, flicker) → `heard == 1`; (2) launch-opened store reloads on unlock → `heardAtLaunch == 0`; (3) late open never signals → `heard == 1` (not 0). Two guards (observer removal + `!isStoreLoaded`) each stop a re-fire, so only losing both goes red — accepted; red branch removes both. Stale while here: Inbox `TodaySnapshotTests` / `TodayFeed.swift` lines — both files gone with Today.

## 2026-12-12 · Chocolate Aquafaba Mousse uses 100 g chocolate
- The bosh.tv source lists 200 g but its method melts 85 g and grates "the remaining 15 g"; we follow the method (100 g, ~25 g a serving). Live page unreachable from the agent container. Step says "most of the chocolate" rather than grams so it stays right when scaled.
- Pre-mortem: wrong amount ships → `aquafabaMousseChocolateAmount`; old installs keep 200 g → same test checks the refresh + history pin bump; curated/seed drift → generator drift test.

## 2026-12-12 · TagRowView shows one pill per name
- `TagRowView.init` runs `RecipeTagList.shown` once (not in `body`) and stores `visibleTags`/`hiddenCount`, so "+N" counts names, not raw twins; an empty result renders nothing, and the detail Tags card gates on `shown` too (reviewer: all-blank legacy tags left an empty card). Stored tags stay raw until next save (see below).
- Pre-mortem: twin pills → `tagRowDedupes`; "+N" miscount → `tagRowHiddenCountAfterDedupe`; Swift 6 isolation in tests → `@MainActor` tests, CI compiled.

## 2026-12-12 · RecipeStore keeps tidy tags in memory (save / legacy repair / sample refresh)
- `RecipeStore.save`, the legacy sample repair and the sample refresh's written copies hold `RecipeTagList.shown` tags, matching the store. Rejected: re-fetching after save (a Core Data round-trip per edit); tidying on fetch (broader, covers older stored data — the `TagRowView` Inbox item). Challenger's `sync` drift dismissed: `RecipeDetailView` onChange takes the store's tidy copy before any favourite/cook/rating `sync`.
- Pre-mortem: rows show twins until relaunch → `saveKeepsTidyTagsInMemory`; photo sync diff → tags don't feed `removedPaths`; refresh skips a repaired untidy sample → repair tidies in memory (untested, one-time `LocalStore.shared` key → CHALLENGES).

## 2026-12-12 · Every recipe save stores tidy tags (RecipeSaveParameters / updateRecipe)
- Tidy at the persistence write, not at each caller (editor, backup add): one place covers editor, backup additions, seeding, background updates and iCloud copy merge. Fetch stays raw, so existing stored tags change only when that recipe is next saved (rejected: a migration pass — rewrites every synced recipe for an invisible gain). Twins collapse to the first spelling, the editor's existing rule.
- Pre-mortem: blank/twin tag still stored on insert → `saveRecipeModel_newRecipe_tidiesTags`; on update → `updateRecipe_tidiesTags`; devices flip-flop over tags → tidy is idempotent and only on local save (challenger checked). Not fixed: in-memory copy after save stays untidy (Inbox 🟡).

## 2026-12-12 · Editor shows one tag chip per name (RecipeTagList.shown/removing)
- Display-only: the editor shows tidied, de-duplicated tags and × removes every `nameKey` twin; the stored array is not rewritten on load (rejected: `onAppear` rewrite — marks the draft dirty, and tidying on save is its own Inbox item). Rejected: iterating indices (would still show twin chips).
- Pre-mortem: duplicate ids → `shown` unique-by-nameKey test; × leaves a raw twin (" vegan") → `removing` twins test; blank chip → blanks-dropped case. Not caught by tests: a view regressing to `ForEach(tags…)` (no view test, accepted).

## 2026-12-12 · Restore tidies a backup's new tags (BackupMerge)
- Only the backup's *new* tags are tidied; stored tags stay as the user wrote them (dedupe already uses `nameKey`). Added recipes left for a separate Inbox item — different code path (save).
- Pre-mortem: blank tag lands → case `["", "  ", " Spicy"]`; untidy spacing stored → `"  Hot \t sauce\n"` case; a tag-only no-op restore reports a change → `nothingToChange` + empty `newTags` keeps `merged.tags == stored.tags`.

## 2026-12-12 · Editor tags by nameKey (RecipeTagList)
- Logic pulled out of `NotesStepView` into `RecipeTagList` (pure, testable) — rejected: testing the view. A typed tag is stored `spacingCollapsed` (case kept), matching what filters and Discover key on; tags already on a recipe in two spellings are left as they are (not this item's scope).
- Pre-mortem: twin tag by case → `sameNameNotAddedTwice`; suggestion shown though present → `suggestionsHideSameName`; messy spacing stored → `collapsesInnerSpacing`.

## 2026-12-11 · Tag filter by nameKey (RecipeFilterCriteria)
- Chips keep the first spelling met (single-spaced), shared with cuisines via `distinctNames`; selection is checked by `nameKey` (`containsName`/`togglingName`) because that first spelling can change when the library reorders — rejected: re-keying `selectedTags` on facet rebuild (more state). Toggle-off removes every spelling so no twin sticks in `ActiveFiltersBar`.
- Kept test-then-fix commit order (repo pattern, red proof) despite a reviewer's bisect note.

## 2026-12-11 · Discover chapter spelling (DiscoveryPool nameKey)
- Display spelling = first capitalised spelling (single-spaced), else first with only its first letter capitalised — not `.capitalized`, which mangles "BBQ"/"iCook"; accepted: an all-lowercase "bbq" still reads "Bbq", and "ITALIAN" beats "italian".
- Blank tags now match whitespace-only tags (+2 score) — accepted, wizard drops blank tags; same as `TasteFingerprint`.

## 2026-12-11 · One nameKey rule (builder)
- Widened `String.nameKey` (collapse inner whitespace) rather than making `AddRecipeLinkResult` trim-only: the link import already treated "Fish  pie" as a duplicate and a test pinned it; one rule everywhere beats two. No `nameKey` value is persisted (both reviewers checked all ~56 sites), so nothing on disk changes.
- Accepted: with iCloud sync on, `SyncMerge.foldSameThing` on load now folds shopping/pantry rows that differ only by inner spacing; shopping keeps the max quantity, pantry keeps the first row (existing fold rules, unchanged). Rare (scraped doubled spaces) and they were the same item.
- `cuisineKey` now returns `nameKey` (reviewer: Discover chapters group by `nameKey`, the filter sheet by `cuisineKey` — they'd disagree). `GrocerySuggestions.make` still matches trim+lowercase (pre-existing, cosmetic "Add …" row) — left.
- Siri busyReply speaks the name trimmed only; inner double spaces are inaudible in TTS (challenger nit, kept).

## 2026-12-11 · Shared file re-tap re-reads (builder)
- Held value is `SharedFileOpen.HeldFile { url, tap: UUID }`, not a bare URL: `.task(id:)` restarts only when the id changes, and the
  `held() == file` guard must tell two taps of one URL apart. Rejected: a tap counter beside the URL (two pieces of state). The read
  already cleared the hold after a failure, so the fix matters only for a re-tap during a slow/stuck read or a wait behind a sheet.
  The stuck first `Task.detached` read can't be cancelled; its result is dropped. **Pre-mortem:** (1) same-file re-tap ignored →
  `eachTapOfTheSameFileIsANewHold`; (2) the older open clears the newer tap → `aRetapOfTheSameFileWinsOverTheFirstOpen`; (3) one tap
  delivered twice shows two sheets → second hold cancels the first task (traced; same as before).

## 2026-12-11 · Badge waits for the file import sheet (builder)
- new `fileImportBusy` (true when the import sheet is shown, false in its `onDismiss`) feeds `BadgeReveal.isHeld(importingFile:)`
  and `isAnySheetUp`, mirroring `addRecipeBusy`; `pendingFileImport` alone can't be used — it goes nil at dismissal *start*.
  Cover binding + `isBadgeRevealDue` now share one `badgeToReveal`. **Pre-mortem:** (1) badge drops after saving a
  file from any tab → `revealWaitsForAClosingFileImportAfterLeavingSettings`; (2) flag stuck true if the sheet never
  presents → badge and later files wait forever — accepted like `addRecipeBusy` (`openHeldFile` presents only once no
  sheet is up); (3) a call site missed → compile error (new required argument).

## 2026-12-11 · Shared file held above onboarding (builder)
- chose *hold the URL in `AppRootView` and open it from `ContentView` with `.task(id:)`* over *defer onboarding when a
  file arrives* (changes first-run flow) and over *a shared singleton inbox* (more state; @State is enough while the
  process lives). `.task(id:)` gives cancel-on-newer-file and cancel-on-view-gone for free, replacing `fileOpenTask`.
  The open clears the URL only if the root still holds that same URL — a newer file can land before SwiftUI cancels
  the older open (reviewer). `showOnboarding` is now computed before the first frame, so ContentView no longer flashes
  then leaves mid-open. Accepted: URL lost if the app dies mid-onboarding; same-URL re-tap doesn't re-read (Inbox 🟡).

## 2026-12-11 · Shared recipe file waits for sheets (builder)
- chose *hold until no sheet is up*
  (poll 300 ms, `SharedFileOpen.waitUntilClear`, probe walks every foreground window's controller tree for a
  `presentedViewController`) over *present from the top-most controller* (UIKit hosting outside SwiftUI's sheet state)
  and over *dismiss what's up* (could drop a half-typed edit). Pre-mortem: (1) probe misses a child tab's sheet → recipe
  still dropped — device check, no UI test can open a file URL; (2) a sheet that never closes (cooking mode) → silent
  wait until it closes, accepted, the recipe appears then; (3) newer file during the wait → cancelled by
  `fileOpenTask`, pinned by `aNewerFileCancelsTheWait`. Review fixes (reviewer + challenger agreed): two clear looks in a row
  (modal hand-off gap), keep waiting while backgrounded, the error alert waits too, badge reveal / Made it / "+" flags
  count. Landed 915344c..9b02ce6.

## 2026-12-11 · StepIngredientMatcher unit word as head (builder)
- a one-word shortened match on a unit word (`UnitConversion.unitSynonyms`) after an amount (numeral, glyph, a/an/one–six/half) measures the food named next (skipping "of"/"the") when that food is another row's word or a `madeFromWords` word (frosting, icing…) — challenger showed a "any next non-stop word" rule dropped "4 slices bacon" and "2 sticks then simmer" — "1 cup frosting" isn't the peanut butter cups. Kept narrow: full names untouched, "add 2 sticks to the pan" still the cinnamon sticks. Python scan: only the 2 Peanut Butter Cake steps change. Not reworded: "half the chopped Reese's" names no candidate, so step 7 lists nothing (precision over recall). Pre-mortem: (1) drops a real unit-named food → `unitWordAsIngredient` + catalogue scan; (2) misses "1 cup of frosting" → `unitBeforeAnotherFood`; (3) bundled step still chips → `bundledPeanutButterCupFrosting`.

## 2026-12-11 · StepIngredientMatcher form word "chips" (builder)
- "chips" is a *form* word, not a cut word: its "chocolate" candidate gives way to
  another row's own name on the same span ("dark chocolate" in Cupcake Jemma, "bittersweet chocolate" in Mocha cake —
  plain cut-word handling chipped the chips there), skips "oven chips", and is dropped before shavings/curls/shards/
  sprinkles/mix/mixture (Easy Mousse "chocolate shavings", Yule Log "chocolate mix"). Fold step reworded ("whipped heavy
  cream") rather than a code rule: a full-name garnish match has no general tell. Python port diff: 10 bundled steps
  change (Mousse ×4, Easy Mousse ×3, Cornflake Clusters ×2 …), all correct. **Pre-mortem:** (1) chips on a step that
  uses another chocolate → `formWordChips` "dark chocolate" case; (2) garnish still on melting/fold steps →
  `bundledMousseChocolateAndFold`; (3) installs keep the old fold text → history regen + version 29 + `ownWordsCopyRefreshes`.
- After review: the chips also stand aside for any other row named with the food (a "chocolate bar" has no bare "chocolate" candidate but may be the one melted), for another row's word just before ("the white chocolate"), dish words after (frosting, batter, cake…), stop words ("fish and chips") and heads borrowed by "or".

## 2026-12-11 · StepIngredientMatcher garnish tie (builder)
- A garnish row gives way only when all hold: its note is an allow-listed finishing verb ("to serve/garnish/finish/decorate/dust/top/drizzle/sprinkle/scatter" — "to taste"/"to fry" are cooked in); the step names it by a shortened form (head word / last two words), not its full name; the overlapping row is a non-garnish with a *different* match key (same-key rows stay with `sameNameRowsLeftOut`, which keeps garnishes on purpose); and the step's free words don't name its purpose ("Dust with…", "…serve"). Rejected: "prefer the earlier row" (a guess, shows a wrong amount as right) and "garnish always gives way" (reviewer: broke `servingRow`, dropped 9 correct serving-step chips). Different tiers (e.g. "double cream" + "cream, to serve") aren't handled — no bundled case.

## 2026-12-11 · One dinner-course rule — `RecipeCourse` (builder)
- `ProfileStats.dinnerCourses` moved to `Models/Recipe/RecipeCourse.swift`; `PlanDeck.dinnerRecipes` and Use soon's plan line use `RecipeCourse.isDinner`, so imported "Dinner"/"Main Course"/"Main Meal" recipes count on Profile, reach Plan my week and Use soon. Fallback kept per caller (deck offers everything when no dinners; Use soon hides). Added "main meal(s)" (parser's `courseWords` has it — challenger caught the drift). Rejected: deriving the set from the parser's private `courseWords` (share-extension file, mixes non-dinner courses) — a comment ties them. Accepted → CHALLENGES: joined categories ("Lunch/Dinner") aren't dinners. Pre-mortem: (1) imported dinner never dealt → `importedDinnerCoursesAreDinners`; (2) Use soon hides it → `planLineCountsImportedDinnerCourses`; (3) a cake/starter leaks in → `notDinners`, `planLineSuggestsMainsOnly`.

## 2026-12-11 · StepIngredientMatcher same-name rows (builder)
- **StepIngredientMatcher same-name rows** (builder 2026-12-11): a step drops a same-key row only on evidence — rows whose "for/to" purpose words (stemmed, split on non-letters; prep notes like "melted" aren't evidence) appear in the step outside every candidate ingredient phrase and outside brackets beat rows that score less; with no note word, a lone row with no purpose beats "for …" rows unless a "to …" garnish row is present; else every row stays (old behaviour). v1 (first row on a tie, item's "no step chips two same-key rows" test) rejected: reviewer + challenger both showed wrong picks (Korean Chicken Bao, Fish Curry, Lemon Drizzle, Clay Pot) and that the catalogue test couldn't fail — replaced by a bundled Yule Log test. Known gaps → CHALLENGES: a stray single note word elsewhere in the step still wins 1–0; plural-different keys ("green chilli"/"green chillies") aren't grouped; 6-letter stems collide (buttercream/butter). Different-key same-span ties (Mousse "cream") stay on their own Inbox line. "X in Y" names match by X; "chunks" generic + cut. Pre-mortem: (1) wrong row → purpose/forms/brackets tests; (2) packed food silent → packed-food tests; (3) a guess presented as fact → noEvidenceKeepsAll.

## 2026-12-11 · Profile redesign slice 3 (builder)
- **Profile slice 3** (`agent/profile-taste`): Milestones are cook-log only — `CookingStory` lost its badge folding and
  `badges:` input (badges live once, as medals); titles keep "meals cooked" (milestones count every cook, the stats row
  counts dinners — `ProfileStats` doc). Rows show title + date only (the old detail line repeated the title). "See all"
  pushes `MilestonesView` instead of expanding in place, like My Cookbook's See all. `BritishDate` is the one home for
  Profile dates: en_GB, Gregorian years in the caller's time zone (challenger: a Buddhist calendar showed 2569);
  MyCookbook lost its `locale:` parameters. Taste's headline wording kept ("You lean towards…") — the mock-up's
  sentence was sample copy. **Pre-mortem:** (1) badges reappear in Milestones → the type has no badge case + UI test;
  (2) US device shows "Nov 26" → `BritishDateTests` on the en_US simulator; (3) See all hides the first cook →
  `testZZCaptureCookbook` asserts `story.row.first-cook` after See all (seeded log gives 4 milestones).

## 2026-12-11 · Profile redesign slice 2 (builder)
- **Profile slice 2** (`agent/profile-cookbook`): small cards have no share button (mock-up has none) — share moved to
  See all's full-size pages (one tap there) plus a long-press Share on each card; `CookbookPage.cardLine` always en_GB
  ("2 Dec", "Today · ★★★★"); medals = `BadgeCard` with a smaller disc (4 × 88 pt overflowed a 375 pt phone; 4 × 76 pt overflows 320 pt Display Zoom, so `ViewThatFits` falls back to 60 pt), tap →
  that badge on the shelf; `me.profile` moved to "See all N" so UI tests keep their handle. **Pre-mortem:** (1) share
  unreachable → `testZZCaptureCookbook` opens See all and shares; (2) US device shows "Dec 2" → `cardLine` test with
  en_US; (3) a badge shown twice in the medals → `profileMedalsNeverRepeatABadge`.

## 2026-12-11 · StepIngredientMatcher partial amounts (builder)
- quarter/third/last/most (and hyphen forms read by their last part: three-quarters, two-thirds) count as the step's
  own amount only before "of" (`partialOfWords`): bare, they are verbs ("Quarter the tomato") or order words ("a third
  bowl", "the last layer"). Checked against all 332 bundled recipes via a Python port: 14 steps change, all correct.
- Catalogue-wide test asserts only that most steps (>50%; port says 74%) list an ingredient — index/order invariants
  were dropped as tautological (`uses` sorts its own keys).

## 2026-12-11 · Seafood Paella + Mandarin sponge methods (builder)
- sources checked — paella's
  source lists parsley and never uses it, so the dried parsley goes in with the saffron (dried herbs want cooking; the
  note's fresh swap kept). Sponge source "1 tbsp cornstarch/ 3 tbsp icing sugar" (one scaler figure, 3.0) reads as
  either-or: icing sugar sweetens, cornstarch "too if you like" (double cream holds firm peaks alone); ingredient names
  unchanged so refresh tests hold. Edited curated + seed by exact string replace (no re-serialise); history regenerated
  (+4: both recipes + the never-shipped intermediate Tuna/Yule versions from 7240981 — reviewer: correct, the
  earlier fix's review edit skipped regenerating), sampleRefreshVersion 27→28, Mandarin id added to `ownWordsCopyRefreshes`. Pre-mortem: wrong
  chip in cooking mode → matcher test on the rice step; installs keep old text → refresh case + pin; bad food advice →
  reviewer. Red proof: `agent/paella-sponge-methods-red` (test only).

## 2026-12-11 · Profile redesign slice 1 (builder)
- header + stats row + Edit sheet + grouped
  surfaces for the whole Profile screen (cards swapped to `.groupedCard()` so no frosted card sits on grey). "Dinners
  cooked" = `cookCount` of `RecipeCourse.dinnerCourses` (was `ProfileStats.dinnerCourses`) (owner's word; imports' "Dinner"/"Main Course" count);
  "recipes saved" = non-sample, same as Collector badges (rule 4); zero stats hidden (rule 6). Edit sheet: Cancel/Save,
  swipe-down blocked once changed; `MeStats`/`MeHeroCard` replaced (renamed files, not shims); `me.summary` →
  `profile.stats`. Pre-mortem: (1) name can't be changed → `testCaptureTrophyShelf` edits it via `profile.edit`;
  (2) stats row empty for a cook → `-seed-cookbook` asserts weeks in a row + cooking since; (3) grey bar/text
  illegible in dark → Screenshots 17 look. Left: slices (3) cookbook row, (4) medals, (5) taste card, (6) milestones,
  (7) food preferences last; British dates.

## 2026-12-11 · Tuna Pasta Bake + Yule Log methods (builder)
- edited curated + seed by
  re-serialising (seed via a byte-identical Swift-JSONEncoder clone in scratch), history regenerated (+2 = main's copies),
  sampleRefreshVersion 26→27, both ids added to `ownWordsCopyRefreshes`. Tuna: pasta boiled 2 min under packet and
  drained (source skipped it); leek/mushrooms/chillies/pepper fried with the onion (raw mushrooms water out under foil);
  all tomato paste in one step; parsley's other half to serve; bake 20 covered + 15 uncovered, cook 45 min (both reviewers: the source's 25 + 30 assumed raw pasta). Yule: source stops at the
  ganache, so whip the 150ml cream, fill, re-roll, cover with ganache + fork bark; prep 45 min; note says those steps
  are ours. Pre-mortem: unsafe/uncookable step → fact-checker reviewer; wrong chip in cooking mode → content test via
  `StepIngredientMatcher` + challenger; installs keep old text → refresh test cases + history pin. Red proof:
  `agent/tuna-yule-methods-red` (test only).
  History kept from the first fix commit: the review edit changed only today's text, so main's copies are still the +2.

## 2026-12-11 · Settings audit (builder)
- premise checked — "Groceries reminders" + "Daily reminder at" are NOT dead:
  `NotificationSettingsView.syncGroceriesReminder` → `NotificationManager.syncGroceriesReminder` schedules a real daily
  notification (tested in NotificationManagerTests) — kept; so a grep-for-dead-`@AppStorage` check would flag live keys, not
  added. Root keeps the row titles "Appearance & theme" and "Data management" for now (UI tests find them by text).
  Notifications is a General row, not its own group (a one-row group). Pre-mortem: (1) inline menu Picker clips at AX
  sizes → screenshot of root at AX; (2) a UI test still opens a deleted screen → Screenshots run; (3) Privacy Policy
  unreachable → slice 2a puts it on the root About group (`legalDocumentsAreOnTheRoot` checks sheet + row). Slice 2a
  (landed a058c87): GDPR/DPA badges deleted, not reworded — Privacy 10.1 already says "designed to comply"; contact card
  deleted — Help has email + website, policy text prints both. Left (2b): split Data management into root rows (iCloud
  sync, Backup & restore, Import, Ask before deleting, Reset) — moves Privacy 4.3/7.1 "Settings > Data Management" paths
  (legal → two reviewers) and `testCaptureOtherAppImportSummary`; licence as a tappable row; Help copy.
  Slice 2b pre-mortem: (1) Reset easier to hit by accident → still a pushed screen + alert, its own screen (`resetStandsAlone`);
  (2) root iCloud value stale/misleading → reads `@AppStorage(wantedKey)` live, screen explains next launch (shot 37);
  (3) UI test can't find the new rows → Screenshots run on the branch. Files renamed (DataManagement→Reset,
  ICloudSyncSection→ICloudSyncSettingsView) not kept as shims; Privacy lastUpdated not bumped (path-only wording).
- Slice 2b: the root iCloud row shows `SyncStatus.shortTitle`, not the bare switch — "On" before the next open would let a
  cook wipe a phone believing it synced (challenger). Reads the switch via `@AppStorage(LocalStore.keyPrefix + …)`:
  LocalStore prefixes every key (reviewer). Reset kept its alert and moved to a screen of its own; force-push refused,
  so the rebased branch landed via a merge commit instead.

## 2026-12-11 · nameKey everywhere (builder)
- `SharedImportPlanTests.nameDifferingByANewlineIsNotADuplicate` was a
  refactor-time pin of the old rule, flipped (not weakened) per the 🐞 and CHALLENGES:65. Voice lookup moved into
  `OpenRecipeIntent.recipe(named:in:)` so Open + Start Cooking share it (DRY) and it's unit-testable; exact match is
  now `nameKey` (lowercased) instead of `localizedCaseInsensitiveCompare` — same for ASCII names; substring fallback
  unchanged. `busyReply` left as is (compares two app-held names). Pre-mortem: (1) share import still twins a
  "Soup\n" → parameterised verdict test; (2) Siri opens "Fish pie topping" for "Fish pie" → AppNavigationTests
  newline test (red on old code: exact match missed, fallback picked the first substring); (3) quick add shows an
  item as not added → thin glue, same `nameKey` the managers' merge keys use.

## 2026-12-10 · Own words batch 14 — last 5 (builder)
- Apam Balik and Thai Banana Pancakes do have source text (SEO-titled entries); the Python ranking couldn't link them, but the Swift test's `makeModel` id path does, so the pin is 332, plus `everyCuratedRecipeIsOwnWords` (all curated recipes flagged). Same step/pre-prep counts as before, so the seed was patched by exact string replacement per recipe block. Pre-mortem: lost fact → fact-checker; wrong chips → challenger's matcher port (scratch); installs keep old text → Chana Dal refresh case + history pin. Review: naming a row's full key again in a later step ("the cumin seeds", "the dal", "the banana") re-chips it — say "the cumin", "the soak", "the filling"; "with butter" on a greasing step chips the filling butter too (same key), so "a little butter" hides both amounts. Draft committed locally for the stop hook, reset and rebuilt after review before the first push.

## 2026-12-10 · Own words batch 13 (builder)
- All 28 sourced recipes left had 0 seven-word runs, so the next 25 went by id (Thai Green Curry Chicken … Masala Chips); batch 14 = Matcha Frappe, Simple Garlic Butter, Instant Pot Chana Dal + the 2 sourceless pancakes. Scripts rebuilt in scratch (byte-identical round trip; keep curated's trailing newline). Pre-mortem: lost fact → fact-checker; amounts shown wrongly → checker matcher port + challenger; installs keep old text → Thai Green Curry refresh case + history pin.
  Review: "the marinade oil" chips toasted sesame oil too — name the full key ("the marinade vegetable oil"); "jelly cubes" chips "ice cubes" (cut word); "rinse in several changes of water" chips the cooking water; a comma resets a partial word ("more fish sauce, palm sugar" → say "more" twice). A split the text can't give in a step (coconut milk to crack) goes in the notes. Draft committed locally for the hook, reset and rebuilt after review before the first push, so history only holds shipped versions.

## 2026-12-10 · Own words batch 12 (builder)
- Same ranking (55 unflagged; 53 matched, Apam Balik and Thai Banana Pancakes have no source; only 3 with a 7-word run
  left, the rest by id). Scripts rebuilt in scratch (byte-identical round trip; matcher port); checker also runs the
  render audit's step rules and the wash-test regex. Pre-mortem: lost fact → fact-checker; amounts shown wrongly /
  ingredient lost from a step → checker matcher port + challenger; installs keep old text → Tofu Stir Fry refresh case +
  history pin. Review: a step that pours "over the ice"/"over the tomatoes" or adds "the milk mixture" re-chips a row
  already used — say "into the glasses"/"into the pan"/"the icing base". A source's own fan figure wins over −20°C
  (cupcakes 185/170). Reviewed before the seed commit, so no `-land` branch.

## 2026-12-10 · Own words batch 11 (builder)
- Same ranking (78 unflagged matched; top 25 by per-step 7-word runs,
  ties by id — most have only 1–2 runs left). Scripts rebuilt in scratch (byte-identical round trip; Python matcher
  port of `StepIngredientMatcher` + `IngredientNameFormatter.matchKey`). Pre-mortem: lost fact → fact-checker; amounts
  shown wrongly / ingredient lost from a step → checker matcher port + challenger; installs keep old text → Sichuan-Style
  Braised Tofu refresh case + history pin.
  Review: challenger's 8 fixes were all cooking-mode chips — a bare "water"/"oil" or "the rice" in a step now chips the
  recipe's water/oil/rice row; "the salt for the batter" still chips the marinade's salt too (same key), so say "the batter
  seasoning". Pot Pie now names the filling's "unsalted butter"/"plain flour" (old "the butter" chipped the pastry rows).
  Brief error: "some of" is a partial word (hides the amount) — say "holding back about a fifth" instead.

## 2026-12-10 · Own words batch 10 (builder)
- Same ranking (103 unflagged matched by name id or source URL; Apam Balik
  and Thai Banana Pancakes have no source; top 25 by per-step 7-word runs, ties by id). Scripts rebuilt in scratch
  (byte-identical round trip); checker now ports `StepIngredientMatcher` to flag lost ingredient matches and new
  amount words per step. Pre-mortem: lost fact → fact-checker; amounts shown wrongly / ingredient lost from a step →
  checker matcher port + challenger; installs keep old text → Tomato Tofu Soup refresh case + history pin. Review (both agreed): split lines of the same
  ingredient ("plant-based butter" / "…, very soft"; "fine sugar" / "…, for the meringue"; two vegetable oils) were
  drafted as "some of"/"the rest of" — that hides cooking mode's amount and the text no longer gave one. Name the line
  instead ("the caster sugar for the buns"): the matcher shows both rows with amounts and the text says which.
  Don't add a bare "water"/"flour" the list has as an ingredient when the step means boiling/dusting. Draft committed on
  `agent/own-words-10-draft` (hook wants a clean tree); the landing branch got one seed commit after review.
  `poultryWashCopyRefreshes` now takes the newest *washing* history copy: a rewrite of a washed recipe ships a pat-dry
  version into the history.

## 2026-12-10 · Raw poultry/meat washes (builder)
- Fixed by exact string replacement in `recipes_curated.json` + `recipes_seed.json` (generator copies steps verbatim),
  history regenerated (only shipped versions: intermediate branch versions equal today's or main's). Wording drops
  only the wash ("pat dry with kitchen paper"); Slow Cooker Curry's "Clean" read as trim fat. Herbal Chicken Soup keeps
  its rinse — the chicken is blanched first. Hakka velveting: "rinse well" dropped, baking soda cut to "a small pinch"
  so no rinse is needed. The test regex is a pin, not a parser: word order like "give the chicken a rinse" and the
  Hakka phrasing needed their own alternatives; "chops?" left out (matched "chop the tomatoes").
  Pre-mortem: a wash phrasing the regex misses → food-safety reviewer's own searches; installs keep old text →
  refresh cases + history pin; drift gate fails on escaping → strings had no escapes (challenger checked).

## 2026-12-10 · Own words batch 9 (builder)
- Same ranking (130 unflagged left, all matched by source URL; top 25 by per-step 7-word runs, ties by curated key:
  Seafood Paella … Matcha Steamed Cake). Scripts rebuilt in scratch (byte-identical round trip of both JSON files);
  local checker now also compares first durations per step, °F, raw-meat washing and the render audit's step rules.
  Review fixes came after the first push → landed from `-land2` (`-land` red: "fat log" in a vegan step) (cherry-picked pin + one seed commit), history 1240 → 1265.
  "Most of" isn't a partial word to the matcher — use "some of … (about three-quarters)". An ingredient named
  "X or Y" must be named in full or by its head word in steps ("cornstarch" alone misses "cornstarch or potato starch").
  Added a 74°C doneness check to the air-fryer wings (source gives it). Same-name split lines (salt for the meatballs /
  for the sauce) can't be fixed by wording → existing Inbox 🟡 matcher item.
  Pre-mortem: lost fact → fact-checker (caught halved frying time); amounts shown wrongly → challenger's matcher port;
  installs keep old text → Seafood Paella refresh case + history pin.

## 2026-12-10 · Own words batch 8 (builder)
- Same ranking (335/340 curated matched; top 25 unflagged by per-step
  7-word runs, ties by curated key: Mapo Tofu … Chocolate Kunafa). Scripts rebuilt in scratch (byte-identical round
  trip first); 3 drafting agents to a written brief: same step count, each step's first duration unchanged (timers). Landed from `-land2`: the first land branch went red on the render audit ("Pin on…" step).
  Pre-mortem: lost fact → fact-checker; amounts frozen/doubled in steps → checker + challenger; installs keep old text
  → Mapo Tofu refresh case + history pin.
  Review: "quarter"/"last" aren't partial words to the matcher, so oil splits say "some of"/"a little more of"/"the rest of"
  (Inbox 🟡 to add them); equal splits by "half"/"the rest of". Unsafe source advice (rinse raw chicken) is dropped, not reworded.

## 2026-12-10 · Own words batch 7 (builder)
- Same ranking (top 25 unflagged by per-step 7-word runs, ties by curated key: Hotteok … Matcha Pound Cake; ranking,
  checker and Swift-style JSON writers rebuilt in session scratch — byte-identical round trip checked first). Drafted by
  3 agents to a written brief. Review fixes came after the first push, so landed from `agent/own-words-7-land`
  (cherry-picked test pin + one seed commit) to keep the draft out of `seed-history.py`'s lineage; unshallowed first,
  1180 → 1205, 0 dropped. A source that says "no fan" keeps "fan off" instead of the −20°C fan figure (Milk Buns).
  Two equal split lines ("agar agar powder, for the lychee layer" / "…coconut layer") are named "half the" / "the rest
  of the" so `stepGivesAmount` hides the doubled amount; unequal splits stay on the Inbox 🟡 matcher fix.
  Pre-mortem: lost fact → fact-checker; amounts frozen/doubled in steps → checker + challenger's matcher port; installs
  keep old text → Hotteok refresh case + history pin.

## 2026-12-10 · Own words batch 6 (builder)
- Same ranking (top 25 unflagged by per-step 7-word runs, ties by curated key: Aloo Sabzi Tikki … Roasted Butternut
  Squash Soup). Drafted by 3 agents with the batch-5 brief + local checker; reviewed in the working tree *before* the
  seed commit, so `agent/own-words-6` itself holds one seed commit (no `-land` branch needed). Cloud clones are shallow:
  `git fetch --unshallow` before `tools/seed-history.py`, then check the new history only adds the batch (1155 → 1180,
  0 dropped). "Times are estimates" notes stay wherever our prep/cook minutes are still invented, even if the source
  gives some times (challenger: 6 drafts dropped it untruly). Steps name an ingredient by its full head word
  ("cocoa powder", "vanilla extract") — `StepIngredientMatcher` skips generic heads like "powder"/"extract". Inches → cm
  (7 in → 18 cm, 9 in → 23 cm); US quarts → litres rounded up (6.5 qt → 6.5 L or bigger).
  Pre-mortem: lost fact → fact-checker; amounts frozen in steps → checker + matcher port; installs keep old text →
  Aloo Sabzi Tikki refresh case + history pin.

## 2026-12-10 · Own words batch 5 (builder)
- Same ranking (top 25 unflagged by per-step 7-word runs, ties by curated key:
  Tandoori Chicken … Slow Cooker Texas Beef Chili). Drafted by 3 agents to a scratch brief + local checker (7-word runs,
  °F, amounts in steps, duration diff); landed from `agent/own-words-5-land` off main (one seed commit; the review fixes came after the first push). °F figures in the current text converted (sourdough 230/200°C, inside 96°C; milk bread 180°C, 88°C); fan
  figures added where missing; chili's "times are estimates" note dropped (source gives 8 h low / 5 h high / 35 min IP).
  Pre-mortem: lost doneness/time → fact-checker + duration diff; amounts frozen in steps → checker + challenger;
  installs keep old text → Tandoori refresh case + history pin.
  Review: Haleem's "loosen with half a cup to a cup of boiling water" made cooking mode show all 3 cups — amounts in
  words still dodge `stepGivesAmount` unless a partial word (little, more, rest) sits right before the ingredient.
  Batter scoops and dough-piece weights stay in steps (they don't scale with servings).

## 2026-12-10 · Own words batch 4 (builder)
- Same ranking (327/332 matched; top 25 unflagged by copied 7-word runs, ties by curated id: Chicken Mei Fun … Pan-Fried
  Pakistani Pakora). Runs are counted per step, as the Swift test does — joining steps makes false cross-step hits.
  Drafted on `agent/own-words-4`, landed from `agent/own-words-4-land` off main (one seed commit). Steps name an
  ingredient without its amount ("the salt for the meat"): step text never scales, and a number before an ingredient
  makes `StepIngredientMatcher.stepGivesAmount` drop cooking mode's scaled amount (challenger). Serving suggestions
  outside the ingredients (rice, chutney) stay in notes/last step, as before. 180°C sources with no fan figure get
  160°C fan (house convention). Pre-mortem: lost doneness/time → fact-checker + local duration diff; amounts frozen in
  steps → challenger diffed number+unit pairs; installs keep old text → Mei Fun refresh case + history pin.

## 2026-12-10 · Own words batch 3 (builder)
- Same ranking as batch 2 (327/332 matched: curated id via `stableUUID(lowercased source name)` + source URL ↔ seed
  notes URL; top 25 unflagged by copied 7-word runs, ties in curated-key order: Red Lentil Dal … Pakistani Beef Kofta
  Curry). Drafted by 3 parallel agents, 7-word gate run locally before push. Seed patched in Python (notes = new text +
  the old URL suffix), byte-identical round trip of both JSON files checked first. Landed from `agent/own-words-3-land`
  (fresh off main, draft seed commit squashed) because seed-history walks every commit that touched the seed: a draft
  commit in the lineage would ship draft versions as "old copies". `ownWordsCopyRefreshes` now also expects the
  history copy to share name + ingredient names with today's (challenger: an older pre-curation copy would refresh
  too, so the test couldn't tell the lineage). Fact-check kept the mud cake's note without "times are estimates" (its
  source gives ~2 h). Close paraphrase (LCS 0.27–0.53 vs source; batches 1–2 0.14–0.57) stays the accepted standard.
  Pre-mortem: lost doneness/time → fact-checker; step loses its timer → durations checked by both reviewers; installs
  keep old text → Pad Thai refresh case + history pin.

## 2026-12-10 · TasteFingerprint tags by `nameKey` (builder)
- Same `nameKey` as the category fix; a strict superset of the old `.whitespaces` trim, so no tag that matched before stops matching. Pre-mortem: "Quick\n" tag ignored → `tagWithStrayNewline` (5 traits); over-matching → only edge whitespace/newlines collapse; DiscoveryPool tags left for their own Inbox item (WIP=1).

## 2026-12-10 · Settings tab replaces the You avatar (builder)
- Owner taste, final. Root is a grouped list, Profile row first → pushes `YouView` (titled Profile) via `ProfileRoute` on a type-erased `NavigationPath`; `SettingsTabView` is the tab root. Tab bar button matched by label "Settings" (tabItem can't take an identifier). "View all badges" → `badgesRequest` binding + `select(.settings)`; `presentAfterYou`/`youBusy` gone with the sheet. Both reviewers: the sheets moved into the tab rather than disappearing, so the badge reveal now waits while Settings is on screen (`BadgeReveal.isHeld`), as it waited for the You sheet. File-open over any sheet left as Inbox 🟡 (pre-existing for other tabs). Pre-mortem: settings rows unreachable → testSettingsTabShowsTheSettings; View all badges misses the shelf → testBadgeRevealViewAllClosesAndOpensYou; avatar left on a tab → ScreenRulesTests.settingsIsATab.

## 2026-12-10 · TasteFingerprint category by `nameKey` (builder)
- Same `nameKey` as `PlanDeck`/`UseSoon`. Scope: category only (WIP=1); tags' `.whitespaces` trim → own Inbox 🟡. Pre-mortem: "Soup\n" not comforting → `soupCategoryWithStrayWhitespace`; " Dessert " bake missed → `dessertCategoryWithStrayWhitespace`; `nameKey` target membership → CI build.

## 2026-12-10 · Use soon planned names by `nameKey` (builder)
- Same `nameKey` as `isMain` and `PlanDeck`, so Plan's Use soon line and the deck agree on "same dish". Pre-mortem: planned "Curry\n" re-suggested → `planLineSkipsADishPlannedWithATrailingNewline` (both directions); over-matching distinct dishes → only whitespace/case collapse, existing past-day test unchanged. `recipe(in:)` left for its own Inbox item (WIP=1).

## 2026-12-10 · Plan → recipe name fallback by `nameKey` (builder)
- `MealPlanModel.recipe(in:)` uses `nameKey`, the same key as the relink (`MealPlanningManager` `recipeIDsByTitle`) and `UseSoon`, so lookup and relink agree. Accepted: `lowercased()` drops `caseInsensitiveCompare`'s full case folding ("STRASSE"/"straße") on the id-miss path only. Pre-mortem: stray-whitespace name unlinked → `aNameWithStrayWhitespaceStillFindsItsRecipe`; id match lost → `findsTheRecipeById`; deleted recipe resolves → `aDeletedRecipeIsNil`.

## 2026-12-10 · Course-word cuisines hidden at read, imports only (builder)
- Read-time in `mapToRecipeModel`, not a one-off repair write: no data change, nothing to sync, a later save clears it naturally. Imports only (`sourceText != nil`): the editor takes free text, and a cook's "Dessert" is theirs (both reviewers). `RecipeParser.isCourseOnly` skips `decodeHTMLEntities` — it builds a WebKit HTML `NSAttributedString`, too slow per row and unsafe off main (both reviewers). Accepted: imports from before source text was kept, and mixed "Dinner, Italian", still show as saved. Pre-mortem: course still shows → `importedCourseWordReadsAsNoCuisine`; real cuisine lost → its cuisine rows; typed value lost → `typedCourseWordStays`.

## 2026-12-09 · Dinner categories compared by `nameKey` (builder)
- `PlanDeck.dinnerRecipes` and `UseSoon.isMain` both use `nameKey`, fixed together so the deck and Use soon agree on what a dinner is. Kept two call sites rather than one shared helper (different fallbacks: the deck offers everything when no mains). Reversed 2026-12-11: the rule is shared (`RecipeCourse`), the fallback stays in `PlanDeck`. Pre-mortem: "Main\n" not a dinner → `dinnersIgnoreNewlinesInTheCategory`; Use soon hides → `planLineCountsAMainWithATrailingNewline`; non-mains leak → existing `dinnersAreMainsAndSoups` / `planLineSuggestsMainsOnly`.

## 2026-12-09 · Plan deck compares cuisines by `cuisineKey` (builder)
- `PlanDeck.cuisineKey` now wraps `RecipeFilterCriteria.cuisineKey` (newlines trimmed) and the "A night of X food" reason trims newlines too. Pre-mortem: (1) imported "Italian\n" two nights running → `varietyIgnoresATrailingNewline`; (2) reason shows a stray newline → `cuisineReasonDropsANewline`; (3) blank " \n" cuisine names an empty cuisine → `blankCuisineGivesNoCuisineReason`. Not done (WIP=1): `dinnerRecipes` category trims `.whitespaces` only → Inbox.

## 2026-12-09 · Course words aren't an imported cuisine (builder)
- `RecipeParser.cuisineName` skips course/meal words (a fixed lowercased set) and takes the next named entry ("Dinner, Italian" → Italian). Inline lowercasing, not `RecipeFilterCriteria.cuisineKey`: the share extension compiles this file but not RecipeFilterCriteria. Rejected: dropping at display/badge time (every reader would need it); migrating saved recipes (pre-freeze; import-time only). Joined values ("Lunch/Dinner", "Breakfast & Brunch", `;` lists) count as courses when every part is one (both reviewers). **Pre-mortem:** (1) real cuisine dropped → `realCuisinesAreKept`; (2) JSON-LD array path misses it → `jsonLDCuisineArraySkipsCourseWords`; (3) WPRM path → `wprmCourseWordIsNotTheCuisine`.

## 2026-12-09 · Globetrotter counts real cuisines only (builder)
- Owner's 2026-11-25 answer: no category fallback; earned badges stay (no revoke path touches non-collection badges). Accepted: progress can drop and bundled-only cooks reach 0 until cuisines are set.
- Reused `RecipeFilterCriteria.cuisineKey` so the badge and the filter sheet agree on spellings. Rejected: a course-word blocklist here — belongs at import (Inbox 🟡).

## 2026-12-09 · Name-linked plans re-point `recipeId` (builder)
- Relink by title only when the title is unique in the library and only for today-or-later plans (past rows aren't rewritten, same reason as the rename fix).
- Gated on `RecipeStoring.holdsWholeLibrary` (loaded, store open, sync off): with iCloud on, a plan row can arrive before its recipe, and a same-titled sample (fixed id) would take the link for good on every device — both reviewers found this. Rejected: relink on every list change (that bug); relink on user action only (misses reminders/Siri). Sync-on relink waits for a reliable "first import done" signal (Inbox).
- The display fallback `MealPlanModel.recipe(in:)` stays; the relink just saves what it already shows (and is stricter on shared titles).

## 2026-12-09 · Plan names follow a renamed recipe (builder)
- Write-through, not render-time lookup: reminders and the Siri dinner intent read the stored `recipeName`, so it has
  to change; render-time lookup alone would leave them stale. Matched by id only (the name fallback can't be stale).
- Past plans are left alone: every rewrite syncs the whole row, and a stale copy could undo a Made it marked on another
  device (reviewer + challenger). A brief old/new flip between devices when plan rows sync before the recipe row is
  accepted — it settles when the recipe row lands.
- The manager keeps the last titles and reapplies them after reload/merge/restore (both reviewers: plans arriving later
  stayed stale). The trigger lives in a tiny child view of ContentView so the root doesn't observe `recipes`.

## 2026-12-09 · Difficulty label (builder)
- A label reads with a colon/dash, or with a level word straight after it — the Inbox's "require the colon" alone
  dropped stat-row tables ("Serves 4 Difficulty Easy" from `<td>`s; reviewer + challenger). The value is cut at a digit,
  the next `Word:` / `Word time|level|size:` label or a camel glue only once it has named a level, so "3/5 Medium",
  "1 (Beginner)" and "Not too hard: a weeknight dish" stay whole. The level-word lookahead reuses
  `Difficulty.levelWordPattern` (one word list). Rejected: dropping level words inside hyphenated compounds
  ("hard-boiled") — the digit cut covers the reported case and keeps "Medium-hard".

## 2026-12-09 · Glued web text, label left side (builder)
- **Inbox 🟡 glued left side** (landed 99c281a): in `durationUnit(wordBreak: false)` an hour's bare minutes join a minute range that ends at the line end or a glued `rangeEndLabels` word, and join a range to hours whose unit ends at `\b`, a digit or a glued `rangeEndLabels` word; `unitEnd`'s all-caps glue also takes title-case labels (`gluedTitleLabels`). Rejected: `unitEnd` for the hour lookahead (first version) — "1 hr 30 - 2 hrsIngredients" became 90, a value not on the page (challenger). Accepted: lowercase glue ("minservice") joins since labels match case-insensitively, as in `unitRangeTail`. Pre-mortem: (1) step/ingredient word glued after a range summed → Active/Rest/Ingredients/hourglass rows; (2) all-caps ingredient read as unit → existing "5 MINT LEAVES" row; (3) text labels change → reviewer checked `wordBreak: true` is equivalent.

## 2026-12-09 · Glued web range end (builder)
- **Inbox 🟡 `unitRangeTail` glued word break** (landed 437302e): `rangeOrClockTail(wordBreak:)` / `unitRangeTail(wordBreak:)` — on web text the range end's unit word ends via `unitEnd`, and the phrase may end where a digit or a next label (`rangeEndLabels` = `gluedLabelWords` minus REST/ACTIVE, case-insensitive) is glued on; two glued digits after an hour word are its minutes ("1hr30"). Rejected: any `\B` as phrase end (first version) — "10 minutesActive" summed the step to 70 (reviewer). Accepted: other glued step words not in the label list keep the left side. Left: left-side bare-minutes lookaheads not glue-aware → Inbox 🟡. Pre-mortem: (1) step after a glued range summed → Active/Rest/Chilling rows; (2) ingredient glued word read as unit → "hourglass" row; (3) text labels change → reviewer checked `wordBreak: true` is equivalent.

## 2026-12-09 · Web label unit word-break (builder)
- **Inbox 🟡 web label unit word-break** (landed 6dda87e): `RecipeParser.unitEnd(wordBreak: false)` — a unit word ends at `\b`, a digit, a lowercase→capital join (`(?-i:)` keeps it case-exact) or, all-caps, a glued label word (`gluedLabelWords`, seed-corpus "20 MINUTESCOOK TIME"); lone h/m always need `\b` ("10 mL"). Rejected: `cleanHTML` turning inline closes into spaces (the backlog's plan) — splits wprm fraction spans "1</span><span>/</span><span>2" and doesn't help text glued without an opening tag. Accepted: lowercase glue "minutesyield" and all-caps glue onto a non-label word stay unread. Pre-mortem: (1) glued web times stop reading → existing "minutesYield"/"minsServings" rows + corpus row; (2) ingredient words still read as units → `unitPrefixIsNoDuration`; (3) text labels change → reviewer checked `wordBreak: true` is equivalent.

## 2026-12-08 · cleanHTML omitted closes (builder)
- **Inbox 🟡 `cleanHTML` omitted close tags / case-insensitive tags** (landed 350682b): break on the *opening* tag of the next cell, after the close rules — `<tr>`/`<dt>` → line break unless one (plus up to 40 spaces/tabs, bounded ICU lookbehind) is already there, `<td>`/`<th>`/`<dd>` → space; `\b` keeps `<thead>`/`<tbody>`/`<track>` out. Rejected: `<li>`/`<p>` opening breaks (out of the item's scope; no evidence). Accepted: custom elements like `<td-x>` match (`\b` at `-`). Pre-mortem: (1) well-formed tables gain blank lines → existing exact-string tests + "</tr> <tr>" row; (2) `<SCRIPT>` text leaks into page text → new case; (3) yield glues across an omitted close → `omittedCloseYieldStaysApart`.

## 2026-12-08 · cleanHTML cells (builder)
- **Inbox 🟡 `cleanHTML` cell gluing** (landed 8afe1e5): `</td>`/`</th>`/`</dt>` → a space, not a line break — a row's cells and a term with its definition read as one line ("200g flour", "Difficulty Easy"); `extractDifficulty` takes `[ \t]*` after its label, so a break after `</dt>` lost "Difficulty</dt><dd>Easy" (reviewer). The cell regex eats the source whitespace after the tag (indented markup) and runs before block closes, else "</td></tr>" swallows the row's break (CI 48156081245). Rejected: breaking on opening tags too (omitted close tags) — kept to the item; Inbox 🟡.

## 2026-12-08 · No-break spaces in times (builder)
- **Inbox 🟡 U+00A0 in web times** (landed 4a124d3): fold in `NumberText.plain`, not `cleanHTML` — pasted text and step timers carry `&nbsp;`-decoded spaces too, and every time/amount parser already runs `plain`. All fixed-width Zs spaces fold (U+00A0, U+2000–U+200A, U+202F, U+205F, U+3000), not U+2028/2029 (line breaks). Rejected: widening each `[ \t]` gap to `\h` (many regexes, easy to miss one). Cost: the fast path is skipped on more web text (speed only).

## 2026-12-08 · Text label left-side fraction (builder)
- **Inbox 🟡 text label left-side fraction** (landed 91cbedc..1bca61f, builder 2026-12-08): `TextRecipeParser.timeAmount`'s fraction lookahead now accepts a unit after a range's other end (`RecipeParser.timeAmountPattern`), not a full switch to the web pattern — the text label still needs a unit so "Cook ½ cup onions" can't hide a later label. Pre-mortem: (1) "1½ to 2 hrs" still 1 → new `rangesAndClockTimes` rows; (2) "Prep 5-10 1/2 cup" starts reading the fraction → existing row; (3) web/text disagree → parity rows in `ISO8601DurationTests.unitRange`. Challenger + reviewer: a glyph right end with words after it then read the left glyph alone — `rangeOrClockTail` now takes a bare glyph end and both share `rangeJoiner`.

## 2026-12-08 · One way into Settings (builder)
- **Inbox 🐞 Two ways into Settings** (landed 72e02de): keep the top-bar gear, delete the bottom row (owner looked at the top first; one tap). Guard is a source scan (`ScreenRulesTests.oneWayIntoSettings`: exactly one `showSettings = true`, in YouView) because UI tests only run nightly/dispatch. Pre-mortem: (1) Settings unreachable → `testYouGearOpensSettings` + every screenshot that calls `openSettings`; (2) row comes back → `oneWayIntoSettings` + UI assert `me.settings` absent; (3) UI helpers still wait for `me.settings` and time out → dispatched UI shards on the branch.

## 2026-12-08 · Range fraction on the right side (builder)
- **Fraction on a range's right side** (landed f9ac5ee): one `RecipeParser.fractionPart` (" 1/2", "-1/2", "½") and `timeAmountPattern` feed the web label amount, `unitRangeTail`'s range end and `rangeOrClockTail`'s upper bound. In `rangeOrClockTail` (unit optional in text labels) the fraction needs a time unit after it, so "Prep 5-10 1/2 cup" stays 10. Accepted: "10 - ½ hour" reads 10½ hours (TimeExtractor's documented dash-before-glyph rule). Left for its own Inbox item: text labels' left-side fraction ("1½ to 2 hrs") and U+00A0. Pre-mortem: (1) bad regex → `try?` nil kills all label times — existing label tests; (2) cup fraction read as time — pinned; (3) web "h" unit — none, own Inbox item.

## 2026-12-08 · Text label bare minutes (builder)
- **Bare minutes after hours in labels** (landed c8a48c0): the label regex takes "1h30" / "1 hr 30" only when the bare number ends the line, is a minute range ending the line ("30-45 min", "30 to 45 min" → TimeExtractor's 105), or leads a range to hours ("- 2 hrs"); 0–59 only. Rejected: any punctuation/dash after the number (challenger + reviewer: "1 hr 4-6 servings" → 64, "1 hr 2. Preheat" → 62). Accepted: "1 hr 30, serves 4" and "1 hr 30 – 2 hr 15" stay under-read (as before).

## 2026-12-08 · Label vs bare range rule (builder)
- **One range rule** (landed 3441578): `TimeExtractor.unitRangeMinutes` = right ≥ left ? right : left + right, used by `RecipeParser.rangeMinutes` (labels) and `upperBoundOfUnitRange` (bare). Rejected: larger side (`agent/label-bare-range`, green) — it lowered saved bare times ("1 hr - 30 min" 90 → 60, timer ends early) and needed a `rightIsOneDuration` regex that split "(rest)" label 25 / bare 40 (challenger, verified). Accepted: a label with words after the range ("25 min - 15 min rest", "5 minutes per side") keeps its left side while the bare time sums — pinned label tests, comments say so. Pre-mortem: (1) saved recipe times change → bare path unchanged (reviewer traced 9 cases equal on main); (2) label and bare disagree → `labelAndBareAgree`; (3) a temperature or step read as a range → existing `notAUnitRange` rows.

## 2026-12-08 · At home search render (builder)
- **At home search render** (landed 654dbe6, builder 2026-12-08): new pure `GrocerySuggestions`
  (free-text row + catalog matches + aisle) made once per `searchText` change into `@State`; "already added" via a
  name-key Set built once per render (was `items.map` per row). Rejected: `MemoCache` on `searchFoods` (rule says
  @State; cache would still rebuild rows per render). Pre-mortem: (1) suggestions stale after typing → `onChange(of:
  searchText, initial: true)` + UI test `testZZZZGroceriesFromPlan`/`testGroceriesSearchResultsPassesAudit`;
  (2) ✓ wrong after add → `knowsWhatIsAlreadyAdded` pins parity with `GroceriesMode.contains`; (3) free-text/divider
  rules drift → `GrocerySuggestionsTests` + `GrocerySearchResultsViewTests`.
  Then the challenger showed the real cost was the catalog search itself (cache thrash) — fixed in the engine too; `onChange` one-frame lag accepted (CHALLENGES).

## 2026-12-08 · Plan week Month dots (builder)
- **Plan Month dots** (landed b312ea8, builder 2026-12-08): each Month day keeps its dinner photo and adds a
  row of dots, one per other meal (pure `PlanDay.otherMeals`, same dot as the week strip); a day without dinner keeps
  the photo's space so dots line up. VoiceOver reads every meal by name (`PlanDay.monthCellLabel`: "Today, Wednesday
  18 November, breakfast: Porridge and dinner: Curry"; past days add ", cooked"; empty = "nothing planned", as the
  strip). Past days now show their cooked meals' dots too (dimmed), matching the week. **Pre-mortem:** (1) dots push
  the cell taller / clip at large text → shot 72-plan-month (the UI flow now plans a breakfast first, so the shot
  draws a dot and asserts the label names it — challenger found the shot had no dots); (2) a twin plan draws two dots → `monthDotsAreOnePerOtherMeal`;
  (3) label drops a meal or misorders → `monthCellSaysEveryMeal`.

## 2026-12-07 · Plan week Fill the week (builder)
- **Plan redesign (5) Fill the week** (`agent/plan-fill-week`, builder 2026-12-07): label "Fill the week for me" from the
  owner-picked mock-up; deck keeps its "Plan my week" title (Privacy 4.2/4.3 name it) and `plan.planMyWeek` id (UI tests).
  `PlanWeek.Action.getGroceries` removed, not kept hidden — Groceries' "From your plan" card owns plan → list. Pre-mortem:
  (a) button off-screen under a long day → Screenshots `testZZZPlanMyWeek*` taps it; (b) full week still shows a button →
  `PlanWeekTests.aFullWeekAheadOffersNothing` + UI assert; (c) cook can't find groceries → Groceries tab card (shot 59).

## 2026-12-07 · Plan week Use soon (builder)
- **Plan redesign (4) Use soon** (`agent/plan-use-soon`, builder 2026-12-07): reuses `UseSoon.pairs` (Today's ranking, dead since Today went) via `UseSoon.planLine` instead of `PantryExpirySuggestions` (which has no expiry day, so it can't say "still good that day"). Shown only on a day from today with no dinner; items gone off before that day are dropped first; mains + soups only, strictly (no `PlanDeck.dinnerRecipes` fall-back — the bug was cake for dinner); food preferences filter before ranking. Tap = `addToPlan(.dinner)` (toast + Undo), no sheet. Lines precomputed off-main for today…+3 with upcoming plans + weekly dinners (`upcomingPlans`), recomputed when they, inventory, At home items, recipes or preferences change; `planLine` skips taken nights (weekly too) and dishes already planned from today on (id or name), and the view re-checks dinner so a tap hides the line at once. Review round 1 (reviewer + challenger): fixed stale `pantryExpirySuggestions` animation key (build break), same-dish-twice, weekly dinners, untested production guard; accepted: no refresh at midnight while foregrounded (only misses a line), tap plans at once (spec). Rejected: line on a day that has dinner (tap would replace it). `PantryExpirySuggestions` + its tests now unused → Smells follow-up (WIP=1). Pre-mortem: (1) cake/dessert suggested → `planLineSuggestsMainsOnly`; (2) lemons gone by Saturday still suggested → `planLineUsesOnlyWhatIsStillGoodThatDay`; (3) tap doesn't plan / line stays → UI `testZZZPlanDayUseSoon` + shot 75.

## 2026-12-07 · Nightly testZZZZGroceriesFromPlan (builder)
- **At home search wait 5 → 15 s** (`agent/groceries-shop-tick-order`): no app change. The ticked row stays in
  place (`ShopTrip` orders by aisle, a tick dims in place), staples aren't in this flow, names match by `nameKey`;
  the green 12-06 log shows the "Already in kitchen" button missing every poll and found only on the post-timeout
  check. Rejected: reordering the scroll-to-end check before the tick (first guess, disproved by that log and
  reverted). The slow search render is its own Inbox 🟡, not bundled (WIP=1).

## 2026-12-07 · Plan week header (builder)
- **Plan header (redesign slice 1, 2026-12-07):** one line "‹ 30 Nov – 6 Dec ›" + a plain "Month"/"Week" text
  button (id `plan.mode`, label = the other view, so UI tests' `buttons["Month"]`/`["Week"]` still work). Every week
  shows its dates (`PlanWeek.title(nights:)`); "This week" survives only for VoiceOver (`spokenTitle`). Today link kept
  when stepped away — dropping it leaves no one-tap way back after swiping weeks. **Pre-mortem:** (1) line overflows
  on a small phone / large text / long locale dates with Today + Month → `ViewThatFits` drops the links to a second
  line; `testTabActionsSitBelowTheTitleRow` steps a week ahead and asserts title, Today, Month hittable (shot 64 is
  NOT stepped away — challenger); (2) Month toggle
  breaks switchMode → screenshot test taps Month/Week (72); (3) VoiceOver loses "this week" → `nearWeeksAreNamedAloud`.
  Title formats in the passed calendar's zone/locale (both reviewers: the test failed west of London).

## 2026-12-07 · Clear past plans removed, tidy on open (builder)
- ⋯ menu, confirm dialog and `pastPlanCount` gone; `MealPlanningView.onAppear` calls new `tidyPastPlans(knowing: recipes)` = `pastPlans` (newest weekly copy kept) ∩ plans whose recipe is loaded — rejected plain `clearPastMealPlans(keepingCookedIn: recipes)` on open because an empty/partly-synced recipe list would delete legacy-cooked plans (cooked via `lastCookedAt`, shown on past days). **Pre-mortem:** (1) deletes a visible plan → `TidyPastPlansTests.onlyPlansPlanHidesGo`; (2) recipes not loaded yet → `planWhoseRecipeIsNotLoadedWaits`; (3) weekly repeat stops → `weeklySeriesKeepsItsNewestCopy`; UI `testTabActionsSitBelowTheTitleRow` asserts no ⋯/Clear past plans.
- Review: reviewer + challenger both found a cooked-elsewhere plan could be deleted before sync (local delete wins `SyncMerge`) → only plans over `tidyGraceDays` (7) old are tidied.

## 2026-12-07 · Plan week day strip (2)+(3) (builder)
- new pure `PlanDay` (cells, meals, actions, hint) + `PlanDayStrip` + `PlanDayView` replace `WeekDinnersView`/`WeekDinnerEmptyTile` in Week; Month unchanged (still opens `PlannedMealsSection`). Dinner card first, then Breakfast, Lunch, Snack-if-planned — the chosen mock-up's order; the BACKLOG test line's "in that order" read as the four meals all showing (owner can say if they want strict time order). ⋯ gone: tap opens, swipe left takes off (`SwipeToRemove` shared), long-press = Cook / Move to… (one-off dinners) / Repeat weekly / reminders / Take off, so week mode keeps the repeat + reminder controls the tapped-day section had. Past week opens on its Monday (read-only). `PlanWeek.pastToFold` deleted (no fold). Screen rule 5 now conflicts for Plan (owner 2026-12-07 overrides: past days shown) — DesignSystem.md updated on landing. Pre-mortem: (a) breakfast still invisible → `PlanDayTests.aDayWithOneMealShowsIt` ×4 + `PlanDayViewTests`; (b) long-press menu/drag/swipe fight each other → UI tests `testZZZPlanMyWeek` (Move to… via long-press) + `testZZZPlanMyWeekAgain` (swipe); (c) strip too cramped at AX sizes / past days look dead → Screenshots 54/64/70 look.
- Review follow-ups: after Sunday midnight a picked day from next week re-shows its week (`refreshAfterMidnight`); a dropped dinner opens its new day; a day with breakfast, lunch and dinner offers a free Snack row (else no route to a snack in Week).

## 2026-12-07 · Unit range with bare minutes on the left (builder)
- Left side may end `h…[ \t]*<number>` (the minutes of an hour amount); a bare number after a minute word is not part of it ("5 min 10 - 15 min" stays 20 — tested mutation). `[ \t]*`, not `\s*`: across a line break the number is the next step's range (challenger). Rejected: any unit + bare number (breaks the minute case). The right ≥ left guard keeps "1 hr 30 - 45 min" = 105.

## 2026-12-07 · Label times with a unit range (builder)
- one shared `RecipeParser.unitRangeTail` (named groups rangeTail/rangeEnd) on both label regexes (RecipeParser `extractTime`, TextRecipeParser `extractMinutes`) + `RecipeParser.rangeMinutes` = max of the two sides. The tail must end the phrase (line end / punctuation): challenger found "25 min - 15 min rest" → 40, "15 minutes - 2 hours chilling" → 120, "1 hour - 10 minutes active" → 70 with a bare tail. Rejected: passing the whole span to `TimeExtractor` (sums a descending pair). `between … and …` on RecipeParser's label only (TextRecipeParser labels need a number right after). Pre-mortem: (1) temperature/ingredient/step after a dash swallowed → `notAUnitRange`; (2) next line's bullet joined → tail is [ \t] only, `dashOnNextLineIsNotARange`; (3) same-line run-on text after the range ("… 1 hour Serves 4") drops the tail → old left-side value, safe.

## 2026-12-07 · Time ranges with a unit on each side (builder)
- `TimeExtractor.upperBoundOfUnitRange`: left side ends in a unit word, then "to"/dash, then an h…/m… amount; read the right side alone. Only when right ≥ left — else the dash separates two steps ("25 min - 15 min rest" → 40, challenger) and the old sum stands; a non-time right side (temperature) is not a range. "between X and Y" → "X to Y"; a plain "and" stays a sum. Rejected: a one-pass segment scanner (challenger's alternative) — bigger rewrite of a hot path for the same cases. Pre-mortem: (1) "1 hour and 30 minutes" read as a range — pinned; (2) step dash shortened — pinned; (3) temperature read as minutes — pinned.

## 2026-12-07 · Label time spans (builder)
- one shared `RecipeParser.rangeOrClockTail` (range upper bound via dash/"to", or ":mm") after the first number, [ \t] only so a bullet "- 2" on the next line is not a range; `extractTime` rebuilt as one label regex → whole span → `TimeExtractor` (was first int × 60 if "hour"). A clock needs no unit; any other amount still needs one ("Cook time: 3 steps" stays nil). Pre-mortem: (1) a method line "cook 2-3 minutes" now wins as 3 not 2 — same first match, tests `rangesAndClockTimes`; (2) a bullet on the next line joins as a range — `dashOnNextLineIsNotARange`; (3) a lone "Cook time: 3 steps" turns into minutes — `noDurationGivesNil`. Review: a clock on the line after the label (video chapters) reads its first number only; web labels tried in their old order.

## 2026-12-07 · Worded time ranges and h:mm (builder)
- "to" between two numbers becomes a dash so the existing range rule takes the upper bound; h:mm runs first and eats its unit word (any `h…`/`m…` word, so "horas"/"heures" can't scale it again); a minute word makes it m:ss (challenger). Seconds are dropped. Ranges with units on both sides ("45 minutes to 1 hour") left as a separate 🟡. Pre-mortem: (1) "1:30-2:00" sums → test; (2) "1:30 hours" ×60 → test; (3) "up to 30" breaks → test.

## 2026-12-06 · Text import time amounts (builder)
Label regex group 1 is a shared
  `timeAmount` (fraction first; any fraction needs a time unit after it, reviewer + challenger; else "3/4" stops at "3"; `[ \t]` only so a next-line "1/2 cup" stays out); TimeExtractor
  still does the maths. Ranges ("10-15 min" → 10) left as before — separate 🟡. Pre-mortem: (1) "3/4 hour" → 3 —
  `fractionalTimeAmounts`; (2) next-line ingredient fraction joins the time — `fractionOnNextLineIsNotATime`;
  (3) whole-number times regress — existing `hourAwareTimeExtraction` + fixture suites.

## 2026-12-06 · One dash-join helper (builder)
- `NumberText.joiningDashedFractions(_:acrossSpaces:)` is the one dash rule. Spaced "1 – ½" joins only in recipe-time fields (`TimeExtractor`, one duration per field); step timers and ingredient lines keep a spaced dash as punctuation — the item's ask (join `\s*` everywhere) was dropped after both reviewers found "gas mark 4 – ½ hour" → 270-min timer and "3 – ½ cup milk" → 3½. Gap is `[ \t\u00A0]*`, never a line break. Pre-mortem: gas-mark timer (test), numbered OCR line (test), NBSP in a time field (test).

## 2026-12-06 · Dead old timer (builder)
- retired `recipeTimer.*` keys cleared at launch via `LocalStore.retiredKeys` (not the Reset list — they're stale state, not settings; launch clears them on upgrade without a Reset). Pending "recipe-timer-complete" notification left to fire once (harmless; taps route to CookingTimers). Pre-mortem: (1) something still references the old timer → build breaks / `oldTimerIsGone` scan; (2) clear removes a live key (`timerNotifications`, `rf.*`) → `clearRetiredKeys_removesTheOldTimerState_andLeavesTheRest`; (3) pbxproj left dangling → CI build.

## 2026-12-06 · One timer home in cooking (builder)
- `CookingTimers` is the one timer: cooking-mode toolbar timer dropped (owner 2026-11-25), recipe-page control moved
  onto it with `recipeKey` (round-1 reviewers agreed a recipe-page timer otherwise vanished in cooking mode).
- Timers now persist (UserDefaults, local only, like the old recipe timer did) — reverses slice 3b's "app session
  only": both round-2 reviewers showed a closed app left an unstoppable alert and a second one on re-Start. Done timers
  come back for 30 min only. UI-test launches clear the key. Privacy 4.2 "app preferences and settings" left as is
  (list isn't exhaustive; old timer state was already stored).
- No-cook-time picker → preset menu 5 min–2 h; "Set New Timer" dropped (stop + start). Recipe timer named
  `CookingTimerName.recipe` (≤3 words) so a pill stays short. Notification tap does nothing (pill shows Done).
- Old `RecipeTimerManager`/`CookTimerView` left in place, now unused → Inbox 🟡 deletion (WIP=1).
- Pre-mortem: (1) old timer reachable again → `cookingHasOneTimerHome` source scan; (2) recipe/step key clash →
  `recipeKeyIsNotAStepKey`; (3) lost on relaunch → `timersSurviveRelaunch`, `oldDoneTimersAreDropped`.

## 2026-12-06 · Plan deck counts weekly dinners (builder)
- Chose `MealPlanningManager.weeklyCopies` (the projection propagation runs) over a new `PlanDeck.weekPlans`: the first
  version re-derived weekly copies and put one on nights already holding a one-off dinner (dish wrongly held back, wrong
  cuisine for variety) — reviewer + challenger agreed. One source of truth for "what's on a night".
- Called from the view (precedent: `sortedOrderedMealTimes`) so Domain `PlanDeck` doesn't depend on Persistence.
## Item decisions
- **Inbox 🟡 whitespace-only unit** (`agent/whitespace-unit`, builder 2026-12-05): trim once in the private
  `ShopTrip.amount(quantity:unit:)` (every amount, single and merged rows, goes through it); share text keys its
  space off `ShopTrip.amount(item).isEmpty` instead of re-deriving the lone-1 rule (DRY). Trimming at save time
  rejected — would touch persisted/synced data. Pre-mortem: (1) padded known unit " g " stays unpluralised/spaced →
  `amountTrimsTheUnit`; (2) blank-unit item merged with no-unit item shows "3  " → `mergedRowTrimsUnits`; (3) share
  text keeps a double space → `shareTextTrimsBlankUnit`. No UI layout change, so no screenshots needed.
- **Inbox 🟡 shop mode lone "1"** (`agent/shop-lone-one`, builder 2026-12-05): only single-item rows reuse `ShopTrip.amount(_:)`; merged rows keep summed totals so "1 + 1 cup" still shows the 1 (blanking a lone-1 total inside the join was rejected — it would hide that). Pre-mortem: a merged pair reading "" (caught by `loneOneRowHasNoAmount` "2"), To buy/shop mismatch (test compares with `ShopTrip.amount`), VoiceOver trailing comma (view reads "In the basket" alone).
- **Inbox 🟡 CategoryClassifier "tin" + prep notes** (`agent/classifier-tin`, builder 2026-12-05): a trailing tin is equipment only when no food keyword precedes it, so "chopped tomatoes 400g tin" stays Canned; bakeware whose first word is a food keyword (pie, bread, swiss roll) is listed in `equipmentPhrases`. Sold-as parts: rejected a closed "amount words" list (both reviewers: "1 large tin", "14-ounce tin" regress) — a part counts when it ends in the form, or opens with it followed only by and/drained/rinsed/defrosted/thawed or "in …". Accepted: "berries (fresh or frozen)" → Produce; a lone "1 tin" → Other.
- **Inbox 🟡 success toast copy** (`agent/import-toast-copy`, builder 2026-12-05): `addRecipe` takes `RecipeImportNote.SaveSource` (imported/added), not a `RecipeImportNote` — a free note would let a failure/notice glyph follow a successful save (challenger). Rejected: a view test for the .imported/.added choice at call sites (view code; low impact, wrong verb only).
- **Inbox 🐞 Nightly `testZZZZGroceriesFromPlan` red** (`agent/groceries-from-plan-order`, builder 2026-12-05): not a regression of cb2a92e — test-order dependency. Evidence: run 47470887969 shard 1 dump shows To buy already holding the first bundled recipe's ingredients (testCaptureScreenshots "Add all" earlier on the shard) and `-seed-tonight-plan` plans that same recipe, so `WeekGroceryPlan.needsMore` is rightly false. Shards are dealt by duration, so the order changed when the test list changed (12-04 shard 1 also ran EstimateAmounts etc. and passed). Fix: the test empties To buy through its own menu first (no app change, no assertion weakened). Rejected: changing the seed hook's recipe choice (still order-dependent). Pre-mortem: menu label drift → helper asserts fail loudly; At home items covering the plan → card still hidden (not seen in the dump); dialog button not found → assertion names it.
- **Inbox 🟡 Made it sheet calm icons** (`agent/made-it-calm`, builder 2026-12-05): ✓/flame/fork → accent; the
  milestone icon keeps `Badge.color` — it shows one badge, matching BadgeReveal/CookingStoryCard, not an icon set.
- **Inbox 🐞 `RecipeImportToast` ✓ on failure** (`agent/import-toast-kind`, builder 2026-12-05): `RecipeImportNote` in
  `SharedImportPlan.swift` (no new file) with three kinds — a duplicate share is a notice (ⓘ), not a failure. Glyph
  changes only; colour stays accent (Rule 7: status colour must come with words, and the words already say it).
- **Inbox 🐞 Plan feels dinner-only** (`agent/plan-any-meal`, builder 2026-12-05): meal is a visible segmented
  control, not the old title menu (owner: "why can you only add dinner?"). Default = recipe's own meal via
  `PlanDayChoices.mealTime(for:)` (category contains "breakfast" → Breakfast, else Dinner; no lunch/snack inference —
  categories don't carry it). Weekly-copy lookup generalised to any meal (`PlanDayChoices.meal`), matching
  `weeklyCopies`, which already copies every meal. Move to… keeps the plan's meal and no picker (only dinners reach
  it). Toast names non-dinner meals since the sheet that chose them has closed. Plan my week stays dinner-only.
- **Inbox 🟡 Rule 7 hues left in Groceries rows** (`agent/groceries-row-hues`, builder 2026-12-04): "In kitchen" tag →
  neutral pill (`.primary` text on `Color.primary.opacity(0.08)`). Rejected: accent text on an accent 12% capsule
  (~3.5:1 in Dark, breaks DesignSystem 2026-10-09 "no accent content text on frosted"), filled accent pill (a
  hand-rolled accent button — `accentButtonsArePrimaryButton` red — and loud beside the row's controls). Pin swipe →
  `Color(white: 0.4)`: the swipe glyph is always white and both the accent and system greys turn light in Increase
  Contrast + Dark. Added ✓ → accent (an icon, and the button's label says "Already in …"). Other bare `.green` ✓s
  elsewhere → own Inbox 🟡 (WIP=1). Pre-mortem: (1) tag unreadable → contrast reasoning + challenger; (2) scan
  false-positive on these files → CI green; (3) UI tests keyed on colour → they use ids/labels (challenger checked).
- **Inbox 🟡 Groceries search Add pill / ✓ width** (`agent/add-pill-width`, builder 2026-12-04): the ✓ draws over the hidden Add pill in a
  `ZStack`, so both states share the pill's own width at every text size (rejected: a fixed width on both — breaks
  with Dynamic Type). ✓ colour (`.green`) left to its own Inbox 🟡 (WIP=1). Pre-mortem: (1) hidden pill still read by
  VoiceOver → the button's own `accessibilityLabel` replaces its children (label test); (2) ✓ missing when added → ViewInspector test;
  (3) pill visible behind ✓ → opacity test.
- **Inbox 🟡 Fruits aisle icon** (`agent/fruits-icon`, builder 2026-12-04): `basket.fill` (SF Symbols 3, iOS 15+) over `leaf`/`carrot` variants already taken by other aisles; shares a glyph with Kitchen inventory `.grains`, which no view renders beside aisles. Guard test rejects any `apple*` symbol on aisle lists. Red run skipped — failure is deductive.
- **Inbox 🟡 Rule 7 rainbow icon sets** (`agent/rainbow-icons`, builder 2026-12-04): Add a recipe tiles take `AppTheme.accentColor` (the per-option `color` is gone, not set to accent, so no one re-adds hues); the glyph tells them apart. Recurring pin → `.secondary` (a small marker, not an action, so neutral not accent). Add-ingredients search aisle icon → accent, per DesignSystem rule 7 ("aisle icons … Add ingredients are the accent"), and `aisleIconsAreCalm` now requires `AppTheme.accentColor` (`.secondary` passed the old hue-only check). `InfoItem`/`InfoPairView` deleted with `InfoItemTests` (no callers). Out of scope: "In kitchen" blue tag and orange swipe tint in ShoppingListItemRow (status with words / swipe action). Pre-mortem: (1) accent-on-accent glyph unreadable on a theme → IconBadge .solid check + screenshot of Add a recipe; (2) build break from a stray `.color`/InfoItem ref → CI; (3) tiles indistinguishable → glyphs differ, look at shot. Review fix: solid accent badge glyph → `AppTheme.onAccent` (white vanished on the lightened Increase Contrast + Dark accent), guarded by `solidAccentBadgesUseOnAccent`.
- **Inbox 🟡 Accent buttons left** (`agent/accent-buttons-left`, builder 2026-12-04): Add snack → `PrimaryButton(.large, fillWidth)` dimmed at `glassLightOpacity` while empty; photo import → Library the one filled `.large` (rule 1), PDF + camera `.secondary` regular full-width; sentence case. `PrimaryButtonLabel.init` made `nonisolated` so PhotosPicker's `@Sendable` label can build it (the old file-scope builder + captured theme existed only for that; body still reads the theme on main). Pre-mortem: (1) Swift 6 rejects the nonisolated init / PhotosPicker label → CI build; (2) theme change no longer repaints the photo buttons → body reads `AppTheme.accentColor` (observed); (3) Add snack tappable while empty → `.disabled(!canAdd)` kept. Red: deductive — both files match `handRolledAccent` once off the allowlist.
- **Inbox 🟡 Accent capsules → PrimaryButton** (`agent/accent-capsules`, builder 2026-12-04): Of the four named, WeekDinners no longer hand-rolls one (empty
  night is a frosted + circle) and PlanDeck's capsule is the swipe hint — a label, not a button — so both stay.
  Groceries search Add → `PrimaryButtonLabel(.compact)` inside the existing Button (keeps its VoiceOver label and the
  ViewInspector tests that find it); timer Start → `PrimaryButton(.large, fillWidth)`, copy sentence case. Mistake-proof:
  `ScreenRulesTests.accentButtonsArePrimaryButton` scans for `Capsule().fill(`/`.background(` + accent. QuickSnackSheet
  Add snack and PhotoImportSheet source buttons are the same smell → allowlisted + queued Inbox (WIP=1). Pre-mortem:
  (1) ViewInspector can't find the Add button → GrocerySearchResultsViewTests; (2) scan false-positives on a non-button
  tint → allowlist + pattern test; (3) disabled Start looks enabled → kept `.opacity(0.5)` when 0 s.
- **Inbox 🟡 Aisle icons calm colour** (`agent/aisle-icons-calm`, builder 2026-12-04): icons take `AppTheme.accentColor` in `GroceryCategoryHeader` and `AddIngredientSheet`; `CategoryClassifier.categoryColor` deleted (no other caller), so the classifier drops `import SwiftUI` (Domain rule). Guard = `ScreenRulesTests.aisleIconsAreCalm` source scan (same style as the Settings rule) — a ViewInspector colour read was rejected: `foregroundStyle` inspection is unproven in this repo. Status colours with words (row ✓ green, "Use soon" orange) are not aisle icons — out of scope. Capsules → PrimaryButton split to slice 2 (WIP=1). Review: the name-ban test was strengthened to read the colour after each `categoryIcon(for:)`, and Produce → carrot, Sauces → flask after the challenger showed the pre-mortem's "distinct glyphs" was false. Pre-mortem: (1) accent icons blend into the accent-tinted card in some theme → look at shots 03/46 (2) icon sets read as identical, aisles harder to scan → icons keep distinct glyphs; shot 03 (3) a missed call site keeps a hue → the scan covers all app source.
- **Inbox 🟡 Title row = title + You** (`agent/title-row-actions`, builder 2026-12-04): Recipes gets a Filter `CircleButton`
  between search and +; Collections is an "All collections ›" push inside Filters (pushed, not a second sheet, so the
  cook returns to filters; Collection section now shows even with no collections so the first can be made). Groceries'
  ⋯ ends the To buy / At home row (hidden while searching, like the switch — search is for adding). Plan's "Add meal"
  dropped per owner (each day's + plans a meal); its `MealTimeSelectorSheet` presentation removed (struct → Inbox
  dead code). Challenger caught it was the only way to a recipe-less Quick snack: the recipe picker now offers "Quick
  snack, no recipe" while Snack is the meal (`onQuickSnack` → `.quickSnack`). Groceries ⋯ hidden while typing: accepted. `ScreenTitleHeader` keeps its trailing slot for Import's
  ✕. Pre-mortem: (1) Filter unreachable → UI test taps `recipes.filter` → `filters.collections`; (2) ⋯ still beside
  You → UI test compares frames below the hittable avatar; (3) Groceries row too tight at 375 pt with Shop → screenshot
  of Groceries To buy.
- **Inbox 🐞 Plan expiry strip ignores food preferences** (`agent/expiry-strip-prefs`, builder 2026-12-04): `preferences` is a required param (not defaulted) so a new caller can't forget it; filter before `quickMatches` + cap so clashing recipes never take one of the 3 slots; strip recomputes on preference change (`.onChange`, as DiscoverView). Pre-mortem: (1) avoided recipe shown → `leavesOutRecipeClashingWithPreferences`; (2) clashing recipes fill the slots → `clashingRecipesDoNotUseUpSlots` (clashing ones match two items so they'd outrank without the filter); (3) stale strip after a preference change → onChange (no UI test). Accepted: un-cancelled overlapping recompute Tasks (pre-existing; last finisher wins).
- **Inbox 🟡 Privacy §4 food-preferences wording** (`agent/privacy-prefs-wording`, builder 2026-12-04): "which recipes Discover suggests" → "which recipes the Application suggests" (deductive: MealPlanningView+Actions passes `preferences:` into PlanDeck since deae24a). Open-ended per copy rule, so a future third user needs no edit. Also capitalised 10.1 "Your feedback" (Log 2026-11-29 deferred it to the next legal edit). Date → 4 December 2026 (Privacy only; Terms keeps its own). Pre-mortem: (1) date test not bumped → LegalDocumentTests catches; (2) new wording still untrue somewhere (e.g. other users of preferences) → reviewers grep usages; (3) website drifts → website session mirrors privacy.html. Challenger: Plan expiry strip ignores preferences — fixed in code next (Inbox 🐞), not by narrowing copy.
- **Inbox 🟡 overflow ••• + You Settings gear** (`agent/overflow-ellipsis`, builder 2026-12-03): `ellipsis` (not `ellipsis.circle`) because `CircleButton` already draws the frosted circle — a circled glyph inside it doubles the ring. `CircleButton` gets a 44 pt square (`@ScaledMetric(relativeTo: .title2)` after both reviewers saw AX sizes spill the glyph past a fixed frame; the challenger's cap-the-glyph option rejected — it would freeze large text): ••• is short, and the old padding-sized frame would draw a squat ~29 pt circle; 44 matches the You avatar beside it (Screen rule 2). Gear sits `.topBarLeading` so ✕ stays alone trailing; Settings row kept. Pre-mortem: (1) ••• circle too small/clipped → Screenshots 59/Plan/Recipes headers; (2) gear doesn't open Settings or lands outside the sheet's stack → `testYouGearOpensSettings`; (3) ☰ returns in a later header → `ScreenRulesTests.overflowIsMore`.
- **Inbox 🐞 Plan deck ignores food preferences** (`agent/plan-deck-prefs`, builder 2026-12-03): `PlanDeck.init(preferences:)`
  picks `dinnerRecipes` from the whole library *then* filters with `FoodPreferenceMatcher.suggestions` (first draft
  filtered first — both reviewers: every main clashing then dealt puddings for dinner; running dry is honest). No "Show everything" in the deck: a clashing dish dealt for
  dinner could hurt someone; when the pool runs dry the finish copy points at food preferences. Pre-mortem: (1) clashing
  dish still dealt → `anAvoidedAllergenIsNeverDealt…`; (2) everything filtered → blank deck → `whenNothingFits…`;
  (3) preferences not passed from the view → reviewer traced `openPlanDeck` (only caller).
- **Discover prefs row** (`agent/discover-prefs-row`, builder 2026-12-03): row filter lives in `DiscoveryFeedModel.recentlyCooked(_:preferences:)` (testable, same matcher as the feed) rather than inline in the view; `fitsTooFew` = preferences narrow, library non-empty and no chapter dealt (reviewer: one fitting recipe can't fill a 2-recipe chapter, so `suggested.isEmpty` left a blank feed); note hidden when the Recently cooked row shows something; copy "Few suggestions fit your food preferences yet" (true for 0 or 1; names its subject for VoiceOver and doesn't contradict the unfiltered Tonight line, which the cook chose). Empty library keeps its add-a-recipe invitation; no preferences never blames them. `recentlyCooked` is `nonisolated` (pure; called from a non-MainActor test). "Show everything" reuses the chip's ✕ path (this visit only, preferences stay saved). **Pre-mortem:** (1) a nut recipe still shows in the row → `recentlyCookedRowFitsPreferences`; (2) blank feed under the chip → `feedFitsTooFew`, `feedOneFitIsTooFew`; (3) empty library / no preferences shows the note wrongly → `emptyLibraryIsNotTooFew`, `noPreferencesIsNeverTooFew`.
- **What to Test invalid text** (`agent/whats-new-invalid-text`, builder 2026-12-03): Apple refuses some symbols in whatsNew (409 INVALID_TEXT, '✕'); only '•' and '—' are proven. Two tiers: `clean_notes` keeps Latin letters + general punctuation (accents survive), a refusal retries once as ASCII. Rejected: ASCII-only always (challenger's simpler option — folds accents for no proven reason), making the step non-fatal (Inbox suggestion — the red run was the only signal; the failure loop came from PREV = last green run re-sending the bad subject). testflight.yml paths now include the notes scripts so a fix to them gets a run that proves it.
- **Private picture hosts** (`agent/private-host`, builder 2026-12-03): literals parsed under `inet_aton` rules (`RemoteRecipeImage.ipv4Address`); a host ending in a numeric label that isn't a valid address is refused (no public name ends in one). Names are resolved (`HostResolving`/`SystemHostResolver`, getaddrinfo) and refused if any address is private or none resolve (fail closed — the picture retries next launch). Redirects go through the same `PublicImageURLGate` (`RemoteImageRedirectGuard`, task delegate). Rejected: blocking by `URLSessionTaskMetrics` remote address (after the fact). Accepted residue: DNS rebinding between our lookup and URLSession's (blind GET, reply must decode as an image). Page import (`HTMLFetcher`) unchanged — user-initiated. **Pre-mortem:** (1) a public CDN is refused (false positive) → `publicAddresses`/`publicNameIsAllowed` tests; (2) a numeric spelling slips through → `numericLocalFormsAreNotDownloadable`; (3) redirect delegate not consulted for `bytes(for:delegate:)` → offline `URLProtocol` wiring test (challenger). Reviewers (both): 198.18/15 left out — VPN fake-IP DNS answers from it; `::a.b.c.d`, fec0::/10 and 64:ff9b:1::/48 private; every trailing dot stripped.
- **Export zip caps** (`agent/zip-caps`, builder 2026-12-03): one budget (`ZipArchive.Limits.totalSize`, 500 MB) for everything an export unpacks — each zip entry counts max(packed, unpacked) (packed bytes are copied, unpacked allocated), and Paprika's per-recipe gzip charges the same budget after inflating (entries that aren't gzip aren't charged, so a broken entry still counts as unreadable). 500 MB not the Inbox's 200 MB: photos ride base64 inside the JSON, and both reviewers flagged false rejections of real libraries. Over-limit is `.tooLarge` ("smaller batches"), never "damaged" — re-exporting the same library would fail the same way. Kept the duplicate-local-offset check though the budget already bounds it (cheap, catches the classic reuse bomb). Rejected: overlap-range rejection (budget suffices), memory-mapped reading (separate change). Limits are injectable so tests use bytes, not hundreds of MB.
- **Start Cooking shortcut** (`agent/start-cooking-intent`, builder 2026-12-03): made it start cooking rather than delete it — the voice Next/Previous step intents need a way in. The request rides `.openRecipe` userInfo (`RecipeOpenRequest`, string "true" flag) and is held in ContentView as a binding, not observed by RecipeSearchView, because Recipes may not exist yet (same reason as `recipeBrowseRequest`). Refuse rather than replace while cooking: a second `fullScreenCover` can't present over the first, and silently ending a cook mid-recipe loses the cook's place. Rejected: a separate `.startCooking` notification name (two paths to keep in step).
- **Food preferences** (`agent/vision-prefs`, builder lane B 2026-11-29): allergen words get their own home (`FoodAllergenWords`, per-allergen terms + per-term "not after" qualifiers + exempt runs + "gluten free"/"dairy free" line claims); vegetarian/vegan reuse `DietaryInference.infer`, pescatarian = `containsMeat` after dropping seafood words (and stock when a seafood word was dropped). Conservative on purpose: generic "nuts" = tree nuts + peanuts, stock/broth/gravy = celery, chocolate/margarine = milk, mayo = eggs + mustard, wine/vinegar/dried vine fruit = sulphites, oats = gluten; no-ingredients recipes are left out once a diet/allergen is chosen. Nut-free / egg-free claims are not trusted (only gluten free / dairy free, common product labels). Stored in `LocalStore` (rf.) only — not Core Data, so no iCloud sync, not in `BackupArchive`; the policy says so. Rejected: a Core Data entity (sync would make it leave the device; owner's "stays on your iPhone"), trusting a recipe's own DietaryInfo flags for allergens. Household size left out (challenger: unused data = GDPR data minimisation + untrue "why" line) — owner call: add it with default servings. Card shows on the first Discover visit only (seen flag read at launch, so it stays while on screen), "Not now" remembered; its button is secondary (Discover keeps the one filled button). Copy says "your device" (app runs on iPad). Free claims apply per clause (split at , ; / and or/and/with/plus) so "gluten-free oats or breadcrumbs" still counts (reviewer). Milk qualifiers apply to milk/butter/cream/cheese/yoghurt/curd/kefir only — "hazelnut chocolate", "coconut custard" stay milk (reviewer). Pre-mortem: (1) a lookalike hides food (coconut milk, butternut, eggplant) → `lookalikesDoNotCount`; (2) an allergen slips through → `lineNamesItsAllergens` + recipe cases; (3) the feed slows → `foodPreferencesBudget`; (4) Reset leaves them → manager `removeAll` + `resetsClearAllRemovesThem`.
- **Vision tabs** (`agent/vision-tabs`, builder lane A 2026-11-29): Today's screen and its models went whole —
  TodayView/IntroCards/Sections/NudgeCard/PlanTomorrowCard, TodaySnapshot, TodayFeed's hero/NextMeal/MealSlot,
  TodayMealDay, TonightTiming, TodayNudge, TodayCards, TodayWeek (+ `PlanWeekTests.planAndTodayShareOneWindow`),
  TodayProgress (TrophyShelfRequest kept in its own file), PrepAhead, CookingSheet, StreakChip, RecipeBrowse and the
  clipboard card (the "+" sheet's paste box already takes links, so the card was dropped, not moved) — with their tests.
  Kept: `RecipePicks` (quick + kitchen matches, used by Discover chapters, Plan deck, taste). Discover = the existing
  feed + Recently cooked + one `TonightDinner` line (open planned dinner; cooked = ticked or cooked today, as Plan);
  an empty library gets one "Add a recipe" button. You = sheet from ContentView (not per tab) so one place closes it on
  tab switches and holds badge reveals (`youBusy`); avatar via `\.openYou` env set only on tab roots, read by
  `ScreenTitleHeader` — no edits to Plan/Groceries files. Title now leading (centred wrapped "Groceries" beside two
  buttons). Badges = one row near the bottom ("6 earned"), so the header line drops its badge count (MeStats) and is
  no longer a button; ids `me.profile` (Badges row) / `me.settings` kept. Rejected: a gear in the You toolbar
  (Settings would be said twice); keeping `recipes.mode` (owner: Recipes = all recipes). Retired keys
  `recipes.mode`/`today.eatAt` stay in Reset's list so an old copy is still cleared (Privacy §4.3). Discover icon
  `fork.knife`.
- **Vision reset (C) Plan calendar** (`agent/vision-plan-calendar`, builder 2026-11-29): Plan = Week (Mon–Sun rows:
  date, dinner photo + name, tonight outlined + filled date; ‹ › a week, "Today" back) or Month (Monday-first grid from
  `MealPlanCalendar.monthGrid` — no longer dead — dinner thumbnail / dot, tap a day → its meals below). Monday first
  whatever the region (`PlanWeek.mondayFirst`, the spec says Mon–Sun); recurring copies still use the device week
  (`weekStarts(touching:)`). Rows, not a 7-column grid: seven photo columns are ~45 pt wide on a phone. Kept "Plan my
  week" / "Get groceries" as the week's one filled button (rule 1 — the per-day + are plain, so it is still the only
  primary; both serve the loop), above the rows so it stays in the top third (rule 3); hidden in Month (a look, not a
  plan). Past days readable but quiet: dimmed, a cooked dinner still shown (isShown unchanged), a missed night is only
  its date — no tile, no +, no ⋯ (rule 5's "never a dead tile"; the calendar needs the position). + → picker (Recent =
  last cooked ×6, Favourites, All recipes; search = one list) — one tap plans dinner; "Add to dinner ▾" in the bar
  changes meal, never a step. Move: visible ⋯ › Move to… = the same 14-day `PlanDaySheet` as Add to plan (own day and
  weekly-held days disabled; swap kept), drag a one-off dinner onto another row as the bonus. Add to plan on the
  recipe page: "Plan" secondary first in the row under Cook (label "Add to plan" for VoiceOver; three equal labels
  don't fit "Add to plan"), half sheet, tap → closes, `.toast` with Undo (`PlanAddition` keeps the replaced dinner so
  Undo leaves the day as it was). Use-it-up ideas open the same sheet (MealTimeSelector no longer forced there).
  Removed with the rolling week (tests): PlanWeekTests nightsStartTonight, nextWeekIsTheSevenNightsAfter,
  lastWeekIsTheSevenNightsBeforeTonight, planAndTodayShareOneWindow, pastEmptyNightsAreHidden,
  pastCookedNightsAndEmptyNightsAheadStay, lastWeekCountsItsCookedDinners, historyFoldsTheWeekBeforeIt,
  weeksAheadFoldNothing, foldTitleNamesTheCount, noCookedDinnersHidesTheFold (fold "Last week: N cooked →" gone — ‹
  reaches last week); WeekDinnersTests dinnerHintOffersNoMoveWhenNoOtherNightIsAhead (Move to… always has 14 days).
  UI: hold-to-move → ⋯ › Move to…; plan.thisWeek/nextWeek → plan.today/next. Smell left: `WeekDinners.moveTargets`
  now only in tests; `MealTimeSelectorSheet` still reached from the header's ⋯ Add meal (snack free text).
  Review round (reviewer + challenger, separate sessions): this week's past days fold into one line
  (`PlanWeek.pastToFold`; a week stepped back to shows in full — you went there to look); missed days are a one-line
  date, no card. Same dish again = no change, toast without Undo (`PlanAddition.changesPlan`). Toast names a weekly
  dinner not yet copied (`PlanDayChoices.dinner`) but Undo restores only a real occupant. Picker bar "Dinner · Wed 2
  Dec ▾"; Add another meal → picker on the first free meal. Unfixed → docs/CHALLENGES.md 2026-11-29 item pass.
- **Use-by from FoodKeeper** (lane D, 2026-11-29): data = USDA FSIS FoodKeeper v128, CC0 per catalog.data.gov/dataset/fsis-foodkeeper-data (`"license": "https://creativecommons.org/publicdomain/zero/1.0/"` in its JSON-LD). fsis.usda.gov and web.archive.org answer 403 here, so `tools/foodkeeper/foodkeeper-v128.json` is a GitHub mirror (lakshita-07/FoodGuard), cross-checked field for field against two independent mirrors (FlamingLasrSwrd/structr-recipe 128 products, JarmonN/HealthyFresh 29) — 0 mismatches on storage fields; the mirror lacks "after opening" columns (unused). Rules (script, one home): cautious low end of the range; fresh groups use the fridge figure, others the cupboard, with UK cupboard foods (potatoes, onions, garlic) on the cupboard figure — rejected "max over places" (spring onions got a month on the counter) and "min over places" (aubergine 1 day); "pack date" foods (milk) get their group's lower quartile (milk 7); category fallback = group median of cautious figures (lower quartile tried: bakery 1 day). Freezer, baby food, leftovers, frozen/shelf-stable meat left out; frozen names → no date. UK: eggs 21–28 (Reg. 589/2008 Art 13 via legislation.gov.uk + FSA "keep refrigerated"); FSA 5 °C vs USDA 4.4 °C covered by the cautious end, no number changed. Matcher (Swift `ShelfLife`): UK aliases (coriander→cilantro unless ground/seeds, aubergine, courgette, mince→ground, pasta shapes…), processing qualifiers (canned/tinned, smoked, juice, sauce…) must agree both ways, tiers exact name → name contains → keyword → overlap (≥2 shared words or all of them, incl. the last), ties → minimum. Behaviour changes accepted: chicken 1 day (was 3), coriander 14 (was 5), bacon/lemons/chorizo now asked by Still got (data says ≤10 days; chorizo matches FoodKeeper "fresh" 1 day — UK cured chorizo under-estimated, cautious). Estimate labels now "Use in about 5 days / 3 weeks" ("Use about today"), never a weekday; At home rows show the same label under the name only for 4–60 days (Use soon owns ≤3 and past; staples' years are noise). Review round (reviewer + challenger sessions): fresh aisles never take Shelf Stable/Condiments entries unless the name says canned/packet; whole name (with "fresh") tried before stop words; Frozen aisle → no date; hours ≠ shelf life; whole-word skip list; UK mozzarella/burrata → soft cheese keyword; chilled-aisle fallback = lower quartile. Credit + explainer shown only with an estimate. Unfixed → docs/CHALLENGES.md 2026-11-29 (D).
- **"8 cloves" parse** (builder 2026-11-29): step 9 keeps any lone unit word as the name — a general rule over a spice whitelist, since a nameless row is always dropped, so keeping the text is never worse.
- **App vision reset** (owner 2026-11-29: "direction and cohesion is off… flip-flopping without clear vision… do it
  asap"): four tabs Discover · Recipes · Plan · Groceries, Me → "You" avatar sheet. Owner asks: discovery feed where
  Today was, Recipes = all recipes, optional dietary questions, drop Me, calendar Plan, auto-guessed use-by.
  Research (3 agents, cited): library-first apps (Paprika, Crouton, Mela, AnyList) keep own recipes a plain list with
  search; two discovery surfaces confuse (Samsung Food Home vs Explore — same shape as our Today + Recipes feed);
  planners people like are calendars (Paprika, Plan to Eat, BigOven complaint when it left); top complaints are
  long add-to-plan wizards, forced meal type, no confirmation, hard to move meals → 14-day half sheet, one tap, Undo
  toast, dinner default, drag to move; Apple apps put the account behind a top-right avatar, HIG prefers fewer tabs
  and warns against vague Home tabs; badges low-key (Apple Fitness keeps Awards at the bottom); onboarding questions
  brief, optional, after first value (NN/g; most drop-off on screen 1) → one skippable card on first Discover.
  Rejected: researcher's "Plan opens first with tonight" (owner wants discovery first); 5 tabs keeping Me; Halal/
  Kosher in diets (religious belief = special category, and we can't infer them from ingredients). Shelf life: USDA
  FoodKeeper CC0 (data.gov), cautious minimum, UK overrides (eggs, 5°C fridges); WRAP/StillTasty not licensed for
  reuse. Food preferences are health data under UK GDPR → device/own-iCloud only, no analytics, Privacy Policy line
  (two reviewers). Supersedes: Today "decide tonight" (2026-11-14), Recipes Discover|My recipes toggle (2026-11-16),
  rolling 7-night Plan list (design pass 1, 2026-11-28), Me design pass (4).
- **Editor round-trip** (`agent/editor-round-trip-fix`, builder 2026-11-29): keep the stored ingredient for an untouched row rather than make the line parser lossless — the parser is shared with imports (dropping brackets, canonical units and leading numbers is right for pasted text) and an exact editorLine↔parse inverse is a moving target. Rows are seeded from the stored ingredients as written (`PrefilledRecipeData.ingredientItems`); the ingredients box keeps a row whose line text is unchanged instead of re-parsing it (`IngredientTextBlock.items(from:reusing:)`, same group first), so the save matches on the shown row only (`makeIngredients(from:keeping:)`, each stored ingredient claimed once, same group first; group taken from the row). Rejected: matching parsed forms too (first attempt) — an edit into the parsed form ("1 egg (large)" → "1 egg") was ignored, deleting the first of two alike lines brought it back, and opening the box made Cancel ask (reviewer 2). Pre-mortem: edited line ignored → `boxEditToTheParsedFormIsSaved`; alike lines swap → `deletingTheFirstOfTwoAlikeKeepsTheOther`, `identicalLinesKeepTheirOwn`; a bundled line drifts, incl. two box visits → `everyBundledIngredientSavesBack`.
- **Design pass (8) Settings + app-wide** (`agent/design-settings`, builder 2026-11-29): mistake-proofed in the source,
  not per screen — `ScreenRulesTests` (pattern of `LocalStoreTests`' @AppStorage scan) scans Settings for hue literals /
  per-row icon colours, Settings + Badges + Kitchen + Plan header/empty state + FilterSheet for mid-sentence capitals
  (proper names and named documents allowed; legal bodies skipped), and the whole app for hand-rolled close buttons.
  `SettingsIconTile` lost its colour parameter (all accent + `onAccent`), so a rainbow can't come back. Three sizes =
  explicit heights in `PrimaryButton.Size` (50 / 44 / 32, compact hit 44 via `hitOutset`); compact was ~28 before.
  `PrimaryButtonLabel` split out for `ShareLink` (cookbook share), `isLoading` for Export backup / Choose export file,
  so Data management's three hand-rolled fills (blue/green/orange) + warning Reset → one accent primary (Export),
  the rest secondary; Reset stays secondary (rule 1: destructive never primary; the alert carries the red). One close:
  `sheetDismissButton(title:placement:)` replaced by `.sheetCloseButton()` (✕ trailing) and `.sheetCancelButton()` —
  no title parameter, so "Done"/"Not Now"/"Close" can't drift back. Live-apply sheets (filter, amount, wizard section
  editor) get ✕ (changes are already kept); rejected "Done" as a third style. Hand-drawn headers (badge pager/reveal,
  shop mode, plan deck, add recipe, quick add/snack, meal time) use `SheetCloseButton` — the 44 pt frosted circle shop
  mode/plan deck already had. Badges: Show less moves below the shelf it opens; Earned drops its count (header
  "4 / 30" says it). Settings row names sentence case; Privacy Policy still says "Settings > Data Management" /
  "Recipe Search" (case only, not untrue) — left for the next legal edit (two reviewers + website). "Clear All" chip
  (pass 7) and FilterSheet also sentence case. Plan empty day: "Add a meal for <day>" replaces the negative heading +
  "Tap below" line. Out of scope, noted: hand-rolled accent capsules on other tabs (WeekDinners, GrocerySearchResults,
  CookTimer, PlanDeck controls) → next slice. Pre-mortem: (1) a sheet left with no way to close → UI tests tap
  `sheet.close` on amount + share sheets, `badge.*.close`/`shop.close`/`planDeck.close` ids kept; (2) a renamed row
  breaks a UI lookup → UI tests updated (Data management, Appearance & theme, Colour theme, Import finished) and the
  UI shards run; (3) compact pills grow and wrap a row (Shop pill, Today) → shots 03, 16, 34a.
- **Shopping amounts** (`agent/shop-amounts-2`, builder 2026-11-29): singular at 1 via a reversed `countUnitPlurals` map in `unitText` (one place; ShopTrip is its only caller). Rejected: under-a-cup → whole tbsp in `RecipeShoppingList` — both reviewers showed it splits same-ingredient merges by unit (½ cup + 1 cup rice → "8 tbsp + 1 cup"; scaled servings split too) and reintroduces spoon totals the cupboard rule removed. True fractions need a Double `quantity` (model 19) → Needs owner. Pre-mortem: (1) a plural unit at 1 still reads plural → `amountSingularisesAtOne`; (2) a merged row keeps "1 cups" → `mergedRowSingularisesAtOne`; (3) capitals lost → "Cups" case.
- **Plan rollover decision** (`agent/plan-rollover`, builder 2026-11-29): `rolledOver` → `rollover` returning one of
  three cases so the view's `else if` branch (c15d8dfd, untested) is a model decision; `weekStarts(touching:)` replaces
  the view's Set/sort. Case named `.stay` not `.none` (Optional ambiguity). Behaviour unchanged. Pre-mortem: (1) a
  picked day after midnight no longer refreshes weeks → `aDayTheCookPickedStaysButTheShownWeeksRefresh`; (2) week starts
  miss the second week of a rolling seven → `aRollingWeekTouchesBothCalendarWeeks`; (3) same-day ticks re-propagate
  → `sameDayChangesNothing` (both selections).

- **Design pass (6) Recipe page + cooking** (`agent/design-recipe`, builder 2026-11-28): Cook is the one large
  filled button, Shop + Made it secondary beneath it. Facts card → one line "10 + 50 min · Serves 8 − +"
  (`RecipeDetailCopy.timesLine`); difficulty/category dropped from the page (edited in Details; cuisine has its chip),
  multi-colour tints and their tests removed (owner OK 2026-11-28, the brief removes them). Servings: stepper only,
  frosted circles (filled accent circles were extra filled buttons); `RecipeServingsCard` → `RecipeServingsStepper`.
  Per-row carts removed (header cart + Shop both open the same sheet); `addedToGroceries(name:)` went with them.
  "All set" keeps its Start cooking, now secondary. Cooking: Next/Finish large accent `PrimaryButton`, Back secondary
  large (same height); green Finish/checks → accent; step header gone, the progress bar carries
  `positionDescription` for VoiceOver and the resume UI test; step timer button hidden while its timer runs
  (`stepTimerOffer`) — the pill is the one place. Toolbar timer (second timer system) untouched (Inbox 🐞).
  Step text stays `.title2` (already met the brief). `RecipeModel.servings(scaledBy:)` + `updateServings(to:)`
  now unused (latter only in a test) → Smells. Review (reviewer + challenger, separate sessions): fixed header-cart
  hint + 44 pt target, pencil on the times, scaled state ("×2" + VoiceOver "recipe serves 4"), facts line stacks at
  AX sizes (ViewThatFits), Voice Control input labels, no gap when the timer button hides, resume asserts a step.
  Dismissed per brief: on-screen "Step n of N" (brief drops it), Back at `.large` (brief: same height). Not fixed,
  pre-existing: a finished timer frees its step's Start button while the done pill still shows.
  Pre-mortem: (1) stepper taps open the Details editor → UI test `testCookTimeEditorOpensFocusedOnFirstPresent` +
  02 shot; (2) resume loses its position check once the header goes → UI test reads `cooking.progress` value;
  (3) a running timer still shows twice → 51 shot + `startTimer.waitForNonExistence` assertion.
- **Quails eggs / goats cheese** (`agent/dietary-quail-goat`, builder 2026-11-28): both Inbox 🐞 lines (:84 and :80)
  are one rule in one function — "<animal> ['s] <what it gives>" isn't meat — so done as one item. Text-level, not
  word-level: `withoutAnimalsNamingProducts` drops "quail"/"goat" only when a space, hyphen or 's joins it to its
  product (quail → egg; goat → cheese/milk/butter/yoghurt/curd/kefir), so "goat, yoghurt-marinated" stays meat
  (both reviewers found the word-level version tagged it Vegetarian — `words(in:)` loses punctuation). Goat cheese
  counts as vegetarian like plain "cheese" (the list only rules out named rennet cheeses). No bundled ingredient
  changes tag (checked recipes_seed.json), so no seed regen. **Pre-mortem:** (1) a meat dish tagged Vegetarian →
  `theAnimalIsStillMeat` ("goat cheese-stuffed lamb", "goat, yoghurt", "quail eggs wrapped in bacon"); (2) "goat
  curry" read as dairy → only listed product words exempt; (3) vegan leak → product word stays, tests `!isVegan`.
- **Notification switches while denied** (2026-11-28, landed): only `.denied` blocks (notDetermined still asks on first use; provisional/
  ephemeral deliver). Switch shows off + disabled + "Off in iOS Settings"; the stored choice is kept so allowing in iOS
  brings it back — rejected writing `false` (loses the choice). **Pre-mortem:** (1) switch still ON when denied → UI
  assert in testCaptureNotificationSettings; (2) cook stuck with no way to iOS Settings → banner / Sunday note stay;
  (3) a tap while denied clears the stored choice → setter ignores writes while blocked (unit-tested logic). Sunday Planning stays tappable (its ask-and-flip-back flow), and a tap while stored-on but blocked shows the note.
- **Design pass (4) Me** (2026-11-28, landed): header = photo button · name button · "N meals · N-week streak · N badges ›"
  button (three siblings — nested buttons fail, DECISIONS Me 1b). "Meals", not the brief's "dinners": the count is every
  cook (DECISIONS My Cookbook 1/2, Me 1). Zeros dropped from the line (rule 6); all zero → "Your badges". Cuisines and
  chef type left the header (chef type lives on Badges, where it's picked; its colour is the avatar). The meal count is
  said once: cookbook headline (`MyCookbook.headline`), story year line (`CookingStory.yearLine`) and the taste
  headline's "9 of 15" removed; taste headline kept without the count. Taste = `topShares` (3 biggest cooked, ties by
  headline order so the top bar matches the headline), accent bars, radar removed (rule 7: no multi-colour sets).
  Story previews 3, "See all" expands in place (no new screen). Photo picked on Me only (saved only from the picker,
  never on load); Badges has no avatar, so the colour can't disagree. Settings › Profile, `ProfilePersonalInfoSection`,
  `ProfileTextField`, `ProfileAvatar` deleted. Accepted: a two-word first name can only be typed via the inline split
  (first word / rest; a stored "Mary Ann" is kept) — it only changes initials. Badge tiles: no "Locked", no date (the
  pager shows "Earned <date>"). `CookingStreak.cooksThisYear` now unused in the app (kept; model). **Pre-mortem:** (1)
  header counts disagree with badges → `MeStatsTests.matchesBadgeMetrics`; (2) a 0% or 4th bar → `topThree`,
  `noEmptyBars` + UI assert 1–3 rows; (3) photo/name unreachable after Settings row removed → UI test asserts `me.photo`
  hittable and renames via `me.name`, shots 17-me / 43.

- **Shop mode slice 2 merge rows** (a2c74b9..ba89a33, builder 2026-11-28): rows key on aisle + trimmed lowercased name (reviewer: name-only put a cross-aisle row in one aisle and taught aisle order the wrong aisle); same canonical unit sums, others join " + "; row ticked = all items ticked; tap ticks the rest, or unticks all; progress/Done count rows. Kept `toggleItem(at:)` per id (one conformer, no protocol change). List view (ShoppingListItemRow) unchanged — separate slice. Pre-mortem: (1) tap ticks only one item → `mergedRowTicksTogether`; (2) mixed units summed wrongly → `sameNameItemsMerge`; (3) Lemon/Lemon Juice merged → `differentNamesStayApart`; UI shard 59 still ticks +1. Challenger: fixed row id/amount flipping on a partial tick (grouped() sorts unticked first → items now in list order), Done puts away basket rows only (reviewer: a partly ticked row's half went At home while shown unticked); `amount` stored once (body rule); kept per-id `toggleItem` (double haptic/save on a merged tap, minor) — `toggleItems(ids:)` is a later protocol change.
- **Own words batch 2** (7ba1220..981d2db, builder 2026-11-28): ranked by copied 7-word runs with a local script —
  curated id → source by `stableUUID(lowercased source name)` (SHA-256 of `bundled-recipe:<key>`, v5 bits, as the
  generator), plus source URL ↔ seed notes URL; 327 of 332 matched. Seed patched in Python (only
  `instructions`/`prePrepInstructions`/`notes` + URL line), re-encoded Swift-style (indent 2, `" : "`, sorted keys,
  empty arrays as `[\n\n  ]`) — byte-identical round trip checked first. Kept from the fact-check: Tamil dal's
  "lemon or lime" dropped (not in the ingredients, as batch 1's coconut cream). Close paraphrase (sentence order kept,
  synonyms swapped) passes the 7-word gate — same standard as batch 1; structure isn't measured (CHALLENGES).
- **Own words batch 1** (d17d1eb..ff14a1a, builder 2026-11-28): curated entries carry `"ownWords": true`;
  `ownWordsMethodsCopyNoSourceRun` fails if a flagged method shares any 7-word run with any source `rawText` of its id
  (duplicate names unioned; URLs ignored). 7 not 6: at 6 the hits are oven settings and ingredient lists, facts nobody
  owns; 8 let source clauses through (challenger). The gate is a floor — a reviewer still reads each batch. Batches go
  most-copied first. Facts kept, °F → °C (US cooks lose the °F figure — owner taste, CHALLENGES 28 Nov). Coriander
  Chickpea Bowl's unlisted "coconut cream" dropped. History regenerated after squashing the branch so it holds only
  shipped versions.
- **Seconds-first step timer** (204c240..32fabc8, builder 2026-11-28): an under-a-minute first duration gives way to a
  ≥1-minute later one only as the next step — after "then" or a new sentence (".;!" + capital, so "approx. 2" isn't
  one) — and never past a limit/note word in the gap (within, up to, before, after, keeps, ready, total, ahead,
  alternatively) or "ahead"/"in advance"/"in total" after it. Rejected: any later duration (reviewer + challenger:
  "30 seconds to 2 minutes" → 2, "keeps up to 48 hours" → 2880); "then" only (seed scan: loses "…until hot. Leave 5
  minutes" ×3). One-duration steps unchanged ("Stir for 30 seconds" → 1).
- **Dash before a fraction glyph** (8de9423..a44107d, builder 2026-11-28): joined in `normaliseUnicodeFractions` (so
  parse, wizard amount and validator all gain it) via one `NumberText.joiningDashedFractions`, shared with timers —
  a third hand-copied glyph list rejected; `NumberText.fractionGlyphs` lives in Models (Utilities may depend on Models,
  not the reverse) and a test pins it to `RecipeParser.unicodeFractionCharacters`. Guard is "has a glyph", not "has a
  dash" (6% of seed lines have dashes, ~0 have glyphs). Spaced "1 - ½" kept as a range (see CHALLENGES 28 Nov).
- **Tens number-word timers** (8a40350..791d7a6, builder 2026-11-28): added teens + tens words (and "fourty") to the
  existing word list rather than only a `(?<![\w-]|ty )` guard — a guard would give no timer for "forty-five minutes",
  words give the right one. Compound separator is a dash (-–—) or spaces, not `\s` (no joining across lines). Hundreds
  rejected by lookbehind (nil, not a wrong 20). "fifteen and a half hours" moved from the nil list to 930 (it is now a
  real amount); "umpteen and a half hours" keeps the lone-"a half"-after-"and" check. **Pre-mortem:** (1) "forty-five"
  still read as 5 → `tensNumberWords`; (2) "hundred and twenty" → 20 → `notADuration`; (3) "forty-five-minute rest"
  gives a timer → `notADuration`.
- **Swap notes name every swap** (d13c03d..4988956, builder 2026-11-28): one parameterised test (vegan / vegetarian) reads
  notes that offer a swap ("make it vegan", "for a vegetarian version") minus the source URL, and needs each ruled-out
  ingredient named by one of its own words. Word presence, not sentence parsing (accepted: a stray mention passes).
  Fixed Hakka + Chow Mein in the same item (same class, the widened test found them). **Pre-mortem:** (1) note still
  misses an ingredient → the test; (2) installed copies keep the old note → history + version bump, pin test;
  (3) URL slug fakes a mention → URL stripped.
- **Empty take-off toast** (de1c146..96d4bbe, builder 2026-11-27): new `MealPlanTakeOff.toast(…)` returns nil when nothing has come off in the row, and
  `takeOff` returns before touching the toast state. Kept `after` non-optional (its 12 tests and the shared-Undo row
  stay as they are). Rejected: dropping only the Undo button (the toast would still claim a meal came off).
  **Pre-mortem:** (1) first stale tap still shows a toast → `aFirstTapThatChangesNothingShowsNoToast`; (2) a stale tap
  while the toast is up loses the earlier Undo → `aStaleTapWhileTheToastIsUpKeepsTheEarlierToast`; (3) a real
  take-off stops showing its toast → `aTakeOffThatChangesSomethingShowsTheToast` + existing take-off UI tests. Accepted: the view's guard has no UI test of its own; `undoNoteDelay.callOff` moved below the guard so a no-op tap leaves a "stayed off" note up (reviewer + challenger).
- **Same-dish take-off fallback** (f738f0a..ac6a6ae, builder 2026-11-27): `MealPlanningManager.takenOffIDs` (in memory) holds every id removed by any route (`remove(where:)`, `stopSeries` later copies, a take-off's folded-away id); `takeOff`'s same-slot same-recipe fallback (for iCloud fold twins) skips those ids; `restore` forgets ids it puts back. Rejected: dropping the fallback (brings back the fold bug, `takeOffFindsTheSameDishWhenAFoldKeptItsTwin`), persisting the set (stale taps don't outlive the process), comparing `createdDate` (a legitimate fold twin is newer too). **Pre-mortem:** (1) stale tap removes same dish planned again → `aStaleTakeOffLeavesTheSameDishPlannedAgainSince`; (2) next week's dropped weekly copy → `aStaleTakeOffOfADroppedWeeklyCopyLeavesTheSameDishPlannedAgain`; (3) Undo then fold blocks take-off → `aMealPutBackByUndoCanBeTakenOffViaItsFoldTwin`. Accepted: a folded-away id held by a second stale screen after a by-id take-off still falls back.
- **TestFlight retired ids** (d969266..49dfdd1, builder 2026-11-27): the skip list is an Actions *secret*, not a committed file or a variable — the repo and its run logs are public; a hashed file left a permanent pseudonymous record of who asked for deletion (unsalted, Apple holds every id) and one bad line stopped the job; a `vars.` value is printed in the step's env block. One-line secret (multi-line masking is unreliable). Primary path stays docs: close notices; delete in App Store Connect first (API stops listing it); the secret is the fallback. Rejected: docs-only (challenger's first pick) — doesn't catch a delete done in the wrong order, the 25 Nov failure.
- **Seed a recovered syncing store when signed out** (57d6dce..9030d8f, builder 2026-12-06): with sync on and a fresh
  store file, `seedIfNeeded` asks `hasICloudAccount()`: false → re-seed (nothing will refill it), true → wait for iCloud,
  nil → no seed and the file isn't recorded, so the next launch asks again. After the await it re-reads
  `seededStoreFileID` and stops if another load adopted the file (both reviewers: the await broke the flags-before-await
  guard). Accepted: seeded fixed ids upload as new records if the cook later signs in, so bundled recipes deleted
  elsewhere can return — same exposure as a fresh install with sync on; a wrong `false` from CloudKit on a signed-in
  device would do the same (unproven). Replaces the 11-27 "sync-on recovery stays empty" acceptance.
- **Seed gates per store file** (14277e8..7f538b7, builder 2026-11-27): the seed flags stay in UserDefaults but are tied to
  the store file's identifier (`seededStoreFileID`, NSStoreUUID — same signal `CookingStreakManager` uses). A different
  file clears them (recovery). No recorded key = adopt the open file, never re-seed: an update must not bring back
  bundled recipes the cook deleted. Sync on: no re-seed on a fresh file — iCloud refills it, and seeding fixed ids
  would export deleted ones back to every device (challenger). Accepted: a sync-on recovery with an empty iCloud stays
  empty; installs already left empty by an earlier recovery adopt that file. Rejected: clearing flags in
  `attemptStoreRecovery` (Persistence would reach into RecipeStore's keys).
- **Dashed mixed-number timers** (aad6ef5..13693da, builder 2026-11-27): "1-1/2" is a US mixed number when the part after
  the dash is a proper fraction (→ 1½); a whole number or improper fraction after the dash stays a range (lower bound,
  owner 2026-11-25). Done as a first `amount` alternative so every other shape matches as before. Rejected for now:
  the challenger's normalise-first rewrite (also fixes U+2044/U+2011) — queued as its own Inbox 🐞.
- **Sample refresh vs synced edits** (5b18b43..addaf9b, builder 2026-11-27): the background save re-reads each starter and
  skips it unless `BundledRecipeCatalog.isUnchanged(stored, since: snapshot)` (text + favourite, rating, photos, tags,
  hero, servings, sample flag; cook history is re-read on write anyway). Any skip leaves the version unmarked so the
  next launch decides from the copy as it is then — rejected marking it done (a favourite-only sync would strand that
  starter on stale text, e.g. an allergen fix, for good). Tradeoff: a copy that mismatches every launch re-runs the
  pass each launch (cheap, safe). Load-generation guard added before assigning `recipes`. **Pre-mortem:** (1) a synced
  rating is overwritten → `launchRefreshKeepsChangesSyncedInMeanwhile`, `updateRecipesInBackground_skipsChangedSinceSnapshot`;
  (2) the skipped starter never refreshes → same test's second launch; (3) a field compared that the refresh doesn't
  carry, or one missed → `isUnchangedSinceSnapshot`. Reviewer + challenger: skipped ids now return the stored copy, not the snapshot (otherwise the generation guard could publish a newer load's pre-refresh copies).
- **Store opened after unlock** (f1b15a8..5c3ef30, builder 2026-11-27): a closure list on `PersistenceController`
  (`whenStoreOpensLate`), not a `NotificationCenter` name — testable through the injected controller, no global name; run
  after the synchronous `loadStore()` in the unlock observer, so recovery-after-unlock counts too. `RecipeStore` only; other
  managers + the iCloud reloader (reads `isSyncing` once) stay with Inbox 🟡 "A store opened late". The RecipeStore test runs
  the real `load()` (LocalStore.shared flags, exemption noted) until the RecipeStore `storage` seam lands.
- **Copy merge keeps the losing hero** (6543b14..9f45133, builder 2026-11-26): the losing copy's own hero takes the kept copy's
  hero slot when that slot holds no own photo (none / web / bundled art), rather than joining `photoNames` as the Inbox line
  said — every hero is saved at `RecipeImages/<recipe id>.jpg`, so as a gallery entry the next hero would overwrite the file
  and removing the hero would leave the gallery pointing at it (reviewer + challenger agreed). The cook's own photo replacing
  a web picture is the cook's choice winning. Web/bundled/`web-` pictures never move (they'd count as cook photos for badges).
- **Step timer phrases** (ff80a1c..33ab63f, builder 2026-11-26): one regex kept (amount = number / ½-style / " 1/2" / a, an,
  half an, a half; optional range; unit) rather than a tokenizer — the existing compound-duration loop works unchanged on its
  matches. Range = lower bound (owner 2026-11-25), not the reviewer's upper bound. Range separators: unspaced dash or spaced
  "to"/"or"; a spaced dash is punctuation (rejected "upper ≥ lower" guard: "gas mark 4 - 25" passes it). "a/an second(s)" is
  dropped as an ordinal.
- **Difficulty parser** (3d1c5d1..c07ac7a, builder 2026-11-26): the "3 places" already shared `RecipeWizardBuilder.normalizeDifficulty`; the bug was
  its substring match, so the fix is one `Difficulty` enum (`Models/Recipe/Difficulty.swift`) that reads whole words and
  `normalizeDifficulty` delegates to it (call sites unchanged — a String→enum migration of `Recipe.difficulty` would
  touch Core Data/sync for no cook-visible gain). Rules: negated level → Intermediate; range → mean rounded
  toward the easier end (order-independent; "medium-hard" → Intermediate as the item asks, "easy–medium" → Basic).
  Rejected: harder end for ranges (keeps "medium-hard" → Expert, the reported bug). **Pre-mortem:** (1) the 332
  bundled recipes change level → their values are exact level words, identity holds (`normalizesDifficulty` cases);
  (2) "not easy" still files under Easy recipes → `normalizesDifficultyByWord`; (3) word order flips the result →
  "Not hard, easy" / "easy, not hard" cases. Web importer now passes the whole label (was its own 8-word substring list).
- **Mary Berry Fish Pie rename** (d5e9de6..513679a, builder 2026-11-26): renamed + rewrote only titles naming a person or shop (Mary Berry, Pret); ingredient lists kept (not copyrightable); the bbc.co.uk source URL kept as credit (both reviewers: dropping it leaves an uncredited copy). History regenerated in a worktree at `origin/main` so an unshipped branch version never enters it (else a later regen changes the pinned hash). Test checks capitalised possessives with a family-word allowlist; non-possessive brands left to a hand audit (Inbox). Rejected: renaming in `recipes_source.json` (ids derive from the source name). **Pre-mortem:** (1) installed copies keep the old name → `namedTitleCopyRefreshes` + version pin; (2) seed drifts from curated → `committedCatalogMatchesGenerator`; (3) a new person-named title slips in → `titlesNameNoPersonOrBrand`.
- **Import resource limits** (6fe121d..9f86aa7, builder 2026-11-26): slice 1 — page fetch streams with a 5 MB cap (decoded bytes; declared Content-Length over it refused) and a 60 s whole-fetch timeout raced in a task group (`timeoutInterval` is idle-only); Share extension 15 s. Slice 2 — shared files read through `NSFileCoordinator` (sync `coordinate(readingItemAt:)`, already off main in `Task.detached`) so iCloud placeholders download; a `DispatchWorkItem` calls `cancel()` after 30 s (thread-safe; ends a wait that hasn't reached the reader) → `notDownloaded`. Rejected: async `coordinate(with:queue:)` + continuation (bigger change for the same bound); size pre-check (CHALLENGES). Seam `FileReadCoordination` so tests check the coordinated URL is the one read.
- **Groceries store filter** (owner bug 2026-11-26, 257c3c4..beb0d54): Cause: items with no store show under every store, so picking a store with nothing assigned changed nothing. Fix: a picked store shows "At <store>" then "Anywhere"; with nothing set to it, a "Choose items" hint. One tiers shape (`ShoppingListGrouping.tiers`) so the first assignment doesn't rebuild the list. Kept: collapse is shared by category name across tiers (one Dairy toggle); shop mode (`ShopTrip`) stays in aisle order rather than store-first — you walk the shop by aisle. Rejected: hiding untagged items under a store (they're bought anywhere; hiding them would lose items).
- **CI hardening (2)** (757fa39..4318d7c, builder 2026-11-26): lockfile holds today's resolved versions so nothing
  changes in the build; `project.pbxproj` keeps upToNextMajor ranges so Dependabot can propose bumps (the lockfile +
  `-onlyUsePackageVersionsFromResolvedFile` is the pin). Actions pinned to the commit the floating `v4` tag already
  pointed at (no behaviour change). Lockfile hand-written as v2 (no Xcode here) — CI accepts it; Xcode may rewrite it
  to v3 on the owner's Mac, which is fine to commit. Rejected: a `git diff --exit-code` guard (would trip on that v3
  rewrite); dropping the swift Dependabot entry (supported for .xcodeproj since March 2026).
- **Store recovery waits for unlock** (cc506b3..f869bee, builder 2026-11-26): a failed open while `isProtectedDataAvailable` is false leaves the store in
  place and reopens it on `protectedDataDidBecomeAvailable` (backup-before-upgrade re-checked then too); a store that
  still won't open after unlock is recovered as before. Rejected: never recovering while locked without a retry
  (library empty for the whole session). Not done (next Inbox 🟡): lists loaded empty before the late open don't
  re-read. **Pre-mortem:** (1) healthy store moved aside while locked → `lockedDeviceLeavesTheStoreInPlace`;
  (2) store never reopens after unlock → `unlockOpensTheStoreAgain`; (3) truly corrupt store never recovered →
  same test + `corruptStoreIsPreservedNotDeleted`; healthy store reopens in place → `unlockOpensAHealthyStoreInPlace`.
  Lock is checked before `retryWithoutSync` (reviewer + challenger: else a locked launch turns iCloud sync off).
- **refreshStaleSamples wiring test** (1380e01, builder 2026-11-25): seam = `refreshStaleSamples` made internal with injected `storage: LocalStore`
  and `bundle` loader (defaults = real), not a full `load()` test — `load()` also hits `LocalStore.shared` and
  `BadgeManager.shared` in other passes. **Pre-mortem:** (1) wiring reverted to bundled-only → starter fixes never
  reach installs → `launchRefreshReachesStarters` (seen red on the -red twin, run 45696661498); (2) missing bundle marks the version
  done → never retries → `launchRefreshWaitsForBundleData`; (3) pass reruns every launch → `launchRefreshRunsOncePerVersion`.


- **Starter Greek salad gluten-free** (bd8decf, builder 2026-11-25): set false rather than rewording the method to
  "gluten-free bread" (honest about the recipe as written). Existing installs: starters join the stale-sample refresh
  via `SeedRecipeProvider.shippedVersions` (all 3 shipped Greek salad content keys, from git) + `refreshSources`,
  version 6→7; starters alone never complete a run when bundle JSON is missing. Edited copies keep the old tag by the
  refresh's "a miss is safe" rule → Needs owner. Rejected: freezing old versions as literals (3×30 duplicated lines) —
  a comment on `makeGreekSalad` says to copy it to a literal before any other edit.
- **Needs owner batch** (owner 2026-11-25, "go with recommendations"): Privacy §2.2/§6.2 keep "only" (a legal
  limit, not product copy); §7.4 share-sheet clause is covered by §7.3 Sharing (f4c8431..d4f516e); Plan deck swipe-up
  → option (b); toolbar timer retired; cuisines count real cuisines only; Today 8am leads with the next meal's
  suggestion. Seven model/feature items → Parking lot, after launch.
- **Take-off by id** (7df56e5, builder 2026-11-25): `MealPlanningManaging.takeOff(_:)` removes the stored copy by id
  (else the same dish on its night — an iCloud fold may have kept the twin) and returns it + the Undo snapshot, nil
  when nothing came off; moved into the manager so it's tested (view glue was 0%). Rejected: snapshotting the slot's
  plans (keeps the stale-tap delete, only makes it undoable). **Pre-mortem:** (1) stale tap deletes the new dish →
  `aStaleTakeOffLeavesTheDishPlannedSince`; (2) weekly → `…OfAWeeklyMeal…`; (3) Undo after a stale tap →
  `undoAfterAStaleTakeOffKeepsTheDishPlannedSince`; fold twin → `takeOffFindsTheSameDishWhenAFoldKeptItsTwin`.
- **undoNote call-off** (061585b, builder 2026-11-25): wait held in a tiny `DelayedToast` value (Toast.swift, no new
  file) so cancel/replace is unit-tested; view wiring is thin glue (*unconfirmed*: no test sees the overlap).
  **Pre-mortem:** (1) note still shows after a take-off in the 450 ms wait → `callOffDuringTheWaitKeepsItHidden`;
  (2) note already up covers the new toast → `callOffHidesAShownNote`; (3) two Undos queue two notes →
  `newerNoteReplacesTheWaitingOne`. No layout change. `.onDisappear` also calls it off (challenger: a waiting note showed out of context back on Plan).
- **Take-off toast counts per tap** (5476015, builder 2026-11-25; supersedes the 4355abd count below): `MealPlanTakeOff.meals`
  +1 per tap whose `changed` holds the tapped plan; stale taps add 0 and keep the last counted meal's name (`named`).
  Rejected: counting snapshot ids (a weekly dinner's later-week copies each counted: "4" for 2 taps) and grouping weekly
  snapshots by weekday + meal time (W2 then the kept W1 read as 1 meal — reviewer). `isPlanned(_:)` deleted (dead).
  **Pre-mortem:** (1) weekly + copies over-counted → `laterWeeklyCopiesTakenOffWithTheirDinnerCountOnce`; (2) kept copy
  taken off next under-counted → `theKeptEarlierCopyTakenOffNextIsOneMoreMeal`; (3) stale tap renames/recounts →
  `aStaleTapOnAnotherMealKeepsTheNameOfTheOneTakenOff`, `aStaleSecondTapOnAWeeklyDinnerKeepsTheOneMealMessage`.
- **Plan empty-night contrast** (931ade6, builder 2026-11-24; `WeekDinnerEmptyTile`): cause was double dimming — the
  past tile is 0.55 (owner 2026-11-20) and `.disabled` on a plain Button dimmed it again; before/after screenshots
  (Screenshots 45420282072) confirmed it. A missed night is now plain content, not a disabled button; its text is
  primary like a cooked night's dish name (secondary × 0.55 ≈ 2.7:1 in Dark, challenger). Kept the owner's 0.55.
  **Pre-mortem:** (1) still faint → looked at 04-meal-plan; (2) a night ahead loses its tap →
  `nightAheadPlansItsDateOnTap`; (3) VoiceOver calls a past night a button → past branch has no `.isButton`, label tested.
- **Toast VoiceOver announcement** (508a17b, builder 2026-11-24; `ToastAnnouncement.text`): every toast posts an
  announcement from `ToastModifier`'s `.task(id:)`; plain toasts were silent since the file's first commit with no recorded
  reason (challenger checked the history). Text kept in a pure function so it is tested; the `.post()` call is thin glue.
  **Pre-mortem:** (1) a toast read twice (a call site also announces) → reviewers grepped all 5 `.toast(` sites, none do;
  (2) a toast re-read when the screen comes back → cancelled wait clears the message (`cancelledWithSameMessageClears`);
  (3) plain toast still silent → `plainToastAnnouncesItsMessage` (seen red) for the text, the post itself *unconfirmed*.
- **Take-off toast count** (4355abd, builder 2026-11-24; `MealPlanTakeOff.after`): counts snapshot ids no longer planned (an earlier weekly copy
  that only stopped repeating stays planned → not counted); still-planned check by id on any day (`isPlanned(_:)` added
  to the protocol after review: a kept copy moved while the toast was up counted as gone); a no-op second tap keeps
  the one-meal text. Seen red on `agent/plan-takeoff-count-red`. New file in Models/MealPlanning (pbxproj by hand) rather than growing MealPlanModel (285).
  **Pre-mortem:** (1) count too high for a weekly series → `anEarlierWeeklyCopyThatStaysPlannedIsNotCounted`;
  (2) Undo loses the first take-off's snapshot → `aSecondTakeOffSharesTheUndoAndKeepsTheFirstSnapshot`;
  (3) single take-off text regresses → `firstTakeOff…` tests.
- **Undo says what stayed off** (45dc4be, builder 2026-11-24): `restore` returns the plans it skipped
  (`@discardableResult`, CQS bend accepted: the skip is decided inside the same write); text is pure
  `MealPlanModel.notPutBackMessage` (counts dishes by recipe, so a weekly dish's later copies are one meal), shown on its
  own `undoNote` toast 450 ms after Undo (the Undo toast clears in the same tick — showing at once overlapped it),
  warning haptic. Same dish re-planned in the slot isn't a skip. Review: reviewer + challenger — fixed untrue copy
  ("that meal is planned again"), moved doc comment, cart icon, overlap, haptic, copy count, same-dish skip.
  Rejected: putting the old meal back over the new one (drops the cook's later choice). **Pre-mortem:** (1) a night
  refilled by a weekly copy loses the one-off silently → `undoSkipsAOneOffWhoseNightAWeeklyCopyRefilled`; (2) toast
  says "stayed off" when everything came back → `undoThatPutsEverythingBackSkipsNothing` + `nothingSkippedSaysNothing`;
  (3) view never shows it — thin glue, no test (unconfirmed on device). Seen red on `agent/plan-undo-skipped-red`.
- **Share card drawn-check (flake)** (2405a30): failing logs (runs 45101329693, 45135500689) showed corner alpha **0** while the card has `.background(Color.black)` — so nothing was drawn, not translucent tints. First fix (opaque CG bitmap on black via `render`) rejected by the challenger: it turns a blank render into a black card that passes. Now: `uiImage` (no `isOpaque`, so an undrawn card reads see-through), `isDrawn` corner check, one retry, nil → the sheet's existing "Try again". Root cause (CI stall) stays with the CI lane. Can't reproduce on demand → *unconfirmed*. **Pre-mortem:** (1) blank card shipped → `placeholderCardIsOpaque` now asserts the corner isn't black + `isDrawn` unit tests; (2) check wrongly rejects real cards → every render test `#require`s a card; (3) wrong pixel → `isDrawn` reads the same (2,2) the test reads.
- **CookingResume seam host test** (5ec7f83, `agent/cooking-resume-host`, red check `agent/cooking-resume-host-red` = view reads
  `.shared`, must fail): hosts the real CookingModeView in a UIWindow with a fake `CookingResuming` (first view-hosting
  unit test). Chosen over "log the gap" because the gap is exactly the mutation reviewers named. **Pre-mortem:** (1)
  onAppear/onDisappear never fire offscreen → waitUntil times out, asserts fail (red run tells); (2) flaky under the
  XCTest stall → 5 s poll; (3) shared CookingSession/idle timer leak → onDisappear ends both.
- **NotificationManager seam:** a struct of three closures (not a protocol over `UNUserNotificationCenter`): matching
  the SDK's `@Sendable` completion signatures by retroactive conformance is brittle under Swift 6. Only `.shared`'s
  initializer makes it the center's delegate, so a test instance can't steal tap routing (`sharedInstanceRoutesTaps`).
  7 uncalled helpers (daily reminder, immediate, shopping update, cancel-all/timers, pending, badge) deleted rather
  than seamed (both reviewers flagged them uncovered; YAGNI). Tap routing stays untested
  (`UNNotificationResponse` can't be built). **Pre-mortem:** (1) the seam drops a request on the floor → every
  scheduler test asserts one request added; (2) a reminder asks for permission it shouldn't (or stops asking) →
  `asks` count per scheduler; (3) the real app stops routing taps → `sharedInstanceRoutesTaps`. Gap: the `.system` adapter is never run by a test.
- **Vegan seed methods (Chapati, Chai):** reworded to plant versions (vegan butter or oil; plant milk) rather than
  untag — both are vegan at heart and the dairy was optional/serving-only. Test checks every vegan-tagged bundled
  recipe's steps with `DietaryInference.containsAnimalProduct`; recipes titled "Vegan" skipped (author's dairy words
  mean plant versions), 3 checked false positives listed. **Pre-mortem:** (1) installs keep the old step → history
  regenerated (+2) + `sampleRefreshVersion` 6 (existing refresh tests); (2) the own-words rewrite re-adds butter/milk →
  `veganSeedMethodsArePlantOnly`; (3) curated/seed drift → `committedCatalogMatchesGenerator`.
- **Plan take-off with Undo (owner 🐞, owner chose "fix all"):** no confirm dialog — take-off is immediate with Undo on a toast (6 s, 15 s with VoiceOver, announced); take-offs while the toast is up share one Undo; `restore` puts plans back by id and never over a slot filled since. Bin sits beside the card, not inside its button (a tap also opened the recipe picker). Rejected: keeping the weekly confirm (the owner's pop-up), an undo stack (one merged Undo is simpler and loses nothing).
- **Plan meals in time order (owner 🐞):** a day orders by each meal's reminder time, else its slot's usual time (8:00/13:00/15:00/19:00 — the existing reminder defaults); a dragged order stays only on the day it was made, and a reminder change re-sorts. Rejected: fixed slot order (a 3pm snack after dinner); querying anything from iOS beyond the clock and calendar already used.
- **WeekDinners past dinners** (2026-11-22, 4d5c943): deleted the "missed dinner moves forward"
  branch instead of feeding unfiltered past plans — Plan shows past days as history (only cooked dinners,
  `MealPlanModel.isShown`, from the 20 Nov plan bug fix), so restoring missed dinners would undo that. The branch was
  also live for *cooked* past dinners (hold → "Move to Thu" would move a cooked dinner forward). **Pre-mortem:**
  (1) a cooked dinner still offers moves → `cookedPastDinnerOffersNoMoves`; (2) tonight's dinner can't move →
  `moveTargetsSkipPastNights` (from tonight); (3) a past swap sneaks through `move()` → `pastDinnerDoesNotSwap…`.
- **Seed dietary tags** (2026-11-22, c4e1ed7): infer only Vegetarian / Vegan, conservatively (any maybe-animal word rules the tag out; plain
  "stock" counts as meat; parmesan = animal rennet; "chow mein" noodles = egg). Allergen/diet flags (Gluten-, Dairy-,
  Nut-Free, Low-Carb, Keto) are never guessed — a wrong "Nut-Free" can hurt someone → Needs owner (hide those chips or
  hand-tag?). Inference lives in the app (`Utilities/Recipe/DietaryInference.swift`) so imports could reuse it later
  (not wired — WIP=1). Seed regenerated by a one-off Python mirror (no Swift here); drift test is the check. "Vegan" in a
  title is trusted (the author's claim — else vegan cookies with "dark chocolate" missed the filter); unqualified
  "fat" is not vegan ("full-fat coconut milk" is); dripping counts as meat.
  **Pre-mortem:** (1) a meat dish tagged vegetarian → `meatIsNotVegetarian` cases + shipped "no chicken dish" test +
  2 reviewers read tagged lists; (2) existing installs keep untagged copies → `untagged_isRefreshedWithTags` +
  version bump; (3) Python vs Swift tokenising differ → drift test fails on CI.
- **Sunday nudge week (Inbox 🐞):** the nudge checks the Monday after it up to the end of Plan's week holding that Monday (`MealPlanCalendar`), so it agrees with the week a tap opens and the "next week" copy stays true. Rejected: Plan's whole week (in Sunday/Saturday-first weeks it starts on or before the nudge, so tonight's or a past dinner cancelled it); fixed Monday–Sunday (old: counted a Sunday Plan shows in another week).
- **Stop Repeating on a later copy (Inbox 🐞):** `stopSeries` re-syncs each copy it turns into a one-off (the weekly reminder lived on the newest copy alone), and `toggleRecurring` no longer syncs the stopped copy again. Rejected: leaving the second sync — a second cancel-then-add on one id can lose the reminder, since remove/add aren't promised to run in order.
- **Restore weekly reminders (Inbox 🐞):** a restored weekly copy adopts this device's series reminder time (the newest local copy's, nil included) — the cook's current choice beats an older backup. Rejected: `foldTwins`-style any-non-nil wins (would let a stale backup time override a reminder the cook turned off).
- **Theme slice 2b:** owner chose a symbol per swatch (2026-11-21) — re-tuned colours top out ~0.04 ΔE under deuteranopia and greyed Herb/Raspberry; deleting colours left Herb/Teal (tritanopia) colliding.
- **Theme slice 2a (accessibility):** Increase Contrast = Light accent L 0.42 (white ≥7.9:1), Light gradient +0.06 L
  (black ≥7.9:1, HC accent ≥3.4:1 on it — standard is 1.8), Dark accent L 0.78 with **black** `onAccent` (≥9.8:1).
  Rejected: white-on-Dark-HC accent — 7:1 needs Y ≤0.10, which sinks into the #121214 base (≈2.7:1); iOS's own Dark
  high-contrast colours go lighter too. HC variants derived with `OKLCH.withLightness` (chroma eased into gamut), not 32
  hand-typed numbers. Reduce Transparency: `.appCard` only (other materials adapt via iOS). **CVD (2b) parked:** at one
  shared lightness, Tomato/Saffron/Honey collapse under deuteranopia (min ΔE OK 0.005 Light / 0.011 Dark); a random
  search within ±12° hue, gamut and contrast bounds tops out at 0.035–0.044 and only by greying Herb (c 0.04) or
  Raspberry (c 0.075). Names sit beside every swatch, so WCAG 1.4.1 holds. **Pre-mortem:** (1) black text lands on a
  non-accent fill in Dark HC → all 12 `onAccent` sites checked on accent fills + reviewer; (2) HC accent clips or
  fails 7:1 → HC contrast + gamut tests per theme; (3) picker unreadable/VoiceOver says "Checkmark" at AX sizes → UI
  capture asserts labels + selection, shot 63.
- **Theme palette (slice 1, landed a45fecd):** text on accent fills is white (`AppTheme.onAccent`) — 12 sites used
  adaptive black, which failed on the deeper accents; Dark gradients deepened to L 0.28→0.15 so Dark accents are ≥3:1
  on every stop (they were ~2:1). Themes defined in OKLCH, not sRGB, so accents share one perceived lightness per mode
  (L 0.52 light / ~0.56 dark) and gradients step lightness on one hue family (±20°). Accent luminance is pinned to the
  window where white text is ≥4.5:1 *and* the dark accent is ≥3:1 on the dark base — so accents are deeper than before
  (Honey reads as amber, not lemon: yellow can't carry white text). Light gradients went lighter (L 0.82→0.66) so black
  text is ≥4.5:1 on every stop (old teal end was ~4:1). Light accent vs the Light gradient is 1.8–3.2:1 (old teal
  1.0–2.0) — 3:1 would need near-white gradients; recorded in CHALLENGES. Gold+Yellow merge into Honey; old names map in
  `ThemeType(storedValue:)` and ThemeStore writes the new name back. Hue degrees in the item are HSL; code uses OKLCH
  hues (Tomato 30 … Raspberry 358). **Pre-mortem:** (1) a saved theme resets to Teal on update → `oldNamesMigrate` +
  `migratesOldName`; (2) an accent fails contrast / clips out of gamut → per-theme contrast + gamut tests;
  (3) a gradient looks muddy or text vanishes on it → black/white-on-every-stop tests + 61/62 screenshots in both modes.
- **Stop Repeating crash (Inbox 🐞)** (landed 4d9ef95): fix = re-look-up the toggled plan by id after `stopSeries`, not a reorder of
  `mealPlans` (order is the store's; sorting would touch every reader). **Pre-mortem:** (1) still crashes when a later
  copy precedes → `stopRepeatingWithALaterCopyListedFirstKeepsThisWeeksMeal` (seen red first); (2) the removed copy's
  weekly reminder keeps firing → same test asserts it's not live; (3) the wrong copy is made one-off → asserts this
  week's plan stays, not recurring.
- **Today — decide tonight, slice 3 (one nudge)** (landed 86d5811): `TodayNudge.pick` shows one thing: something going off *today*
  (wasted by tomorrow; skipped once Today has moved on to tomorrow — no meal left to use it, a marinade can still go on) → tomorrow's first prep-ahead (miss it tonight and the cook's plan fails) → soonest use-soon.
  One `TodayNudgeCard` (title Prep ahead / Use it up, recipe photo + small badge, "Your kitchen →" only for Use it up)
  replaces `TodayPrepAheadRow` + the 3-row `TodayUseSoonCard` (file renamed). `UseSoon.pairs` / `PrepAhead.nudges`
  unchanged (Plan deck etc. don't use them; kept for their tests). UI seed spinach moved to expire *today* so an
  earlier test's tomorrow prep plan can't take the slot. Left out (WIP=1): whether a later-meal plan should outrank
  the next meal's suggestion (CHALLENGES 21 Nov). **Pre-mortem:** (1) prep-ahead hidden behind a far-off use-soon →
  `tomorrowsPrepBeatsSomethingGoingOffLater`; (2) nudge vanishes / wrong kind wired → `tomorrowsFirstPrepIsTodaysNudge`,
  `kitchenItemsGoingOffArePairedWithARecipe` + UI 18-today-planned / 29-today-use-soon; (3) kitchen link lost →
  `linksToKitchen` expectations + UI 47-today-kitchen-at-home.
- **Today — decide tonight, slice 2 (next meal)** (landed cd999ad): the hero is for the next meal by the clock — breakfast 5–11,
  lunch 11–4, dinner 4–9, then tomorrow's breakfast (small hours = that day's breakfast). Tonight's planned dinner, if
  still open, keeps the card past 9pm (a late dinner is still dinner); a cooked planned dinner moves the card on from
  4pm. Plans order: next meal, later meals, then earlier still-open ones (a missed breakfast never leads at 1pm).
  Suggestions say their meal ("For breakfast · Ready in 15 minutes"); "Start by…"/"Dinner at" only for tonight's
  dinner (a breakfast idea at 8am said "Start by 6:40 to eat at 7" — the owner's "not time aware"). Day strip: one
  card, three tappable meals (open → pick a recipe for that meal; planned/cooked → open it; passed unplanned → dimmed
  "—"; owner 2026-11-28 overrode: passed empty slots and the hero's planned meal are left off, the card hides when empty). Rejected: a new `MealSlot` case for "tomorrow" (it drives category filters; the day is a separate fact).
  TodayFeedTests' `now` pinned to 6pm (it used the real clock, so meal-aware ordering would depend on CI time).
  **Pre-mortem:** (1) 9:30pm with dinner not cooked yet flips to breakfast → `anOpenPlannedDinnerKeepsTheEveningOnTonight`
  + UI 21:00 evening-line assertion; (2) morning pick still shows dinner timing → `breakfastAndLunchIdeasGetNoDinnerClock`;
  (3) strip plans the wrong day/meal late at night → `lateEveningShowsTomorrowWithNothingPassed` (date = tomorrow) +
  `PlanningDay.mealTime` passed to the sheet and `planMeal`.
- **Today — decide tonight, slice 1 (trim)** (landed 22a48d0): browsing leaves Today because Discover already deals the same picks
  (`DiscoveryPool` cookAgain = recent + `RecipeRediscovery`, usesWhatYouHave, newToYou), and "Keep browsing →" sits
  under tonight's card. `TrySomethingNew` deleted rather than moved: Discover's *New to you* covers never-cooked.
  Starters shelf kept for new users (Today must never be empty on day one). `RecipeRediscovery` stays (Discover uses
  it). **Pre-mortem:** (1) a cook loses quick access to recent dishes → Discover cookAgain tests + Recipes "Recently
  cooked" row; (2) new user's Today goes empty → starters kept, new-user screenshot; (3) kitchen matches stop driving
  tonight's pick → `unplannedDayUsesTheBestKitchenMatch` + `kitchenMatchesNeedHalfTheIngredients…`.
- **Smell Batch E recipe-writes split** (landed 46d6749): split by job — single writes stay in `+RecipeWrites`,
  field mapping in `+RecipeSaveParameters`, seed + merge-restore in `+RecipeBatchWrites`. `updateRecipesInBackground`
  deliberately stays in `+RecipeWrites` until `agent/recently-deleted` lands (that green branch edits it; moving it
  would turn a one-line hunk into a move conflict). Pure move, verified by sorted-line diff; dead-init deletion and
  `updateRecipe` reusing `populate` left as separate CHALLENGES items (WIP=1, behaviour-preserving smell).
- **Groceries writes itself slice 4 ("Still got the coriander?")** (landed 3f81c28): asks only about
  At home *perishables the next 7 days' plan needs* that have been home longer than they keep (`StillGotCheck`:
  meat/fish 3 d, bakery 4, fresh herbs 5, produce 7, dairy 10; staples never) — the plan subtracts At home, so a stale
  bunch of coriander silently kept it off the list. One question at a time, longest overdue first, on To buy above the
  plan card (both buttons secondary: the plan card keeps the one primary). **No** = off At home + the plan's lines
  for it onto the list via `WeekGroceryPlan` (never doubles); **Yes** = `stillHave` stamps `dateAdded` today. Uses
  the existing synced `KitchenItem.dateAdded` — nothing new stored → no Privacy change. `putAway` of a name already
  At home now refreshes its date (bought again = fresh; else it'd ask about what was just bought). Undated legacy
  items (2001) aren't asked (unknown isn't old — challenger: else a burst after upgrade). Name overrides beat the
  aisle: coriander is a fresh herb (classifier files it as the spice), onion/garlic/eggs/butter/hard cheese/cured
  meat/citrus never ask. ✕ "Ask me later" hides a question in memory (challenger: in the shop the cook can't check,
  and Yes would re-create the silent miss). A name also in tracked inventory isn't asked ("No" couldn't remove it). **Pre-mortem:** (1) asks about something
  just bought → `putAwayAgainRefreshesTheDate`; (2) No doubles the list → `noNeverDoubles`; (3) card never shows →
  UI `testZZZZZGroceriesStillGot` (`-seed-still-got`) + screenshot 60-groceries-still-got.
- **Groceries writes itself slice 1 (plan → list)** (landed 257c72b): a one-tap card, not a silent auto-write — writing the list behind
  the cook's back would re-add items they deleted and fight iCloud folding; principle 7 is still one gesture. Window =
  next 7 days from today (Groceries has no week picker). No new stored state (a "shopped for meal X" set would be new
  on-device data → Privacy text → owner): the card is derived — plan − at home − on the list (ticked = bought;
  shortfall per normalised name + canonical unit, so "g"/"grams" are one line; capped at 999 = what a line holds).
  Review round 1 (deep reviewer + challenger, both: >999 g weeks made the card stick; reviewer: top-up merged into a
  ticked line and hid; reviewer: unit synonyms double-counted; challenger: Clear checked → card re-asks the whole week,
  deleted item → card nags). Fixes: `addItem` on a ticked line starts a fresh unticked amount; "Clear Checked" became
  **Put Checked Items Away** (ticked one-offs → At home via `KitchenInventoryManaging.putAway`, pulled forward from
  slice 2); "Not now" hides the card in memory until the plan needs something new (`needsMore(than:)`, nothing
  stored). Plan's Add Week deleted in slice 5 (Groceries owns plan → list). **Pre-mortem:** (1) adding twice doubles
  → `addingTwiceNeverDoubles`; (2) card never shows → UI `testZZZZGroceriesFromPlan`; (3) after a shop the card asks
  again → `putAwayStopsThePlanAskingAgain`.
- **Groceries writes itself slice 5 — delete duplicates** (landed 39bf095): merged only what was truly the same — the
  aisle header (To buy shows left/total, At home a count, so the count is passed in). The two rows stay separate:
  To buy's has tick, stores, pin and a 999 cap, At home's a 1–99 stepper — one row with flags would be harder to read
  than two. Plan's Add Week deleted, not moved to a ⋯ item: Groceries' card already does plan → list from today;
  challenger's gap (no week choice beyond today + 6, no way back after Not now) → CHALLENGES for the owner rather than
  rebuilding the button. **Pre-mortem:** (1) header toggles the wrong set → `tapCollapsesThenExpandsItsCategoryOnly`;
  (2) To buy's chevron wrong again → `chevronPointsUpOpenAndDownCollapsed` (inspects the view); (3) Groceries shops for
  meals already eaten after folding `from:` → `shoppingFromTodayLeavesOutMealsAlreadyPast`.
- **Reset clears preferences** (landed 216eb49): code follows §4.3 rather than rewording it (Reset = full erasure, owner 2026-11-16).
  Hand list of unprefixed keys, not "remove every non-`rf.` key" — standard defaults also hold Apple/SDK keys.
  Kept: `today.handledClipboardChange`, `recipes.discoverRequests` (screen plumbing). **Pre-mortem:** (1) a key
  dropped from the list → literal pin test; (2) clear misses a key → `coversEveryListedKey`; (3) theme/sync choice
  wiped → same test asserts they survive.
- **Shop mode keep-awake re-hold** (landed ac8a211): the hold keeps its pre-open value across app switches (both reviewers: re-reading on return could switch off Settings' Keep Screen Awake). one shared `ScreenAwakeHold.sceneChanged(isActive:)` instead of copying cooking's
  if/else into the shop (DRY; tested). **Pre-mortem:** (1) hold not restored after background → screen never sleeps
  → `sceneRoundTripReholds`; (2) repeated phase flips lose the original value → `sceneChangesKeepTheOriginal`;
  (3) cooking regresses through the shared method → existing cooking UI tests + same tests (wiring not visible to XCUITest).
- **Plan bug hunt (owner "meal planning is buggy")** (landed 0acb4fd): two reviewers; acted on what both found + owner
  specifics. Weekly meals: removing a copy or Stop Repeating **stops the whole series** (no "skip one week" marker —
  that would be new stored data → Privacy/model change → owner). Weekly reminder lives on the series' newest copy only
  (weekly trigger ignores the date). Clear Past Plans keeps each series' newest copy (it's the template); cook history
  is `RecipeModel.cookCount/lastCookedAt`, untouched by plans (nothing ever set `isCompleted`). Deck "worked once":
  the button hid once the shown week was full → now names the next open week (`weekToPlan`, ≤4 weeks ahead). Swipe-to-
  remove: custom `SwipeToRemove` on the day list's card (VStack in a ScrollView, no List swipeActions; ≡ handle keeps
  its reorder drag). Removing a weekly meal asks first (it ends the repeat) — skip-one-week needs a stored marker →
  Needs owner. Add Week counts from today (`from:`), not the week's first day —
  kept the old API for Groceries' card. Parked (one reviewer, low/risky): time-zone shift of midnight-dated plans
  (needs a stored-date change), future-dated weekly reminder firing early, rename leaves old plan name, Sunday nudge
  week with Sunday-first locale, top-up of a ticked grocery line.
- **Keep screen awake (Inbox 🟡)** (landed 7e70ceb): wired, not removed — reading a recipe hands-busy outside cooking mode is the
  switch's point. Root writes only "on" when the app comes back (an "off" there could race cooking/shop holds turning it
  on); "off" is written when the switch flips, from Settings, where neither cover is up. Cooking mode moved to
  `ScreenAwakeHold` so leaving a cook restores the setting instead of forcing off. No new stored data (key existed).
  **Pre-mortem:** (1) leaving cooking turns the setting off → `leavingAHoldKeepsTheSetting`; (2) coming back with the
  switch off kills cooking's keep-awake → `appActiveWithSwitchOffLeavesHoldsAlone`; (3) switch off leaves the screen
  stuck on → `switchWritesItsValue`.
- **Groceries writes itself slice 3 (aisle order)** (landed 9dda50b): owner OK 2026-11-20 for the new on-device data (Privacy §4.2/4.3).
  Learned per shop ("" = no shop chosen); a shop with nothing learned uses the usual order. A trip's aisles **swap among
  the places they already hold** (learned, else the usual order's 0…1 place) into the order walked; untouched aisles
  keep theirs. Rejected after review round 1 (reviewer + challenger agreed): spreading each trip over 0…1 and blending
  40% — a top-up trip through the last two aisles dragged them to the front, and blending two aisles toward each
  other's places never crosses (challenger's maths). So the latest trip wins for the aisles it touched (no "one odd
  trip" damping). Guards instead: first tick per aisle; one-aisle trip ignored; ticks spread < 60 s ignored
  (checkout / unpacking at home); an untick drops its tick (`TripTicks`). Learned on leaving shop mode (Done or ✕),
  never mid-trip. LocalStore `rf.` → Reset clears; never synced; shops gone from the list (iCloud delete) are pruned
  on load. **Pre-mortem:** (1) order never applied → `tripFollowsLearnedOrder`, `learnedOrderPersists`; (2) Reset
  leaves it → `resetForgets`; (3) a bad trip scrambles it → `topUpTripKeepsTheHabit`, `rushedTripLearnsNothing`,
  `untickDropsTheTick`. View wiring is thin glue, no UI test (rows don't show their aisle).
- **Groceries writes itself slice 2 (shop mode)** (landed 1505253): a full-screen cover, not a toggle on the list — big rows need the
  whole width and none of the row's steppers/menus (a mis-tap in the aisle would change a quantity). Whole row = one
  tap target (≥76pt); a tick dims the row **in place** (aisle order = category, then name) — first build sank ticked
  rows to an "In the basket" section, so the next row slid under the thumb (challenger). **Tick = at home** happens on
  the one *Done* ("Done · put N away"), not on each tick: ticking straight into At home would need untick to remove
  from At home, which can delete something that was already there before the shop. A Close (✕) leaves and keeps the
  ticks (slice 1 already counts ticked as bought). Done acts on **this store's basket only**
  (`ShoppingListManaging.putAway(_:into:)` + `clearChecked(ids:)`; both reviewers: the first build cleared other
  stores' ticks while its label counted only this store's). The ⋯ dialog uses the same `putAway` with every tick.
  Screen awake via `ScreenAwakeHold` (restores the earlier value). Settings' "Keep screen awake" was read nowhere (wired 7e70ceb) — older
  dead setting, noted for Inbox. No new stored data → no Privacy change. **Pre-mortem:** (1) screen stays awake after leaving →
  `ScreenAwakeHold` tests; (2) Done loses items / staples vanish → `finishPutsTheBasketAway`; (3) tick doesn't
  register or Done doesn't reach At home → UI step in `testZZZZGroceriesFromPlan`.
- **Plan — swipe to match slice 4 30-day memory** (landed 47a3e95; owner "Do it" 2026-11-20, §4.2 line approved): `PlanDeckMemory` = `[recipe id:
  date passed]` in `LocalStore` key `planDeckPassed` (rf. → Reset clears it; not Core Data → never synced, no model
  change). Views reach it only through `MealPlanningManaging` (`recentlyPassedDinners` / `rememberPassedDinner`).
  Remembered passes start the next deck as `passed` (behind fresh, still fill a night). Each ✕ is saved as it's made
  (like picks) so a killed app keeps it; re-passing restarts its 30 days; planning the dish by **any** route
  (`addMealPlan`) forgets it; every plan load (launch) drops expired entries so "kept for 30 days" is true at rest
  (both reviewers); future dates don't count. Busy / Leave open aren't passes. Rejected: saving on Close only (lost
  on kill, challenger); a score penalty instead of the "behind fresh" tier (challenger: one ✕ buries a favourite for a
  month) → CHALLENGES, kept the spec's tier rule. **Pre-mortem:** (1) a passed dish never returns, small library →
  `…StillFillsANightWhenNothingFreshIsLeft`; (2) old passes never leave the device → `launchDropsPassesOlderThanThirtyDays`;
  (3) Reset leaves it / policy claims more than code → `resetClearsTheMemory` + two reviewers on text vs code.
- **Inbox 🐞 Sunday Planning denied** (landed 9a01bb5): the switch schedules only after iOS answers yes; on no it flips back off and
  a note (whole note opens iOS Settings) says why. Sync reads the stored switch, so toggling off mid-prompt stays off.
  Reproduced by a UI test (unit test would be ceremonial: logic is view glue). Groceries Reminders has the same
  ask-and-schedule-anyway path — not touched (WIP=1). **Pre-mortem:** (1) switch still on after Don't Allow → UI test
  asserts value 0; (2) no reason shown → UI test finds the note; (3) granted path stops scheduling → existing
  `SundayPlanNudgeTests` resync tests + reviewer read.
- **Plan — swipe to match, slice 6 busy nights** (landed 6f5d2eb): a "Busy night" toggle on the deck card, kept for this
  deck only (no stored weekday → no Privacy line; remembering busy weekdays/calendar → Needs owner already). Busy =
  quick (≤30 min) first, then shortest cook (untimed counts as an hour), outweighing every other rule, even at the
  weekend. Ranked as a tuple (time, fresh-before-passed, score) — not one weighted score, which let a 1-minute gap
  tie and dropped fresh-first among quick dishes (both reviewers). A busy re-deal fades, not flies off a side. Lock / re-roll: covered by the deck itself — planned nights are never re-dealt (lock), ✕ deals another dish
  (re-roll one); "re-roll all" has no meaning without a one-tap fill, so not built (YAGNI). **Pre-mortem:** (1) busy
  still shows a long dish → `busyNightDealsTheQuickDishEvenAtTheWeekend`, `…BeatsExpiringItemsAndFavourites`;
  (2) toggling moves to another night / deals a picked dish → `busyNeverDealsADishAlreadyPicked`, UI test checks
  night unchanged; (3) busy leaks to the next night → `busyCountsForThatNightOnly`; toggle clipped at large text →
  ViewThatFits + screenshot 56-plan-deck-busy.
- **Plan — swipe to match, slice 5 Sunday nudge** (landed 6954ab2): opt-in switch in Settings › Notifications ("Sunday Planning", off by default),
  stored as LocalStore key `rf.sundayPlanNudge` so the manager reads it through its injected store and Reset turns it
  off. One one-shot notification at Sunday 18:00 when the following Mon–Sun has no *dinner* (breakfast/lunch don't
  count; a repeating dinner covers every week from its date). Looks 4 Sundays ahead so a planned next week doesn't
  drop the nudge for the week after. Re-synced on every plan load/save and when the app becomes active (one-shot, so
  it re-arms after firing). Tap opens Plan. Rejected: a repeating weekly trigger (can't skip planned weeks). Local
  notification + on-device bool → Privacy §6.2 ("meal reminders… only with your permission") already covers it.
  "Next week" is Mon–Sun whatever `firstWeekday` is (UK app; a US Sun–Sat Plan week differs by one night — accepted).
  When all 4 look-ahead weeks are planned nothing is pending until a plan changes or the app opens (one-shot; fine).
  Sync makes one call — schedule (same id replaces) or cancel — never cancel-then-add (UN remove/add order isn't
  promised; reviewer 1).
  Tap opens Plan on the Monday after the nudge (userInfo `weekStart` → `ContentView.planWeekRequest` →
  `MealPlanningView.showWeek(of:)`) — on a UK Sunday evening Plan otherwise shows the week ending tonight (challenger).
  **Pre-mortem:** (1) nudges a cook whose week is planned → `aDinnerNextWeekMoves…`, `aRepeatingDinnerMeansNoNudge`;
  (2) fires at the wrong hour across the October clock change → `firesAtSixLocalTimeOnTheClockChangeSunday`;
  (3) keeps firing after switching off / Reset → `switchingOffCancelsThePendingNudge` (Reset clears the rf. key, then
  `removeAllMealPlans` re-syncs → cancel).
- **Plan — swipe to match, slice 1** (landed 23134c8): the deck is an overlay in MealPlanningView's ZStack, not a
  fullScreenCover — the first plan unlocks the Meal Planner badge, whose reveal is a root cover and can't present over
  another cover. Rules are scores, not filters, so a small library still fills the week (quick weeknight +3, long
  weeknight −3, weekend long +1, cuisine next to a planned night −4, ≤2 expiring items +2 each, favourite +1, ≥4★ +1;
  ties by seeded shuffle). Dinners = mains/soups, else everything (Today's rule). Passed-on dishes are remembered for this
  deck only — remembering it 30 days means storing it (privacy text), so later slice. Main-ingredient variety skipped
  (no reliable "main ingredient" field). **Pre-mortem:** (1) deck deals a dish already on the week → unit
  `dishesAlreadyPlannedThisWeekAreNotDealt`; (2) a pick lands on the wrong day / meal → UI test checks the night moves
  on + savePick uses pick.day and .dinner (reviewer to read); (3) badge reveal hides behind the deck or deck traps the
  cook → UI test dismisses the badge and closes via Done/✕.
  Added at review: a passed dish returns on a later night only behind every fresh one (a small library still fills
  the week); "Leave <day> open" keeps its dish fresh; card changes run on the next main-actor turn so the exit edge
  lands first and a double tap can't plan an unseen night; the overlay hides the planner from VoiceOver.
- **Cooking flow slice 4 last step → Made it** (landed c1cafb8): Finish now closes cooking mode straight into the Made it sheet
  (was: in-cover "Nice cooking!" card → Done → sheet — two celebrations, one extra tap). `onFinish` returns whether
  the cook counted; already cooked today (one cook a day, no sheet) keeps the done card, reworded "already in
  today's cooks" (old "logged to your cook history" was false there). `isFinished` (no resume save) split from
  `showDoneCard`. **Pre-mortem:** (1) sheet never appears after the cover closes → UI test asserts `madeIt.done`
  after Finish, screenshot 41; (2) resume place re-saved on dismiss → `isFinished` set before dismiss, resume UI
  test; (3) second cook today closes silently → second Finish in `testZCaptureMadeIt` asserts the done card.
  UI check lives in `testZCaptureMadeIt` (sorts last so its cook doesn't leak into other shots — challenger); no unit
  test (thin glue; `recordingCook` once-a-day and `presentHeld` already tested).
- **Cooking flow slice 2 step ingredients** (landed 0e81fd8): word matching on `IngredientNameFormatter.matchKey`, one longest-first
  claim loop: full name (each side of an "or") → last two words ("soy sauce" for "light soy sauce") → head word
  ("onion" for "red onion", unless generic: sauce/powder/stock…) or the meat before a cut ("chicken" for "chicken
  breast"). Rejected matches: span claimed by a longer name ("sesame oil", "spring onions"), followed by a compound
  word ("garlic powder", "pepper flakes", "tomato paste"), after "without"/"no", or a one-word match right after another
  ingredient's name end ("garlic cloves" ≠ the spice). Amounts are the recipe's, left off when the step sets its own
  ("1 tbsp oil", "remaining", "half"); heading "Ingredients in this step". Checked on all 332 bundled recipes with a
  Python port (challenger found 64 + 20 false positives in v1; fixed). Rejected: on-device AI (slow, not testable),
  any-word matching. Computed once in `onAppear` into `@State`. Known misses (accepted, precision first): "vanilla"
  for "vanilla extract", "the onions" when two onion lines exist shows the plain one.
  **Pre-mortem:** (1) wrong ingredient shown → claim/compound/negation/garlic-cloves tests + 2 real seed steps;
  (2) plurals missed → plural table; (3) card pushes step/Next off-screen → inside the step ScrollView, screenshot 50.
- **Cooking flow slice 3b named timers** (landed 4d04ae3): pure `CookingTimerBoard` (time passed in) + `CookingTimers` store
  (`@Environment(\.cookingTimers)`, alerts behind `CookingTimerAlerting`). App session only, like resume (persisting
  = new on-device data → owner). One timer per step (key recipe#index; button does nothing while it runs or is paused, Stop/Clear
  frees it). Name = ingredient the step mentions first, last two words ("Soy sauce"), else "Step N". Strip of pills
  under the progress bar on every screen, tap → Pause / +1 min / Stop; ticks via `TimelineView`, no ticker. Done is
  signalled by the scheduled notification (foreground banner + sound) plus one in-app haptic while the strip shows. Toolbar general timer
  (`RecipeTimerManager`) left as is → Needs owner. Finished timer frees its step (start replaces it); paused holds it. **Pre-mortem:** (1) timer vanishes on Next → UI test checks pill after moving;
  (2) pause/resume leaves a stale alert → CookingTimersTests pause/resume/+1/stop; (3) wrong/long name → naming
  tests + screenshot 51.
- **Cooking flow slice 3a resume** (landed 7a3d86e): in memory only (this app session) — persisting the place would be new on-device
  data not covered by Privacy §4.2 and not cleared by Reset (legal text = guardrail) → Needs owner question. Keyed by
  recipe id; valid only while the recipe's cooking lines + ingredient names match (edit → start over, ticks can't land
  on the wrong row); 12h expiry; leaving at index 0 with no ticks clears; Finish (or Done on last step) forgets.
  Rejected: saving in `CookingSession` (Siri session ends on disappear), UserDefaults (above). **Pre-mortem:**
  (1) reopens on a different step after an edit → `editedRecipe`; (2) finished cook reopens on the last step →
  `forget` + finishCooking calls it; (3) restore doesn't reach the view → UI test leave/reopen compares position.
- **Smell Batch D screen 3 CookingModeView** (landed 7f4580c): 392→201 + `CookingModeParts.swift`
  (progress bar, ingredient checklist, nav row, finished card) as standalone structs, not `+Content` extensions —
  the Cook lane's next slice rebuilds this screen and can swap parts one at a time. Timer regex + session lines →
  `CookingPlan` (pure, tested); tests renamed from `CookingModeView.cookTimerMinutes` to `CookingPlan.timerMinutes`.
  **Pre-mortem:** (1) Done/Finish stops crediting the cook → unchanged code path (`finishCooking`), `cooking.finished` in `RecipeFinderScreenshotTests`; (2) checklist amount text drifts
  from the recipe screen → `CookingIngredientChecklist.line` tests; (3) Live Activity lines change → `sessionLines` test.
- **Difficulty order** (landed 599cf90): list lives next to `normalizeDifficulty` (the thing that produces
  those three labels) so the filter, editor and normaliser can't drift; filter sheet takes the editor's easiest-first
  order. Active-filter chips iterate a `Set` (order unstable) — left alone (WIP=1). **Pre-mortem:** (1) a filter no
  longer matches a recipe → `normalisedDifficultyIsAListedLevel`; (2) orders drift again → facets == builder test;
  (3) a UI test taps by position → no UI test touches difficulty (grep).
- **Screenshots timeout** (landed a1352af): capture went over the 30-min job limit on xcode-27, and a job timeout
  is a *cancel*, so `success() || failure()` publish steps were skipped. Step-level caps (boot 10, Capture 36) end as
  *failure*, so publish still runs; job 50 = caps + ~4 min setup/publish. Reused the prepare action's quieting rather
  than its cached booted device (cache key is for the test device, Screenshots uses a Pro Max).
- **Smell Batch D screen 2 (RecipeSearchView)** (landed eaaccc2): folded 11 filter `@State`s into one
  `filters: RecipeFilterCriteria` (bindings `$filters.x`) so reset = `RecipeFilterCriteria()` and a browse request
  = `request.criteria(keepingSort:)` instead of three hand-synced field lists; its kitchen/collection fields stay empty
  — read through `filterCriteria`. Kept on purpose (refactor, not fix): name trim is `.whitespaces` only, filter
  sheet difficulty order (→ Inbox 🟡). Share-inbox routing → pure `SharedImportPlan` (extracted saved before the sheet
  opens instead of interleaved — same result, the duplicate check reads the live library). Dropped the file's unused
  logger. **Pre-mortem:** (1) a second shared link lost → `requeue` test; (2) a share saved twice / half-parsed →
  verdict tests; (3) filter sheet loses a course/cuisine → facets tests.
- **Xcode 27 / iOS 27 SDK** (landed 6608835): `macos-26` stops at Xcode 26.6; Xcode 27 is only on the `xcode-27` runner label
  (macOS 27 base, standard size = free). All app jobs moved there; `tools-build.yml` stays on macos-26 (Mac tool, no
  upload). `.github/actions/select-xcode` picks the newest non-beta `Xcode_27*.app` and fails loudly if missing, so
  an image change can't silently ship an old SDK. DerivedData cache key now includes the Xcode build (a 26.x cache
  restored under 27 would just be rebuilt or confuse it). Xcode 27's type checker times out on long inferred chains
  and inline arithmetic `@Test(arguments:)` tuples → split/typed, values unchanged. Rejected: `setup-xcode` action
  (third-party dep, and the app isn't on the image anyway). **Pre-mortem:** (1) TestFlight still uses 26.x → the
  select step runs first in testflight.yml and fails if 27 is missing; (2) iOS 27 SDK changes runtime behaviour on
  device → UI shards + Screenshots on the branch; (3) cache miss makes runs slow for one main push → expected, once.
- **Smell Batch D screen 1 (MealPlanningView)** (landed d52b80d): kept the "last 24 hours = yesterday" empty-state rule exactly (not the
  calendar day) — refactor, not a fix; pinned by `MealPlanDayContentTests`. Moved state to internal (not private) so
  the `+Actions` extension can reach it, same as RecipeDetailView+Actions. **Pre-mortem:** (1) Add Week shows wrong
  count/copy → `WeekGroceryPlanTests` pin every string; (2) old day shows the wrong empty state → day-content tests;
  (3) week arrows stop propagating recurring meals → moveWeek reads `currentWeekStart` after the date moves (same
  order as before), screenshot 02-plan + UI tests.
- **Me with character (4b) cooking story** (landed by 2026-11-18, Me with character done 40253df): `CookingStory.moments` = first cook + meal
  rungs (10/25/50/100) + streak rungs (2/4/12/52, each told once, first time reached) **from the cook log**, plus every
  other earned badge on its `dateEarned`; a cook/streak badge is skipped only when the log tells that same rung
  (log can lag `cookCount`, so an earned Cooked Ten still shows); badges earned on one day fold into one line ("4
  badges earned", opens the newest) — imports/restores unlock several at the same instant. Future cooks dropped.
  Rejected: "first save" / "first cuisine" / photo moments with their own dates — recipes have no created-at and cooks
  aren't linked to recipes, so those would need a model change (guardrail); the First Recipe / First Cook Photo
  badges already date them. Hidden until the first cook (new cook: hero + cookbook invite). Newest 5, "Show all" in
  place; a badge row opens that badge on the shelf (`TrophyShelfRequest`). `CookingStreak.cooksThisYear` → "14 meals
  cooked in 2026" under the title. `recordedCookDates` added to `CookingStreakTracking` (no fakes to update).
  Pre-mortem: (1) streak rung on the wrong cook / told twice → `streakRungDate`, `streakRungsOnce`, `gapRestarts`;
  (2) duplicate "first cook" + "Head Chef" lines → `cookLogBadgesSkipped`; (3) timeline line/clipping or first cook
  hidden behind Show all → UI test taps Show all when present, asserts `story.row.first-cook`, shot 49-me-story looked at.
- **Me with character (1b)** (landed by 2026-11-18, Me with character done 40253df): the name is its own button *above* the profile button, not inside it — nested buttons in
  one label are unreliable and VoiceOver can't reach them. One field, split by `ProfileNameFormatter.rename` (first
  word / rest; unchanged → nil; a stored multi-word first name is kept when the text still starts with it; 60-char
  cap). Commits on Done, return, focus loss and disappear (`editing` guard → once). Form + photo → new
  `ProfileSettingsView` (Settings row "Name & photo"); Me › Profile keeps photo/badges/chef type and saves the chef type
  with the manager's current name, so nothing stale clobbers an inline rename. Rejected: two inline fields (first/last)
  — heavier for a hero. UI test renames to a name ≠ the stored one (shared simulator keeps the profile). Pre-mortem: (1)
  edit not saved → UI label assert with a fresh name; (2) "Mary Ann" re-split → `renameKeepsAMultiWordFirstName`; (3)
  field leaves stale text → cursor-to-end + clear in the UI test.
- **Me with character (1)** (landed by 2026-11-18, Me with character done 40253df): stats reuse `BadgeMetrics` (cuisine falls back to category, like the Cuisine badge) so
  the strip and badge rings never disagree — cuisine-only count → Needs owner (both places or neither). Label "meals",
  not the spec's "dinners": the count is every cook (cookCount sum, all time). Strip shows if any stat > 0. Hero above the cookbook per spec order. Zero cooks → one warm line instead of three zeros; the
  cookbook's empty state below carries the action. Pre-mortem: (1) counts disagree with badges → `matchesBadgeMetrics`
  test; (2) hero squeezes at accessibility sizes → vertical layouts + screenshot; (3) seeded UI value lacks stats →
  `testZZCaptureCookbook` asserts "[1-9]… meals cooked".
- **Me with character (4a) taste fingerprint** (landed 0dd898f, 2026-11-18): slice 4 split — 4a fingerprint, 4b cooking
  story. Five fixed traits (spicy, comforting, quick, baking, fresh), visible keyword rules: tags → name words →
  ingredients → method/time; share = cooks of trait recipes / all cooks (repeats count, shares overlap). Seed has no
  tags or cuisines, so rules lean on names/ingredients (seed spread: quick 129, spicy 122, baking 88, comforting 71,
  fresh 37, none 32 of 332). Cuisines left out of the shape: cuisine is empty on every starter recipe and the
  category fallback is in Needs owner. Shape scaled to the biggest trait (min 6%) so one-note cooks still see a
  shape; rows carry the meaning for VoiceOver. Rejected: "pot"/"hot"/"pie" as trait words ("Instant Pot", "Hot
  Chocolate", savoury pies as baking); baked dinners as baking (Dessert/Breakfast only). Pre-mortem: (1) wrong trait
  for a common dish → name/ingredient tests incl. medallions/Instant Pot/hot chocolate; (2) card shows zeros for a
  new cook → hidden when nothing cooked (`nothingCooked`); (3) row doesn't open its recipes → screenshot UI test taps
  a row and waits for `recipe.row` (48a).
  Review fixes: heat lines skip optional/Kashmiri/mild/sweet/garnish; fresh skips powder/seed/ground/oil/dried/
  sauce/paste and counts distinct words; "baking powder/tray…" stripped from the method, steamed/bao/radish names
  aren't baking; headline ties go comforting → fresh → baking → quick → spicy (spicy is the commonest); card hidden
  until a trait exists. Seed spread after fixes: quick 129, spicy 110, comforting 71, baking 68, fresh 24, none 44.
- **Me with character (3)** (landed 82d238c, 2026-11-18): Profile shelf = Earned (all groups, newest first) → Next
  up (3 closest locked threshold badges, count under each ring) → See all toggles the grouped shelf in place
  (rejected: a pushed screen — would need its own pager + Today deep-link plumbing). Ranking extracted to
  `BadgeType.closest` (share done → fewest left → list order) and Today's next-badge row now calls it with the
  cooking metrics, so the two can't disagree; library badges count on Me (Today stays cooking-only). Only Welcome
  Aboard earned (it unlocks on launch) → "Your next medal is one cook away" + Pick something to cook (`.openToday`). One-off badges never in Next up
  (no count). Review added: one step per ladder, pager follows the tapped row, deep link opens See all. Pre-mortem: (1) Next up ranks wrong → `nextUpIsTheThreeClosestLockedBadges` + `nextUpAgreesWithTodaysNextBadge`;
  (2) locked wall still shown → UI test asserts `me.badge.streak_twelve_weeks` absent until See all; (3) Today deep
  link to a locked badge not on screen → pager still opens on any badge (`testTodayBadgeRowOpensItsBadgeOnTheShelf`).
- **Kitchen you can find slice 2** (`agent/kitchen-today-links`): a "Your kitchen →" link in the header of the two
  kitchen-built Today sections (Use it up, Fits your kitchen) posts `.openGroceries` with
  `GroceriesMode.openRequest(for: .atHome)`, so it reuses the reminder routing (tab root stores the side, no root
  `@AppStorage`). The To buy row's "In kitchen" tag became a button that flips the switch in place. At home's empty state
  now also checks `inventoryItems` (use-by items), else the Use it up link landed on "Your kitchen is empty".
  Rejected: making whole shelf tiles open the kitchen (tiles open recipes). **Pre-mortem:** (1) link opens To buy →
  `opensTheSideALinkAsksFor` + Screenshots `testCaptureTodayUseSoon` asserts At home; (2) At home hides the expiring
  items → same test asserts Spinach, shot 47; (3) the tag steals row taps → `testGroceriesReachesAtHomeInOneTap`.
  Review (deep-review high + challenger, builder 2026-11-17): both flagged "N ingredients" counting use-by items that
  aren't shown → `GroceriesMode.atHomeCount` (plain + alert names, once each); tag hit inset 12→8 (reached the minus
  button). Accepted → CHALLENGES: link/reminder land on search suggestions if text is left in the field; dated items
  with no alert stay unlisted (pre-existing, only via restore/sync); tag UI test taps the first tag, not Saffron's.
- **Kitchen you can find** (branch `agent/kitchen-at-home`): an inline switch, not a sheet, using the same pattern as
  Recipes' Discover | My recipes so cooks learn one pattern. Groceries opens on To buy, its job. The header field adds
  to the side showing. Kitchen adds go through the pure `GroceriesMode.add`, which returns `.alreadyInKitchen` for an
  existing name, because `toggleItem` would remove it. The switch hides while searching, like Recipes. **Pre-mortem:**
  (1) cook can't find At home → `testGroceriesReachesAtHomeInOneTap` + shot 46; (2) a typed item lands on the wrong
  list → `GroceriesModeTests` add cases + the UI test; (3) remembered At home breaks other UI tests → `-ui-testing`
  resets to To buy. Rejected: `addItem` for kitchen adds — it isn't on `KitchenInventoryManaging`. Reminder routing
  writes defaults via `GroceriesMode.rememberSide` instead of a root `@AppStorage` (failed the a11y audit twice).
- **Smell Batch C chipStyle** (builder 2026-11-17): the "9 copied files" premise was off — most capsules differ on
  purpose (size, font, fill, material vs colour). Only the 12×6 `Capsule().fill` chip is truly duplicated (4 sites), so
  that's all `.chipStyle` covers; widening it would change pixels. Lives in `View+AppCard.swift` (surfaces) to avoid
  a pbxproj entry. Batch B ticked without code: 5/6 managers already share `MirroredSnapshot`; CookingStreak keeps
  `LegacyBlobMigration` because cook dates are add-only (union on sync) — forcing whole-list replace onto it is a data
  change, not a refactor. Pre-mortem: (1) chip renders differently → Screenshots of Shopping/Recipes filters;
  (2) a type mismatch in the ternary → CI build; (3) a missed identical site → challenger grep.
- **Tester 1 (3) Foreign recipes** (builder 2026-11-17): heuristic text path + ingredient-line parser only (JSON-LD pages are
  language-neutral; their ingredient lines go through the same `IngredientLineParser`). Foreign units map to the
  existing canonical tokens in `unitSynonyms` (no new unit kinds). Foreign prep/cook labels match on the same line
  only (`[ \t]`) because "Zubereitung"/"Preparación" is also the method header above "1. …". Digits normalised to
  ASCII up front (`RecipeTextCleanup.normalizingDigits`) rather than teaching each regex Unicode digits — `\d` in ICU
  already matched "٢" but `Double("٢")` is nil. Rejected: a translation/locale model (on-device FoundationModels path
  already handles any language when available; this is the fallback). **Pre-mortem:** (1) an English recipe parses
  differently (short keys "el"/"tl"/"gr", "de " name strip) → existing fixtures + seed-corpus quality tests + new
  `englishNamesUntouched`; (2) Japanese steps all merge into one (no capitals, "。") → ja fixture pins 4 steps;
  (3) "Zubereitung" header read as prep time → de fixture pins prep 20 / cook 25.
- **🐞 Recipe file open** (builder 2026-11-17): reading moved into `RecipeFileExporter.read(from:)` behind a `ScopedFileAccess` seam (URL's
  scoped-access methods can't be faked otherwise). 5 MB cap enforced by `FileHandle.read(upToCount: max+1)` (a size pre-check alone could be stale for iCloud placeholders; reviewer). A newer tap cancels the older read so the latest file wins.
  Pre-mortem: (1) access never stopped on a damaged file → `readFromURLStopsScopedAccessWhenTheFileIsDamaged`;
  (2) a huge file hangs the UI → size-limit test + decode in `Task.detached`; (3) stop called without a grant →
  `readFromURLDoesNotStopAccessItNeverGot`.
- **Tester 1 (2) Badges from Today** (builder 2026-11-17): the card keeps two jobs as two buttons (stats → Cooking sheet, which is the
  streak's only explainer; badge row → the shelf) rather than repointing the whole card — dropping the sheet would lose
  the streak explanation. The pager opens on the badge (its card shows progress + "earn it here"), so the row lands
  on the badge, not a shelf to hunt through; all earned → shelf only. Request is a value cleared once handled so a
  second tap works when Profile is already on screen. **Pre-mortem:** (1) pager not presented during the push → UI
  test `testTodayBadgeRowOpensItsBadgeOnTheShelf` asserts the card; (2) row opens the wrong badge → unit tests pin
  request = nextBadge (closest); (3) VoiceOver reads "4 / 5" or loses the stats → spoken-text test + stats label kept
  (`testCaptureTodayProgress`).
  Review: presentation now waits 450 ms in `.task(id:)` (both reviewers: a cover set mid-push/tab switch is dropped);
  row hidden once every cooking badge is earned (no permanent "all earned" row on Today).
- **Smell Batch A slice 4** (builder 2026-11-17): one `+Actions` extension (191 lines) rather than a helper object —
  the actions mutate `@State`/`@Environment`, so a separate type would need bindings for ~10 members; the testable
  parts (one-cook-a-day rule, toast copy) went pure instead. Some `private` members became internal (file split).
  Pre-mortem: (1) a cook double-counts / stops counting → `recordingCook` tests; (2) toast text drifts →
  `RecipeDetailCopyTests`; (3) new file not compiled → CI build + pbxproj mirror of RecipeDetailView.swift.
- **Smell Batch A** (builder 2026-11-16): took it over the top Smell (recipe times → Int minutes) because that needs a
  new Core Data model on a synced entity, which must stack on unmerged model 18 (Recently deleted, waiting on the
  CloudKit Production deploy) → noted in Needs owner. Nutrition numbers moved to a pure enum so they're tested, not
  just moved; the label is built from `NutritionLabelFormat.rows` so wiring (value/unit/RI per line) is tested too
  (challenger: no screenshot covers Nutrition). 0 g → "1%" pinned as-is, not fixed in a refactor (Inbox 🟡).
- **Tester feedback 1 — cuisine** (builder 2026-11-16): display, wizard field and import (JSON-LD `recipeCuisine`,
  WPRM) already existed — the slice adds the tap-through and fixes the facts card editing a cuisine it didn't show.
  Chip sits under the title, not inside the facts card (that card's tap = edit). Request held by ContentView as a
  binding, not observed in RecipeSearchView, so it survives the Recipes tab never having been opened. Matches every
  spelling ("Italian"/"italian ") since the filter compares exact strings. Pre-mortem: (1) tap from Today does
  nothing (Recipes not built) → binding + onAppear apply; (2) chip pops nothing / leaves search hiding it →
  `criteria` clears filters, UI test asserts row + active filter; (3) cuisine unreachable in editor → UI test edits
  it via the facts card.
  Review round: `.id(stackID)` on the Recipes NavigationStack pops destination-link pushes that `navigationPath`
  can't; cuisine filter compares trimmed+lowercased, so the request selects one name; imports keep the first of a
  comma list (matches the array case) rather than splitting the filter.
- **Recipes toggle + Today link** (Discover lane 2026-11-16; tester batch 1 item 4 + owner option D):
  segmented *Discover | My recipes* under the search header, remembered (`@AppStorage("recipes.mode")`); Discover =
  Recently cooked + endless chapters, My recipes = the full list; typing/filtering/sorting shows results on either
  side (`RecipeBrowse.content`). The 6-card preview + "See all" is deleted (the toggle does that job). Default *Discover*
  (Recipes' job in PRODUCT.md; challenger: the UI-test reason was moot since the launch hook pins tests to My
  recipes). Today's "Not feeling it? Keep browsing
  →" (under tonight's pick) flips to Discover, and bumps `recipes.discoverRequests` so an open Recipes tab pops a
  pushed recipe and clears search/filters/sort (reviewer + challenger both found it could land elsewhere). Toggle hidden
  when it wouldn't change the screen (searching, <7 recipes); `.id(content)` resets scroll per side; feed only built on
  Discover. UI tests start on My recipes (`-ui-testing` resets the
  key; `-recipes-discover` for the discovery shots). Next slice: "Pick one for tonight" checkpoint cards (needs Today
  to accept any recipe as tonight's pick). **Pre-mortem:** (1) search shows chapters instead of results →
  `searchingShowsResultsOnEitherSide`; (2) choice forgotten / reset by a rename → `theRememberedModeKeepsItsStoredValues`;
  (3) UI tests land on Discover and miss `recipe.row` → launch hook + `40-recipes-discovery-0` shot.
- **Inbox 🟡 nutrition 0 g → 0%** (builder 2026-11-16): 0 g (or bad data: negative, NaN, infinity) reads "0%"; any
  positive amount still rounds up to at least 1%. Kept the 1% floor for traces rather than "<1%": changing that is a
  label/copy call → CHALLENGES. `isFinite` guard added because `Int(_:)` traps on infinity (challenger).
- **Inbox 🟡 View-all badge test flake** (builder 2026-11-16): longer waits, not a changed assertion. The failing run
  was the first test on a cold simulator, where one accessibility query took 7–11 s; the reveal closed late and the
  Me/shelf asserts passed. A stuck reveal never closes, so a 20 s `revealTimeout` still catches the TestFlight bug.
  Rejected: retrying the test, or dropping the close check. Challenger added the 5 s Me/shelf waits, the same close
  wait in `testCaptureBadgeReveal`, and a 2 s wait for a queued reveal that is still sliding in.
- **My Cookbook slice 3 (share a page)**: visible share button on the page (not a long-press menu — primary actions
  visible). Card drawn with `ImageRenderer` from a bitmap fetched via Kingfisher (KFImage loads async, so a rendered
  `RecipeImageView` would capture the placeholder). Fixed font sizes: it's a picture for other people's screens. 4:5
  1080×1350 JPEG fits feeds and messages. Unlike the recipe file share (which strips rating/cooks/photos on purpose),
  the card *is* the cook's own page — that's the point, and the user picks where it goes in the system share sheet; the
  app sends nothing itself, so policy text unchanged (legal text = owner guardrail) and an optional §7.4 clause is
  asked in Needs owner. Share line uses an absolute date (a kept picture saying "yesterday" goes wrong). Opaque black
  base + dark scheme so the placeholder card isn't see-through. Downsample long side 2700 so fill-cropped landscape
  photos stay sharp. **Pre-mortem:** (1) card captures a blank/placeholder instead of the photo
  → 44-cookbook-share screenshot (seeded recipes use bundled art); (2) share button steals the page tap or is hidden
  → UI test taps share, then still taps the page into the recipe; (3) caption/stars wrong → MyCookbookTests share cases.
- **Docs refresh slice 2 (ROADMAP archived)**: ROADMAP's "freemium" + `.xcconfig` API-key lines NOT carried into
  PRODUCT.md — superseded by the 2026-11-03 free decision; no xcconfig/API keys exist since UnsplashClient was deleted.
- **My Cookbook slice 2 (subtract)**: Me's root is now `MeView` itself (cookbook + `MeProfileRow`), and
  `ProfileView` is just the profile page (lost `showsSettingsLink`/`showsCookbook` flags). One line = chef type +
  `CookingStreak.cooksThisYear` (new, from the cook-date log, calendar year of `now`) — "cooks", not "dinners" (not
  every cook is a dinner). Row also shows badges earned ("5 / 24") so the shelf is findable one tap deeper. "View all
  badges" still lands on Me (not deep-linked into Profile — a tab that may not exist yet can miss a notification; the
  row is right under the cookbook). Settings → Profile left as is (Me 3/3 tidies Settings). **Pre-mortem:** (1) wrong
  count/wording → `CookingStreakTests` cooksThisYear (+ no-live-streak path) and `MyCookbookTests.meLine`; (2) badges
  unreachable → `testCaptureTrophyShelf` taps `me.profile` then a badge; (3) row missing/blank or layout clipped →
  `testZZCaptureCookbook` asserts `me.profile` value + 17-me/43 screenshots looked at.
- **My Cookbook slice 1**: pages come from what recipes already store (`cookCount`, `lastCookedAt`, `rating`,
  `photoNames`) — no model change. One page per dish (not per cook): cook dates aren't linked to recipes, so a
  per-cook page would need a new entity (guardrail). Picture = the cook's latest own photo, else `heroImageName`
  (web picture/built-in art). Headline counts dishes + cooks, not "dinners this year" (the year count needs the
  date log on the streak protocol, and not every cook is a dinner). Shown only on Me's root; Settings → Profile stays
  a form. Empty page's button reuses `BadgeEarnAction.cook` (→ Today, which picks tonight). **Pre-mortem:** (1) wrong
  dishes/order/picture → `MyCookbookTests` (only cooked, newest first, own photo wins); (2) page doesn't open the
  recipe (Me's stack had no UUID route) → `testZZCaptureCookbook` taps a page and expects Start Cooking Mode;
  (3) empty Me dead-ends or layout clips → 17-me + 42/43 screenshots (Screenshots run on the branch). Review fixes:
  shade under all page text, page height scales with Dynamic Type, page lines built once (+ refresh on foreground),
  next page peeks, headline under the title, own `showsCookbook` flag (not the gear's flag).
- **Made-it moment** (`MadeItMoment` pure copy/motion rules; `MadeItSummary` moved beside it): the existing Made it
  sheet already had cook #N, streak, stars and photo buttons, so this adds what was missing rather than a new screen:
  the dish picture (hero/art) popping in with a tick, "First time making X!" / "X · made N times", "N cooks this week"
  (north-star number shown back), a photo prompt only when the dish has no photo yet, its own haptic
  (`HapticManager.madeIt`) and confetti fired **from the sheet** once it is up — fired in `recordCook` they landed
  behind cooking mode's closing cover. Reduce Motion: no confetti, no pop; haptic + words stay. VoiceOver gets one
  announcement. Rejected: a full-screen moment (two modals vs badge reveal sequencing in `MadeItPresenter`); Spoons/
  levels/impact line (parked Play extras). Not done: the "Measure" share of cooks with rating/photo — no on-device
  counter yet (My Cookbook can show it). **Pre-mortem:** (1) wrong/odd copy (first vs repeat, blank name) →
  `MadeItMomentTests`; (2) motion ignores Reduce Motion → `reduceMotion` test; (3) sheet no longer opens or Done
  hidden by the bigger header → HabitLoop UI test (Done hittable + `madeIt.week`) and screenshot 41-made-it.
- **Ephemeral link import**: mirror `URLSessionRemoteImageFetcher` (one ephemeral session per fetcher; cookies live in memory for one importer, so consent/redirect cookies within one import still work). Rejected: clearing `HTTPCookieStorage.shared`/`URLCache.shared` on Reset (keeps data between resets). Policy §5.1 makes no cookie claim → no text change. **Pre-mortem:** (1) still persisted → new config test; (2) sites needing a cookie across redirects break → same session within a fetch, existing import fixtures; (3) compile/Sendable → CI.
- **Nightly timeout** (Inbox 🐞): timeout is an expression — 75 min for schedule/dispatch, 30 for pushes (pushes skip UI tests, so a hang still fails fast). Rejected: splitting UI tests into a second job (second build or artifact hand-off ≈ +7 min and more YAML for the same result). **Pre-mortem:** (1) 75 still too short → the dispatched branch run must finish; (2) push runs lose their fast-fail → push run still shows 30; (3) coverage still fails → dispatched run publishes coverage.txt.
- **Endless discovery** (`DiscoveryPool` ranks, `DiscoveryPager` deals, `DiscoveryFeedModel` pages, `RecipeBrowse`
  decides browse vs results): browsing = nothing typed, filtered or re-sorted → Recently cooked row, a 6-card library
  preview (own recipes + favourites first, then A–Z) + "See all N recipes", then chapters forever. Why the preview: all
  332 bundled recipes are in the library, so chapters under the full list would never be reached. Loop rule (owner
  2026-11-15, relayed by another session): pool spent → reshuffle (chapter order, layouts, recipe order), never a recipe
  from the chapter just before; a library one chapter can hold lets that chapter follow itself rather than end. The row
  and preview are kept out of the first deal. Seed has no cuisine/tags → "Because you loved" = ≥2 shared ingredient words
  (staples/descriptors dropped, no regex). Kitchen read on appear, not observed in `body` (pantry toggles in a pushed
  detail re-rendered this view before). `replacePool` always swaps: `RecipeModel ==` ignores names. Libraries ≤6 show no
  chapters. Not in this slice: plan/cook action or double-tap on tiles, Play cards, a discovery→cooked counter.
  **Pre-mortem:** (1) repeats/dead end → `noRecipeRepeatsUntilThePoolIsSpent`, `theScrollNeverEnds`,
  `noRecipeShowsInTwoChaptersInARow`, `aLibraryOneChapterCanHoldStillNeverEnds`; (2) slow with 300+ →
  `PerformanceBudgetTests.discoveryFeedBudget`; (3) stale/deleted recipes or search capped at 6 →
  `aLibraryChangeKeepsTheChaptersOnScreen`, `anEditedRecipeIsDealtWithItsNewName`, `browsingIsNothingTypedFilteredOrResorted`.
- **Photo files after a Reset elsewhere** (`ErasedPhotoCleanup`): with sync on, after each load: remember the store
  file once it holds photo rows (`syncedStoreFile.recipePhotos`); when that same file holds **zero photo rows and no
  recipe shows an own photo** (throwing fetch, never the swallowing `fetchRecipesAsync`), delete own photo files
  (`syncablePath` names, legacy absolute refs count as shown) written before min(check, last finished export − 10 min), then
  forget the file. Export guard from the challenger: a sign-out purge looks like a Reset, and an unsent photo file
  may be the only copy; no finished export → keep all. Rejected: "store has no recipes" — Reset
  re-seeds samples at once, so other devices may never see it empty; "file without a row" (4b-2a). Kept: web copies
  (re-downloadable caches). Accepted: a sign-out purge clears only photos iCloud already had; deleting
  every own-photo recipe elsewhere one by one clears too (correct: they're orphans). Queued on the `photoSync` chain so
  an in-flight pass can't write a file back after (CHALLENGES 14 Nov). **Pre-mortem:** (1) recovery/first import
  wipes photos → `anEmptyStoreInANewFileKeepsThePhotos`, `anUnknownStoreFileKeepsThePhotos`; (2) a photo still in use
  or just taken deleted → `aRecipeThatStillShowsAPhotoKeepsThePhotos`, `aPhotoARecipeShowsIsKept`,
  `aPhotoSavedAfterTheCheckIsKept`; (3) failed read counts as erased → `anUnreadableStoreKeepsThePhotos`,
  `storeView` throws.
- **History purge while sync is off**: purge only before `min(now − 7d, start of last finished successful CloudKit
  export)` once sync has ever been on (`iCloudLastExportStart`, recorded from `eventChangedNotification` while
  syncing); never-synced devices purge at 7 days as before. First cut (a week of syncing *launches*) rejected by the
  challenger: `isSyncing` = mirror attached, not exported (signed out / iCloud full / offline). A purge that outruns
  export loses *deletes* (mirror resets, re-sends survivors). Rejected: reconciling on re-attach. Accepted: history
  grows while nothing exports; Reset clears the mark → no purge until the next export; deletes already lost by
  earlier builds can't be recovered; device check of off-period delete export still owner's (CHALLENGES).
  **Pre-mortem:** (1) off > 7 days loses deletes → `syncOffForAMonthKeepsEverythingSinceTheLastExport`; (2) attached
  but not exporting purges → `syncOnWithNoExportYetKeepsAllHistory`, `onlyAFinishedSuccessfulExportCountsAsSent`;
  (3) never-synced store grows forever → `aDeviceThatNeverSyncedPurgesFromStorage`.
- **Photo removals with sync off**: delete the row in the local store at once (same store file, history tracking always
  on), so CloudKit exports the delete on re-attach — the same path every other off-period change takes. Rejected: a
  pending-removals list in UserDefaults (second source of truth, needs its own clear/retry rules) and reconciling rows
  vs files on re-attach (inferring deletes from missing files was rejected in 4b-2a). No upload/download with sync off
  (no second photo copy on disk). Depends on history surviving the off period → the 7-day purge 🔴 is still open.
  Replaced test `deletingARecipeFromTheStoreKeepsOtherDevicesPhotosWhenSyncIsOff` (it pinned the bug).
  **Pre-mortem:** (1) removal still lost → `deletingARecipeWithSyncOffRemovesItsPhotosRow`,
  `aPhotoTakenOutWithSyncOffRemovesOnlyThatRow`; (2) a photo still shown elsewhere deleted →
  `withSyncOffAPhotoAnotherRecipeStillShowsKeepsItsRow`, `removingRowsWithSyncOffSkipsShownAndUnsafePaths`;
  (3) sync-off device starts copying photos → `withSyncOffANewPhotoIsNotCopiedIntoTheStore`, `withSyncOffNothingIsMirrored`.
- **Cook history after a Reset elsewhere** (`CookingStreakManager.load`): same rule as `MirroredSnapshot` — with sync
  on, an empty store in the file this device last loaded (`syncedStoreFile.cookDatesLog`) or after a synced load this
  session = erased elsewhere → followed, not refilled; fresh/unknown file = recovery → refilled. Both reviewers: the
  kept copy must also *follow* the store on every synced load, else a Reset-then-cook elsewhere leaves old history in
  it for a later recovery to resurrect — fixed. Accepted (as lists): a kept copy ahead after a failed save is
  add-only (migrateBlob runs before the check); an iCloud account purge in the same file is followed.
  **Pre-mortem:** (1) history returns on reload → `aResetOnAnotherDeviceStaysGoneWhenThisDeviceReloads`,
  `…EvenWhenTheStoreFileIsUnknown`; (2) recovery loses cooks → `aFreshStoreFileGetsTheKeptCopyBackAtLaunch`,
  `anUnknownStoreFile…`; (3) old history resurrected later → `theKeptCopyFollowsAStorePartlyErasedElsewhere`.
- **Reset clears photos + searches (this device)**: delete the whole `RecipeImages/` folder, not per-recipe paths
  (kept web copies and orphans live there too; recipes are all gone anyway), and only if `deleteAllRecipes()` worked
  (both reviewers: otherwise recipes survive without photos). Recent searches keep their global key (renaming lost
  them; both reviewers) and `LocalStore.clearAll` also clears `unprefixedUserDataKeys`. Other devices' files left for a follow-up — inferring
  deletes from missing rows was rejected before (4b-2a). **Pre-mortem:** (1) photos remain after Reset →
  `deleteAllPhotosRemovesThePhotoFolder`; (2) new photos fail to save after Reset (folder gone) →
  `deleteAllPhotosWithNoFolderSucceeds`; (3) old searches survive Reset →
  `clearAll_removesRecentWebSearches`; (4) failed erase loses photos → `deleteAllRecipes_removesEveryRecipe` checks the result.
- **Data safety 2/4 slice 4b-2c (erased elsewhere while closed)**: marker = the store *file's* identity
  (`NSPersistentStore.identifier`, local metadata UUID; recovery/reinstall make a new one), recorded per list
  (`syncedStoreFile.<key>`) after each successful shared load. At launch an empty store in the same file this device
  last loaded = deletes arrived from iCloud → followed; a new/unknown file = recovery → kept copy added as before.
  Rejected: a synced "erased" row (model change, model 18 is promised to Play), store history (purged after 7 days).
  Unchanged: unmarked key and a save that only reached the kept copy still add it. Accepted: an iCloud account
  change/sign-out purge (same file) is now followed too — consistent with recipes, and stops one account's lists being
  re-uploaded into another. Fakes return nil (protocol default) → old behaviour in manager tests.
  **Pre-mortem:** (1) recovery loses lists → `aFreshStoreFileGetsTheKeptCopyBackAtLaunch`, existing nil-file test;
  (2) clear elsewhere still comes back → `aListClearedOnAnotherDeviceWhileTheAppWasClosed…`; (3) offline edit lost /
  file recorded on a failed load → `aSaveThatOnlyReachedTheKeptCopy…`, `anEmptiedStoreFileIsFollowedOnlyAfter…`,
  `aStoreFileSeenOnlyWithSyncOff…`, `eachStoreFileHasItsOwnNameAndKeepsIt`. No UI.
- **Data safety 2/4 slice 4b-2b (fold same item)**: generic `SyncMerge.foldSameThing` + `SyncRules.sameThing`, run on
  every shared-store load. Two-phase (challenge: devices folding at once lost one device's copies, last write wins):
  another row is deleted only once the *stored* kept row already holds what it adds, else kept row updated, other waits. Kept row = lowest id (uuidString) of the group — same on every device, so the global
  lowest is never deleted (recipe-copy rule). Folds must be order-free/idempotent: shopping = same name + canonical
  unit (`addItem`'s rule), max quantity (sum would double-count on a device with a partial view), to-buy unless all
  ticked, union of stores, recurring if any; kitchen = same name, kept row as-is (units may differ). Left out:
  inventory (expiry reminders keyed by the dropped id would keep firing — needs reminder cleanup on reload), meal
  plans (slot = calendar day, differs across time zones; restore keeps same-slot plans on purpose), collections
  (same names allowed locally), grocery stores (id is the name already). Accepted: a tick made on a copy another
  device just folded away is lost; two same-name lines made by editing a name are folded too (max, not sum).
  **Pre-mortem:** (1) two devices delete each other's row → `everyDeviceKeepsTheSameRow…`,
  `aDeviceThatHasSeenFewerRows…`; (2) a still-to-buy item or store tag lost → `aFoldedShoppingItemStaysToBuy…`,
  `…KeepsEveryStore…`, `foldingGivesTheSameItemWhateverOrder…`; (3) sync off changes / save resurrects the folded row →
  `withSyncOffTheSameThingTwiceIsLeftAlone`, `withSyncOffTwoItemsWithTheSameName…`, `aSaveAfterTheFold…`. No UI.
- **Data safety 2/4 slice 4b-2a (photo pruning)**: a photo's iCloud row is deleted only by the device that made
  the change, where it happens: `RecipeStore.save` (photos the old copy showed and the new one doesn't) and
  `delete(id:)`, minus anything another recipe still shows (`RecipePhotoSync.removedPaths(before:after:library:)`).
  Other devices never infer deletes. Rejected (review caught it): diffing the library between passes — a failed fetch
  (`fetchRecipesAsync` returns [] on error) then one save, or a stale load overwriting a newer one, read as "every
  photo deleted" and wiped iCloud. Rejected: a time delay on orphan rows (row date = photo age, not arrival). Cost
  accepted: a delete whose pass never ran leaves an orphan row (bytes only; CHALLENGES 14 Nov). Files untouched.
  **Pre-mortem:** (1) a device deletes photos still in use → `aPhotoAnotherRecipeStillShows…`,
  `aHeroKeptAtTheSamePath…`, `aPhotoThatArrivedBeforeItsRecipeIsKept`, `aRemovedPathThatIsShownAgainIsKept`;
  (2) deleted photo lingers → `deletingARecipeRemovesItsOwnPhotos`, `aPhotoTakenOutOfARecipeIsRemoved`,
  `everyCopyOfARemovedPhotosRowIsRemoved`; (3) unsafe path deletes web copies → `webPictureCopiesAreNeverRemoved`,
  `aRemovedPathOutsideThePhotoFolderDeletesNothing`. Store glue thin (`isSyncing` false in unit tests). No UI.
- **Data safety 2/4 slice 4b-1 (photo sync)**: photos stay files (`RecipeImages/`, recipes keep relative paths);
  while sync is on each own photo is mirrored into `RecipePhotoEntity` (path, JPEG Binary external storage →
  CKAsset, updatedAt) and rows from other devices are written to the same path. Newer wins per path (file mtime vs
  row `updatedAt`, 1 s tolerance) because heroes are replaced in place at `<id>.jpg`; a received file is stamped with
  the row's date so it isn't sent back. Runs after every RecipeStore load (launch + iCloud change reload) and save,
  one pass at a time, background context, batches of 8 + reset (memory). Not synced: kept web-picture copies
  (`web-`, re-downloadable), legacy absolute paths, non-JPEG/>20 MB rows; incoming paths validated (no `..`, `/`,
  must be `RecipeImages/*.jpg`). Reset also batch-deletes photo rows. Rejected: moving photo storage into Core Data
  (touches every image path; big) — cost accepted: a second on-disk copy of photos while sync is on. No pruning
  yet (a row can arrive before its recipe; pruning naively would delete it everywhere) → 4b-2. Model 17 bumped
  Play's PlayEventEntity to 18 (BACKLOG Needs owner + docs/PLAY.md). **Pre-mortem:** (1) a new hero never reaches
  the other phone → `aPhotoReplacedOnThisDeviceIsSentAgain`, `aNewerPhotoFromAnotherDeviceReplacesTheOlderFile`;
  (2) an older iCloud copy overwrites the cook's newer photo / ping-pong → `aNewerPhotoOnThisDevice…`,
  `aReceivedPhotoIsNotSentStraightBack`; (3) a crafted row writes outside the folder or garbage →
  `aStoredPhotoWithAPathOutsideThePhotoFolderIsNotWritten`, `aStoredRowThatIsNotAJPEG…`; (4) upgrade loses data →
  `v16StoreMigratesAndGainsThePhotoEntity`. No UI → no screenshots.
- **Data safety 2/4 slice 4a (history purge)**: history tracking is always on, so history grew forever even with sync
  off. Purge at launch, background context, everything older than 7 days (Apple's CloudKit sample uses a week;
  CloudKit's first export doesn't need history). Checkpoint = latest transaction, so after ≥7 idle days the launch
  purge expires it → one extra reload of every list (accepted; rejected awaiting the purge before tracking — could
  miss launch-time imports); expired → reload once and read on from now, never "no change" forever. Accepted,
  unverifiable in CI: sync on but not uploaded for >7 days (offline / iCloud full / off→on) relies on CloudKit's
  expired-history recovery (full re-sync), as in Apple's sample. **Pre-mortem:** (1) purge deletes recipes, not just history →
  `purgingHistoryKeepsTheRecipes`; (2) another device's edits stop reloading after a purge →
  `anImportAfterAPurgeThatKeptTheCheckpointIsSeen`, `aPurgedCheckpointReloadsOnceThenReadsOn`; (3) purge removes too much/too little → `historyIsKeptForAWeek`,
  `historyBeforeTheCutoffIsRemoved`, `historyAfterTheCutoffIsKept`. No UI → no screenshots.
- **Data safety 2/4 slice 3b-2b (switch)**: opt-in (off by default), against the item's "on by default": the shipped
  policy promised opt-in. Switch writes `wantedKey`; `key` copied at launch first thing in `App.init`, so the CloudKit
  mirror and every list's merge rules agree for the whole launch. Old installs with `key` on and no `wantedKey` stay on.
  Status: off / on / turns on|off next launch / paused here (fell back to local) / sign in. Account check only when the
  store opened with CloudKit (CKContainer without the entitlement crashes CI simulator builds). Reset warns "every
  device" for any status but `.off` (CloudKit exports history incl. deletes once mirrored). "iCloud full"/syncing
  events (`eventChangedNotification`) left for later. **Pre-mortem:** (1) switch flips rules mid-launch → deletes other
  devices' rows → `flippingTheSwitchLeavesThisLaunchsRulesAlone`; (2) Reset forgets sync → next launch rules
  "kept copy wins" → `resetKeepsTheSyncChoice`; (3) sync on by accident → `syncIsOffOnAFreshInstall` + screenshot of
  Data Management shows Off.
- **Data safety 2/4 slice 3b-2a (recipe copies)**: done *before* the toggle (reordered from WORK.md): bundled recipes
  have fixed ids and are seeded on every device, so the first time sync meets a second device (or the reinstall test)
  the library would show every built-in recipe twice and edits would hit an arbitrary copy. Keep = lowest CloudKit
  record name (immutable, same on every device) so two devices never delete each other's copy and leave none; the
  global-minimum copy is never deleted even by a device that hasn't seen all copies; copies not yet uploaded (no
  record name) wait. Kept copy's text stays; cooks = max, last cooked = latest, favourite = any, rating = kept's
  unless unrated, photos = union. Rejected: "most invested wins" (devices with stale views could pick different
  keepers → both deleted); the one-time `removeDuplicateCopies` (content-keyed, samples only, once per install).
  List also shows one copy per id meanwhile (`oneCopyEach`). Runs in `RecipeStore.load`, so every iCloud reload.
  **Pre-mortem:** (1) both copies deleted → `everyDeviceKeepsTheSameCopy`, `aDeviceThatHasSeenFewerCopies…`;
  (2) a cook's favourite/rating/cooks/photo lost in the merge → `cooksFavouriteRatingAndPhotos…`,
  `anUnratedKeptCopyTakesTheOthersRating`; (3) list shows doubles before the merge can run →
  `theListShowsEachRecipeOnceUntilTheCopiesMerge`; sync-off unchanged → `aRecipeHeldOnceIsLeftAlone` + guard on
  `isSyncing` (CloudKit record ids can't be produced in a unit test — glue untested, noted).
- **Data safety 2/4 slice 3b-1 (reload)**: split from the toggle so the reload exists before sync can be switched
  on. The remote-change notification fires for this app's own saves too, so reload only when store history since
  the last check has a transaction *with an author* touching an app entity (this app never sets
  `transactionAuthor`; CloudKit's importer does) — avoids a reload→save→notify loop. Unreadable history = no reload
  (next launch catches up) rather than "changed" (could loop). Bursts coalesce: one pending reload, 1 s delay,
  history checked after the delay. Only started when the store actually opened with CloudKit (`isSyncing`), not
  from `SyncPreference`, since the container is set at launch. Rejected: filtering on the importer's author string
  (undocumented). **Pre-mortem:** (1) own saves trigger endless reloads → `thisAppsOwnSaveIsNotAnOutsideChange`,
  `thisDevicesOwnSaveReloadsNothing`; (2) an import is missed → `anICloudImportIsAnOutsideChange`,
  `anImportAfterThisAppsOwnSaveIsStillSeen`, `theStoresRemoteChangeNotificationSchedulesAReload`; (3) an import
  burst reloads N times / runs with sync off → `aBurstOfStoreChangesReloadsOnce`, `syncIsOffForAStoreOpenedWithoutICloud`.
- **Data safety 2/4 slice 3a (container)**: container is always `NSPersistentCloudKitContainer`; history tracking +
  remote-change options always on (CloudKit needs history from the start; turning history off later would make the
  store read-only). `cloudKitContainerOptions` only when `SyncPreference` is on at launch (read once — a live switch
  would mean re-adding the store mid-session; slice 3b's toggle applies on next launch). No `aps-environment` /
  remote-notification background mode: owner enabled iCloud+CloudKit only, push would need a new capability; without
  it CloudKit still imports on launch/foreground, enough for the reinstall test. Revisit with owner if live sync wanted.
  **Pre-mortem:** (1) CloudKit refuses the model → store fails with sync on → recovery would move every recipe aside →
  `retryWithoutSync` reopens locally + `theShippedModelIsOneCloudKitAccepts` guards future model versions;
  (2) sync switches on by accident / in tests → `theAppsStoreIsSetUpWithSyncOffByDefault`, inMemory never syncs;
  (3) entitlement breaks TestFlight signing → automatic signing + -allowProvisioningUpdates, owner set up container
  2026-11-12; check the TestFlight run after merge.
- **Data safety 2/4 slice 2b (profile)**: sync id is a constant ("profile") — every device's profile row is the same
  row. No modified date on `ProfileEntity` (adding one = RecipeModel 17), so the store picks deterministically on
  every device via `ProfileRecord.shared(from:)`: named over empty, then oldest `createdDate`, then uuid; no field
  fill from losing rows (challenge: a removed photo came back). Every write still deletes the other rows → after the first save it's
  last-writer-wins. Accepted: a device still holding its own profile in memory (no remote-change reload yet) and
  saving overwrites the iCloud one. Remote-change reload moved to slice 3 (the notification only fires once the
  CloudKit container sets history tracking + remote-change options, so nothing to wire or test before then).
  **Pre-mortem:** (1) a new device starts a second, empty profile and it wins → `aNamedProfileIsPickedOver…`,
  `withSyncOnANewDeviceTakesTheProfileAlreadyInICloud`; (2) devices disagree on which profile is theirs →
  `ofTwoNamedProfilesEveryDevicePicksTheOldest` (both orders), `…SameMomentArePickedByUUID`; (3) this device's kept
  copy overwrites the shared profile → `withSyncOnTheProfileInICloudReplacesThisDevicesOwn`; removed photo
  returns → `aPhotoTheChosenProfileDoesNotHave…`; constant id → `…OnlyReachedTheKeptCopyIsAdded…`.
- **Data safety 2/4 slice 2a (wire rules)**: profile left out — its store deletes other-uuid rows and two devices
  have different uuids, so it needs the newest-row store change in the same slice (2b). Shopping stores use the
  name as id (a store name added on two devices is one store — wanted). Flag lives in `LocalStore`, read per
  `load()`, so slice 3's toggle only has to set it. **Pre-mortem:** (1) a manager missed → its list loses other
  devices' rows → one `withSyncOn…AnotherDeviceAdded…IsKept` test per manager; (2) sync switches on by accident →
  `syncIsOffUntilTheCookTurnsItOn`; (3) sync-off behaviour changes → existing migration suites unchanged and green.
- **Data safety 2/4 slice 1 (sync-safe snapshot)**: under sync the store can hold rows this device never saw, so the
  1/4 "kept copy wins / replace store" rule would delete them everywhere. With `SyncRules.isOn()` true (read per
  `load()`): store wins on load and the kept copy follows it; save = `SyncMerge.applyEdits(base: lastKnown, local,
  store: fetch())` (deleted-here rows deleted, edited-here rows win, unchanged-here rows take the store's version,
  store-only rows kept); store written before the kept copy; a failed save / unreadable store marks
  `keptCopyAhead.<key>` and the next load *adds* the kept copy (never replaces). Accepted: a row deleted elsewhere
  while this device's save failed can come back (resurrection over loss). Rejected: making `replace` add-only per
  store (7 store edits) — the generic merge in one place is smaller. Reset under sync will erase on every device
  (slice 3 must say so in the UI). **Pre-mortem:** (1) a save deletes another device's rows →
  `aSaveKeepsRowsAnotherDeviceAddedWhileTheAppWasOpen`; (2) a second device's first move wipes the first device's
  rows → `firstMoveOnASecondDeviceAddsItsRowsAndKeepsTheFirstDevices`; (3) an unchanged local copy overwrites a
  remote edit → `aRowLeftUnchangedHereTakesTheOtherDevicesEdit`; sync off unchanged → `withSyncOffTheKeptCopyStillWins`.
- **Data safety 1/4 slice 3g (profile)**: one `ProfileRecord` (uuid, names, chef type raw, created date, photo JPEG)
  through `MirroredSnapshot` as a 0/1-element list; kept copy = the old six `profile*` keys (blob closures, like
  badges). Kept copy is nil only when `profileUUID` is missing (every older build wrote it first) → store wins then.
  No profile anywhere → a fresh uuid is made and saved (as before). Photo held in memory (was read from defaults
  on demand; same bytes). Reset now calls `removeProfile()` (loadProfile alone would bring the store's profile back
  after clearAll). Designated `init(storage:profileStore:)` only loads; welcome badge + stats stay in the shared init
  (tests must not touch other singletons). Store: one row, matched by uuid, sync duplicates ignored/deleted.
  **Pre-mortem:** (1) name/photo/chef type lost on update → `everyProfileKeyBecomesOneRow…`, `aFailedWrite…`,
  `anUnreadableStore…`; (2) profile rewritten every launch / photo bytes differ → `anUnchangedProfileIsNotRewritten…`,
  `coreDataStoreRoundTripsEveryField`; (3) Reset keeps the old name/photo → `resetAsSettingsRunsItClearsTheProfile`,
  `aResetWhoseDeleteFailsIsFinishedNextLaunch`.
- **Data safety 1/4 slice 3f (badges)**: the old kept copy is two keys (`unlockedBadges` dict + `shownBadgeCelebrations`
  ids), so `MirroredSnapshot` gained a designated init taking read/write/remove closures (old init now delegates,
  unchanged behaviour) — the old two-key shape stays current for downgrade, no new blob key. One `EarnedBadgeRecord`
  row per id in earned ∪ shown (a shown-but-revoked badge keeps its flag → never celebrates twice). Display fields
  are rebuilt from `BadgeType` (old saved titles dropped — current titles show); an unknown id keeps a bare badge so it
  survives. Entity has no sortOrder → records sorted by badgeId in Swift on both sides (store collation can't cause
  "differs" every launch). Nil kept copy = badges dict missing/corrupt (shown ids alone never replace the store).
  Reset → `removeAllBadges()` (also drops a queued/open celebration). Badge.isUnlocked=false in a crafted backup now
  loads as unlocked (presence was already what counted). **Pre-mortem:** (1) badges lost on update →
  `everyEarnedBadgeAndShownCelebrationBecomesARow…`, `aFailedWrite…`, `anUnreadableStore…`; (2) a celebration pops
  again / dates rewritten each launch → `aShownCelebrationForARevokedBadge…`, `aCelebrationShownBeforeARelaunch…`,
  `aBadgeEarnedNowIsNotRewrittenOnRelaunch`, `coreDataStoreSortsLikeTheKeptCopy`; (3) Reset leaves badges →
  `resetAsSettingsRunsItClearsBadges`, `aResetWhoseDeleteFailsIsFinishedNextLaunch`.
- **Data safety 1/4 slice 3e (kitchen)**: one `KitchenStoring` for both lists (same manager, two `MirroredSnapshot`s),
  generic upsert-by-id helper in the store (both models have UUID ids). Unknown category/location → `.other`/`.pantry`
  like the blob decoder. Reset previously only `reload()`ed — with entities that would have kept the whole kitchen
  (flags cleared, blob gone, store still full), so Reset now calls `removeAllKitchenData()`, which also cancels expiry
  reminders. Legacy "non-food" filter (`migrateOldDataIfNeeded`) untouched (removed 2026-12-26, 5945ed5d).
  **Pre-mortem:** (1) kitchen lost on update → `everyBlobItemAndInventoryItemBecomesARow…`, `aFailedWrite…`;
  (2) a field lost in Core Data (optional expiry/notes/min qty, sub-second dates, enum raw values) →
  `coreDataStoreRoundTripsEvery*`, `…ClearsOptionalInventoryFields`, `…KeepsTodaysExactTimes`,
  `anItemAddedNowIsNotRewrittenOnRelaunch`; (3) Reset leaves the kitchen → `resetAsSettingsRunsItClearsTheKitchen`,
  `aResetWhoseDeleteFailsIsFinishedNextLaunch`.
- **Data safety 1/4 slice 3d (shopping)**: one `ShoppingListStoring` for both items and grocery stores (same manager,
  two `MirroredSnapshot`s, each its own flag). Store names have no id → rows matched by name (unique per
  `GroceryStoreNames`), new rows get a fresh UUID, a rename = delete + insert (acceptable; sync dedupe later). "Seed
  stores from item tags" now only when the stores blob never existed AND the loaded list is empty (blob checked
  before load), so a saved empty list stays empty. Legacy-category normalisation still runs on load and saves through
  the mirror. **Pre-mortem:** (1) list/stores lost on update → `everyBlobItemAndStore…`, `aFailedWriteLeavesTheKeys…`;
  (2) a field lost in Core Data (stores tags, isCompleted≠isChecked, recurring, sub-second dateAdded) →
  `coreDataStoreRoundTripsEveryFieldInOrder`, `…KeepsTodaysExactTimes`, `anItemAddedNowIsNotRewrittenOnRelaunch`;
  (3) Reset leaves items/stores or seeds them back → `resetAsSettingsRunsItClearsTheList`,
  `aResetWhoseDeleteFailsIsFinishedNextLaunch`, `anEmptyStoreListTheCookSavedIsNotReseeded`.
- **Data safety 1/4 slice 3c (meal plans)**: reuses `MirroredSnapshot` unchanged; `setIfChanged` made internal and
  takes `NSObject?` (notes/reminderTime can be cleared). A row without id/recipeId/date is skipped on read; unknown
  mealTime → dinner, missing servings → 4. Reset doesn't cancel pending reminders (wasn't before either — not this
  slice). **Pre-mortem:** (1) plans lost on update → `everyBlobPlanBecomesARow…`, `aFailedWriteLeavesTheKeyUnmarked…`;
  (2) a field lost in Core Data (notes, reminder, recurring) or sub-second dates failing the check every launch →
  `coreDataStoreRoundTripsEveryFieldInOrder`, `…KeepsTodaysExactTimes`, `…ClearsOptionalFields`; (3) Reset leaves
  plans → `resetAsSettingsRunsItClearsPlans`, `aResetWhoseDeleteFailsIsFinishedNextLaunch`.
- **Data safety 1/4 slice 3b (collections)**: whole-list data ≠ append-only cook dates, so new generic
  `MirroredSnapshot` instead of `LegacyBlobMigration.run` (its multiset "insert what's missing" would duplicate a
  collection renamed while in blob mode, and can't carry deletes). Rule: blob is always written first, so it's never
  behind the store → whenever the key is unmarked, the store is *replaced* by the blob (edits/renames/deletes carry
  over). Any read/write failure → blob mode + unmark. Store is upsert-by-id with sortOrder = index (rows updated in
  place, sync-friendly), drops rows without id / duplicate ids. Cook dates left on their own path (append-only; port
  later only if it shrinks code — WIP=1). **Pre-mortem:** (1) collections lost/duplicated on update →
  `everyBlobCollectionBecomesARowInOrder…`, `aRetryAfterAHalfFinishedRunDoesNotDuplicate`; (2) edits/deletes made
  while the store fails are lost or resurrected → `editsMadeWhileTheStoreCouldNotBeWritten…`,
  `aDeleteMadeWhileTheStoreCannotBeReadStaysDeleted`, `aChangeWhoseSaveFailsIsKeptNextLaunch`; (3) Reset leaves
  collections → `removeAllCollectionsEmptiesTheStore`, `aResetWhoseDeleteFailsIsFinishedNextLaunch`.
- **Data safety 1/4 slice 3a (cook dates)**: `LegacyBlobMigration.run` is generic (decode blob → write only what the
  store lacks (multiset, so a half-finished run never duplicates) → re-read and check every value is there → set
  `migratedToCoreData.<key>` flag). Corrupt/missing blob → marked, nothing moved (LocalStore already keeps
  `.corrupt`). Failure → not marked; manager keeps reading/writing the blob this launch so cooks aren't lost, next
  launch moves the extra ones. Blob is never deleted or updated after the move (fallback for one release, stale by
  design → changed after challenge: blob is now KEPT CURRENT (dual-write) for the release, and an empty store with a
  non-empty blob is refilled, since recovery can replace an unreadable store). Failed save/read → blob mode + unmark.
  Reset = pending-wipe flag retried each launch (a failed delete must not resurrect history). Store uses KVC on NSManagedObject (codegen `init(context:)` breaks with many test containers). Reset
  must delete rows (clearAll alone would leave them) → `removeAllCookDates()`. **Pre-mortem:** (1) streak lost on
  update → `everyBlobCookBecomesARow…`, `blobMovesIntoARealStoreAndSurvivesARelaunch`; (2) store write fails → streak
  vanishes/duplicates → `aFailedWrite…`, `cooksRecordedWhileTheMoveFailed…`, `aRetryAfterAHalfFinishedRun…`;
  (3) Reset leaves old streak → `removeAllCookDatesEmptiesTheStoreAndTheStreak`.
- **Data safety 1/4 slice 2 (v16 entities)**: one entity per blob, no relationships (CloudKit-easy; collection
  recipe ids + shopping item stores are JSON Binary, like Recipe's arrays). Entities named `*Entity` (codegen classes
  must not clash with `Badge`/`MealPlanModel`…). `sortOrder` on list entities keeps the arrays' order. Legacy
  `KitchenItem` and `KitchenInventoryModel` both live → both get entities. Shown badge celebrations = a flag on
  `EarnedBadgeEntity`. Profile photo Binary with external storage (CKAsset later). Enums stored as raw String.
  Challenge pass (7, 6 fixed): `Integer 64` for Swift `Int` (servings default 4 like the struct); `id` UUID on every
  entity (CloudKit can't have unique constraints → slice 3/2/4 dedupe by id); typed per-attribute test; Recipe
  versionHash pinned v15==v16. **Array Binary fields (`recipeIDs`, `stores`) are JSONEncoder-encoded** — slice 3
  must use that. Noted: CLAUDE.md `isSampleRecipe` crash hint is now historical (CHALLENGES.md).
  **Pre-mortem:** (1) v15 store fails to upgrade / loses recipes → `v15StoreMigratesAndGainsTheNewEntities` + slice-1
  store copy; (2) model CloudKit can't take in 2/4 → `currentModelIsCloudKitReady`; (3) a blob has no entity →
  `currentModelHasAnEntityForEachBlob`.
- **Data safety 1/4 slice 1 (store backup)**: copy only when opening would migrate (metadata incompatible with
  current model, or unreadable) — not every launch (disk churn). Copy happens before `loadPersistentStores`, store
  not yet open, so plain file copies of sqlite/-wal/-shm are consistent. Folders `store-<15-digit ms>-<8 hex>` in
  Application Support/StoreBackups, newest 3 kept, other files untouched. A failed copy logs and the upgrade proceeds
  (blocking launch locks the cook out; recovery still preserves unopenable stores). Remaining slices: v16 entities
  (CloudKit-ready) + `.xccurrentversion` + CLAUDE.md "RecipeModel N" mentions; per-manager blob→entity migration
  with count check, old blobs kept one release. **Pre-mortem:** (1) upgrade loses recipes and no copy exists →
  `upgradingAnOlderStoreKeepsACopyAndTheRecipes`, `theBackupHoldsTheStoreAsItWasBeforeTheUpgrade`; (2) backups pile
  up / delete the wrong thing → `onlyTheNewestThree…`, `otherFilesInTheBackupFolder…`; (3) copy on every launch or
  on fresh install → `openingACurrentStoreMakesNoBackup`, `aFreshInstallMakesNoBackup`.
- **Pictures 1/4 slice 2 (placeholder art)**: SF Symbols composition (no bundled assets → no app-size cost, adapts to
  Dynamic Type/dark mode). Drink category → drink (iced/cold → cold, chai/latte → hot); Dessert → always sweet
  (challenge pass: "Espresso Cookies"/"No-Bake Bars"/"Apple Crisp with Oat" looked wrong); else first food word in the
  name (whole words, plural-stripped, priority sweet → breakfast → soup → snack → curry → wok → baked → fish → poultry →
  meat → veg; drink words ignored outside Drinks; meat-free words skip meat/poultry/fish; "kebab"/"bake" dropped), else
  category. Colour = cuisine family (from `cuisine` or a cuisine word in the name — bundled
  recipes have no cuisine field) else the old name hash, so lists stay varied. Accents only on tiles ≥90pt.
  Memoised with MemoCache. MealTimeCard only has the name → name keywords still work there.
  **Pre-mortem:** (1) blank tile from a symbol missing on the OS → `symbolsExist` per motif; (2) wrong/odd art
  ("Pancakes" as cake, chicken curry as bird) → `nameBeatsCategory`, `pancakesAreNotCake`; (3) cramped/cluttered on
  small thumbnails or hard to see on a theme → Screenshots of recipe list + Today, looked at.
- **Pictures 1/4 slice 1 (keep web pictures)**: the recipe KEEPS its web URL in `imageName`; a phone copy lives at
  `RecipeImages/web-<sha256(url)>.jpg` (Documents, not purgeable cache) and `RecipeImageView.resolvedSource` prefers it.
  First build swapped `imageName` to a local path (as the backlog wording said) — challenge pass showed that breaks
  refresh-from-source (diff sees a new image every open), `.recipe` export (only exports http) and backups (no image
  files → dead path on restore), plus a fixed `<id>.jpg` + `.withoutOverwriting` got stuck. URL-keyed copy fixes all,
  needs no Core Data change, recipes sharing a URL share a file. Queued from `RecipeStore.save/add` (every import path)
  + after load; one at a time; each URL tried once per launch (dead links don't refetch on every save). Trust
  boundary in `RemoteRecipeImage`: https only (ATS blocks http anyway), no localhost/.local/private/link-local/IPv6
  literal hosts, 10 MB streamed cap, ≤50 MP declared, ImageIO type check, re-encoded JPEG ≤1600px. Fetcher: ephemeral
  session, Safari UA (as page import), skips Low Data Mode. Delete removes the copy unless another recipe uses it.
  **Pre-mortem:** (1) picture still gone offline → `importKeepsPicture`, `launchKeepsExistingImports` (+ display
  path is one function, all screens use it); (2) hostile link fetched/stored → `otherReferencesAreNotDownloadable`,
  `htmlIsNotAnImage`, `oversizedIsRejected`, `hugeCanvasIsRejected`; (3) refetch storms / leaked files →
  `failureIsTriedOncePerLaunch`, `keptPictureIsNotRefetched`, `deleteRemovesUnsharedCopy`.
- **Badges 1/2 slice 2 (reveal + tilt)**: `.fullScreenCover` replaces the 380pt sheet; same wait rule (Made it / "+"
  busy) now pure `BadgeReveal.showing`. Covers don't swipe away, so the reveal has its own drag-down-to-close (keeps
  UI-test helpers that drag the window working), a ✕, `.escape` action and the 8 s auto-close. Close = medallion
  shrinks/drops toward the tab bar (the "settle onto the shelf") then dequeues — guarded so ✕/swipe/timer can't fire
  twice. Reduce Motion: no flip, sweep, confetti or settle; haptic + text stay. Tilt shine is relative to how the
  phone was held when the pager opened (baseline), clamped ±1, NaN → centre; sensors run only while the pager is up.
  Shelf tiles keep `BadgeCard` (60pt, different layout) — `BadgeMedallion` is shared by pager + reveal only.
  Shown-once + order come from existing BadgeManager queue (new tests: 3 earned mid-reveal reveal once in order;
  revoked-then-re-earned never reveals twice). DEBUG `showRevealForUITesting` sets pending without unlocking.
  **Pre-mortem:** (1) reveal can't be closed / covers tabs forever (UI tests stuck) → shot 36 test taps ✕ and waits
  for it to go; screenshot suite's drag helper; (2) a badge reveals twice or out of order → the two new
  BadgeManagerTests; (3) reveal pops over the Made it sheet or motion ignores Reduce Motion → `revealWaits…`,
  `reduceMotionShowsTheBadgeStill`.
  Review + challenge (separate agents): 8 fixed — flick-to-close via predictedEndTranslation + audit helper drags the
  window, confetti `hapticFeedback: false`, `.title.bold()`, ViewThatFits→ScrollView at AX sizes, no auto-close under
  VoiceOver, lazy CMMotionManager, shine moves by `.offset` (animatable), shine nil until a sensor reading. 4 noted
  in docs/CHALLENGES.md (other covers stall the queue, wiring untested, sheet-vs-cover, tilt baseline/settle).

- **Badges 1/2 slice 1**: groups by metric — Cooking = cooks/cuisines/same dish/rated/cook photo; Streaks; Importing =
  library size + first import/photo import + Welcome Aboard; Planning = meal plan + groceries. Earned newest first
  (undated earned after dated), locked in list (earning) order — not "closest", keeps rows stable. Pager = shelf order
  flattened, "3 of 24" instead of 24 page dots. Earn routes reuse ContentView's open* notifications (+ new
  `.openToday` for cook/streak badges); posted in the cover's onDismiss so the tab switches after it closes. Rating /
  cook-photo badges → Recipes. Collapsible "Achievements" header dropped (shelf is the point of Me). Metrics refresh on
  Me appear (badges unlock on other tabs). **Pre-mortem:** (1) a badge missing/duplicated on the shelf or in the
  pager → `everyBadgeSitsOnTheShelfExactlyOnce`, `pagerSwipesThroughTheShelfInShelfOrder`; (2) wrong progress
  ("12 / 10", wrong unit) → `progressNeverOverflowsTheTarget`, `progressReadsCurrentOverTarget…`; (3) earn button does
  nothing / wrong tab, or pager can't swipe → `earnActionOpensItsTab` + UI `testCaptureTrophyShelf` (shots 34, 35).
- **TodayView smell**: behaviour-preserving only. Snapshot takes `plansOn: (Date) -> [MealPlanModel]` (the planner's
  lookup) + an injected calendar; `propagateRecurring` stays in the view (it mutates the store — CQS). Pre-mortem:
  (1) week/feed built with different plans than before → `eachPartMatchesBuildingItAlone`, `theWeekShowsPlans…`;
  (2) tomorrow's prep-ahead lost → `tomorrowsPlansReachPrepAhead`; (3) a card/shelf missing or repeated → shelves tests
  + Today UI tests / shot 16.
- **Today+ 3/3 (progress + something new)**: "Your cooking" card after This week: streak weeks, cooks this week
  (from `CookingStreak`), next badge = locked *cooking* badge (library-size badges stay on Me — Today rewards cooking)
  with the highest share done (integer cross-multiply), then fewest left, then list order; reached-but-unrecorded
  badges skipped (no "0 more"). Tap → existing `CookingSheet`. "Try something new" = never cooked (cookCount 0 and no
  lastCookedAt), own recipes before samples, lowest FNV-1a(weekStart + id) wins (stable all week, across launches and
  list order — Swift `hashValue` is per-launch seeded). Hidden for new users (Starters shelf) and when it's the recipe
  on the Tonight card. Once cooked, next pick appears (no "done" state). Header streak chip kept (small overlap with
  the row) — tidy in Me/polish. TodayView now ~370 lines → Smell (extract refresh/plan helpers).
  **Pre-mortem:** (1) pick changes every launch/refresh or shows a cooked recipe → `pickHoldsAllWeek…`,
  `pickIsNeverCooked`, `aRecipeWithACookDateCountsAsCooked`; (2) next badge silly ("0 more", library badge, far one
  over near one) → `theClosestBadgeWins…`, `aBadgeAlreadyReached…`, `libraryBadgesAreNot…`; (3) row missing/clipped or
  tap does nothing → UI `testCaptureTodayProgress` asserts labels + Cooking sheet (shots 32, 33).
- **Today+ 2/3 slice 2 (week strip)**: own "This week" card after Use it up, before shelves: 7 days from today, filled
  dot = any plan (cooked ones too), ring = nothing. Empty day → `RecipeSelectionSheet` (dinner) for that day; a
  planned day → Plan tab (no per-day deep link into Plan yet). "Plan tomorrow" shows only when tomorrow has no dinner;
  pick = favourite → own → most cooked → name, skipping Tonight's options, this week's planned recipes and anything
  cooked in the past 7 days. "Plan it" plans directly; "Choose" opens the picker for tomorrow. The picker's choice is
  planned in the sheet's onDismiss (mealPlanner badge sheet can't show over a sheet mid-dismissal). Both buttons are
  frosted (Cook this keeps the one accent). Shown for new users too (planning a starter is fine). Challenge pass
  (4 real fixed): Today now runs `propagateRecurring` from today (recurring dinners showed as empty and got planned
  over); refresh on scene active (overnight-background "Plan it" dated today); `planDinner` never replaces an existing
  dinner; date circle `@ScaledMetric` + scale factor; "Choose" button dropped (same as tapping tomorrow's cell);
  VoiceOver day names en_GB like Use it up. Skipped `NSCalendarDayChanged` async loop (Notification isn't Sendable —
  Swift 6 risk); scene-active refresh covers the overnight case. Notes → CHALLENGES.md: planned-day tap opens Plan on
  today (no date deep link); two week-strip visual languages (Plan's per-meal colours vs Today's single dot).
  Deep-review (high): 4 findings — 2 already fixed by the challenge pass (rollover, ScaledMetric); fixed "Plan it"
  Voice Control input label, picker "Clear search" empty-state action (+ empty library → empty day opens "+"); method
  reference → closure (MainActor conversion risk).
  TodayView is now ~340 lines → Smell candidate (extract refresh/plan helpers). **Pre-mortem:** (1) dots on the wrong
  day (time zones / late-night plans) → `lateNightPlanCountsForItsOwnDay`, `plansOutsideTheSevenDaysAreLeftOut`;
  (2) "Plan tomorrow" offers tonight's dish or one just cooked, or shows when tomorrow is planned →
  `pickSkips…`, `tomorrowWithADinnerNeedsNoSuggestion`; (3) tapping a day does nothing / plan doesn't appear →
  UI test `testCaptureTodayWeek` asserts the tapped day reads "dinner:" after picking (shots 30, 31).
- **Today+ 2/3 slice 1 (Use it up)**: reads `kitchen.inventoryItems` (the ones with expiry dates), window 0–3 calendar
  days (matches `isExpiringSoon`), expired items left out (Kitchen's alerts cover them). One row per recipe, max 3
  rows: each item gets its best recipe not already on the row; if all its recipes are taken it joins that row
  ("Spinach and Feta: use by tomorrow"). Best = uses more expiring items → more kitchen coverage → favourite → own
  over sample → name. Same ingredient twice = one entry at its soonest date. Placed after prep-ahead, before shelves;
  one card with photo rows (calm). Kept existing Plan-tab `PantryExpirySuggestions` (recipe-centric, different job)
  — possible Smell (two expiry matchers). **Pre-mortem:** (1) wrong items (expired / 4+ days / no date / used-up)
  → UseSoonTests window cases; (2) same recipe twice or an odd pick (gin→ginger, sample over own) → pairing tests;
  (3) row clipped / unreadable or missing → screenshot 29 + UI assert on "Spinach: use by tomorrow".
- **Today+ 1/3 slice 2**: eat time is a "Dinner at 7 pm" pill (Menu + Picker, 5–10pm on the half hour) beside
  Shuffle, not in Settings and not on the timing line — review found the line vanishes once the time passes (stranding
  the choice) and some lines ("Quick tonight?", morning prep) ignore it. Hidden for a planned lunch/snack
  (`asksEatTime`). Stored minutes not in the choices fall back to 7pm. Quick-ideas evening starts at
  max(6pm, eatAt − 1h). Action row uses ViewThatFits (pills drop below "Cook this" at large text). "Calmer": dropped the
  bottom "Check your groceries" card (Groceries is a tab), shelf tiles are bare photos (no card each), Plan-tonight
  and prep-ahead badges tinted so "Cook this" is the one accent. **Pre-mortem:** (1) picked time ignored / not saved
  → `aLaterEatTimeMovesTheStartTime` + UI step asserting "eat at 8" (shot 28); (2) garbage stored value shows odd
  times → `storedEatTimeFallsBackToSeven…`; (3) shelf text unreadable without a card on light gradients → look at
  shots 16/18 (and Light if available).
- **Today+ 1/3 slice 1**: Shuffle cycles `[hero] + alternatives` (≤3): today's open plans (dinner first), kitchen
  matches, quick recipes (≤30 min known time; favourites, own over samples, most cooked, name). Suggestions skip the
  single most recently cooked recipe; plans never skipped. With nothing planned and no kitchen match, a quick recipe is
  now the hero (was the "Plan tonight" shortcut) — `noPlanAndEmptyKitchenHasNoHero` became "…and nothing quick"
  (spec change, not a weakened test); `cookAgainIsRecentCooksNewestFirst` fixtures made slow so no quick hero drains
  the shelf. New users: a quick pick can follow a plan/match but never lead (Starters lead). Time line is pure
  `TonightTiming.line(minuteOfDay:)`; planned lunch/snack never counted back from 7pm; evening falls back to "Quick
  tonight?" if the planned dinner can't be timed any more. Times read "5:40"/"7" (spoken 12-h, per spec).
  Shuffle tracks the shown recipe id (`TodayFeed.tonightPick/nextTonightPick`), not an index; shelves drop the shown
  pick. Evening quick line 6–10pm; morning prep cue 5am–noon. Challenge pass: 3 real fixed, 3 notes → CHALLENGES.md.
  **Pre-mortem:** (1) shuffle shows the same dish twice or the one cooked last night → `aRecipeShowsOnce…`,
  `suggestionsNeverRepeatTheLastCooked`; (2) "Start by" wrong for odd times (no time, 20-hour recipes, lunch plans,
  after 7pm) → TonightTimingTests nil cases; (3) hero card crowded/clipped on small screens or new users see a random
  quick hero → Screenshots 20/24–27 looked at + `newUsersGetStartersNotQuickPicks`.
- **Add flow 3/3 slice 2 (groups)**: a group is `Ingredient.section: String?` — a label on each row, not a header row,
  so groceries/scaling/"Add amount"/missing-amount checks never see it. Lives in the ingredients JSON blob → no Core
  Data change; old data decodes nil. In all text (editor box, import prefill, edit prefill) a group is a header line
  "Title:" (`IngredientSections`); header = ≤6 words, no digits, ends ":" or "For/To make the X". Bare vocab words
  ("GARNISH", "Sauce") are headers only in `TextRecipeParser` (in the editor "Sauce" alone stays an ingredient).
  Shown as a headline on recipe detail + draft screen. Not done: cooking mode / print / share text don't show groups;
  HTML (JSON-LD/DOM) paths still drop headers; HTML text path not run through `RecipeTextCleanup`.
  `WizardIngredientParser` now unused by app code (tests only) — Smell candidate.
- **Add flow 3/3 slice 1**: fixtures are self-written in the formats of real sources (WPRM blog card, recipe-card site
  with ratings, BBC-style STEP n, Instagram keycap caption, TikTok "You'll need", cookbook OCR with FOR THE X groups,
  family message) — not copied page text. Junk is dropped at line level (`RecipeTextCleanup.isBoilerplate`); Notes /
  Variations / How to store go to the recipe's notes, Nutrition panels are dropped. With no method header, the first
  full sentence or numbered step ends the ingredient list. "N.N M unit" treats the first number as a scale artifact
  (was integers only). **Not done → slice 2:** keep ingredient section headers ("For the sauce") — the model has no
  ingredient groups; storing them as ingredient rows would hit groceries/scaling/"Add amount", so it needs a
  representation decision. Also HTML text path doesn't use RecipeTextCleanup yet.
- **Add flow 2/3 slice 2**: one `AddRecipeImportFlow` sheet (reading → `RecipeWizardView` draft swapped in place) for
  link + text from "+", Today clipboard, share-extension links and web search. Incomplete link imports now open the
  draft (its orange highlights replace the old "Recipe looks incomplete" alert); duplicates still ask first
  (`AddRecipeLinkResult`). Fake staged progress (sleeps) dropped — just a spinner + site name. Photo keeps its picker
  sheet (picking photos needs it).
- **Add flow 2/3 slice 1**: link vs text = a web link with ≤8 words total is a link; longer text (captions with a
  recipe and a link) is read as text. Paste goes through `PasteButton` (no Allow-Paste prompt) and submits at once, so
  "+" → Paste → importer = 2 taps; typed input = "+" → type → Continue. `.link`/`.paste` options removed (box covers
  them); "Create manually" → "Start blank". Kept the existing sheets this slice so failure fallbacks keep working.
- **Add flow 1/3 slice 2**: removed all step headers rather than shrinking them — each editor now opens in a sheet
  whose nav title is the section name, and placeholders already say "one per line". Ingredients' "e.g. 200 g flour"
  hint lives in the TextEditor placeholder. Stale "Step N of the Recipe Wizard" doc comments left for the Large-wizard smell.
- **Add flow 1/3 slice 1**: kept the existing section editors (one canonical editor) and show them one at a time in a
  sheet from the draft screen rather than editing inline — inline TextEditors inside a scroll of cards fight the
  keyboard and would duplicate the step views. Photo pickers attach to the top-most sheet (section sheet on the draft
  screen, root for focused edits) — a sheet can't present from the view beneath another sheet. Focused edits from
  detail unchanged (toolbar Save). Full "Edit" (focus nil, editing id) also gets the draft screen, Save says "Update".
- **Tabs 2/3 slice 4b (clipboard card)**: detection via `UIPasteboard.detectPatterns(.probableWebURL)` (no paste
  prompt); the read happens only through SwiftUI `PasteButton` (user tap = consent). First http(s) link in the paste
  → `RecipeImportView(initialURL:)` presented from ContentView (`addRecipeBusy` holds badge sheets). Pasted/dismissed
  copy remembered by pasteboard `changeCount` in @AppStorage. Re-probed on scene active (no Combine notification).
  New-user shot = UI test named to sort first; that made Estimate-amounts run 2nd, where its seeded recipe unlocks
  "First Bite" → shared `dismissBadgeSheet` helper. In CI the Paste button renders greyed (clipboard really empty).
  "New imports" shelf → Needs owner (Core Data guardrail); Spoons-on-Today folded into Spoons 1/2.
- **Tabs 2/3 slice 4a (prep-ahead)**: nudge = tomorrow's open plans whose steps say "overnight", defrost/thaw, or a
  long-lead verb (marinate/soak/prove/rise/chill/refrigerate) with a 2+ hour wait. Short waits ("marinate 15 minutes")
  and "no need to thaw" excluded; "chilli" isn't "chill". Uses `String.range(of:options:.regularExpression)` (no
  `try?`, no non-Sendable static Regex). Shown all day, under the hero. Clipboard card deferred to its own slice
  (reading the pasteboard shows iOS's paste prompt — needs `detectPatterns` care).
- **Tabs 2/3 slice 3**: "Let's cook" pushes the recipe detail with `startsCooking: true` (one-shot onAppear) instead of
  presenting CookingModeView from Today, so finishing reuses detail's Made-it / streak / badge path. Card split into
  two sibling buttons (open vs cook). `RecipeRediscovery.pick` now only used by its tests — kept (tested, tiny); drop
  in a Smells pass if wanted. Verified by Screenshots run on the branch (UI tests aren't in push CI).
- **Tabs 2/3 slice 2**: UI tests tap Recipes after launch (not a launch-arg override) so CI exercises the real default.
  Planned-day shot is its own test sorting after `testCaptureScreenshots`, so 16-today stays unplanned despite
  shared simulator data. Seed plans the first recipe by name; leaves an existing dinner plan alone.
- **Tabs 2/3 slice 1**: launch kept on Recipes this slice — flipping it breaks ~6 UI-test helpers that assume Recipes,
  so it gets its own branch. Hero = open dinner plan, else earliest open plan, else best kitchen match (≥ half the
  ingredients). Cook again = cooked ≤21 days; Rediscover = older (no overlap; `RecipeRediscovery.ranked`). New user =
  every recipe is an uncooked sample. "Let's cook" opens the detail (cooking mode lives there). "New imports" skipped:
  recipes have no add-date (Core Data change = guardrail). Today has its own NavigationStack path.
- **Tabs 1/3**: launch stays on Recipes until Today has content (no placeholder landing for TestFlight users).
  "+" sits beside the search field (title row too narrow for + and menu). "+" sheet is presented from the app root
  and closes on save; badge celebrations wait for its onDismiss (`addRecipeBusy`) — a sheet over/mid-dismissal of
  another is dropped. "View all badges" now switches to the Me tab instead of a Profile sheet. Settings still has its
  own Profile row (redundant inside Me) — left for Settings tidy-up. Other-app import is in both "+" and Data Management.
- **Tabs → Today · Recipes · Plan · Groceries · Me** (owner OK). Import is rare-use → "+" on Recipes; Settings →
  gear in Me. Today is the daily reason to open the app.
- **Groceries + Kitchen merge** with To buy | At home and "Put away"; owner explicitly wants redundant code deleted.
- **Plan my week** must become a proper feature (owner: "beautiful").
- **Spoons**: on-device, cosmetic-only spending, no purchase/cash-out. Real-money/charity pledge = owner decision
  later (Needs owner). Loot boxes/random paid rewards rejected (UK/EU gambling scrutiny).
- Owner 2026-11-10: yes to taste profile, skill tree, heirloom mode, cook-along Q&A (only if well implemented);
  widget and/or Live Activity — whichever suits (both already specced in BACKLOG). Fridge photo undecided.
- **CI (build.yml)**: 100-repo survey → Linux gate skips re-testing main commits that passed on a branch,
  build-for-testing + test-without-building, simulator boots during compile, DerivedData cache saved only by main,
  runner tune-up (Spotlight/ReportCrash off), no coverage/index/test diagnostics. Measured warm branch run 11m25s
  (restore 2m34, build 4m14, test 3m35) — not yet ≤5 min. Next CI step: try caching only Xcode compilation cache
  (Element X) and find why the build isn't incremental; if no gain, revert to pre-cache setup. A freshly booted
  simulator makes Swift Testing slow (119s vs 45s settled).
- **TestFlight** fixed: owner added CI_DEV_CERT_P12/PASSWORD (cert made in a cloud session; expires 2027-11-10,
  renew by then). Caching the Release archive was judged useless (whole-module, no SPM deps).
- Website lives in AsadK47/RecipeFinderWebsite; a separate session improves it (TestFlight link
  https://testflight.apple.com/join/UJWrMbk2 sent to it; sign-up form untouched by owner request).

## Constraints discovered
- Files in the repo can be bundled app resources (`screenshots/home_page.png` was): before deleting any non-.md file, `grep` it in `project.pbxproj` — a dangling Resources entry breaks the build (main went red 2026-11-10, fixed on `agent/fix-home-png`).
- New Swift files must go in the **app** target's Sources phase (first mirror attempt landed in the share extension).
- Auto-mode blocks force-push (even with owner OK), remote branch deletes and some rm; land branches by merging main into them (no rewrite), and ask owner to delete stale `agent/*` branches.
- Screenshot UI tests share simulator data: open seeded recipes by name, not `firstMatch`.
