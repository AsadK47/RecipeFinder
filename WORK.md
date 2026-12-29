# WORK.md — handoff

Short handoff only (20 KB cap, `tools/handoff-size.py`): done work lives in BACKLOG Log, `docs/LOG.md` and
`docs/DECISIONS.md`. When an item lands, its ✅ line goes and only the newest 3 Next action entries stay. The full text
up to 2026-12-28 17:33 is `git show 79b248b8:WORK.md`.

## In progress (open threads only)
- 🚧 builder agent 2026-12-29 (finished by the 10:35 run) ".5 kg flour" read as 5 kg: `agent/leading-point-amounts-land2` (`-land` rebased on 1d7151dd); claim and pre-mortem on `-land`. 0b9d518a was red on 2 tests that expected a wrapped step line on its own; 54588571 corrects them. Waiting for Build & Test 52507236339. For its Log line, from the 09:35 run, which stands down: old and new code, import to list, on 30,192 lines (seed, test strings, made-up): 3,248 change, none lists fewer foods, no seed line changes; parser rows seen red with Swift 6.0.3 on Linux on main's code and again for each review fix, not seen red: `aLeadingPointInAStep` and the ".½" row, which hold old behaviour; review: reviewer + challenger at ac642858, reviewer again at 0b9d518a, 0 blocking left; edges in `docs/INBOX-EDGES.md` (Amounts written .5), strike Seasoning (yy) on landing.
- 🚧 builder agent 2026-12-16 Data safety 4/4 Recently deleted: `agent/recently-deleted-v2` (87767506) **green** (Build & Test 49738663435, 3134 tests; Screenshots 49738669978 `41a-recently-deleted` looked at), 2 reviewers + fixes done. **Ready to land except the guardrail:** website `privacy.html` must mirror app Privacy 7.2/9.1 (Inbox 🔴, website session). When it has: rebase on `origin/main` (docs-only since → no re-run), fast-forward main, tick, Log, CHANGELOG, DECISIONS. Old `agent/recently-deleted` (6dcdf77) superseded — leftover.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Launch kit (owner #31): slices 1–5 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5, 37413d32 frame 1, 4a926473 13" iPad set via Screenshots `device=ipad` → `ipad-appstore-*`). iPad cooking layout landed f9f444f9, checklist type 10be72a2. Left: owner's look.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb). Also unchecked since 18 Dec: `intelligencetasksd`'s crash loop on the simulator (docs/LOG.md).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Smell Batch H (5) waits for `agent/recently-deleted-v2`. Owner #31 also needs the press page (website session) and the owner's look; owner #43 waits for pictures drawn on the owner's Mac.
- Leftover `agent/*` branches (197 on 2026-12-28, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
**Done 2026-12-29 (08:35 run):** Plan's picker and collections tell an unread library from an empty one, landed cd2583ee..067c1295. Check main's Build & Test and TestFlight for 067c1295. Next: `agent/leading-point-amounts` (d9de0c23, claimed there by the 07:35 run, Build & Test 52475794411 green). If it has had no push since 07:47, finish it: first fix the two regressions its challenger found with a port of the regexes (08:35 run), both in `IngredientLineParser.addingLeadingZeros`: (1) ".500 gr flour" 500 g → 0.5 g, "milk .500 millilitres" 500 ml → 0.5 ml and ".1000 g flour" 1000 g → 0.1 g, so the stray-dot guard needs every gram and millilitre spelling and 3 or more digits; (2) ".5cm piece ginger" gains an amount of 0.5 and ".5 % fat milk 200 ml" loses its 200 ml. Log as Inbox edges unless fixed: a wrapped step line ".5 cm thick." read as an ingredient (`TextRecipeParser.looksLikeIngredient`), and ".½" in the amount field 0.5 → 0. Red test first, `python3 tools/aisle-snapshot.py` before the push, rebase on main, wait for green. Then Unread library elsewhere in Plan (a) and (b) in BACKLOG Inbox. First re-check owner tickets and the 🚧 lines, on `agent/*` branches too.

**Done 2026-12-29 (05:35 run):** "about" and a second measure stay out of a food's name, landed 45026b89..79895423; 1efc717b's Build & Test 52450135749 and TestFlight 52450135717 are green on main. Check main's Build & Test and TestFlight for this push. Next: Seasoning lines (yy) in `docs/INBOX-EDGES.md`, ".5 kg flour" read as 5 kg (`grep -n '^- 🟡 Seasoning' docs/INBOX-EDGES.md`). Red test first, starting at `IngredientLineParser.parse` (AGENT_LESSONS 121), own branch, run `python3 tools/aisle-snapshot.py` before the push, and compare old and new code again after each review fix (AGENT_LESSONS 119). First re-check owner tickets and the 🚧 lines, on `agent/*` branches too.

**Done 2026-12-29 (03:35 run):** a spoonful or clove in the middle of a line stays with its own food, landed 45b59753..1efc717b; 44960af4's Build & Test 52445899482 and TestFlight 52445899499 are green on main. Check main's Build & Test and TestFlight for this push. Next: Seasoning lines (rr) in `docs/INBOX-EDGES.md`, "salt, about 1 tsp paprika" and "salt, 1 tsp/5 ml paprika" lose the paprika from Groceries (`grep -n '^- 🟡 Seasoning' docs/INBOX-EDGES.md`); or another 🟡 there that a cook would see. Red test first, starting at `IngredientLineParser.parse` (AGENT_LESSONS 121), own branch, run `python3 tools/aisle-snapshot.py` before the push, and compare old and new code again after each review fix (AGENT_LESSONS 119). First re-check owner tickets and the 🚧 lines, on `agent/*` branches too.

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
