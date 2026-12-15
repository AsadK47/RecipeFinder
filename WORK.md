# WORK.md — handoff (2026-12-15, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-15 Inbox 🐞 thousands comma / count before pack size — `agent/thousands-comma` (d7f9327), red `agent/thousands-comma-red` (717a0d6); waiting on Build & Test + 2 reviews.
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- Launch kit (owner #31): slices 1–5 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5, 37413d32 frame 1, 4a926473 13" iPad set via Screenshots `device=ipad` → `ipad-appstore-*`). iPad cooking layout landed f9f444f9, checklist type 10be72a2. Left: owner's look.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
✅ Editor amounts landed (f47c2e5e..cbd00941). Next: new Inbox 🐞 *Typed "1,250 g" saves 1.25 g; "2.4 400g tins" saves 400 g* (test first in `IngredientLineTextTests`), then F10 `Text("\(Int)")` sites (unconfirmed — check iOS locale resolution first), else Inbox 🟡 full screenshot class fails on iPad. BACKLOG.md is over its 160 KB cap: 16 Dec rotation moves the 13 Dec Log lines.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Thousands comma / pack count** (`agent/thousands-comma`): `IngredientLineParser.joiningThousands` — 1–3 digits
  (not 0) + 3-digit comma groups = thousands ("1,250 g" → 1250; corpus has "1,000 grams udon", "1,050 g chicken");
  one group before kg/l/lb stays a decimal comma ("1,500 kg" = 1.5 kg, never 1500 kg at home); "0,250" stays 0.25.
  Rejected: device-locale decimal separator (a pasted UK recipe on a German phone must read the same). "2 400g tins"
  keeps count 2 and "400g tins …" in the name (a container word after the pack size stops the artifact hop);
  rejected multiplying to 800 g like "2 x 400g" — an edited "2.4 400g tins" row would change shape on save.
  **Pre-mortem:** (1) European "1,250 kg" → now 1.25 still (kg rule) — test `thousandsComma`; (2) a real scrape
  artifact "5 900g lamb" stops hopping → kept in `countBeforePackSize`; (3) amount field ignores the unit → row
  cases in `typedThousandsComma`.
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
