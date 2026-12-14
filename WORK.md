# WORK.md — handoff (2026-12-14, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- builder agent 2026-12-14 F6 follow-up `agent/f6-badge-cover` (on main 9aa069b8^ base, cherry-pick of f84588d6): plan/groceries F6 tests accept a first-earned "Badge Earned!" cover as the visible result and drag it away (`MealPlanningManager:194`/`ShoppingListManager:234` → `unlockBadge` → `ContentView:92` fullScreenCover hides the toast on a fresh shard; reviewer finding, verified in code) + SHIP_BAR F6 drops the unenforced "Plan tab 2 taps" claim. UI dispatch 49380703892: all 4 F6 tests pass; only red is shard 3 `testDeletingStoresLeavesNoBlankCell` (Inbox 🐞, pre-existing). Land once that test is fixed (re-dispatch, ff main).
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- 🚧 builder agent 2026-12-14 #31 frame 1 on `agent/showcase-import-frame` (DEBUG `-import-fixture`, `ShowcaseImportFixture.swift`). Launch kit (owner #31): slices 1–3 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5). Next slice: frame 1 import fixture (local HTML, Paste a link → review → saved) in `testZZZZZZShowcaseFrames`, then 13" iPad set; run Screenshots on main to publish `appstore-*`.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
✅ Inbox 🐞 `testGroceriesReachesAtHomeInOneTap` landed (93b7786b, Return timed alone; CI typing backlog). ✅ LazyVGrid item landed (f65841dd). ✅ F6 tap counts landed (fd7fb168). ✅ #31 frame 5 landed (b99aec8b). Own words is done (LAUNCH #1, 05b7e59). Next: Inbox 🐞 `testDeletingStoresLeavesNoBlankCell` (shard 3 red 3/3, blocks UI dispatches), then land `agent/f6-badge-cover`, then #31 frame 1 (import fixture), then Inbox 🐞 CI stale build after a merge. UI-test branches need a dispatched Build & Test (`gh api -X POST repos/AsadK47/RecipeFinder/actions/workflows/build.yml/dispatches -f ref=<branch>`).

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **#31 frame 1** (`agent/showcase-import-frame`): a DEBUG `-import-fixture` fetcher answers any link with a local
  JSON-LD page read by the real parser — the frame can't depend on (or show) someone else's blog; link on
  `example.com` (reserved). Picture = Meat Lasagne's bundled art (`bundled-art:` reference), name "Weeknight Lasagne"
  (no bundled clash → no duplicate alert). Captured last, on a relaunch, and not saved, so frames 2–6 and later runs
  never see it. Rejected: live fetch of a real blog (flaky, someone else's content). **Pre-mortem:** (1) parser misses
  times/yield → banner on frame → `reviewOpensWithoutTheLowConfidenceBanner` + UI assert; (2) picture missing →
  `pictureIsABundledIllustration` + `draft.photo` "Change photo"; (3) fixture reaches release → `#if DEBUG` around the
  enum + factory branch, release path is `RecipeImporter()`.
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
