# WORK.md — handoff (2026-12-16, builder agent)

Short handoff only: done work lives in BACKLOG Log, `docs/LOG.md` and `docs/DECISIONS.md` (pruned 2026-12-13).

## In progress (open threads only)
- ✅ builder agent 2026-12-19 05:35 Smell (11) leftover kitchen↔recipe UK/US: `agent/kitchen-match-uk-us` **landed** 8ac966fb (BACKLOG Log). Leftovers `-red`, `-red2`.
- ✅ builder agent 2026-12-19 04:35 Smell (11) Groceries add check: `agent/strict-food-key` **landed** f7670b50 (BACKLOG Log). Leftover branches: `agent/strict-food-key-red`, `agent/kitchen-add-same-food(-red)`, `agent/same-food-key(-red)`, `agent/same-food-key-add(-red)`.
- ✅ builder agent 2026-12-19 01:00 CI: `agent/ci-paths-ignore-sim-labels` **landed** b0047560 (BACKLOG Log).
- ✅ builder agent 2026-12-19 00:25 CI: `agent/ci-quiet-calaccessd` **landed** fc87477d (BACKLOG Log): calaccessd, syncdefaultsd, homed, routined booted out; green 50415041187. Host settle still hits its 300 s cap (load 27) — next CI read: main's next Build & Test `slow` annotations for the next hot daemon; intelligencetasksd crash loop still unchecked.
- ✅ builder agent 2026-12-18 23:40: recovery extract **landed** f25df0ab (BACKLOG Log). CI lane evidence: att 1 (job 155510717533) Test cut with `calaccessd` 287–291 % at load 244–324, widgets already stripped — quiet calaccessd next (calendar daemon; may need its launchd label booted out).
- ✅ builder agent 2026-12-18 22:20: `agent/ci-no-widgets` **landed** 835bfa8a (BACKLOG Log): widgets stripped before boot; Test step load 16–37 vs 418–443. Next CI check: main's next Build & Test should log "Widgets stripped: 7" and stay green; if host stalls return, read the top samples for the next culprit (cloudd/assetsd were absent too).
- CI lane — new runner image ✅ landed d4f15ed7..a49e0bb8 (green 50001850498): main seeds the booted simulator per Xcode/runtime/device; uncached devices boot after Build. Watch: next main run on an Xcode 27C47 runner should log "Seed booted simulator" + "Cache saved with key: simulator-27C47-…"; then 27C47 jobs restore it. Prepare hangs ✅ landed 99a87f5c..849b4c22 (green 49941361030). Left: Screenshots' own boot/build steps (screenshots.yml) get within.sh too; read the stage times (`simctl boot:` / `Simulator launchd:` / `bootstatus:` / `Build:`) on the next hung run — launchd wait was 138–183 s on 2 green runs.
- ✅ F8 tab audit **landed** on main at fc727429 (16:2x, green 49831460779 at 1e5fae8d, same code as `agent/f8-tab-audit-2` cfebab60). Parallel run on `agent/f8-tab-audit-2`: nothing left to do — don't fast-forward it (would diverge); leftover branch.
- 🚧 builder agent 2026-12-16 Data safety 4/4 Recently deleted: `agent/recently-deleted-v2` (87767506) **green** (Build & Test 49738663435, 3134 tests; Screenshots 49738669978 `41a-recently-deleted` looked at), 2 reviewers + fixes done. **Ready to land except the guardrail:** website `privacy.html` must mirror app Privacy 7.2/9.1 (Inbox 🔴, website session). When it has: rebase on `origin/main` (docs-only since → no re-run), fast-forward main, tick, Log, CHANGELOG, DECISIONS. Old `agent/recently-deleted` (6dcdf77) superseded — leftover.
- Inbox 🟡 Reset store copies: ⏸ Needs owner (data-loss risk on `.corrupt-*`); branch `agent/reset-store-copies` (87f5737) unmerged, Decisions on that branch's WORK.md — rework per owner's answer.
- Design: slices (5) Expiry `agent/design-expiry` and (7) Recipes `agent/design-recipes` belong to their own sessions.
- Launch kit (owner #31): slices 1–5 landed (c11be8bb frames 2/3/4/6, b99aec8b frame 5, 37413d32 frame 1, 4a926473 13" iPad set via Screenshots `device=ipad` → `ipad-appstore-*`). iPad cooking layout landed f9f444f9, checklist type 10be72a2. Left: owner's look.
- CI lane (owner TOP): f343fa5 + d775cf6 landed (cached booted simulator, UI shards, coverage.yml); jobs 7:40–10. Next: sample the test host during the ~60s XCTest stall (`xcrun simctl spawn $SIM spindump`) on `agent/ci-10min`, then 3 consecutive pushes ≤10 min → tick. Build & Test cap 30 min (86bbeb8); Screenshots Capture cap now 45 min, job 65 (c11be8bb).
- Docs refresh: only (5b) left — website session adds `behind-the-build.html` with markers and runs `tools/website-behind-the-build.py` weekly; then tick.
- Website session: `privacy.html` mirrors app Privacy 4.2/4.3 food preferences + Settings paths (Inbox 🔴).
- Small open notes: Tester feedback 1 slice 5 is the Cook lane's; top Smell (times → Int minutes) waits on Needs owner.
- Leftover `agent/*` branches (87 on 2026-12-13, `git ls-remote --heads origin 'agent/*'`): merged ones auto-clean daily; `*-red`, drafts and cherry-picked ones need a hand delete (Inbox 🧹; proxy refuses remote deletes).

- 12:30 (other builder run): rerun-failed of 50035151097 → shards 1+4 green, 2+3 cancelled at cap on 27C47 with "Unable to find a device … 60A4A74A" after a 230 s cold launchd (20 min inside `-enumerate-tests`); unit job cancelled again. Dispatched main Build & Test **50049835144** (12:12) to seed the 27C47 simulator — check its step "Save booted simulator" first; if the runner was 27B52, nothing seeded.

- ✅ builder agent 2026-12-17 13:55 CI: Xcode RC symlink fix a5d53ab1 + unit Test step cap 12 min eb7a9015 on main (BACKLOG Log). Both greens ran on old image 20261123 — new-image (20261216) behaviour with 27B52 not yet seen.

- 13:35 builder run: CI lane + Swipes (2) are live in another session (`agent/ci-test-step-cap` 7b79671e pushed 13:33, run 50064947562; Swipes dispatch 50058751300 in progress) — left to it. Nav bar 36 pt 🟡 moved to Needs owner (device check). Nothing else on the launch path is unblocked: Launch kit = owner's look, Recently deleted = website privacy.html, breakfasts = owner Mac art.

- ✅ (landed 303d1666, image-keyed cache) builder agent 2026-12-17 15:40 CI root cause (evidence): runner image 20261216 (Xcode 27B52, same build as old image 20261123) restores the old image's `deriveddata-…-27B52-a5d53ab1` → full rebuild (243 SwiftCompile + 240 SDK pcm vs 27 on old image) with the cached sim booted → Build cut at 900 s (50077727494 unit; 50077576274 shards 1/2/4 + unit). main 50068348573 on the new image cold-built fine (no sim running) but `Save build cache` failed: `hashFiles('DerivedData/**') couldn't finish within 120 seconds` → no new-image cache ever saved. Fix `agent/ci-cache-save-check` 0b969dce (shell `-d DerivedData/Build/Products` check). After it lands, main's next push must log "Cache saved with key: deriveddata-…"; if mixed images keep thrashing, add `$ImageVersion` to the key. Also `agent/ci-ui-step-cap` d963971a (UI step cap 20, job 45; unit run 50077727494 red only from the Build cut above) — re-run after the cache fix. Swipes (2) ba72af83: groceries swipe ✅ (50077576274 shard 3); cookbook swipe still unrun (shards 1/2/4 died in prepare).

- 🚧 builder agent 2026-12-17 17:35 CI: main f21149d1 Build & Test 50108926745 ✅ logged "Cache saved with key: deriveddata-test-macOS-27B52-20261216.0451.1-f21149d1…", but its unit Test step ❌ timed out at 12 min with no output after "Resolve Package Graph" (17:16:21 → 17:28:24). On branch eba39068 (50104225935), the same step resolved packages in 10 s and passed 3127 tests. Fix `agent/ci-test-no-resolve` 51d3ce55: `$NO_RESOLVE` (`-disableAutomaticPackageResolution -skipPackageUpdates -onlyUsePackageVersionsFromResolvedFile -skipPackagePluginValidation -skipMacroValidation`) on all 3 `test-without-building` calls in build.yml. Not yet verified, see Next action.

- builder agent 2026-12-17 18:40: SIM_KEY+image 65fd0f55 **reverted** 8d147b77 — premise disproved: eba39068 (50104225935) passed on image 20261216 with the old image's cached sim; 50128039373 hit device-not-found on an uncached boot. Lane handed to the 19:35 session (0bb30f0f).

- 🚧 builder agent 2026-12-17 19:35: 50128039373 (65fd0f55, no sim cache) evidence: Build 61 s, then after the uncached boot (launchd 192 s) the whole host crawled — xcodebuild took 3m11s to print its command line, "Resolve Package Graph" 6 min despite `$NO_RESOLVE`, then "Unable to find a device" (default 30 s destination timeout), post-job `git config` 20 s each. Green 50104225935 on the same image also ran Swift Testing tests at ~205 s each. 1b41d1de (other run, `-destination-timeout 300`) run 50133350617: prepare still running 28+ min (step cap 22 not firing → runner wedged). Pushed 0bb30f0f: within.sh prints the top-8 CPU processes every 60 s, unit Test xcodebuild wrapped in within.sh 660 — to name the process that pegs the host. **Proof (0bb30f0f, run 50140367523, job 154614424956):** cached sim booted in 238 s, then Build ran 900 s and was cut; load average 223→295 on the 3-CPU runner the whole time; top CPU every minute = 5–7 processes under `iOS_24A434/…/iOS 27.0.simruntime/RuntimeRoot/{usr/libexec,System,Applications}` at 30–84 % each, plus ReportCrashService 5.6 % + aslmanager 6.3 % (crash loop?). xcodebuild itself never in the top 7. Names were cut by the path; 32bd38e8 prints basenames + newest 5 `~/Library/Logs/DiagnosticReports`. 32bd38e8 run 50147579054 (job 154636395877): prepare hit its 22-min step cap at 20:37, then "Keep logs" upload ran 8 min into the 30-min job cap → cancelled, log 404, no artifact. Evidence still owed.

- ✅ builder agent 2026-12-17 21:45: `agent/ci-test-no-resolve` **landed** 13c9f695 (green 50160797002 at 364980a7, same tree): Build 57 s, unit tests green, job 17m32s. "Host settle" hit its 300 s cap at load 42 — the wait costs 5 min; check main's run (Seed/Save steps unchanged path: SIM_READY now set after build) and whether tests stay green with SETTLE_LIMIT lower.

- ✅ builder agent 2026-12-17 23:05: `agent/ci-keep-logs-first` **landed** 1b733342 (green 50173134253); `agent/ci-save-cap` superseded (leftover).

- (done) builder agent 2026-12-17 22:30: main bda3d96c Build & Test 50164383480 ❌: prepare ✅ 11m41s, unit Test hit its 12-min step cap (21:53→22:06), then "Save build cache" hung 19 min to the 40-min job cap → cancelled, log 404. Branch run of the same tree (50160797002) was green → host variance, cause unknown. Pushed `agent/ci-save-cap` effca95b: both main cache saves get timeout-minutes 6 + continue-on-error so the log survives (main-only steps; branch CI only proves the YAML runs).

- builder agent 2026-12-17 22:35 (parallel to the `agent/ci-save-cap` session): pushed `agent/ci-keep-logs-first` 149690ac (base bda3d96c) — moves "Keep logs if it fails" to right after Test (worst case prepare 22 + Test 12 + upload 3 = 37 min < main's 40 cap; with effca95b's caps alone 22+12+6+6 = 46 > 40, log still losable), skips Save build cache when Test failed, and adds `.github/scripts/test_workflow_step_caps.py` (every upload/cache save capped; failure upload before any cache save — red on bda3d96c, green after). After effca95b lands: rebase this onto main, keep the move + test + skip, drop the duplicate caps, push, green → land.

- ✅ builder agent 2026-12-17 23:45: Inbox capabilities pipefail landed b609670e (CI lane left to the `agent/ci-quiet-labels` session, pushed 23:30).

- ✅ builder agent 2026-12-18 00:30: `agent/ci-quiet-labels` landed 5ce1aaf1 (BACKLOG Log): sim services booted out by real label; main 50177552765 had sat at load 390–460 with jetpackassetd/promotedcontentd/maild/spotlightknowledged.updater busy.

- ✅ builder agent 2026-12-18 01:50: `agent/ci-ui-keep-logs` **landed** 38109ff2 (BACKLOG Log): UI step cap 20, UI job 48, unit job 40 on branches; `agent/ci-ui-step-cap` superseded (leftover).

- ✅ builder agent 2026-12-18 04:35: `agent/ci-stage-marks` **landed** 29343abd (BACKLOG Log): prepare stage notices + within.sh half-limit warning survive a lost log; 11 more sim services quieted. One green sample (50222187797); Host settle still capped at 300 s (load 162).

- ✅ builder agent 2026-12-18 09:40: `agent/ci-select-xcode-mark` **landed** 6aaf2949 (BACKLOG Log). On the next prepare hang read the annotations: no "Select Xcode started" = no shell ran in prepare (runner wedged → nothing in-workflow fixes it; consider lower job caps/auto re-run); "started" without "done" = select-xcode hung. UI 1/4 of 50249498351 was a budget cut, not a hang (tests 12–121 s at load 127–342, 20-min UI step cap).

- ✅ builder agent 2026-12-18 15:35 Kaizen (b) aisle snapshot **landed** 5e1d2d87 (BACKLOG Log). Kaizen (a)–(d) are all done; CI host stalls (SpringBoard / WidgetRenderer_Default / cloudd at 73–97 %, load 361) cut 2 of 4 unit runs today → CI lane.

- builder agent 2026-12-18 20:35: Inbox 🟡 photos in external storage is live in the 19:35 session (`agent/external-photo-storage` 75be7057, Build & Test 50373842611 attempt 2 re-run 20:24; `-red` 86f946c5 red 50375484669) — left to it. main 5e1d2d87 Build & Test 50376144527 ❌ = host stall only (code tree = green `agent/kaizen-aisle-snapshot-v2` 5a847247 run 50372968192, WORK.md differs): Test cut at 660 s, load 418–443 for 10 min, top every minute SpringBoard 72–87 % + WidgetRenderer_Default 48–90 % + cloudd 37–59 % + runningboardd + assetsd; launchd stage topped by home-screen widget extensions (PhotosReliveWidget, GeneralMapsWidget, CalendarWidgetExtension, AccessibilityControlsExtension 96.8 %); intelligencetasksd crash-looped 3× (job 155415575342). CI lane next experiment: stop SpringBoard rendering home-screen widgets on the cached device (empty the home-screen widget layout before caching) rather than adding more launchd labels — widget renderers have no launchd label. TestFlight 50376145426 uploaded the build but "Set What to Test" failed on a github.com checkout network error → rerun-failed-jobs 20:4x.

- ✅ builder agent 2026-12-18 21:55: photos in external storage **landed** e0ac3ceb (BACKLOG Log).
- ✅ builder agent 2026-12-18 19:15: recovery keeps sync **landed** 49701b1f (BACKLOG Log).
- ✅ builder agent 2026-12-18 18:00: Kaizen (d) slice 3 recovery matrix landed dc3401a8 (BACKLOG Log); Kaizen (d) done.

- ✅ builder agent 2026-12-18 17:00: Kaizen (d) slice 2 committed v17 store landed (BACKLOG Log).

## Next action
**Done 2026-12-19 06:30:** kitchen↔recipe UK/US fold landed 8ac966fb. Next: (11) last leftovers — ShelfLife.swift:174 third UK/US map → `FoodsList.synonyms`, and the 🟡 plan-match looseness (kitchen "Sea salt and vinegar crisps" → salt at home: `sameFoodKey` whole-word fallback), own branch, test first; launch lane still blocked (website privacy.html, owner's look, owner Mac art).
**Done 2026-12-19 05:50:** strict food key landed f7670b50. Next: (11) leftover — Kitchen Quick add + `KitchenInventoryManager.addItem` match by `nameKey` while Groceries' At home guard uses `strictFoodKey` (KitchenQuickAddSheet.swift:9; toggle must remove by the same key), own branch, test first; else 🟡 drop `sameFoodKey`'s whole-word fallback (sea salt crisps at home → salt counted at home), per BACKLOG Smells (11).
**Done 2026-12-19 03:55:** Smell (11) add check parked (design wrong, see BACKLOG Smells (11)). Next: strict same-food key (nameKey → synonyms + catalogue plurals, no `normalize`) for `GroceriesMode.contains`, `GrocerySuggestions` and `ShoppingListManager.addItem` merge, on a fresh `agent/strict-food-key` from main, tests first incl. Dark/Light soy sauce, Salt/crisps, Salmon/smoked salmon fillet, Flour/00 flour apart.
**Done 2026-12-19 02:00:** Smell (11) landed 39af5fc3. Next: confirm red run 50426461583 failed on the new tests; then (11) leftovers — UseSoon.swift:47 + GroceriesMode.swift:65 use `sameFoodKey`, own branch, test first; launch lane still blocked (website privacy.html, owner's look, owner Mac art).
**Done 2026-12-19 01:00:** Inbox 🟡 sim-labels.sh paths-ignore landed b0047560 (green 50419431549). No red run since fc87477d to read intelligencetasksd from. Next: launch lane still blocked (website privacy.html, owner's look, owner Mac art) → on the next red/cancelled Build & Test read its annotations for intelligencetasksd / the next hot daemon; else the top Smell per BACKLOG.
**Done 2026-12-19 00:25:** CI quiet list +4 landed fc87477d. Next: launch lane still blocked (Recently deleted → website privacy.html; Launch kit → owner's look; breakfasts → owner Mac art) → CI lane: check intelligencetasksd's crash loop on the next red run (`gh api …/check-runs/<job>/annotations`), else the next Smell / Queue item per BACKLOG.
**Done 2026-12-18 23:40:** recovery extract landed f25df0ab. Next: CI lane — boot out `calaccessd` on the simulator (topped Test at 287–291 %, job 155510717533) and check intelligencetasksd's crash loop; else the next Smell / Queue item per BACKLOG.
**Done 2026-12-18 22:20:** CI widget strip landed 835bfa8a. Next: (smell, reviewer 2) PersistenceController.swift 317 lines → extract recovery into `PersistenceController+Recovery.swift` (photo-storage lane has landed, so no conflict now).
**Done 2026-12-18 21:55:** photos in external storage landed e0ac3ceb (BACKLOG Log). Next: (smell, reviewer 2) PersistenceController.swift is 318 lines > ~300 — extract recovery (`attemptStoreRecovery`/`openFreshStore`) + `StoreOpenFallback` into `PersistenceController+Recovery.swift`. CI: 2 of 3 attempts at 50373842611 wedged in prepare (41-min cap, no annotations = no shell ran) → CI lane.

**Done 2026-12-18 19:55:** Kaizen (b) corpus snapshot landed 5e1d2d87 — Kaizen (a)–(d) before-launch set complete. Next unchanged (below).
**Done 2026-12-18 19:15:** recovery keeps sync landed 49701b1f. Next: Inbox 🟡 photos in external storage. Then (smell, reviewer 2) PersistenceController.swift is 317 lines > ~300 — extract recovery (`attemptStoreRecovery`/`openFreshStore`) + `StoreOpenFallback` into `PersistenceController+Recovery.swift`.

**Done 2026-12-18 18:00:** Kaizen (d) slice 3 landed. Next: recovery-after-sync fix (challenger premortem) — sync on × unlocked × corrupt store: `retryWithoutSync` clears the mirror before `attemptStoreRecovery`'s fresh store opens, so the fresh library pulls nothing from iCloud until relaunch; put the iCloud options back before the fresh open (PersistenceController.swift `retryWithoutSync` / `attemptStoreRecovery`, own branch, 2 reviewers, test in `StoreRecoveryMatrixTests`). Then Inbox 🟡 photos in external storage.

**Done 2026-12-18 17:00:** Kaizen (d) slice 2 landed. Next: Kaizen (d) slice 3 — recovery matrix (sync on/off × account yes/no × locked × corrupt) never leaves the library empty; then Inbox 🟡 photos in external storage.

**Done 2026-12-18 14:30:** Kaizen (d) slice 1 backup golden landed (BACKLOG Log). Next: Kaizen (d) slice 2 — a committed RecipeModel 17 SQLite store (Fixtures) opens with the current model and keeps every row; then slice 3 the recovery matrix. CI hosts still stall (load 405–423: WidgetRenderer_Default, cloudd, PosterBoard, financed, securityd, ind + intelligencetasksd crashes, job 155139049018) — quiet those in the CI lane.

**Done 2026-12-18 10:55:** Kaizen (c) churn alarm landed 8d8afe06 (BACKLOG Log). Next unblocked launch-lane item: Kaizen (d) data contracts (backup → restore golden round trip first); (b) is the `agent/kaizen-aisle-snapshot` session's.

**Done 2026-12-18 09:10:** Swipes (2) landed 41b91ccb (test-only; BACKLOG Log) — Swipes item ticked and archived. Dispatch 50257267545 unit Test hit its 12-min cap again and shard 2 its UI cap (0 failures) → evidence for the CI lane.

**Done 2026-12-18 07:30:** badge-waits-for-sheets landed b4424c4d (UI 4/4 green incl. shard 2, dispatch 50243664366) — shard-2 "hanging test" theory answered: it was `testEmptyGroceriesOffersAddItems` failing.

**Newest (builder 2026-12-18 06:05):** read the next red/cancelled job's `stop simulator` before/after notices (`gh api …/check-runs/<job>/annotations`) to confirm the kill frees the host; quiet MercuryPosterExtension / WidgetRenderer_Default / SpringBoard-driven poster+widget rendering if they top unit Test again.

**Also (builder 2026-12-18 01:55, evidence):** UI shard 2/4 is red/cancelled in 6 of 6 UI runs since 2026-12-17 11:38 (50035151097, 50049835144, 50058751300, 50077576274, 50183730999, 50193994082) while 1/3/4 each pass — suspect a hanging test in shard 2, not only the host. Shard 2 (16 tests, reconstructed from source via shard-ui-tests.py) holds `testSharedFileSurvivesClosingTheAppDuringOnboarding` (terminate/relaunch ×3) and `testCaptureNotificationSettings` (springboard alert) — run each alone via a dispatch input passed as `-only-testing:`.

**First:** the wedged host — annotations now land (29343abd): on the next red/cancelled run read `gh api repos/AsadK47/RecipeFinder/check-runs/<job>/annotations` for the last prepare stage + `slow` warnings, and quiet whatever sim daemon tops them (whack-a-mole so far: locationd, then axassetsd). Old text: Two jobs on 2026-12-18 hung past every step cap with logs lost: main 50192088242 (prepare 45 min, cap 22 never fired) and UI shard 2 of dispatch 50193994082 (log upload + post-checkout hung past the 48-min job cap). Branch unit runs settle at load 54 after 302 s (cap hit), so first read the next main run's "Quieting:"/"Host settle:" lines; if a run wedges again, the only surviving evidence is the step timeline (`gh api …/jobs`). Idea to test: a background `within.sh`-style watchdog started in prepare that prints load + busiest processes every 60 s via `::notice::` annotations (annotations survive a lost log). Still waiting: `agent/recently-deleted-v2` on website privacy.html 7.2/9.1.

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
