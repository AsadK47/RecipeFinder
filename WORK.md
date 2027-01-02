# WORK.md — handoff

Short handoff only (20 KB cap, `tools/handoff-size.py`): done work lives in BACKLOG Log, `docs/LOG.md` and
`docs/DECISIONS.md`. When an item lands, its ✅ line goes and only the newest 3 Next action entries stay. The full text
up to 2026-12-28 17:33 is `git show 79b248b8:WORK.md`.

## In progress (open threads only)
- **Finish first, stopped after 4 failed attempts:** Inbox 🟡 CI: the unit suite is near its 660 s cap: `agent/unit-suite-time` (411b5ddc, 3 commits), unclaimed since 2027-01-02 12:55 UTC. No failure was traced to its code: Build & Test 53277666239 attempts 1 and 2 and 53294395646 hung in `prepare` to the 44-min job cap with no test started, and 53288318046 took 627 s on a slow host, past the 600 s each test may take. An earlier version passed (53274775373). To land: rebase on `origin/main`, run `tools/aisle-snapshot.py`, push, one green Build & Test, then the CHANGELOG and Log. Reviews are done.
- 🚧 builder agent 2027-01-02 (12:35 run) Inbox 🟡 Chillies (zz14), raw meat in a list with no counted flavour: `agent/meat-in-any-list`.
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
**Done 2027-01-02 (11:35 run):** an amount after "and" landed 5b0bc495. Check main's Build & Test and TestFlight for it. The next free item is in the 10:35 entry below.

**Done 2027-01-02 (10:35 run):** raw meat or fish in a list landed 346d18aa. Check main's Build & Test and TestFlight for it. `agent/unit-suite-time` is another run's: Build & Test 53288318046 at 308079df **failed**, read its log first. Next free, when no `agent/*` branch of the last 24 h holds it: (zz14) of *Chillies* in `docs/INBOX-EDGES.md` (raw meat in a list with mustard, ketchup or no flavour, 180 to 365 days), then (zz9), then (uu) of *Chillies*.

**Done 2027-01-02 (09:35 run):** raw meat or fish after any sauce or paste landed b946643d. Check main's Build & Test and TestFlight for it. `agent/unit-suite-time` is the 08:35 run's: its Build & Test 53277666239 attempt 1 hung 49 min in "prepare" and was cancelled, attempt 2 was running at 10:25 UTC.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Unit suite time** (`agent/unit-suite-time`, 2027-01-02): `CategoryClassifier.mostSpecificMatch` finds keywords by their first
  word's singular instead of checking all 741. In one process on the CI Mac (53291797959, `agent/unit-suite-time-probe`, old and
  new side by side) a lookup went from about 3 ms to about 0.005 ms. An earlier version gave the same aisle and days as main on
  10,807 names; not re-run since, but the suites and the snapshot passed on 411b5ddc. The whole suite isn't shown to be faster:
  374 s in the one green run, against 295 to 490 s on 2 Jan. Rejected: remembering each keyword's words in
  `IngredientWordMatcher.matches` (no gain with 3 threads on its one lock). Test's limit goes from 660 to 840 s: that saves runs
  cut after their last test (53223124592, and main's 53293774681), not a host as slow to start as 53252208212. Two reviewers
  on each half. **Pre-mortem:** (1) a tie goes to the wrong aisle → `tiesKeepAisle`, seen failing with the order flipped;
  (2) a plural is missed → `keepsTheFirstLetter`; (3) a longer limit loses the log → `test_workflow_step_caps.py`.
- **Raw meat in any list of three foods** (`agent/meat-in-any-list`, Chillies (zz14)): a list no longer needs oil or a sauce, just three
  foods with an aisle, one of them not meat. Two stay one food, as "rice, cooked, prawns" may be. A list's jar rule is its own
  (`isPacketSayingItsFoods`), as ketchup or coconut milk beside foods is no jar of them. "Beans, kidney" and "stock, chicken" are asked of
  `KindOfFood`, but not after noodles or tomatoes, where the meat is as likely a food. Kinds, "such as" and dishes (`meatsAmongFoods`) are asked
  of lists with no flavour alone: asked of all, "olive oil, stock, prawns" went from 1 day to 360 (both reviews). **Pre-mortem:** (1) raw meat keeps its year →
  `meatInAListOfFoodsIsTheMeat`, `meatAfterTheOilKeepsNoLonger`; (2) a packet, note or kind goes to the meat →
  `listOfFoodsNamingNoRawMeatIsNoMeat`; (3) a bundled line moves → `BundledAisleSnapshotTests`.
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
