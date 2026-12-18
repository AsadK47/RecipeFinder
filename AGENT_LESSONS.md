# Agent working lessons

Hard-won lessons from AI-assisted sessions on this repo. Keep short; promote a
recurring one into `CLAUDE.md` (a gate) or the `improve-loop` workflow (a step). New entries end `Check:` or
`No check:` (CLAUDE.md Harness decay); entries whose check has landed move to `docs/archive/` monthly.

## Process
1. **Verify a finding's premise before editing — in *both* directions.** Audits/reviews
   are frequently overstated (e.g. "scaling wipes ingredient check-offs" was false — a
   count-guard prevented it; and 2026-10-01: "5 badges have no unlock trigger" was false —
   all fire at real call sites, ImportView/MealPlanningManager/ShoppingListManager/
   CookingModeView). The status source can *also* be wrong the other way: there the
   ROADMAP table (now `docs/archive/`) was right and the fresh audit wrong. Trust neither marker — read the code.
   The `improve-loop` workflow bakes this in as an adversarial verify step.
2. **Before removing a string/symbol, grep for dependents case-INSENSITIVELY.** A
   case-sensitive grep for "See recipe" missed a test asserting `"See Recipe"` →
   broke the suite. Check tests + code for exact and near-exact matches first.
3. **Fix one thing → verify with a *separate* agent → human commits.** WIP=1. The
   agent that wrote the code shouldn't be the only one that blesses it.
4. **Test cadence:** build + the affected suite per slice; run the full `RunAllTests`
   once before a commit — not per iteration. (Also in `CLAUDE.md`.)

## Judgement
5. **Proportionate fixes.** Prefer a small honest change over a big flow rewrite
   (e.g. imports: stop fabricating placeholders + warn, rather than re-route the
   whole pipeline through the wizard).
6. **Colour is not a readability tool over themed gradients.** Accent text on the
   teal/blue gradient is unreadable on some themes. Use the consistent type scale
   (size/weight + primary colour), not one-off colour pops, for legible values.
7. **Don't over-ask, don't over-talk.** Lead with the result; ask only when the
   answer changes what you build. (Concise-answers gate is in `CLAUDE.md`.)

8. **Green tests ≠ right.** 2026-11-10: the Me gear (a `NavigationLink` wrapping `CircleButton`'s own `Button`)
   built and unit-tested green but never pushed Settings — only the screenshot UI test caught it. Run Screenshots
   for UI work and *look at* the images (BACKLOG step 6b); prefer a plain `Button` + `navigationDestination`.
9. **Argue with yourself, on a schedule.** The daily challenger (`docs/CHALLENGES.md`) and the per-item challenge pass exists because the agent that
   builds also tests and reviews — it can be consistently wrong. Treat a challenge as a real question, not noise.

14. **One agent's confident report is not evidence** (owner, 2026-11-14 — earlier agents' confident nonsense nearly
   boxed the owner into risky positions). Audits, reviews and "facts" about legal, privacy, money, names, accounts or
   deleting anything are verified against the primary source (code, Apple/legal docs, the live site) and agreed by at
   least two independent reviewers before acting; when they disagree, the owner decides. State uncertainty plainly;
   never present a guess as a fact.

## Repo gotchas (see also memory)
- StoreKit scheme `identifier` = `../../RecipeFinder.storekit` (anchored at the
  `xcshareddata` dir, NOT SRCROOT). Cost several wrong guesses — see memory.
- New Swift files via `XcodeWrite`; new tests via Swift Testing (no new XCTest).
10. **Query once, act on the coordinate.** 2026-11-12: `dismissBadgeSheet` waited for the badge sheet, then `swipeDown()` re-queried it after it had closed → Screenshots red on an unrelated branch. In UI-test helpers for transient UI, drag a window coordinate instead of re-querying the element.
11. **Anchored text edits hit the first match.** 2026-11-12: a scripted `replace(..., 1)` on `func replaceCollections(with` landed a helper inside the protocol (same signature prefix) → build red. Anchor on a line unique to the target (e.g. the `{`-ending implementation line) and assert `count == 1`.
12. **No key paths inside `#expect`.** 2026-11-13: `#expect(rows.allSatisfy(\.flag))` failed to compile ("call can throw" in the macro expansion) → write `allSatisfy { $0.flag }`. Check: `tools/source-traps-check.py` (expect-keypath).
13. **Extend a passing UI flow before adding a new test.** 2026-11-14: a new standalone screenshot test (`testCaptureDataManagementSync`, sorts early) never reached Settings ("Me gear should open Settings") → 2 Screenshots cycles. Capturing after the passing import-summary test on the same screen worked first time.
14. **Re-check old expectations after a review fix.** 2026-11-14: tests expected the kept copy deleted (`== nil`); a later write-back made it `[]` → 1 CI cycle. Assert the outcome (`?.isEmpty ?? true`), not the storage shape.
15. **Pin test clocks mid-week.** 2026-11-15: `CookingStreakTests` used `Date()`; CI ran Sunday 01:00 so "3h ago" fell in last week → 1 CI cycle. Check: `tools/source-traps-check.py` (date-with-calendar; 16 older files baselined).
16. **Register every new Swift file.** 2026-11-15: `RecipeBrowse.swift` added after the first pbxproj pass → 1 CI cycle. Before pushing, check each new file in project.pbxproj with `grep -c <name> project.pbxproj`.
17. **Swift 6 traps without a compiler.** 2026-11-15 (discovery, 3 CI cycles): a lazy `filter` closure in a `mutating` func can't capture `self` (copy the sets first); every test touching a `@MainActor` type needs `@MainActor @Test`; a long `.map { RecipeModel(…) }` literal times out the type checker (build it in a loop). Grep new code for each before pushing.
18. **Never chain `git rebase` and `git push … HEAD:main`.** 2026-11-15: a rebase stopped on a conflict and the next command pushed the half-rebased HEAD to main. Push main only from a named, fully rebased branch after checking `git status`.
19. **Count pairs before pushing a hot loop.** 2026-11-15: discovery's perf budget failed in CI (debug build) — `ingredientMatches` rebuilt two word sets per recipe-ingredient × pantry pair (~250k). Precompute per term, then loop.
20. **`set -o pipefail` + a `grep` that may match nothing fails the step.** 2026-11-15 (CI lane): a diagnostic `ps | grep | awk` line killed a Build & Test run → 1 CI cycle. Add `|| true` to any best-effort pipeline in CI.
21. **Moving UI between files? Check `private`.** 2026-11-16: moved cuisine chips into `BasicInfoStepView` but `SuggestionChip` was `private` to NotesStepView.swift → 1 CI cycle. Grep `private struct`/`fileprivate` for every type the moved code uses.
22. **No `@AppStorage` at the tab root.** 2026-11-17: ContentView observing `groceries.mode` re-rendered every tab when the a11y audit changed text size → "Dynamic Type partially unsupported" on an unchanged row, 2 CI cycles. Write defaults from the root; observe them in the screen that shows them.
23. **`isHittable` is true at the first peeking pixel.** 2026-11-18: a screenshot loop swiped "until the card is hittable" and stopped with it under the tab bar → 1 Screenshots cycle. Scroll until the element's *last* part clears the tab bar's `frame.minY`.
24. **`#require`/`#expect` wrap their argument in a closure.** 2026-11-19: `try #require(board.start(…))` on a `var` struct didn't compile ("'$0' is immutable") → 1 CI cycle. Call the mutating method first, then expect its result.
25. **UI-test helpers that call `checkpoint` need `@MainActor`.** 2026-11-19: a private `finishCooking(_:)` helper without it didn't compile (actor-isolated call) → 1 CI cycle. Mark new XCUITest helpers `@MainActor` like the tests.
26. **Never `if let b = Binding($optional)` for a view that animates out.** 2026-11-19: the plan deck crashed on Close — the removal transition re-read the unwrapped binding after the state went nil → 1 Screenshots cycle. Use `Binding(get: { state ?? shown }, set: { if state != nil { state = $0 } })`.
27. **A UI test that plans meals runs late in a week full from earlier tests.** 2026-11-19: `testZZZPlanMyWeek` skipped on a Thursday (tonight..Saturday planned) → 1 Screenshots cycle. Superseded 2026-11-22: the button now looks 4 weeks ahead, so the test requires it on the first Plan screen and fails (never skips) when it's missing.
28. **Build expected time labels with `DurationFormatter.label(minutes:)`, never by hand.** 2026-11-20: a busy-night reason test expected "20 min"; the label is "20 minutes" → 1 CI cycle.
29. **Keep `cond ? method : nil` out of a big `@ViewBuilder`.** 2026-11-21: `onOpenKitchen: nudge.linksToKitchen ? openKitchen : nil` in `TodayView.content` → "failed to produce diagnostic" → 1 CI cycle. Pass the closure and let the child view decide.
30. **Put a defaulted test-helper parameter last and labelled; keep key-path closures out of `#expect`.** 2026-11-22: `infer(_ name: String = "x", _ ingredients:)` called as `infer([..])` → compile error, and `allSatisfy(\.x)` inside `#expect` → "call can throw" → 2 CI cycles; again 2026-12-13 (49077707080, `updates.allSatisfy(\.isSampleRecipe)`). Check: `tools/source-traps-check.py` (expect-keypath).
31. **A closure kept in a `let` can't capture a non-escaping closure parameter.** 2026-11-22: `let key = { minuteOfDay($0) }` in `sortedOrderedMealTimes` → Swift 6 error → 1 CI cycle; read the values into a dictionary first.
32. **A test that uses `Date()` with `Calendar.current` must hold on every weekday and first weekday.** 2026-11-22: weekly dinner planned for "today" (a Sunday, US runner) stopped covering Mon–Sat after the Sunday-nudge fix → 1 CI cycle; pick a date the rule covers whatever today is. Check: `tools/source-traps-check.py` (date-with-calendar).
33. **Branch pushes run unit tests only; UI tests need "Run workflow".** 2026-11-24: a red UI test pushed to `agent/search-field-a11y` sat behind a push run that skips the UI shards → ~10 min lost; for a UI red/green, dispatch `build.yml` on the branch (or Screenshots for screenshot tests). XCUITest still lists `.accessibilityHidden` SwiftUI text — it can't prove something is hidden from VoiceOver.
34. **Land a fix to a scheduled job before cleaning up what it produced.** 2026-11-25: tester issues #14–16 were deleted
   while the hourly feedback job still ran the old code; it re-filed them (#17–19) with tester text and a new artifact
   an hour later → a second clean-up. Fix first, confirm one run of the new code, then delete.
   No check: an ordering judgement across a live schedule.
35. **"Private" on a public repo means checked, not assumed.** 2026-11-23/25: the policy said screenshots were "kept
   privately", but artifacts on a public repo download for any GitHub user; issue edit history and title changes stay
   public after an edit (only deleting the issue removes them). Two reviewers checking text against code caught both.
   Check: queued — CI step that fails if a workflow uploads feedback artifacts or posts tester fields to issues.
36. **One checkout per agent.** 2026-11-25: a docs agent editing `/home/user/RecipeFinder` while another switched it to a
   feature branch nearly committed onto that branch. Give a second lane its own `git worktree`.
   Check: queued — lane start script creates a worktree per `agent/*` branch.
37. **CloudKit Production needs every record type to exist in Development first.** 2026-11-25: a type appears only once a
   row of it syncs (3 of 11 were missing until a photo, a shop and an inventory item were added); a new field can be
   added by hand (Console → Record Types → +, `CD_<name>`). Simulator iCloud sign-in fails on new iOS betas — use a device.
   No check: a manual Console step (docs/OPERATIONS.md).
38. **A bundled title is input to its tags.** 2026-11-25: dropping "Vegan" from "Apple Jalebi (Gluten-Free, Vegan)" lost its
   Vegan tag (`DietaryInference` trusts a title that says Vegan; "coconut milk" reads as milk) — read what the generator
   derives from a field before editing it. Check: `committedCatalogMatchesGenerator` (caught it, run 45715179594).
39. **The share extension compiles the import parser.** 2026-11-26: `Difficulty.swift` joined only the app target, and
   `RecipeParser+TextMetadata.swift` (also in `RecipeShareExtension`) couldn't find it — a type the parser calls joins both
   Sources phases. Check: Build & Test compiles the extension (caught it, run 45861210860).
40. **A step's note can put its word after the time.** 2026-11-28: the seconds-first timer checked stop words only
   between the two durations, so "Can be made 2 hours ahead." still took over (run 46117645596). Read the rest of the
   later duration's sentence too. Check: `CookingModeTimerTests.secondsFirstKept` ("ahead", "in advance").
41. **Diff a heuristic over the real corpus before landing.** 2026-11-28: the Baking Soda classifier fix passed its tests but
   moved 212 of 2,409 bundled ingredient names; only an old-vs-new run over the corpus plus a reviewer showed spring rolls →
   Bakery and cake tin → Canned (agent/baking-soda-category, red 46147651905, 46150310982 → green 46154576912). Check: queued — Kaizen (b).
42. **A test is not weakened to get green.** Agents edit tests or scoring to pass (METR 2025 reward-hacking report);
   deleting, disabling or `withKnownIssue`-wrapping a test needs the owner's OK in the Log line. Check: queued — Kaizen (g).
43. **Three fixes in one area means the spec is wrong.** ~25 `fix(plan)` commits on take-off/undo (22–27 Nov) and ~22 on the
   step-timer regex (26–28 Nov), each fix exposing the next case: stop, write the cases table and tests, then fix.
   Check: `tools/churn-alarm.py --branch` in Script tests.
44. **A new defaulted parameter breaks function references.** 2026-11-28: adding `allowsBareLinks: Bool = false` to
   `RecipeWebLink.first(in:)` broke `compactMap(RecipeWebLink.first(in:))` — a reference names the full signature and
   gets no default (run 46165515638). Grep for `name(label:)` references before adding a parameter. A new closure
   parameter placed before a trailing-closure one rebinds every trailing-closure caller to it (run 46227344388) — add
   it last or label the callers. Check: Build & Test.
45. **Check app drift before every fast-forward, even for a text-only change.** 2026-11-28: the privacy wording landed
   on main over another lane's notification-settings fix without a rerun on the combined tree; main's run
   (46195443777) passed, but only by luck. Step 7 allows skipping a rerun for `.md`-only drift, nothing else.
   Check: queued — Kaizen (f) docs lint could flag a Log line whose base ≠ main's previous head.
46. **Swift won't let a `let` shadow a parameter in the same scope.** 2026-12-03: `var host = Substring(host)` then `let host = String(host)` in `isPrivateHost` → "invalid redeclaration of 'host'", one CI cycle. Rebind under a new name (`trimmed`). No check: compiler already catches it; lesson is to spot it before pushing.
47. **`TextRecipeParser.parse` returns nil without an ingredient and a step.** 2026-12-07: a times-only test fixture whose one candidate line ("Prep 10-1/2 cup rice") was filtered as metadata left no ingredient, so `prepTime` read nil — one CI cycle. Give every parse fixture a "- 1 cup …" line and a "1. …" step. No check: the test fails loudly; lesson is to build fixtures from a passing sibling.
48. **Read the last green run of a red UI test before guessing the cause.** 2026-12-07: blamed swipes added the day before for `testZZZZGroceriesFromPlan`; the green 12-06 log showed the same wait already passing only on its post-timeout check — one CI cycle on a wrong fix. No check: judgement step; BACKLOG step 5 already says read the job log.
48. **Web labels (`RecipeParser.extractTime`) have no single "h" unit; text labels do.** 2026-12-08: a "Cook time: 1 - 1½ h" label test assumed the web path took "h" → one CI cycle (48042364429). Check which parser a test row hits and its unit list before adding it. Check: queued — Inbox 🟡 web label `extractTime` "1h30".
49. **Order chained regex replaces: one that eats whitespace runs before one that emits it.** 2026-12-08: `</t[dh]>\\s*` ran after `</tr>` → "\\n" and swallowed the row break — one CI cycle (48156081245). Check: `RecipeImportHardeningTests.cellsKeepABreak` (th row case).
50. **A parameterised row's label must match the test's `type:`.** 2026-12-09: a "Total time: …" row in a `.cook` test read nil — one CI cycle (48214992024). Check: none — No check: copy the label from the test's other rows.
51. **Review subagents share your checkout.** 2026-12-10: a reviewer ran `git checkout FETCH_HEAD` in the session's repo; the next commit landed on a detached HEAD, `git push` pushed nothing and CI never ran — one CI wait lost. Tell review agents to read with `git diff`/`git show` only, or give them `isolation: "worktree"`; after they return, `git status -sb` before committing. Check: queued — Inbox 🟡 Lesson 36 check (worktree per lane).
52. **A step may not begin with a junk-line word (Notes, Nutrition, Video, Calories, Pin, Print).** 2026-12-10: own-words batch 8 wrote "Pin on the strawberries…" and `BundledRecipeRenderAuditTests` read it as a recipe-card junk line — one CI cycle (48584096762). Check: `BundledRecipeRenderAuditTests.everyRecipeReadsCleanly` (CI); run its junk/unfinished rules in the local own-words checker before pushing.
53. **A vegan-tagged recipe's step may not use an animal word, even figuratively.** 2026-12-10: own-words batch 9 wrote "shape it into a fat log" (Hanami Dango) and `DietaryInferenceTests.veganSeedMethodsArePlantOnly` failed — one CI cycle (48608056803). Check: that test (CI); add its animal-word scan to the local own-words checker.
54. **Rewriting a recipe that another test pins by its newest history copy moves that copy.** 2026-12-10: own-words batch 10 rewrote Slow Cooker Chicken Curry; `poultryWashCopyRefreshes` took `history.last` (now main's pat-dry version) and failed — one CI cycle (48619997194). Fixed by selecting the newest copy that still washes. Check: before pushing a seed batch, grep BundledRecipeCatalogTests for `history.last` arguments and see whether any batch id is among them. No check: a grep step, not automated.
55. **`Ingredient.name` is `.capitalized`, not the raw seed text.** 2026-12-11: the Tuna Pasta Bake test looked rows up with `name.hasPrefix("leek")` and failed — one CI cycle (48722577856). Compare lowercased (or use `IngredientNameFormatter.matchKey`). No check: a test-writing slip, caught by CI each time.
56. **Swift closures take no argument labels.** 2026-12-11: `isOtherRowsWord(word, candidate: c)` on a local closure failed to compile — one CI cycle (48805710330). Call closures positionally, or make it a nested `func`. No check: the compiler is the check.
57. **`#expect` can't call a mutating method; an `init` can't call a static without `Self.`.** 2026-12-13: `#expect(prefs.addDislike("olive"))` (49099779544) and `singulars(…)` inside `init?` (49102206473) each cost a CI cycle. Repeated 2026-12-15 (49521351547, `#expect(deck.dropPastNights(…))` ×7). Bind to a `let` first; write `Self.` in inits; before pushing, grep the new test file for `#expect(` lines calling a `var`'s method. No check: the compiler is the check.
58. **A matcher on the feed's hot path needs its budget measured before pushing.** 2026-12-13: 7 dislike chips × ~30 keywords per line broke `foodPreferencesBudget` (400 ms) twice (49100988127, 49103293024) and the bare `#expect(best < …)` never says by how much. Put the measured value in the expectation's message. Check: queued — `agent/common-dislikes` adds `"\(best)"` to the budget message.
59. **A bundled title edit must fit the render audit's 60 characters.** 2026-12-14: "Pressure Cooker Keema Lobia (Ground Beef & Black-Eyed Pea Curry)" was 64 (Build & Test 49207087811). Check: `BundledRecipeRenderAuditTests` line 49; `python3 -c` length scan before pushing a rename.
60. **An XCUI element "not found" that the screenshot shows: dump the tree before touching the scroll.** 2026-12-14: two scroll rewrites of `testZZCaptureCookbook` failed (49266947810 and the f3990a45 dispatch) before an `app.debugDescription` dump (49272649002) showed Mushrooms drawn but missing from accessibility — a lazy-grid app bug. Check: `RecipeFinderScreenshotTests.swift` asserts the first diet/dislike chips exist; No check for the habit (a debugging step).
61. **A claim can live only on another lane's branch.** 2026-12-14: the builder took Inbox 🐞 "other `LazyVGrid`s" from main's WORK.md and pushed `agent/filter-grids-voiceover` while `agent/eager-chip-grids` (15:36, CI 49324339574) already did it — 3 CI runs cancelled (49337259498/…264042/…282100). Same day, unclaimed: `agent/cookbook-dislike-chips` (4 UI runs, last 49317906448) redid what d7c21d7d had landed — it never wrote the 🚧 claim to main. Before claiming, `git ls-remote --heads origin 'agent/*'` and read branches pushed in the last 24 h; push the 🚧 line to main before the first code commit. No check: a step in BACKLOG step 3.
62. **Don't merge main into a branch CI will build from cache.** 2026-12-14: `git merge origin/main` (d688a804) left the UI test file stamped with main's commit time, so the shards reused the cached bundle and skipped the new test (49315728193: 46 of 47) — green proved nothing. Land rebased; if force-push is refused, push the rebase as a new `-N` branch. Check: queued — Inbox 🐞 "CI reuses a stale build after a merge commit".
63. **A launch-argument `NO` is a String, not a Bool.** 2026-12-14: `-timerNotifications NO` turned `@AppStorage` off (it converts) but `CookingTimers`' `object(forKey:) as? Bool` read it as unset, so frame 5 still showed the notification prompt (Screenshots 49375144183). Pass `<false/>`/`<true/>` for Bool defaults. Check: `testZZZZZZShowcaseFrames` asserts no prompt before frame 5.
64. **A lazy list row can `exist` behind the tab bar.** 2026-12-14: `for … where !more.exists { swipeUp() }` never swiped, the ⋯ stayed unhittable and the coordinate fallback tapped the tab bar → 3 red UI shards (151978340662). Loop on `exists && isHittable` (centre point, what `tap()` uses) with short held drags. Check: `testDeletingStoresLeavesNoBlankCell` asserts the ⋯ is hittable before tapping.
65. **A pushed Build & Test never runs UI tests.** 2026-12-15: the red proof for `testEmptyGroceriesOffersAddItems` came back green on push (49617229059: UI shards skipped — they run only on schedule/`workflow_dispatch`); then two sessions dispatched the same branch and each cancelled the other's shards (49621905019, 49629546977). For a new UI test, dispatch (`gh api -X POST repos/AsadK47/RecipeFinder/actions/workflows/build.yml/dispatches -f ref=<branch>`) on the red and the fix branch, once, and check the branch has no other lane first (`gh api "repos/AsadK47/RecipeFinder/actions/runs?branch=<b>&event=workflow_dispatch&status=in_progress"`) — again 2026-12-17: dispatch 50033126520 cancelled 50024814844's shards 1/4 and 4/4 mid-run. No check: a dispatch is a manual step; BACKLOG step 5 names it.
66. **A shared glyph can be rule-listed.** 2026-12-15: `RecipePicker.EmptyAction` gave Clear search `xmark.circle.fill` (as Recipes' empty state does) and `ScreenRulesTests.oneCloseButton` failed (49654026965) — ⓧ is allowed only in `xmarkCircleUses`. Before using an SF Symbol or token in a new file, grep `ScreenRulesTests.swift` for it. Check: `ScreenRulesTests` (caught it in CI).
67. **Two runs can take the same item.** 2026-12-16: the 00:35 builder and a parallel session both worked F11's collection-picker UI test; the later dispatch cancelled the earlier one's UI shards (49700238019). Before claiming, list `agent/*` pushed in the last 24 h (`git ls-remote --heads origin 'agent/*'` + recent runs) and skip a slug already there. No check: claim discipline; BACKLOG step 3 names it.
68. **A slice-replace edit can swallow the function between its two markers.** 2026-12-16: a Python `s[index(A):index(B)]` replace of `saveRecipeModel` also deleted `deleteRecipe(withId:)` that sat between A and B — Build & Test 49729204489. Diff the file against its last commit (`git diff -- <file>`) after any slice edit. No check: the compiler catches it; the cost is the CI cycle.
69. **A ported view's copy must pass today's screen rules.** 2026-12-16: a 15 Nov view brought back "Something Went Wrong", red in `ScreenRulesTests.copyIsSentenceCase` (49734764783). When porting an old branch, grep its new strings against Screen rules 1–9 first. Check: `ScreenRulesTests`.
70. **A Python replace can duplicate the line it ends on, and a type change breaks literal call sites.** 2026-12-16 (#46): replacing a doc comment up to `enum PicturelessRecipes {` and re-adding the line left it twice (compile red, run cancelled); `[UUID: RecipeModel]` → `Set<UUID>` missed a test's `withoutArt: [:]` (Build & Test 49875749742). After a scripted edit, `git diff` the edges; after a type change, grep the old literal. No check: compile is the check (one CI cycle).
71. **A nav bar toolbar item can't be framed to 44 pt tall.** 2026-12-17: `.frame(minWidth: 44, minHeight: 44)` on a toolbar `Menu` label measured 36.0 pt (Build & Test 49952660316) and a tap 3 pt above it missed (49960229453) — 2 UI cycles. Before asserting `assertHitTarget` on a bar item, assert width only and cite the Inbox 🟡 nav-bar line. Check: `testCollectionMenuRenamesAndDeletesWithoutALongPress` asserts width ≥ 44 only, with the run ids.
72. **`pkill -f` can hang on a wedged macOS runner, and it matches its own callers.** 2026-12-18: three `pkill -f` scans ran past a 1-min step cap at load 335 (50226344715), and a local test killed the shell that started it. List once with `ps`, filter, `kill -9` by pid, spare ancestors. Check: `.github/scripts/test_stop_simulator.py`.

## From owner feedback
O1. **Never ship a screen the owner hasn't seen.** 2026-12-03→10: Plan week, Profile and the You avatar were built from written specs and the owner found them ugly on TestFlight — each needed a redesign. Big visual changes get a mock-up (artifact) and the owner's pick first; small ones follow DesignSystem.md. Check: queued — Inbox line "mock-up before UI items".
O2. **Agent-written specs can be wrong too.** 2026-12-04→13: my own specs caused two Settings entries ("keep the bottom row") and Profile's black background ("Apple's grouped colours"). Before queuing a UI spec, check it against DesignSystem.md's "every screen uses `AppBackground()`" and look for a second path to the same place. No check: judgement; reviewers now read specs too.
O3. **A tidy-up must touch what the user can see.** 2026-12-07: Clear past plans deleted only hidden plans (`isShown` vs `pastPlans`) and looked broken. Every destructive action's test asserts the visible list changes. Check: queued — same Inbox line.
O4. **Hidden controls don't count as features.** 2026-12-04: other meals were "supported" behind a title menu ("Dinner · Wed ▾"), so the owner thought Plan was dinner-only. A choice the cook needs is a visible control. No check: reviewer rule (DESIGN-RESEARCH).
O5. **The work list drifts to easy items.** 2026-12-12: a day of tag tidies and changelog wording while launch items sat. Launch scope line in BACKLOG; digest reports must-ship progress. No check: process.
O6. **Owner decisions are final; docs follow them.** 2026-12-10: sessions argued from PRODUCT.md against the owner's Settings tab. CLAUDE.md now says so; challenger prompt excludes taste calls. Check: challenger prompt.
O7. **Global UIKit appearance escapes the colour tests.** 2025→2026-12-13 (owner #32): nav titles were `UIColor.white` in `RecipeFinderApp` for every mode, ≈1.9:1 on Light, while the palette tests only checked SwiftUI tokens. Appearance colours now come from `AppTheme.navigationBarText`. Check: ThemePaletteTests `navigationTitleReadsOnGradient` + `navigationBarAppearanceUsesAdaptiveText`.
O8. **System button styles aren't theme-safe.** 2026-11-24→12-13 (owner #33): web-search chips used `.buttonStyle(.bordered)` — accent-blue text on faint grey over the teal gradient; slipped through review (lesson 6 existed, nobody looked at shot 13). Pills on a gradient use `.appCard(in: Capsule())` + primary text. No check: audits skip contrast; reviewers look at the touched screenshot.
O7. **A scheduled task that can't push loses its work silently.** 2026-11-30, 12-07: the digest had no repo access (403) — two digests lost. A routine's first step checks push access and notifies the owner if it fails. Check: queued — owner adds repo to the digest task.
O9. **A safety guard with no exit is a permanent bug.** 2026-12-09→13 (owner #36): relinking was switched off while iCloud might be partial, but nothing ever switched it back on, so plans with sync on never relinked; slipped through review (both reviewers checked the guard, not when it lifts). Every "not yet" flag gets a test that it turns true. Check: `RecipeStoreTests.importEndCatchesUp`.
O10. **Fix the class, not the first instance.** 2026-11-27→12-14 (owner #37): the late store open reloaded recipes (f1b15a8) and left every other list and the iCloud reloader on their launch reads; slipped through review (the gap was logged as 🟡 but never taken). A fix for "X reads stale state" lists every reader of that state in its pre-mortem. Check: `PersistenceRecoveryTests` late-open tests (lists, sync switch, active retry).
O11. **A known-short case parked as 🟡 still reaches the owner.** 2026-12-07→14 (owner #39, again #40: the challenger's 2026-12-09 cuisine 🟡; #41: CHALLENGES 160 cheese 🟡 parked 19 days): reviewers logged four import-time gaps as pre-existing 🟡 and runs fixed neighbours around them; the owner hit them on device. Slipped through: prioritisation (pre-existing ≠ harmless). An import-parser gap a reviewer finds with a real string is fixed in the same lane before the next parser item. Check: each owner #39 string is a test (`ISO8601DurationTests.ownerRangesReadWhole`); each #40 word is a row in `ImportedCuisineTests.dietAndOccasionWordsAreNotACuisine`.
O12. **A reviewer-flagged class left as 🟡 became an owner ticket.** 2026-11-26→12-14 (owner #42): both reviewers flagged brand titles without a possessive; the test kept only the possessive check and the rest waited 18 days; it also missed "(Cupcake Jemma)" until the challenger. Slipped through: verification (a hand audit instead of a test). Check: `BundledRecipeCatalogTests.titlesNameNoBrand`.
O13. **"Survives X" must survive the process ending.** 2026-12-11→14 (owner #44): the onboarding fix held a shared file in `@State` "above the swap" — it survived the view swap but not the app being closed; the reviewer flagged it as 🟡 and it waited 3 days. Slipped through: spec ("survives" read as in-memory only). A hold that must outlive a screen is asked "and a relaunch?" in the pre-mortem. Check: `testSharedFileSurvivesClosingTheAppDuringOnboarding` (nightly UI).
O14. **A sheet that removes its own Section on the last delete leaves a gap.** 2026-12-14 (owner #45): the Stores sheet hid "Your Stores" when empty, so the last swipe-delete dropped the Section mid-animation; slipped through verification (no UI test swiped a store, no shot of the sheet). Check: `testDeletingStoresLeavesNoBlankCell` (every cell labelled after each delete, empty row after the last).
O15. **"Untouched" judged by text misses installs older than the text record.** 2026-12-13→16 (owner #46): the picture-less hide rule required a copy's text to equal a shipped version; copies seeded before 9 Nov match none, so on the owner's 2-year-old install they all showed. Slipped through spec + verification: tests only used today's seed. Edits are now recorded on save. Check: `legacyCopyWithUnshippedTextIsHiddenInStore` (red 49874839730).
