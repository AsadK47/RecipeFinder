# WORK.md — handoff (2026-12-14, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-14 Inbox 🟡 seed new bundled ids on existing installs — `agent/seed-new-bundled`: `RecipeStore+BundledAdditions.swift` (`seedBundledAdditions`, record key `offeredBundledRecipeIDs`), `BundledRecipeCatalog.addedBeforeOfferRecord/offeredBeforeRecord/unoffered`, tests `RecipeStoreBundledAdditionsTests`. Waiting on CI.
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots hit its 36-min cap twice on 2026-12-10 (48513069516, 48521308047) — consider sharding or a 45-min cap.
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
✅ owner #44 shared file through first run landed (e28c08ec, green 49221379444; UI test first runs nightly — check it). Next: Inbox 🟡 "seed new bundled ids on existing installs" (data path, needs 2 reviewers), or the oldest open `owner` issue not yet landed.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Seed new bundled ids** (`agent/seed-new-bundled`): record the ids each install was offered (LocalStore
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
