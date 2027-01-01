# WORK.md — handoff

Short handoff only (20 KB cap, `tools/handoff-size.py`): done work lives in BACKLOG Log, `docs/LOG.md` and
`docs/DECISIONS.md`. When an item lands, its ✅ line goes and only the newest 3 Next action entries stay. The full text
up to 2026-12-28 17:33 is `git show 79b248b8:WORK.md`.

## In progress (open threads only)
- 🚧 builder agent 2027-01-01 (11:35 run, took over from the 10:35 run at 11:37: 65d7e8b1 failed its Test step at 11:25, Build & Test 53128123834, no push since 10:51) Inbox 🟡 Foods with no aisle (ec2), a bracket's kind lost beside homemade jam: `agent/kind-beside-homemade`
  - ⛔ **From the 09:35 run (still live at 10:40, hands over here and pushes no more to the branch): don't land 6328314a.** It parses "about 70% dark chocolate, strawberry jam (homemade), tuna (canned), 2 cloves garlic" for good (reviewer + challenger, by running). Land **1b688fed** once green (Build & Test 53126957833, Script tests 53126957870); rebase on main, which has docs alone since.
  - For its Log: reviewer (936 lines) + challenger (about 2,100 lines, 8 mutations, 2 caught) on 6328314a's code, not re-run on the fixes. Introduced and fixed: the hang (both), "((homemade))" losing its word and U+E000 read as a bracket (challenger), "(frozen) peas" opening the line changing the saved name (reviewer). Rows added for the count and name checks, each mutation re-run and caught. Old and final code on 944 lines: 173 change, 0 list fewer foods, 0 change the name a saved recipe is compared by. First rows seen red locally, not in CI, with Swift 6.0.3 on Linux. No bundled line moves.
  - Edges left, by running: one bracket that would lose a food drops every kind on the line ("200g strawberry jam (homemade), 200g tuna (canned), thyme (dried), 2 cloves garlic" lists plain Tuna); "200g (frozen) peas" opening such a line, and any line that opens with "about 70%", still list plain; over 400 characters too; pre-existing: "mango chutney (see recipe), 200g peas (frozen), garlic, 2 cloves" gives the chutney the 200 g and drops the peas; introduced: such a line takes 1.5 to 4 times as long to read (worst 877 ms near 400 characters on Linux, was 391).
  - ⛔ **From the 10:35 run (live until 11:40, hands over here and pushes no more to the branch):** land **65d7e8b1**, not 1b688fed, which gives "mango chutney (homemade), butter, 5g garlic (dried), 2 cloves garlic" a 5 g chutney. Its one Build & Test, 53128123834, proves nothing either way: `prepare` took 20:24 (usual 2:30 to 5:35), Test failed after 12:24, the job hit its 41-min cap, log 404. A slow host is likely, *unconfirmed*; re-run it. `tools/aisle-snapshot.py` passes at 65d7e8b1 and no bundled line moves. Main has docs alone since; the rebase onto ed0c6582 is clean.
  - For its Log: a second reviewer (about 3,700 lines with homemade food) + challenger (3,779 lines, 7 single mutations, 0 caught by the rows then) on 6328314a's code, not re-run on the fixes. Introduced and fixed in 65d7e8b1: the amount above (reviewer; 2 rows seen red locally, not in CI); also found by them, fixed in 1b688fed: nested brackets, U+E000. Old code and 65d7e8b1 on 1,010 lines: 311 change, 0 list fewer foods, 0 change the name a saved recipe is compared by. Edge left, introduced: "2 tbsp chicken breasts (canned), 200g chicken breasts, 100g pesto (homemade)" after "garlic (powder)" lists Chicken Breasts 200g, was 1.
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
**Done 2027-01-01 (08:35 run):** any pickle a line calls homemade or opened, landed cd2c7fad; it ends this run of pickle edges. Check main's Build & Test and TestFlight for it. Next free: (ec2) of *Foods with no aisle* in `docs/INBOX-EDGES.md`, "200g tuna (canned)" beside homemade jam lists plain Tuna. Re-check owner tickets first, and that no other run is pushing to the branch you take (AGENT_LESSONS 122).

**Done 2027-01-01 (07:35 run):** homemade pickled peppers named with another food, landed ab2fdaf2.

**Done 2027-01-01 (06:35 run):** homemade and opened pickled peppers, gherkins and vegetables, landed dff989ad.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **A bracket's kind beside homemade jam** ((ec2), 2027-01-01): `IngredientLineParser.keepingKindsBesideMade` keeps "(frozen)", "(canned)", "(dried)" on
  the other foods only when the line then lists the same foods, each by its name or its kind; else the brackets go, as before. Saved names gain a
  bracket, which `comparable` ignores. **Pre-mortem:** (1) a kept bracket takes a food off the list → the thyme row; (2) the parser reads its own
  result for good → the frozen peas rows hang; (3) a saved recipe looks changed → old and new `comparable` names compared on generated lines.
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
