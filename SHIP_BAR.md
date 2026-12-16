# Ship Bar

The line for "done enough to ship" (TestFlight beta → App Store). Its job is to make "done" **finite**:
decide once what blocks a release, and send everything else to the backlog instead of fixing forever.

**Owner 2026-12-13: "make everything exceptional now, no holding back."** Launch is blocked by any open 🔴, any open "feels off" defect (F1–F12), or any open 🟡 on a screen a cook sees. Order of work stays 🔴 → 🐞/F-codes → must-ship → 🟡, but nothing user-visible is deferred past launch. When in doubt, it **blocks**.

## Blocks ship (must-fix) 🔴
A release cannot go out while any of these are open:
1. **Crash** on a normal path (launch, browse, open recipe, import, cook, settings).
2. **Data loss / corruption** — a user's recipes, cook history, collections, groceries, or meal plans
   disappear or get overwritten.
3. **Core loop broken** — can't: browse recipes → open one → cook it → have it count. Import (at least one of
   URL / paste / photo) must produce a saved, usable recipe.
4. **Privacy failure** — user data leaves the device other than where the user explicitly sent it
   (an import fetch, a share, a backup file).
5. **Dead end with no recovery** — a state the user can't get out of without reinstalling (stuck screen,
   unrecoverable error, blank library that never reloads).
6. **Build/CI red**, or a visibly broken first-run (fresh install can't reach the recipe list).

## "Feels off" — named defects 🐞 (owner 2026-12-13: "define it, codify it")
Each is a 🐞: worked before launch items, never left as 🟡. A ticket or review names the code; the fix adds the check.
| Code | Defect (measurable) | Check |
|---|---|---|
| F1 | **Inconsistent screen** — background isn't `AppBackground()`, cards aren't `.appCard()`, or title/body fonts differ from sibling screens | `tools/screen-surfaces-check.py` in Script tests (Material / system background / hand backdrop in Views+Components); screenshot review |
| F2 | **Saved but invisible** — something you added (meal, item, recipe, setting) isn't shown on the screen you added it from, without a tap | UI test per add flow asserts the new item is on screen |
| F3 | **Action with no visible result** — a tap that deletes, clears, saves or changes produces no on-screen change within 1 s (toast, row gone, value changed) | UI test asserts the visible change: `assertVisibleChange` (`RecipeFinderUITests/XCTestCase+Checkpoint.swift`, 1 s budget from the tap's return) |
| F4 | **Hidden control** — a choice needed for a core task (meal type, servings, day) only reachable via a menu, title tap, long-press or swipe | review against DESIGN-RESEARCH 10; every gesture has a visible twin |
| F5 | **Two ways in** — the same screen or action reachable from two places in one tab or in Settings | review; navigation map in `docs/ARCHITECTURE.md` |
| F6 | **Too many steps** — a core task (plan a meal, add to groceries, start cooking, import a link) takes more than 3 taps from its tab | `RecipeFinderHabitLoopUITests` `test*TakesAtMostThreeTaps` (from Recipes: cook 2, plan 3, groceries 3, typed link to reading 3; each test waits for the next screen after every counted tap, so an added step fails it) |
| F7 | **Clutter before content** — more than 2 rows of controls above a tab's first piece of food or list | screenshot review (owner 2026-12-04, Plan) |
| F8 | **Broken layout** — clipped or truncated text, overlap, tap target under 44 pt, or horizontal scroll at default or largest Dynamic Type | `RecipeFinderAccessibilityAuditTests.test<Tab>TabPassesLayoutAuditAtLargestTextSize` (AX XXXL); `minTapTarget` tests |
| F9 | **Slow** — tap not acknowledged within 100 ms, or a screen takes over 400 ms to show useful content | `PerformanceBudgetTests` |
| F10 | **Wrong or unclear words** — jargon, US dates/spellings, placeholders ("Recipe Chef"), or copy that says something the app doesn't do | copy review (2 reviewers for legal); `en_GB` date test |
| F11 | **Empty dead end** — an empty screen with no button to fill it | empty-state UI test per screen |
| F12 | **Looks unfinished** — placeholder icons where a picture belongs, mismatched picture styles, default system grey where the app has its own colour | screenshot review |

## Fix before launch, after must-ship 🟡
Real and user-visible: fixed before launch, after 🔴, F-codes and must-ship items:
- Edge-case import parsing (unusual sites, malformed OCR, rare schema variants).
- Cosmetic/polish: spacing, animation feel, cold-cache image pop-in, minor copy.
- Rare-path behaviour (iPad split-view sync, offline image load).
- Accessibility nits that aren't a hard blocker.

## Does not block ship (post-ship backlog) 🟢
- "Nice to have" features and refinements — these live in `BACKLOG.md` (Queue / Parking lot), not here.
- Performance micro-optimisation without a measured problem.
- Architecture/refactor wishes (modularisation, ViewInspector coverage expansion, etc.).
- Exotic inputs no real user will hit.

## Pre-TestFlight checklist
Run once before pushing a build; if all pass and no 🔴 is open, **ship it**.
- [ ] `BuildProject` + `RunAllTests` green (UI flakes re-run once, not treated as blockers).
- [ ] Fresh install → lands on recipe list with seed recipes (no blank screen).
- [ ] Core loop by hand: open a recipe → cook → it counts (streak/badge/cook count).
- [ ] One import path works end-to-end (URL or paste), saves a usable recipe.
- [ ] No crash across: launch, each tab, open recipe, import, settings.
- [ ] Settings → Data: backup/export produces a file; restore reads it back.

## How to use this
- Found a bug? Classify it 🔴 / 🟡 / 🟢 **before** fixing. Only 🔴 (and cheap 🟡) get worked now.
- Launch when: 0 🔴, 0 F-codes, 0 user-visible 🟡, checklist passes, testers ≥7 days on the latest build.
- This bar is the definition of done. If something isn't on it, it isn't blocking the release.
