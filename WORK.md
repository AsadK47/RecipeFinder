# WORK.md — handoff (2026-12-13, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-13 owner #24 Hide built-ins without pictures — `agent/hide-pictureless`: `PicturelessRecipes` + `RecipeStore.browsableRecipes/picturelessRecipes/addToMyRecipes`, wired into Recipes tab/search, Discover feed, Plan picker, Plan deck, Use soon; Settings row + `PicturelessRecipesView`; detail card *Add to my recipes*. Review round 2 fixes: red c325870b, fix pending CI; screenshots 49074626212 looked at (17-settings row 30, 01-recipes, 71-plan-picker).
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
✅ Inbox 🐞 workflow (e) What to Test scopes landed 265978a..61530d3 (builder 2026-12-13). Next: the next unticked Inbox 🐞/🟡 needing no owner (candidate: promote `.p8` `trap` + owner-OK note in `testflight-promote.yml`, Inbox line after the notes one).

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Hide built-ins without pictures (#24):** hidden = sample recipe whose id is a bundled recipe with no bundled art
  (`BundledRecipeArt.availableIDs`, which `bundle-recipe-art.py` builds from rejected.txt — so a recipe shows again
  when its picture ships) AND untouched (no hero/photos/favourite/cooks/rating/tags, same text as shipped). *Add to my
  recipes* clears `isSampleRecipe` (no model change; syncs; counts as a collected recipe — intended, the cook added
  it). Starters (5EED… ids) aren't in the catalogue → never hidden (spec says the 30). Filter lives in `RecipeStore`
  (`recipes.didSet` → split) so lookups by id, plans, collections, backups and badges keep the whole library.
  Planned = `MealPlanningManaging.plannedRecipeIDs` → `RecipeStore.plannedRecipeIDs` (app root `PlanNamesFollowRecipes`)
  keeps one visible; "listed" can't apply (list items carry no recipe id). Review round 1 (reviewer + challenger):
  smart collections leaked (fixed), planned (fixed), row vanishing under a pushed page could pop it (fixed: Settings
  row and list read on appear), hard-coded 30/302 (now counted from the bundle). Round 1 also made backup restore and
  iCloud copy merge let an unflagged copy clear the flag; round 2 (reviewer, verified at `RecipeModel.swift:107` +
  `RecipeStore.swift:145`) showed older builds saved built-ins unflagged, so an old backup or copy would un-hide all
  30 and count them as collected (the badge bug the one-time legacy repair fixed) → reverted: the stored/kept flag
  wins. Tradeoff accepted: an added built-in merged with a flagged copy hides again but stays one tap away in Settings.
  Round 2 also: collection picker listed hidden ones (fixed: `browsableRecipes`). Not fixed (nits): Discover/Plan
  picker refresh on `recipes` changes, so an add or plan change from another tab shows on their next appear.
  Accepted: adding counts toward collected-recipe badges/stats — the cook chose to add it.
  **Pre-mortem:** (1) a hidden one leaks into a browse surface → store split test + shipped 302/30 test; (2) Add to my
  recipes doesn't stick after relaunch → persistence reload test; (3) Settings row shows 0/missing → screenshot of
  Settings + the list.
- **Profile background (owner 2026-12-13, taste final):** Profile, My Cookbook, Milestones → `AppBackground()` +
  `.appCard()` + `appNavigationTitle` + `NavigationBarScrollFade` (the pattern `SettingsScreen`/Badges use);
  `groupedCard`/`groupedBackground` deleted, source scan guards it. **Pre-mortem:** (1) a screen keeps grey/black →
  noGroupedSurfaces + profileScreensUseAppBackground; (2) scrolled content shows through the clear bar → scroll fade,
  screenshots 17/48/49; (3) frosted cards unreadable over photos/gradient → look at 17/43/48/49 light+dark.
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
