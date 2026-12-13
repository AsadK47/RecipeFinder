# WORK.md — handoff (2026-12-13, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-13 #29 Diet C one-tap common dislikes — `agent/common-dislikes`: main merged in (Diet A `dislikes(in:)` now reads `CommonDislike.rule(for:)`/`line(_:)`, both memoized; `Rule.matches` skips lines holding none of its first words) to cut `foodPreferencesBudget` (failed 400 ms on 49100988127, 49103293024); waiting on Build & Test (attempt 5). Screenshots not looked at yet.
- Data: `agent/recently-deleted` (6dcdf77) green + 3 review rounds — CloudKit Production has model 17 + model 18 `CD_Recipe.CD_deletedAt` (owner 2026-11-25), unblocked; branch is from 15 Nov, rebase on main before landing. If model 18's field differs from `deletedAt` Date on `Recipe`, deploy again.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Plan swipe to match slice 3 (up = tonight): ⏸ Needs owner; branch `agent/plan-deck-tonight` (e45d1ce) unmerged — rework per owner's (a)/(b)/(c); also fix `tonight` fixed at deck open (midnight-open deck plans yesterday).
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots hit its 36-min cap twice on 2026-12-10 (48513069516, 48521308047) — consider sharding or a 45-min cap.
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
✅ owner #28 Diet B landed (builder 2026-12-13, ba68460b). Next: #29 Diet C — follow the ⛔ line above
(green Build & Test on `agent/common-dislikes` → Screenshots look at `49b-food-preferences` → land); then #30 Diet D.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **Common dislikes (#29):** chips save their title into the same `dislikes` array (no new stored field → no
  migration, iCloud/prefs blob unchanged); a typed "mushroom" lights the Mushrooms chip and isn't listed twice. Each
  chip also skips its other names (cilantro, eggplant, Stilton, chillies — Spicy reuses `TasteFingerprint.spicyIngredients`,
  DRY) and leaves in near-misses ("olive oil", "ground coriander", "sweet chilli"), else the Olives chip would hide
  every olive-oil recipe. Spicy also leaves in whole lines the taste profile doesn't count as hot (`notHotLineWords`:
  optional, to serve, garnish, Kashmiri…); near-misses never span a comma (`CommonDislike.clauses`). Accepted: dislikes
  typed before now act like their chip (challenger's port over 332 seed recipes: typed "spicy" 7 → 120 hidden, "olive"
  34 → 0, "coriander" 55 → 61). Rejected: a separate Set<CommonDislike> field (needs decode/migration, two homes for one fact).
  **Pre-mortem:** (1) Olives chip empties Discover via olive oil → `CommonDislikeTests.nearMisses/matcher`; (2) Spicy
  chip does nothing because recipes say "chillies" not "spicy" → `otherNames`; (3) feed rebuild slows with 7 chips ×
  ~25 keywords → `PerformanceBudgetTests.foodPreferencesBudget` now has all 7 (tokens, rules and lines memoized; first-word prefilter). Recipe page (`RecipeDietNotice`) reads the same `dislikes(in:)`, so chips' other names show there too.
- **Plan deck up = tonight (slice 3):** built as "plan this dish for tonight while tonight is open" (pre-mortem and
  tests on the branch's WORK.md). Challenger showed tonight's card deals first, so up is reachable only after *Leave
  tonight open* → parked for the owner rather than landed. Rejected: up *replacing* a planned tonight (drops the cook's
  choice) — a swap that moves the old dish keeps it (option a).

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
