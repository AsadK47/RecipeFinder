# WORK.md — handoff

Short handoff only (20 KB cap, `tools/handoff-size.py`): done work lives in BACKLOG Log, `docs/LOG.md` and
`docs/DECISIONS.md`. When an item lands, its ✅ line goes and only the newest 3 Next action entries stay. The full text
up to 2026-12-28 17:33 is `git show 79b248b8:WORK.md`.

## In progress (open threads only)
- 🚧 builder agent 2026-12-16 Data safety 4/4 Recently deleted: `agent/recently-deleted-v2` (87767506) **green** (Build & Test 49738663435, 3134 tests; Screenshots 49738669978 `41a-recently-deleted` looked at), 2 reviewers + fixes done. **Ready to land except the guardrail:** website `privacy.html` must mirror app Privacy 7.2/9.1 (Inbox 🔴, website session). When it has: rebase on `origin/main` (docs-only since → no re-run), fast-forward main, tick, Log, CHANGELOG, DECISIONS. Old `agent/recently-deleted` (6dcdf77) superseded — leftover.
- 🚧 builder agent 2026-12-29 (20:35 run) Seasoning lines (vvv): "chopped dried apricots" lists Apricots, `agent/chopped-dried-frozen`
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Launch kit (owner #31): slices 1–5 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5, 37413d32 frame 1, 4a926473 13" iPad set via Screenshots `device=ipad` → `ipad-appstore-*`). iPad cooking layout landed f9f444f9, checklist type 10be72a2. Left: owner's look.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb). Also unchecked since 18 Dec: `intelligencetasksd`'s crash loop on the simulator (docs/LOG.md).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Smell Batch H (5) waits for `agent/recently-deleted-v2`. Owner #31 also needs the press page (website session) and the owner's look; owner #43 waits for pictures drawn on the owner's Mac.
- Leftover `agent/*` branches (197 on 2026-12-28, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
**Done 2026-12-29 (19:35 run):** "500g minced beef" and "beef, minced" list Ground Beef, and "ground" alone no longer matches foods in Kitchen, landed cb135806..00bc5f6a; 01c4f58f's Build & Test 52594422428 is green on main, and its TestFlight 52594422297 uploaded build 693 but failed setting What to Test (Inbox 🟡 CI). Check main's Build & Test and TestFlight for 00bc5f6a. Next: Seasoning lines (vvv) in `docs/INBOX-EDGES.md`: "chopped dried apricots" lists Apricots and "chopped frozen spinach" lists Spinach in Produce; red test first, through `RecipeShoppingList.items`, claim on `main`. First re-check owner tickets and the 🚧 lines, on `agent/*` branches too.

**Done 2026-12-29 (18:35 run):** "1 finely chopped onion", "100g roughly chopped walnuts" and "2 lightly beaten eggs" list Onion, Walnuts and Eggs, landed 8a3d0781..01c4f58f; 07367019's Build & Test 52585473426 and TestFlight 52585473622 are green on main. Check main's Build & Test and TestFlight for 01c4f58f. Next: Seasoning lines (uuu) in `docs/INBOX-EDGES.md`: "500g minced beef" lists Beef, not Ground Beef, so the cook buys the wrong thing; red test first, through `RecipeShoppingList.items`, claim on `main`; `IngredientNameFormatter.isSold` already knows minced meat. First re-check owner tickets and the 🚧 lines, on `agent/*` branches too.

**Done 2026-12-29 (17:35 run):** "1 cup packed brown sugar" on its own lists Brown Sugar 1 cup, and "slightly softened butter" lists Butter, landed 417f54ac..07367019; b6834e0a's Build & Test 52575641872 and TestFlight 52575641811 are green on main. Check main's Build & Test and TestFlight for 07367019. Next: Seasoning lines (ee) in `docs/INBOX-EDGES.md`: "finely chopped onion" lists "Finely Chopped Onion" beside Onion; red test first, through `RecipeShoppingList.items`, claim on `main`; every reader of the raw name (`SoldDried`, `FreshCut`, `FreshHerb`) needs a row, as this one's review found. First re-check owner tickets and the 🚧 lines, on `agent/*` branches too.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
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
