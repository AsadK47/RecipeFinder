# WORK.md — handoff (2026-12-16, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-16 owner #46 picture-less built-ins on old installs: `agent/pictureless-legacy-hide`. Hide rule drops the text test, edits recorded by `RecipeStore.saveEdit` (LocalStore `editedSampleIDs`); jackfruit pair tagged Vegan via `DietaryInference` (quoted title stand-ins, "vegan kimchi"); seed refresh 31→32. Red proof branch `agent/pictureless-legacy-hide-red`.
- ✅ F8 tab audit **landed** on main at fc727429 (16:2x, green 49831460779 at 1e5fae8d, same code as `agent/f8-tab-audit-2` cfebab60). Parallel run on `agent/f8-tab-audit-2`: nothing left to do — don't fast-forward it (would diverge); leftover branch.
- 🚧 builder agent 2026-12-16 Data safety 4/4 Recently deleted: `agent/recently-deleted-v2` (87767506) **green** (Build & Test 49738663435, 3134 tests; Screenshots 49738669978 `41a-recently-deleted` looked at), 2 reviewers + fixes done. **Ready to land except the guardrail:** website `privacy.html` must mirror app Privacy 7.2/9.1 (Inbox 🔴, website session). When it has: rebase on `origin/main` (docs-only since → no re-run), fast-forward main, tick, Log, CHANGELOG, DECISIONS. Old `agent/recently-deleted` (6dcdf77) superseded — leftover.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- Launch kit (owner #31): slices 1–5 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5, 37413d32 frame 1, 4a926473 13" iPad set via Screenshots `device=ipad` → `ipad-appstore-*`). iPad cooking layout landed f9f444f9, checklist type 10be72a2. Left: owner's look.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
Land `agent/pictureless-legacy-hide` (green 49879849768 before rebase; red proof 49874839730). Then: Take the next BACKLOG item per "How an agent works this file" (owner tickets all wait on device checks; Inbox 🔴 are website-session). Still waiting: `agent/recently-deleted-v2` on website privacy.html 7.2/9.1. Note: UI shard 2 and Screenshots both hit their caps (30/45 min) on 2026-12-16 with 0 failures — CI lane.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Picture-less legacy copies (#46)** (2026-12-16): edits recorded explicitly on the editor's save (`saveEdit`), not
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
- **Recently deleted port** (2026-12-16): re-applied the 15 Nov branch's diff onto main instead of rebasing 12 commits over
  1,971. Folded `syncStorage` into main's `storage`; dropped `iCloudImportFinished` — main's `iCloudImport(.ended)` already
  reloads, so a successful end just sets `finishedICloudImportThisLaunch` and that load purges. Purge gate is now "syncing
  now" not "ever synced": with sync off no import comes, so it waited for good (both reviewers); the cost — a delete purged
  while off can remove a restore made elsewhere when sync resumes — is the same as any change made while off (Privacy 7.2).
  Ordinary saves no longer resurrect a trashed row (challenger: a stale page's edit undid the delete everywhere); only backup
  restore (`mergeRecipes`) brings one back. Both seeding passes treat trashed ids as held. Row lives in Settings › iCloud &
  data (Data Management screen no longer exists). Rejected: deferring the purge until an import while sync is off. Open
  risks → docs/CHALLENGES.md 2026-12-16.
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
