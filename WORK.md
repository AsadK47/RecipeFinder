# WORK.md — handoff (2026-12-15, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- 🚧 builder agent 2026-12-16 Inbox 🐞 Codify "feels off" F8: `agent/f8-tab-audit` (154b4701) **unmerged — 7 fix attempts (2 runs)**. Discover, Plan, Groceries, Settings audits green (49785044680). Recipes still red: "Text clipped — What would you like to eat? at (69.7, 152, 269.3×181)" **unchanged** after no line cap (c5021528), full-size `minimumScaleFactor(1)` + `.frame(maxWidth: .infinity)` on the placeholder (154b4701) → the flagged element is probably not the placeholder `Text` (its frame would have widened); suspect the `TextField` (its `accessibilityLabel` is the placeholder). The audit now collects every issue and fails once (4f1cf2dc); Recipes test also asserts Filter sits under the search field (AX size took effect). Reviewer + challenger on the whole branch done 2026-12-16 11:00: 3 fixed (one-issue-per-run handler — both; placeholder lower lines not tappable → tap focuses, 134c00ef — challenger, verified; AX-size proof — reviewer), notes: 1.5 s sleep flake debt, value read twice by VoiceOver in SettingsRow (pre-existing), field height jumps on first keystroke at AX sizes. Screenshots 49779105709 green (not yet looked at).
- 🚧 builder agent 2026-12-16 Data safety 4/4 Recently deleted: `agent/recently-deleted-v2` (87767506) **green** (Build & Test 49738663435, 3134 tests; Screenshots 49738669978 `41a-recently-deleted` looked at), 2 reviewers + fixes done. **Ready to land except the guardrail:** website `privacy.html` must mirror app Privacy 7.2/9.1 (Inbox 🔴, website session). When it has: rebase on `origin/main` (docs-only since → no re-run), fast-forward main, tick, Log, CHANGELOG, DECISIONS. Old `agent/recently-deleted` (6dcdf77) superseded — leftover.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- Launch kit (owner #31): slices 1–5 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5, 37413d32 frame 1, 4a926473 13" iPad set via Screenshots `device=ipad` → `ipad-appstore-*`). iPad cooking layout landed f9f444f9, checklist type 10be72a2. Left: owner's look.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Discover feature tile leaves a gap between title and time; Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

## Next action
On `agent/f8-tab-audit`: make the audit line print `elementType` + `detailedDescription` (already in the attachment, not the log) to identify the clipped element; if it is the `TextField`, give it `.lineLimit(1)` + `.accessibilityLabel("Search recipes")`-style short name only after a reviewer agrees, or a documented audit filter for that element (red first). Then look at Screenshots 49779105709 (Recipes/Settings default size unchanged) and land. Still waiting: `agent/recently-deleted-v2` on website privacy.html 7.2/9.1.

## Decisions (why) — active items only; move an entry to `docs/DECISIONS.md` when its item lands
- **F8 tab audit** (2026-12-16): Apple's own `performAccessibilityAudit` (`.hitRegion`, `.textClipped`, `.dynamicType`)
  instead of a hand-written frame walk — same checks as Accessibility Inspector, no thresholds of ours to get wrong.
  XXXL only (clipping is worst there; hit regions don't shrink with text). Contrast skipped as in the existing audits
  (frosted cards). Pre-mortem: (1) audit flags a system control we can't change → fix or a documented filter, red
  first; (2) mid-animation frames read as clipped → 1.5 s settle after the tab tap; (3) only the first screenful is
  audited → later slices scroll / open sheets.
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
