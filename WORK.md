# WORK.md — handoff (2026-12-14, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-14 Inbox 🐞 "feels off" F6 tap counts — `agent/f6-tap-counts`: 4 UI tests in `RecipeFinderHabitLoopUITests` (cook 2, plan 3, groceries 3, import link 3 taps from Recipes).
- 🚧 builder agent 2026-12-14 owner #45 store swipe-delete blank cell — `agent/store-delete-blank-cell` (fix, dispatch 49288121757) + `agent/store-delete-blank-cell-red` (tests only, dispatch 49288016965). Then: reviewer + challenger, Screenshots look, land, close #45.
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- Launch kit (owner #31): slices 1–2 landed (c11be8bb, frames 2/3/4/6). Next slice: frame 1 import fixture + frame 5 cooking timer in `testZZZZZZShowcaseFrames`, then 13" iPad set; run Screenshots on main to publish `appstore-*`.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
✅ Inbox 🐞 `testGroceriesReachesAtHomeInOneTap` landed (93b7786b, Return timed alone; CI typing backlog). ✅ LazyVGrid item landed (f65841dd). Next: land F6 tap counts; then Launch lane (a) *Recipes in our own words*. UI-test branches need a dispatched Build & Test (`gh api -X POST repos/AsadK47/RecipeFinder/actions/workflows/build.yml/dispatches -f ref=<branch>`).

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **#45 store delete blank cell**: Section stays mounted with a "No stores yet" row (owner spec, option 1) + `withAnimation` on delete; `deleteStore` skips the items write when no item carries the store (an @Observable change of 3 props in one call is already one SwiftUI transaction, so "one update" = no needless list write). Rejected: deferring delete until swipe ends (timing hack). **Pre-mortem:** (1) blank cell still there after deleting the last store → UI test `testDeletingStoresLeavesNoBlankCell` checks every cell has a label after each delete; (2) items keep a deleted store tag → `deleteUntagsItems`; (3) empty sheet looks dead → "No stores yet" sits right under the add field (actionable), screenshot check.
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
