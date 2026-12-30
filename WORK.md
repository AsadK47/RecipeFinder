# WORK.md — handoff

Short handoff only (20 KB cap, `tools/handoff-size.py`): done work lives in BACKLOG Log, `docs/LOG.md` and
`docs/DECISIONS.md`. When an item lands, its ✅ line goes and only the newest 3 Next action entries stay. The full text
up to 2026-12-28 17:33 is `git show 79b248b8:WORK.md`.

## In progress (open threads only)
- 🚧 builder agent 2026-12-30 owner #47, built-ins seeded before 3 Nov re-keyed to their bundled ids: `agent/legacy-builtin-ids`.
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
**Done 2026-12-30 (17:35 run):** stock cubes, powder and granules file with the sauces and keep a year, and homemade or fresh pasta sauce 3 days, landed f7de08aa..25f764fa. Check main's Build & Test and TestFlight for the landing commit. Next, before more seasoning lines: the 🟡 CI: TestFlight line in BACKLOG's Inbox. Builds 710, 712 and 713 (3 of the 4 before this one) uploaded but weren't listed in App Store Connect within `WAIT_SECONDS`, 20 min (`.github/scripts/set_whats_new.py:19`), so their What to Test isn't set; first find out whether Apple listed them later. Then (wwwwwww) in `docs/INBOX-EDGES.md`: "chicken broth" files under Poultry with 1 day. Also re-check owner tickets and the 🚧 lines, on `agent/*` branches too, and that no other run is pushing to the branch you take (AGENT_LESSONS 122).

**Done 2026-12-30 (16:35 run):** yogurt, skyr, quark, kefir and milk named for a flavour file under Dairy & Eggs and keep 7 days, landed a3cf87ca..c0801235. Check main's Build & Test and TestFlight for the landing commit. TestFlight failed on b69a0c91 (52790584680) as on c8a1ffa8: the upload worked, but build 712 wasn't listed within the wait, so its What to Test isn't set (Inbox 🟡 CI: TestFlight). Next: Seasoning lines (mmmmm) in `docs/INBOX-EDGES.md`: "beef stock cubes" get 3 days where chicken ones get 365, and homemade pasta sauce gets 365; red test first, claim on `main`. (nnnnnnn), more dishes with their sugar, is after that. Also re-check owner tickets and the 🚧 lines, on `agent/*` branches too, and that no other run is pushing to the branch you take (AGENT_LESSONS 122).

**Done 2026-12-30 (15:35 run):** cobbler, crisp, strudel and other dishes named for a fruit file and keep as the food alone with their sugar, landed f36909f6..b69a0c91. Check main's Build & Test and TestFlight for the landing commit (4805b9bd's TestFlight passed; c8a1ffa8's upload worked but its What to Test wasn't set, build 710 not listed within the wait). Next: Seasoning lines (nnnnnnn) in `docs/INBOX-EDGES.md`: "apple betty with brown sugar" and "lemon sorbet with brown sugar" still file under Sweeteners with 3650 days; red test first, claim on `main`. This is the 4th run on one closed list of dishes, so weigh the next 🟡 in BACKLOG's Inbox first. Also re-check owner tickets and the 🚧 lines, on `agent/*` branches too, and that no other run is pushing to the branch you take (AGENT_LESSONS 122).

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
