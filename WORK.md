# WORK.md — handoff (2026-12-16, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-17 Swipes (1) slice 3b / F4 — collections: the grid's long-press Rename / Recolour + Delete get a visible ⋯ on the collection's screen, on `agent/f4-collection-menu`. Runs beside `agent/f4-plan-menu` (Plan ×3, another run's). Left after both: collection row Remove from Collection (long-press only — picker is titled Add Recipes, lists only browsable recipes; challenger 2026-12-17 → `RowMenuButton` per row), My Cookbook Share, IngredientRowView Edit amount, RecipeResultsList Delete — check each twin.
- CI lane — prepare hangs: ✅ landed 99a87f5c..849b4c22 (green 49941361030). Left: Screenshots' own boot/build steps (screenshots.yml) get within.sh too; read the stage times (`simctl boot:` / `Simulator launchd:` / `bootstatus:` / `Build:`) on the next hung run — launchd wait was 138–183 s on 2 green runs.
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
Swipes (1) slice 3c ✅ 2026-12-17 (My Cookbook, ingredient row, Recipes list already twinned). Plan ×3 ✅ 2026-12-17 194d07c5. Left in slice 3: collections + Remove from Collection on `agent/f4-collection-menu` — their lanes land them; then Swipes (2) UI tests for row swipes. Your diet ✅ (LAUNCH 5). Next must-ship: Launch kit (owner's look). CI lane: Build & Test `prepare` hung to the 30-min cap 3× on 2026-12-16 21:38–22:45 (49911250300, 49911258351) and twice more on UI shard 4 of 49923822580 (jobs 153869284051, 153903452479, 23:00–00:21) — investigate. Take the next BACKLOG item per "How an agent works this file". Still waiting: `agent/recently-deleted-v2` on website privacy.html 7.2/9.1. UI shard 2 and Screenshots hit their caps (30/45 min) on 2026-12-16 with 0 failures — CI lane.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **F4 slice 3b collections ⋯** (2026-12-17): the ⋯ goes in the collection screen's toolbar (Recipe page's
  `ellipsis.circle` pattern), not on each grid card — a ⋯ on a 2-column card competes with the name and the card is
  one big NavigationLink. Long-press on the card kept. One `deleteCollectionAlert` serves both so the copy can't drift;
  delete from the screen dismisses it (`currentCollection` would otherwise fall back to the stale copy). Red by
  construction (`collection.more` doesn't exist on main) — no `-red` dispatch, saves 5 macOS jobs while another lane
  runs. Pre-mortem: (1) ⋯ under 44 pt in the toolbar HStack → `assertHitTarget`; (2) rename leaves the ⋯/title on the
  old name → test checks the title and `More for <new>`; (3) delete leaves a blank/stale screen or the card stays →
  `.disappears(more)` + card gone check. Screenshot: no capture shows a collection's screen — none to look at.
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
