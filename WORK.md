# WORK.md — handoff (2026-12-14, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-14 Inbox 🐞 `testGroceriesReachesAtHomeInOneTap` F3 1.4 s — `agent/groceries-f3-return`: type the name, wait for `Add "Saffron threads"`, time Return alone.
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots hit its 36-min cap twice on 2026-12-10 (48513069516, 48521308047) — consider sharding or a 45-min cap.
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
✅ Inbox 🐞 `testZZCaptureCookbook` landed (d7c21d7d, eager `ColumnsLayout`). Next: Inbox 🐞 `testGroceriesReachesAtHomeInOneTap` F3 1.4 s red (measure app vs CI), then 🐞 other `LazyVGrid`s vs VoiceOver, then "feels off" slice F6 tap counts; then Launch lane (a) *Recipes in our own words*. UI-test branches need a dispatched Build & Test (`gh api -X POST repos/AsadK47/RecipeFinder/actions/workflows/build.yml/dispatches -f ref=<branch>`).

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Groceries F3 1.4 s = CI typing backlog, not the add** (`agent/groceries-f3-return`): in jobs 151575156942,
  151614852501, 151610907394, 151540666195 the first look after `typeText("Saffron threads\n")` took 1.4–2.6 s vs
  ~0.04 s for looks earlier in the test — the app was still handling 16 machine-speed keystrokes (suggestions per key)
  when the clock started. `KitchenShoppingView.add` → `toggleItem` is synchronous, no delay. Fix: type, wait for the
  final `Add "Saffron threads"` row (proves every key was handled), time Return alone; budget stays 1 s. Rejected:
  raising the budget (hides a real regression), changing `assertVisibleChange` (other 5 call sites are single taps).
  **Pre-mortem:** (1) Return alone still >1 s → stays red, then it's the add path (Core Data replace on main) → profile;
  (2) the free-text row's label differs → waitForExistence fails with its own message, checkpoint shows it;
  (3) typing without Return leaves focus such that `\n` goes elsewhere → `.appears` fails within 5 s.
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
