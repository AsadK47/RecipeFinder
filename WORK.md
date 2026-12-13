# WORK.md — handoff (2026-12-13, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-13 owner #36 Plans relink with iCloud sync — branch `agent/plans-relink-icloud`.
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
✅ owner #34 Notifications are off landed (builder 2026-12-13, f4f1ab68..9d5464cb). Next: oldest open `owner` issue after #31 (Launch kit waits on Showcase screenshots) → #36 Plans lose recipe link with iCloud sync. Screenshots cap still hit (49154643382, 36 min) → Inbox 🟡.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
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
