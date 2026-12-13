# WORK.md — handoff (2026-12-13, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- ⛔ builder agent 2026-12-13 #29 Diet C one-tap common dislikes — `agent/common-dislikes` (a25d0593) unmerged after
  4 failed CI attempts: compiles, 2912/2913 unit tests pass; only `PerformanceBudgetTests.foodPreferencesBudget`
  (now 8 dislikes incl. all 7 chips, 400 ms) fails (49100988127, 49103293024; amount not logged). Built: `CommonDislike`
  (7 chips, other names, near-misses, Spicy skips `TasteFingerprint.notHotLineWords` lines, clauses split at commas,
  `Rule`/`Line` pre-folded), chips + "Foods you'd rather skip" heading in `FoodPreferencesView`, `addDislike` no
  repeat of an on chip, UI-test hook resets food preferences, screenshot `49b-food-preferences`. Reviewer (2 found,
  both fixed) + challenger (4 found, 3 fixed, rest → CHALLENGES on the branch) done. Screenshots 49099403223 hit its
  36-min cap — no look yet. Decisions + pre-mortem are in the branch's WORK.md. Main now has Diet A (#27), which
  reworked `FoodPreferenceMatcher` dislikes into `dislikes(in:)` → rebase conflicts there.
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Plan swipe to match slice 3 (up = tonight): ⏸ Needs owner; branch `agent/plan-deck-tonight` (e45d1ce) unmerged — rework per owner's (a)/(b)/(c); also fix `tonight` fixed at deck open (midnight-open deck plans yesterday).
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots hit its 36-min cap twice on 2026-12-10 (48513069516, 48521308047) — consider sharding or a 45-min cap.
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
#29: rebase `agent/common-dislikes` on main (resolve `FoodPreferenceMatcher.dislikes(in:)` to use `CommonDislike.Line`/
`Rule`), add `"\(best)"` to the budget `#expect` message, then cut the cost: per `Rule` keep a `Set` of each keyword's
first word and skip a clause with none of them before `removing`/`containsRun` (Spicy has ~30 keywords). Push, read
the measured ms; land when green + Screenshots `49b-food-preferences` looked at.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Diet B Fits you (#28):** `RecipeFilterCriteria.fitsYouOnly` (default true) + `foodPreferences` supplied by the
  view; filters with `FoodPreferenceMatcher.suggestions` (one rule with Discover/Plan/recipe page). Off via chip ✕,
  Clear all (bar or sheet, `RecipeFilterCriteria.cleared`) or the empty state's Show all; back on via the filter-sheet
  toggle or any preferences change (as Discover's chip). Card mark = `RecipeDietNotice.cardMark`, nil exactly when
  `warning` is nil (tested over the bundled catalog × 7 preference sets); VoiceOver reads `spokenCardMark`. Diet clash
  reads "Not vegetarian" on a card. Browse requests keep the cook's choice. Save toast adds "· hidden by Fits you".
  **Pre-mortem:** (1) own recipe vanishes from search → empty state "N recipes don't fit your food preferences" + Show
  all (`hiddenByFitsYou`); (2) filter and mark disagree → `cardMarksAgreeWithFits`; (3) chip with no preferences →
  `fitsYouWithoutPreferences`.
- **Plan deck up = tonight (slice 3):** built as "plan this dish for tonight while tonight is open" (pre-mortem and
  tests on the branch's WORK.md). Challenger showed tonight's card deals first, so up is reachable only after *Leave
  tonight open* → parked for the owner rather than landed. Rejected: up *replacing* a planned tonight (drops the cook's
  choice) — a swap that moves the old dish keeps it (option a).

- **CI under 10 min** (`agent/ci-10min`): measured, not guessed. (1) The simulator was the cost, not Xcode: a first
  boot does ~70s data migration then widgets/Health/News/Siri/push peg all 3 CPUs ~5 min (sim+host diagnosticd ~50–90%).
  Booting it in the background starved everything else (cache download 0.3–5 MB/s vs 120, actool 11s→71s, build
  0:43→6 min, 80s stalls inside trivial XCTests). Fix: boot alone after the cache restore, `launchctl disable`+`bootout`
  ~27 services in parallel (bootout, not kill: killed ones respawn), then build. (2) main caches a booted, emptied
  device (0.7 GB, key = Xcode build + UDID): settled in ~130s vs ~260s. (3) UI tests: 3 matrix shards, each builds
  for itself (~1 min from cache) — no artifact hand-off; tests dealt round-robin from `-enumerate-tests`, so new
  tests can't be missed; localization screenshots off (were 235s of ~600s UI time). (4) Coverage moved to
  `coverage.yml` (nightly, unit tests): a coverage build can't reuse the cache (6:51 full rebuild). Rejected: host-
  log level (no effect), iOS 26.2 runtime (same storm), shrinking DerivedData (restore is 0:08–0:12 when the sim is
  idle). Unit-test host skips app launch work (`RecipeFinderApp.isHostingUnitTests`, DEBUG only). **Pre-mortem:**
  (1) a disabled service is needed by a test → UI shards + unit run green; (2) shard misses a test → union is Xcode's
  own list, fail if empty; (3) stale cached device after an image update → key has Xcode build + UDID.
