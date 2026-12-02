# Challenges — the devil's advocate

Written by the **daily challenger** scheduled task (owner 2026-11-11: "challenge aggressively and frequently"),
which assumes every change and rule is wrong until the evidence says otherwise, and by the per-item challenge pass
(BACKLOG step 6d). Its job is to argue *against* how this
project works, not to review code line by line: CLAUDE.md rules, BACKLOG priorities and guardrails, WORK.md +
`docs/DECISIONS.md` Decisions, architecture, CI, test quality ("would this test fail if the feature broke?"), UX assumptions and
anything that looks outdated. Every run it asks, of what changed and of the wider app:
- **Break it** — what if I did this? (hostile/odd input, offline, killed mid-save, huge data, accessibility extremes)
- **Attack it** — does this guard against injection? (web pages, pasted/OCR text, shared files and zips, deep links,
  WKWebView, prompt injection into the on-device model)
- **Simplify it** — what is the simplest version? Are we making it too complex? Why can't it be simpler?
- **Delete it** — what happens if we simply remove this entirely? Who would notice?
- **Tests** — would this test fail if the feature broke?

Each challenge must carry evidence (file:line, a run, a screenshot, a measured number,
or a current Apple/Swift doc) — opinion alone isn't a challenge.

The owner answers each one: **Accept** (it becomes a BACKLOG item or a rule change), **Reject** (with one line why —
the challenger must not raise it again unless the evidence changes) or **Later**.

Format, newest first:

```
## YYYY-MM-DD
- ⚔️ [Break|Attack|Simplify|Delete|Tests|…] <what we assume> — <why it may be wrong, with evidence> — <alternative> — cost if we're wrong: <…>
  → Owner: Accept / Reject (<why>) / Later
```

## Playbook — established methods, not ad-hoc questions

Pick the methods that fit what's being challenged; every run covers at least **1, 2, one of 3–5, 6 and 7**.

1. **Key Assumptions Check** (CIA *Tradecraft Primer*; Red Team Handbook). List the assumptions the change or rule
   rests on; rate each *solid / caveated / unsupported*; challenge the unsupported ones with evidence.
2. **Premortem** (Gary Klein; Red Team Handbook). "It's three months later and this failed for a real cook — why?"
   Write the top causes and whether any test, screenshot or check would have caught them.
3. **Threat model — Shostack's four questions** (What are we working on? What can go wrong? What are we going to do
   about it? Did we do a good job?) with **STRIDE** at each trust boundary: Spoofing, Tampering, Repudiation,
   Information disclosure, Denial of service, Elevation of privilege. Boundaries here: web pages/JSON-LD, pasted and
   OCR text, shared files and zips, deep links, share extension + App Group, WKWebView, backups, on-device model.
4. **OWASP MASVS v2.1** (with the MASTG test guide) — the mobile app checklist, by category: STORAGE, CRYPTO, AUTH,
   NETWORK, PLATFORM, CODE, RESILIENCE, PRIVACY. Ask which controls a change touches and whether they still hold.
5. **OWASP Top 10 for LLM Applications** (2026 edition; prompt injection is #1) for anything using the on-device
   model. Assume instructions can be bypassed: model output is untrusted data, never an action; check what a
   hostile recipe page or caption could make it produce.
6. **Break it — Heuristic Test Strategy Model, SFDIPOT** (James Bach): vary **S**tructure, **F**unction, **D**ata
   (empty, huge, odd units, emoji/RTL, duplicates), **I**nterfaces (share sheet, files, clipboard, deep links),
   **P**latform (iOS versions, Apple Intelligence on/off, low storage), **O**perations (how cooks really use it —
   offline, interrupted, VoiceOver, largest text) and **T**ime (timezones, midnight, killed mid-save, two at once).
7. **Simplify it / Delete it** — YAGNI and KISS, checked against **Chesterton's fence**: before recommending removal,
   say why the thing exists (git log/blame); then ask what problem it solves, for whom, how often, what the smallest
   design is, and what is lost if it's deleted outright.
8. **Would the tests notice?** — a mutation-testing mindset: name a one-line bug in the code under test and say
   whether any test would fail. If none would, that's a finding.

<!-- challenger adds new entries at the top, right below this line -->

## 2026-12-02 (daily challenger — zero lane commits in 3 days, private-host check is literal-only, unbounded image fetch, front tab untested; methods 1, 2, 4, 6, 7, 8 + strategy)
- ⚔️ [Strategy] The build pipeline has stalled while the launch clock runs — `git log --since="3 days ago"` on main is only docs(challenges) ×2 and docs(digest) ×1; the last feat/fix/test commit is 11-29 (4f9c49f), the TestFlight workflow's newest run is still 4f9c49f red (46311345720), `agent/recently-deleted` is still 50 commits behind main (`git rev-list --count origin/agent/recently-deleted..origin/main`) and own-words still sits at 52/332. LAUNCH.md freezes features 14 Dec = 12 days; must-ship #1 (cooking flow) and #2 (own words, a legal blocker) got nothing since the vision reset — Alternative: find out why no lane ran (loop off? waiting on owner answers?) and restart with own-words batch 3 + recently-deleted rebase only; if lanes are paused on purpose, move the 18 Dec submit date now, not on 14 Dec — cost if we're wrong: the owner believes the loop is working while 12 launch days burn.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [MASVS-NETWORK] "Private hosts are blocked for web pictures" holds only for dotted-quad literals — `RemoteRecipeImage.isPrivateHost` (RemoteRecipeImage.swift:36-47) returns false unless the host splits into exactly four decimal octets, so `https://2130706433/x.jpg` (= 127.0.0.1 via getaddrinfo), `https://0x7f.0.0.1/`, `https://127.1/` and any name that resolves to 10.x/192.168.x (`192.168.0.1.nip.io`) pass `downloadableURL`; and no redirect delegate exists (`grep -rn willPerformHTTPRedirection RecipeFinder/` → 0), so a public https picture can 302 to `http://192.168.0.1/…` as well. Path: hostile recipe page's og:image → import saves it as `imageName` → `keepWebPictures` fetches it unprompted on the next launch/save (RecipeStore+RemoteImages.swift:10-25) → blind GET to the cook's router/NAS. Response must decode as an image to be kept, so it's blind-GET only, but GET-with-side-effects on LAN admin UIs exists. Tests: none cover non-dotted forms or redirects (`grep -n "2130706433\|redirect" RecipeFinderTests/*Remote*` → empty); mutation: delete the `(192, 168)` case — only the dotted-quad test fails, the real bypass classes were never tested. MASTG-style: network trust boundary — Alternative: block by resolved address (`NWPathMonitor` is not enough; resolve and check, or use a `URLSessionTaskDelegate` that rejects any redirect to a non-https/private target and a `host` that parses as IPv4 under `inet_aton` rules) — cost if we're wrong: a recipe link can poke the cook's home network.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Break] One slow picture server freezes every later picture download — `URLSessionRemoteImageFetcher.fetchImageData` (RemoteImageFetcher.swift:35-57) has `timeoutInterval: 30` only, which bounds the gap between packets; HTMLFetcher's own comment (HTMLFetcher.swift:19) says exactly why that is not a whole-fetch limit and adds one, the image fetcher never got it. Downloads are one chain (`previous?.value` then a `for` loop, RecipeStore+RemoteImages.swift:19-24), each reference tried once per launch (`attemptedPictures`), so a host that drips a byte every 25 s holds the chain until the app is killed and no later import's picture is kept offline — breaking PRODUCT principle 5 for the pictures. Also `for try await byte in bytes { data.append(byte) }` is a per-byte loop over up to `RemoteRecipeImage.maxBytes`; the file is 32% covered (coverage.txt) — Alternative: reuse HTMLFetcher's capped reader and total timeout; test with a fake that never finishes — cost if we're wrong: imported recipes lose their offline picture for the session, silently (failure is only logged).
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Tests] The front tab has no unit safety net — `Views/Main/DiscoverView.swift` is 0% in the nightly coverage (339 lines, the first screen a cook sees; 11-29's reset moved the feed, the Tonight line, food-preference chip and first-visit card into it). Mutation: delete `.onChange(of: foodPreferences.preferences) { … updateFeed() }` (DiscoverView.swift:67-69) — changing preferences would stop re-narrowing the feed and nothing but a screenshot run would show it (UI tests are `RecipeFinderScreenshotTests` + sheet presentation; neither asserts the chip or the filtered feed). The 11-30 blank-feed/Recently-cooked bypass entries have no owner answer, so the same file is still unguarded and unfixed — Alternative: move `updateFeed`'s decisions (empty pool, chip text, recently-cooked filtering) into the already-tested `DiscoveryFeedModel` and test them there; one UI test: set "Without nuts" → chip visible, a nut recipe absent — cost if we're wrong: the Discover regression ships to TestFlight with green CI.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Rules] The owner queue is growing faster than it is answered — 60 unanswered in BACKLOG "Needs owner" at the start of this run, `grep -c '^  → Owner: Accept / Reject' docs/CHALLENGES.md` = 58 before today's five (53 on 11-30 morning), no owner answer committed since 11-25 and PRODUCT.md "Reversible decisions proceed on the recommended default after 72 hours" is not being applied (the 11-29 and 11-30 entries are past 72 h). The challenger is now adding to a list nobody reads — Alternative: at 72 h an unanswered reversible challenge becomes Later automatically with a Log line, and the digest shows only the five that are irreversible/legal/money (e.g. the 11-30 website privacy lag, the allergen-in-the-deck bug) — cost if we're wrong: the one entry that mattered is entry 59 of 63.
  → Owner: Accept / Reject (why) / Later

## 2026-12-01 (daily challenger — TestFlight notes red 10 pushes, docs outrun features, WORK.md bloat, hourly poll; methods 1, 2, 6, 7, 8 + strategy)
- ⚔️ [CI] "The 409 fix landed, TestFlight notes are fixed" is wrong — the TestFlight workflow has failed on every push since 11-29 05:11 (10 in a row: 46228042005 … 46311345720; last green 46219373290), *including 5 after the fix* (91e270e2 → 4f9c49f6). Run 46311345720 trace: `set_whats_new.py:34 patch(locs)` → `:29 call_fn("PATCH", …betaBuildLocalizations/{id})` → `HTTPError: HTTP Error 409` — the 409 is now on the PATCH itself, a path the fix assumed safe; "Archive & upload" succeeds, so every build since 288 ships to testers with no "What to Test". The Log line (BACKLOG.md:1077) is deductive only and the tests (`test_set_whats_new.py:17,75`) fake a 409 on POST and never on PATCH — they'd pass whatever Apple does — Alternative: read Apple's 409 body (the run log prints none), PATCH-conflict → treat as non-fatal (`continue-on-error` on the notes step, a warning, not a red pipeline), and add a PATCH-409 test; don't mark ✅ without a green run id — cost if we're wrong: testers get blank notes, and a permanently red workflow trains everyone to ignore a red TestFlight, hiding a real upload failure.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Strategy] The build is drifting from the launch list — last 7 days on main: 20 `docs`, 13 `test`, 9 `fix`, 6 `feat`, 2 `perf` (`git log --since="7 days ago"`); launch must-ship #1 *Cooking flow* has one commit in 14 days (3ff6c193, a test seed), #3 *Recently deleted* is still `agent/recently-deleted` 50 commits behind main (schema unblocked 11-25), own-words still 52/332 (last 11-28). Freeze is 14 Dec — 13 days — and the hours went to food-preference perf micro-optimisation (e754e493, 2d5bf0aa) and three privacy edits in one day. Loop step served by today's work: Find only; Cook (the north-star measure) got nothing — Alternative: until 14 Dec, lanes take only LAUNCH.md 1–3 and docs commits are batched into the daily one — cost if we're wrong: launch on 4 Jan with the cooking flow half-built and the legal-blocker recipes still the original text.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Rules] WORK.md is not a short handoff — 199 lines, header says "2026-11-28" but "In progress" still carries 11-15…11-21 entries (Smells batches A–E, Tester feedback 1, Docs refresh 5a, My Cookbook; `grep -c "2026-11-1"` finds 6 dated lines) that CLAUDE.md says move to `docs/DECISIONS.md` once landed. A cold session reads 199 lines to find a 2-line state; the freshest line (vision reset) is item 1 only by luck. Mutation: nothing checks the length — Alternative: a script test in the Script tests workflow that fails WORK.md > 80 lines or any ✅ entry older than 3 days — cost if we're wrong: the next agent resumes from a stale ✅ and repeats or reverts work.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Simplify] An hourly poll for TestFlight feedback — `testflight-feedback.yml:9` `cron: '17 * * * *'` = 24 runs/day, all green and (by the run list for 11-30) producing nothing the owner acts on within the hour; it is 24 of the last 30 workflow runs, burying Build & Test and TestFlight in the Actions list (the TestFlight red above sat among them). Chesterton: it exists so tester screenshots become GitHub issues quickly — Alternative: every 6 h, or run it at the end of the daily agent loop — cost if we're wrong: feedback issues arrive hours later; saves ~20 runner starts/day.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Premortem] "Three months later a cook got a wrong allergen result and the app said it had checked": nothing in the tests ties the *bundled library* to the allergen lists — yesterday's entry stands, and the PlanDeck path is still unfiltered (`MealPlanningView+Actions.swift:148`), so the deck, not Discover, is where the cook decides. No owner answer to either since 11-30; if the answer is Later, say so loudly — Alternative: the one-test sweep from yesterday plus the deck filter — cost if we're wrong: a health-claim bug in a special-category feature that launches 4 Jan.
  → Owner: Accept / Reject (why) / Later

## 2026-11-30 (daily challenger — food preferences only reach Discover, blank feed, website privacy lag, launch lanes starved again; methods 1, 2, 6, 7, 8 + strategy)
- ⚔️ [Break] Food preferences are a promise the app only keeps on one screen — `FoodPreferenceMatcher` is called from exactly one place (`DiscoveryFeedModel.swift:32`; `grep -rn FoodPreferenceMatcher RecipeFinder/` finds no other caller), so "Plan my week" (`PlanDeck`, `MealPlanningView+Actions.swift:148`), the Plan picker, Recipes search, the Tonight line and Shop all ignore "Without: nuts". Traced: avoid Peanuts → Discover hides satay → tap Plan › Plan my week → the deck deals satay. The card says "Recipes that list these are left out of Discover" (FoodPreferencesView.swift:34), but a cook who set an allergen reads it as "the app knows", and the deck is the loop's *Decide* step — Alternative: pass the same preferences into `PlanDeck`'s pool (one filter, same matcher) or word the setting as Discover-only on every surface that shows the chip; either way add a test that the deck never deals a recipe `fits` rejects — cost if we're wrong: an allergic household plans and shops a dish the app "knew" to avoid.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Break] The Recently cooked row bypasses the filter and a strict filter leaves a blank feed — `DiscoverView.updateFeed` builds `recentlyCooked = DiscoveryPool.recentlyCooked(recipes)` from the unfiltered library (DiscoverView.swift:~142) and renders it right under the "Without: nuts" chip (:79-95); and the empty state is only `recipeStore.recipes.isEmpty` (:33), so vegan + gluten-free + dairy-free on a small library (the matcher also drops any recipe with no ingredients, FoodPreferenceMatcher.swift:~83) gives `feed.chapters == []`: a chip and nothing else. PRODUCT principle 4 (never empty). No test covers either (`grep chapters.isEmpty` finds only the pager's own reload). — Alternative: filter the row with `fits`; when the pool is empty show "Nothing fits these yet — Show everything" with the chip's ✕ as the one button — cost if we're wrong: first impression of the new Discover for the cooks who most need it is a blank screen.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Legal] Website privacy.html lags the app by two clauses the owner's own rule says to fix at once — `privacy.html` (Last updated 28 November 2026) has no food preferences in §4 (the app's 4.2 lists them as health information) and §10 relies on legitimate interests only, while the app's 10.1 now names explicit consent (Art 9(2)(a)) for beta screenshots (commits 4f9c49f, 9b181993); the website's §4 also says Reset clears "your preferences" without the food-preferences list. WORK.md:2 lists it as "Open", unclaimed for ~a day while the policy was edited three times in one day — Alternative: land the website mirror this run's batch and make `tools/website-*` check the two policies' headings/dates like `website-behind-the-build.py --check` — cost if we're wrong: two documents give different answers on special-category data (CLAUDE.md: contradicting docs are fixed as soon as found).
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Strategy] The launch must-ship list is starved for a third day — `docs/LAUNCH.md:10-11` freezes features on 14 Dec; own-words is still 52/332 (last lane commit 981d2db, 11-28; `git log --since="3 days ago"` has zero own-words commits), `agent/recently-deleted` is still the 15 Nov tip and 50 commits behind main (`git rev-list --count origin/agent/recently-deleted..origin/main`), while 11-29 shipped four vision-reset slices plus ~20 privacy/perf/review commits for food preferences. BACKLOG.md:146 says lanes take only LAUNCH items until the freeze; the owner's "do it asap" for the reset overrides it for the reset, not for what's left after it. 280 batches-of-25 = 12 more days with the freeze 14 days out and no slack — Alternative: own-words batch 3 and the recently-deleted rebase are the only lane work until both land; stop Discover tuning (the Plan deck / preferences items above are bug fixes, fine) — cost if we're wrong: launch ships with 280 un-rewritten recipes (the legal blocker) or the 4 Jan date moves.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Tests] Allergen word lists are hand-curated and the tests can't say what they miss — `FoodAllergenWords.rules` (FoodPreferenceMatcher.swift:~170-340) has no gluten word for tempura, croquette, meatball, sandwich, spring roll, fish finger or schnitzel, no milk word for skyr or latte (grep for each returns 0). Each is caught only when the ingredient list also names the flour, crumb or milk, so a title-only or terse line ("Fish fingers", "Skyr") passes the filter. Mutation: delete `"breadcrumb"` from the gluten list — a test naming it fails, but nothing asserts coverage over the bundled library. — Alternative: a unit test that runs every bundled recipe through each allergen and compares to a small hand-labelled table of 30 known dishes (recall, not just precision), failing when a labelled-gluten dish passes — cost if we're wrong: a false "fits" on a mis-listed line, in an app whose copy says "Always check labels".
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Rules] The owner queue count is stale again — BACKLOG "Needs owner" said 33 unanswered, `grep -c '^  → Owner: Accept / Reject' docs/CHALLENGES.md` gave 47 before today's six (53 now). The 11-29 item passes added another ~20 in one day while 11-25's batch (all 254 answered) shows the owner does answer in sessions, not in a trickle — Alternative: the weekly digest takes the top five by cost, the rest auto-Later after 72 h per PRODUCT.md "Reversible decisions proceed on the recommended default" — cost if we're wrong: the queue becomes unreadable and real owner calls (Tonight Plan, fractions model 19) sit under cosmetic ones.
  → Owner: Accept / Reject (why) / Later

## 2026-11-29 (item pass: vision reset lane (B) food preferences — fixed: milk missed after nut/coconut words on chocolate/custard/cheesecake, missing gluten/egg/seafood words, whole-line "gluten free" claim, perf test skipped the diet path, one unknown value dropped every choice, "Vegetarian, Vegan" chip (reviewer); untrue "Stays on your iPhone" (iPad), "Tell us", diet line read as a promise, dislike ✕ under 44 pt, card on every visit, filled card button, absolute "not sent to anyone" policy line (challenger); "preferences" said twice in 4.3, screenshot advice (legal 2); not fixed below)
- ⚔️ [Legal] 10.1 names legitimate interests for beta feedback — a TestFlight screenshot of the Food preferences screen would carry health data (special category, UK GDPR Art 9), which needs an Art 9 condition too — legal 2 proposes adding "where a screenshot you choose to send shows health information… the Developer relies on your explicit choice to send it" to 10.1; 4.2 now advises keeping them out of view — cost if we're wrong: a policy gap on special-category data.
  → Owner: Accept / Reject / Later (needs owner + ideally solicitor wording)
- ⚔️ [Simplify] Household size left out of Food preferences though the vision lists it — nothing sizes recipes yet, so collecting it is data held for nothing (Art 5(1)(c)) and its "why it helps" line would be untrue — add it with default servings (recipe opens at that many) — cost if we're wrong: one more question later.
  → Owner: Accept / Reject / Later
- ⚔️ [Perf] `DietaryInference.withoutAnimalsNamingProducts` compiles two regexes per line per call; the vegetarian/pescatarian path runs it for every recipe on each feed rebuild — `foodPreferencesBudget` (400 ms, 3 sets × 350 recipes) now guards it; precompile the regexes if the budget tightens — cost: slower Discover rebuilds on big libraries.
  → Owner: Later
- ⚔️ [Process] Privacy 4.2/4.3 describe a screen nobody can reach until lane (A)'s Discover + You sheet land — `agent/vision-prefs` must land in the same batch as the wiring (WORK.md In progress), and website privacy.html must mirror 4.2/4.3 then.
  → Owner: Accept

## 2026-11-29 (item pass: "8 cloves" parse — not fixed)
- A line that is a measure alone ("200 g", "225g/8oz", "1 can (400g)") now saves as an ingredient named "g" / "can" with no unit, and two such rows merge into one on the shopping list (reviewer + challenger). Kept: before, the row was dropped without a word; now it shows and can be edited. Revisit if testers report "g" rows.

## 2026-11-29 (item pass: vision reset (D) use-by from FoodKeeper — fixed: fresh "Tuna" took the 18-month packet and "Fresh pasta" dry pasta's 2 years (both; fresh aisles skip shelf-stable entries, whole name tried first, packet/pouch = canned), Frozen aisle got fridge figures (both), counter "2 hours" became 0 days (reviewer), "dishes" skip dropped Radishes (reviewer), form/colour/fat words hid the food — garlic cloves, coriander leaves, red pepper, full fat milk (both), mozzarella on the shredded figure (challenger), staples showed "about 10 years" and Use soon items repeated on their rows (both; row label only 4–60 days), per-row inventory scan in body (both; one grouped pass), row not one VoiceOver element (reviewer), credit shown with no guess + clumsy explainer + "Use today (about)" (challenger), egg/provenance citations overstated (reviewer), StillGotCheck table not injectable (reviewer); not fixed below)
- ⚔️ [Vision] Chicken and mince keep 1 day (FoodKeeper 1–2, cautious end from purchase); UK packs often give 3–6, so they reach Use soon on day 0 and ask "still good?" from day 2 unless the cook sets the pack date (challenger 9) — cost: the most common perishables nag every shop. Options: keep; use FoodKeeper's top end for fresh meat/poultry; or a UK +N override (needs a source)
  → Owner: Accept / Reject / Later
- ⚔️ [Vision] Unmatched food still gets its aisle's typical figure (lower quartile for chilled aisles, median for cupboard), which PRODUCT's "nothing matched → no date" doesn't promise (challenger 6; the lane brief asked for the ~20-row fallback) — options: keep (cautious, documented), chilled aisles only, or none
  → Owner: Accept / Reject / Later
- ⚔️ [Break] Eggs: 21 days from put-away can pass the box's best-before (≤28 days from laying, shop eggs often have 14–21 left) (reviewer 7) — best-before is quality, not safety; the set pack date wins. Shorter (14) has no source
  → Owner: Accept / Reject / Later
- ⚔️ [Break] Inconsistent cuts and juices, none dangerous: bacon 7 vs smoked bacon 3, sausages 1 vs pork sausages 3, "ham" 7 (fresh raw ham) vs sliced 3, lime juice 360 (bottled) vs lemon juice 6, orange/apple juice 2/6 (fresh-squeezed, UK cartons last longer), bread rolls 14 vs bread 3, prosciutto 60, chorizo 1 (FoodKeeper "fresh"; UK chorizo is usually cured) — fold into a UK alias pass with a ~50-name UK test table
  → Owner: Accept / Reject / Later
- ⚔️ [Simplify] Row labels are still worked out in `body` (one grouped pass, not per row) rather than cached in `@State` on data change; "now" doesn't tick at midnight (same as Use soon's existing labels)
  → Owner: Accept / Reject / Later
- ⚔️ [Break] Staples now carry long estimates internally: past a year Use soon asks "still good?" about rice/spices, and Still got can ask about them (old code never did) — rare, and arguably right
  → Owner: Accept / Reject / Later

## 2026-11-29 (item pass: vision reset lane A, tabs — fixed: a file/timer/error raised while You is up was dropped → `presentAfterYou` (reviewer), "View all badges" pushed Badges during the sheet's slide-in → `YouView(startsOnBadges:)` (reviewer), dead badge wait after opening You in the cookbook shot, avatar comment, rule 4/9 wording (challenger); not fixed below)
- **Badge reveal waits for You to close** (`ContentView` `youBusy`). A badge earned cooking from You's cookbook shows
  once You closes. Accepted for now (same pattern as the "+" sheet); a cover from inside You would show it at once.
- **Badges said twice on You** — `CookingStory` badge moments plus the Badges row "N earned"; meals/streak in the header
  and as story milestones (`CookingStory.swift:70,98,124`). Me-era design, unchanged here; Screen rule 4.
- **Recently cooked row opens Discover** (`DiscoverView` scroll), overlapping You's My Cookbook (rule 4). Kept: it
  moved with the feed as-is; candidate to fold into "Cook it again".
- **Tonight's Cook is a compact filled button** (`DiscoverTonightLine`); rule 2 pairs filled with large. Kept: it is
  Discover's one filled control and a slim line can't hold a large one — rule 2 may want a "slim line" exception.
- **Avatar shows chef-type colours on every tab** before a photo (`ChefAvatar` hero colours; rule 7). Needs an accent
  variant with `onAccent` text checked under Increase Contrast.
- **Taste card on You isn't in PRODUCT.md's You list** — owner call: keep as part of cooking history, or drop.
- **`propagateRecurring(toWeekStarting:)` gets today, not the week start** (`DiscoverView.refreshTonight`, carried
  over from TodayView) — may copy weekly meals into the next few days early; Plan lane to confirm.
- **`me.*` ids and 34-me-* shot names** kept on purpose (stable ids for UI tests); rename in one sweep if wanted.
- **"Add a Recipe" title case** in `ImportView` (pre-existing; UI tests match it). → fixed on landing: "Add a recipe", tests updated.

## 2026-11-29 (daily challenger — launch lanes vs. design polish, TestFlight What-to-Test red, swipe-dismiss on Cancel editors, Title Case scan gap, owner-queue count; methods 1, 2, 6, 7, 8 + strategy)
- ⚔️ [Strategy] Launch lane (a) *Recipes in our own words* stalled at 52/332 (15.7%, 280 left) with 15 days to the 14 Dec freeze: the last lane commits are 7ba1220..981d2db on 11-28; since then the log shows batch 3 as "Next" in WORK.md yet the 11-29 commits are design pass (12 of 59 commits since 11-26 say "design"), shop amounts, Plan rollover and editor round-trip (3 red Build & Test runs 46225983516, 46227344388, 46225682039). 280/25 = 12 batches → one a day with zero slack, and a day already passed with none. Repeat of 11-27/11-28 with worse numbers — Alternative: schedule batch 3 before any other item today and put a burn-down (n/332, date) in WORK.md line 1 — cost if we're wrong: launch ships with the legal blocker open or the freeze slips.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Strategy] Must-ship #3 *Recently deleted* is "built and green" yet `origin/agent/recently-deleted` still has its 15 Nov tip (6dcdf77) and is not an ancestor of main; schema was deployed 25 Nov (LAUNCH.md owner tasks). Main has 59 commits the branch lacks (`git rev-list --count origin/agent/recently-deleted..origin/main`), so every day adds rebase risk on the Core Data/model-18 path (guardrail area) while polish lands first. Data safety is the Roadmap's "Now" (PRODUCT.md:43). — Alternative: rebase and land it this week, before the next design slice — cost if we're wrong: a mis-tap deletes a recipe permanently in a launch build whose pitch is "remember".
  → Owner: Accept / Reject (why) / Later
- ⚔️ [CI] Main's TestFlight run 288 (46228042005, push 53d1009f) is red: the build archived and uploaded, then job "Set What to Test" failed with `HTTP Error 409: Conflict` (job 141239402096) — testers got build 288 with no notes. `set_whats_new.py:48-55` does GET localizations → POST if none (a non-atomic check; Apple auto-creating the locale while the build processes makes the POST a duplicate), and `asc.py:59` lets `urlopen` raise without reading the error body, so the log can't say which call or why. Runs 281–287 were green, so this is new, not chronic — Alternative: on 409 re-GET and PATCH, and print the response body on any HTTPError — cost if we're wrong: the notes step flakes again and a tester never sees "what changed".
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Break] The design pass made Cancel/✕ the only exit of 9 editor sheets (`sheetCancelButton()` in UseBySheet, CollectionFormSheets, RecipeSelectionSheet, ShopIngredientsSheet, RecipeFileImportSheet, AmountEstimateReviewSheet, RecipeRefreshSheet, PhotoImportSheet, AddRecipeImportFlow) but `interactiveDismissDisabled` appears only twice in the app (OnboardingView:34, RecipeWizardView:165 with `hasUnsavedChanges`). Traced: type into a collection name or use-by date, swipe the sheet down → dismissed, input gone, no prompt — the swipe is a second, silent "discard" beside the visible Cancel (PRODUCT.md principle 2 says gestures are bonuses, not the only path to data loss). Nothing tests it (SFDIPOT: Operations). — Alternative: the Wizard's `hasUnsavedChanges` pattern + confirmation on the editors with free text — cost if we're wrong: a cook retypes a collection or review; low severity, high annoyance.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Tests] Rule 9 (sentence case) is declared "app-wide" in the Log, but `ScreenRulesTests.sentenceCasePaths` (ScreenRulesTests.swift:15-19) scans Settings, Profile, Kitchen and three single files. Mutation: Title Case literals sit unscanned in Recipes today — RecipeEmptyStateView.swift:19 "No Recipes Found", RecipeFileImportSheet.swift:26 `sheetScaffold("Shared Recipe")`, AmountEstimateReviewSheet.swift:36 "Estimate Amounts", RecipeDeleteConfirmationSheet.swift:81 "Remove Recipe", BasicInfoStepView.swift:25 "Prep Time" — and no test fails. The rule and the claim outrun the check; each new screen pass re-does this by hand (00ba1064 fixed 5 such by eye). — Alternative: scan all of `Views/` + `Components/` with the allow-lists already there, and fix what it finds in one slice (belongs to design (7) Recipes) — cost if we're wrong: the next feature reintroduces Title Case and a design pass is spent on it again.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Rules] The owner queue is under-counted: BACKLOG "Needs owner" says 14 unanswered challenges, `grep -c '^  → Owner: Accept / Reject' docs/CHALLENGES.md` gives 27 before today's six (33 now). The weekly CEO digest reads that number (BACKLOG.md:94-98), and the 72 h default only helps if the owner sees the real size. Also open: the Inbox 🐞 for sync-on recovery (RecipeStore.swift:357 `!(isSyncing ?? persistence.isSyncing)`; BACKLOG.md:956, filed 11-28) is still unlanded two days on while shop-amount and rollover items went first. — Alternative: have the count line computed by a Script test, and take the 🐞 with the data-loss shape (empty library) before cosmetic 🐞s — cost if we're wrong: the owner thinks the queue is half its size; a cook with sync on and no iCloud sees an empty app.
  → Owner: Accept / Reject (why) / Later


## 2026-11-29 (item pass: vision reset (C) Plan calendar — fixed: this week's past days fold into one line (challenger, rule 5), same dish again rewrote the plan behind "Already planned" (both), Week ⇄ Month lost the picked day (reviewer), picked day gone stale after midnight (reviewer), weekly dinner ahead missing from the toast (both), Add sheet's ⇄ for a replace (challenger), picker title (challenger), Add another meal forced a meal type (challenger), Month re-read the plans ~90× a draw (reviewer), leftover Undo note over the new toasts (reviewer), UI move-before-open on a Sunday (reviewer), Undo not checked in UI (challenger), shot numbers 65–69 → 70–74 (challenger), year-turn / clock-change / canMove tests (reviewer); not fixed below)
- ⚔️ [Break] Month copies weekly dinners into every week it shows (up to 12 months on), moving the series' newest copy — which carries the reminder — far ahead; Week stepping already did this a week at a time — fix: copy only up to the furthest week the cook actually plans in, or only within 14 days in Month (`MealPlanningView+Calendar.propagateShownWeeks`)
  → Owner: Accept / Reject / Later
- ⚔️ [Assumption] On a Sunday this week has one night left: "Plan my week" deals one card and, once planned, "Get groceries" opens a list built from seven nights that are mostly next week's — option: from Sunday, treat this week + next as "this week" for the main action (`PlanWeek.action`)
  → Owner: Accept / Reject / Later
- ⚔️ [Simplify] The day section under Week/Month (`PlannedMealsSection`) still says "Dinner · Evening", uses "Dec 1, 2026" (other dates read "Tue 1 Dec") and a red trash beside a drag handle — next design slice: title it with the day, drop the slot time, take-off in ⋯ like the week rows (rules 4, 7, 9)
  → Owner: Accept / Reject / Later
- ⚔️ [Would the tests notice] `testZZZPlanMyWeek` takes the first planned dinner for Move to…; a weekly dinner (no Move to…) planned by an earlier test on the shard would fail it — pick the first whose ⋯ offers Move to… if it ever flakes
  → Owner: Accept / Reject / Later
- ⚔️ [Owner taste] Recipe page button "Plan" (three equal secondaries fit) vs the spec's "Add to plan" (needs its own row or drops Made it from the row); VoiceOver already says "Add to plan"
  → Owner: Accept / Reject / Later
- ⚔️ [Owner taste] Month has no filled button ("a look, not a plan") vs "Plan my week" for the picked week; and the picker's Recent also appears inside All recipes (simple) vs leaving them out of All (says it once, list looks incomplete)
  → Owner: Accept / Reject / Later

## 2026-11-29 (item pass: design pass (8) Settings + app-wide — fixed: Add to groceries had no Cancel (cancel button outside the scaffold, reviewer), ✕ beside + on Add to collection (both), colour scan skipped every `AppTheme` line (reviewer), always-true tap-size test (reviewer), Import › From another app lost its filled button (challenger), missed title case + "Save to My Recipes" (challenger), README "Data Management" (challenger); not fixed below)
- ⚔️ [Break] The recipe-section editor (wizard › tap a section) went from Done to ✕; edits apply as you type, so nothing is lost, but ✕ on an editor can read as "discard" — cost: a cook re-types; if a device test shows doubt, add "Done" for save-as-you-go editors to rule 9
  → Owner: Accept / Reject / Later
- ⚔️ [Break] Show less now sits under the full shelf; collapsing removes the rows above it, so the cook can be left scrolled past the card — cost: one scroll up; fix with a ScrollViewReader on collapse if it shows on device
  → Owner: Accept / Reject / Later
- ⚔️ [Would the tests notice] `ScreenRulesTests` misses a close button drawn with a bare `xmark` and another label (FullScreenPhotoViewer's "Close photo" over photos is one, arguably fine), multi-line strings, and ⓧ in an allow-listed file — tighten to an `Image(systemName: "xmark")` scan with a named allow-list next time a close style drifts
  → Owner: Accept / Reject / Later
- ⚔️ [Break] Compact pills are now ≥ 32 pt (were ~28) with a 6 pt tap outset: neighbours 8 pt apart (Pantry answers, draft add buttons) overlap their tap areas by 4 pt (pre-existing), and Import's compact Continue is a little taller than Paste beside it — cost: rare mis-tap; look at shots 13/47
  → Owner: Accept / Reject / Later
- ⚔️ [Assumption] Privacy Policy §4.3/5.1/7.1/9 still name "Data Management" / "Recipe Search" — case only, nothing untrue; align with the next legal edit (two reviewers + website privacy.html)
  → Owner: Accept / Reject / Later

## 2026-11-29 (item pass: Plan rollover decision → MealPlanCalendar — fixed: rollover fixture's firstWeekday pinned (reviewer + challenger), Rollover comment named a non-existent minute timer)
- ⚔️ [Data] `rollOverToToday` now reads the view's `mealCalendar` (a `Calendar.current` copy taken when the view was made) for both branches; the old `else if` read `Calendar.current` live — after a time-zone change while Plan stays alive, a day boundary only the live calendar sees no longer refreshes weeks until the next appear — not fixed: the old code already mixed calendars (`showWeek`/`showNights` still read `Calendar.current`); rare and self-heals on next appear.
- ⚔️ [Tests] Swapping the view's `.moveTo`/`.refreshWeeks` handlers or dropping `lastToday = now` (MealPlanningView.swift:194-203) fails no test — view glue, same gap as before the refactor; the decision itself is now pinned.

## 2026-11-28 (item pass: design pass (5) Expiry — fixed: same-name drops deleted tracked rows (both), Still have kept a stale set date + reminder (both), hidden stale rows (reviewer), sample match by name+unit only (both), "about" copy (both), name tap < 44 pt (both), sheet Save in the bar (reviewer), untested drop paths (challenger); not fixed below)
- ⚔️ [Break] At home and To buy ask about one item — an estimated perishable past its date gets At home's "still good?" and, if next week's plan needs it, To buy's "Still got the …?" (StillGotCheck.swift:69, same `days > keeps`), and the answers differ (+2 days vs put away today) — give the question one home — cost if we're wrong: two prompts for one fact (Screen rule 4)
  → Owner: Accept / Reject / Later
- ⚔️ [Break] An iCloud merge can leave two date rows for one name (`setRow` takes the first; Today/reminders read both) — rare (edits on two devices); the next set collapses them — cost: a stray reminder
  → Owner: Accept / Reject / Later
- ⚔️ [Break] Use soon labels use `Date()` at render and don't refresh at midnight; dates are local midnights, so a west-bound flight can shift one by a day — cost: a label a day off until the next redraw
  → Owner: Accept / Reject / Later
- ⚔️ [Simplify] Estimates don't feed Today's Use it up or the 18:00 reminder (by design, so one shop doesn't take over Today); a cook may expect a nudge for an undated perishable — cost: a missed use-up; revisit with a real-device week
  → Owner: Accept / Reject / Later
- ⚔️ [Simplify] Used it and Bin it both remove (kept as words and a future waste-count hook); StillGotCheck normalises names with `IngredientNormalizer`, use-by with `nameKey` ("Tomatoes" vs "tomato") — fold into the Inbox dup sweep (6) two at-home models
  → Owner: Accept / Reject / Later

## 2026-11-28 (builder — own words batch 2 challenge pass, not fixed)
- ⚔️ [Taste] Harissa Fish Pie, Chicken Chow Mein, Rice Noodle Rolls, Air Fryer Doughnuts and Aloo Gosht keep the source's sentence order with synonyms swapped; 0 shared 7-word runs, 19 stock 6-word phrases. The gate can't measure structure. — Alternative: a human (or second-model) read of each batch against the source before the 14 Dec freeze, reordering where it reads like a paraphrase — cost if we're wrong: a rights holder sees their method reworded rather than rewritten.
  → Owner: Accept / Reject (why) / Later

## 2026-11-28 (builder — own words batch 1 challenge pass, not fixed)
- ⚔️ [Taste] Rewritten methods give Celsius only where the source was US Fahrenheit (Chilli Chicken 160-175°C, Dan Dan 160°C, Fish Curry 63°C core); conversions verified, but US cooks lose the °F figure. — Alternative: "160°C (325°F)" in the step — cost if we're wrong: an American tester reads a thermometer in °F and converts by hand.
  → Owner: Accept / Reject (why) / Later

## 2026-11-28 (daily challenger — sync-on recovery, timer churn continued, lane (a) at zero, WORK.md drift; methods 1, 2, 3 (DoS/Tampering on the store), 6, 7, 8 + strategy)
- ⚔️ [Break] The 11-27 recovery fix leaves the empty library for any cook whose sync is "on" but has no iCloud to refill from: `seedIfNeeded` skips re-seeding when `persistence.isSyncing` (RecipeStore.swift:351), and `isSyncing` only means "the store opened with `cloudKitContainerOptions`" (PersistenceController.swift:41-43), not "signed in / has data". `hasICloudAccount()` (CloudSyncStore.swift:23) is a separate async check nobody consults here. Traced: sync wanted (default for existing syncers, SyncPreference.swift:25) + signed out of iCloud, or offline/new device with an empty private DB → store corrupts → recovery → fresh file ID → flags kept true (sync branch) → nothing seeded → empty Recipes/Today/Plan, principle 4 broken again. Would the tests notice? Tests pin sync-on = no reseed with a stub `isSyncing: true`; none covers "sync on, no account" — flipping the guard to `false` fails only the one test that asserts the opposite. — Alternative: when sync is on, seed after a short wait only if the store is still empty and `hasICloudAccount() != true` — cost if we're wrong: the exact cook the fix was for (corrupt store, no iCloud) still sees an empty app.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Strategy] The 11-27 "freeze the timer regex" challenge (unanswered) was followed by more of the same: 16 of the last 50 commits (3 days) are timer/number-word/dash/fraction work (006e7ab4, 791d7a6c, 2940b73f, a44107d8, 8a40350a, 8de94230 …), and WORK.md:74 queues yet another (`CookingPlan.swift:89` tens number words) behind it. The same 3 days contain 0 commits advancing lane (a) *Recipes in our own words* (only vegan/vegetarian note fixes in `RecipeSeed`: 8b7db065, 49889566) — the legal blocker with feature freeze on 14 Dec (16 days). Refinement: the agents are consuming review findings they generate themselves (each fix spawns a challenger "kept/Inbox 🐞" line, see 2026-11-28 item passes) — a self-feeding loop that never reaches the end of the Inbox, so the "else" lane never runs. — Alternative: cap Inbox 🐞 items from agent review (not tester/owner) at one per day, or pull lane (a) ahead of them; dated target "50 recipes rewritten by 5 Dec" — cost if we're wrong: launch ships copied method text or slips past 18 Dec review submission.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Rules] WORK.md is not a "short handoff" any more and contradicts itself: 165 lines, line 5 says "Cook: slice 1 landed. Next slice: cooking mode one step per screen…" while a later bullet says "Cooking flow done (c1cafb8)"; line 4 says `agent/recently-deleted` is "unblocked; rebase before landing" while LAUNCH.md says it "lands once the owner deploys the CloudKit schema" (done 2026-11-25) and 25 `origin/agent/*` branches (many `-red`, from 15–26 Nov) sit unmerged. The Session start checklist makes the first step "read WORK.md and resume from Next action" — a fresh agent resumes stale work. Premortem: next session "continues" the Cook lane slice that already landed. — Alternative: cut WORK.md to the live lanes (≤40 lines), move everything ✅ to docs/DECISIONS.md, add a CI check that WORK.md ≤ 60 lines — cost if we're wrong: a future session redoes or reverts landed work.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Strategy] `recently-deleted` (LAUNCH must-ship #3, schema deployed 25 Nov, "green + 3 review rounds") is still on a 15-Nov branch while must-ship #1 (Cooking flow) is listed "next slice" in WORK.md — LAUNCH.md says "in order", but the log for 25–28 Nov shows neither landed and the work went to timers, privacy wording and seed notes. Data safety is the Roadmap's "Now" (PRODUCT.md): a cook can lose a recipe to a mis-tap today. — Alternative: rebase and land recently-deleted this week (owner answered the schema step) before any more polish — cost if we're wrong: launch without undo-for-delete in a recipe app whose pitch is "remember".
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Tests] Seed note tests were added the same day as the fixes they pin (075708fe after 8b7db065; d13c03de before) and use "names every non-vegan ingredient" as the check — a substring/word-list oracle (Inbox 🟡 `veganClaimHolds` already notes "eggplant"/"peanut butter" false hits). Mutation: delete "oyster sauce" from a vegetarian note's ingredient list in `recipes_seed.json` → the check passes if the word list also loses it; it tests the list against itself. — Alternative: derive the oracle from ingredient names in the seed plus a small fixed allergen/meat vocabulary maintained separately, fail on any ingredient matching vocabulary but absent from the note — cost if we're wrong: a dietary claim ("vegan swap") wrong for an allergic cook, the highest-liability copy in the app.
  → Owner: Accept / Reject (why) / Later

## 2026-11-27 (daily challenger — own-words lane rate, step-timer churn, seed flags vs a recovered store, number words; methods 1, 2, 3 (Tampering/DoS on the store), 6, 7 + strategy)
- ⚔️ [Strategy] Launch lane (a) *Recipes in our own words* is still the legal blocker with 17 days to the 14 Dec freeze and no rate: `recipes_seed.json` holds 332 recipes, the only rewrite commit in the history is 513679a8 (2 recipes, forced by a rename), BACKLOG.md:224 is still `[ ]`, and WORK.md:74 sets it as the fallback "else" after every Inbox 🐞 — so it loses to any bug the agents file themselves. Repeat of the 2026-11-26 lane challenge; evidence changed for the worse (nothing landed since). — Alternative: make (a) the lane's first item, not its fallback, with a number (e.g. 25 recipes per batch, 332/25 ≈ 14 batches → start today), and drop the lane's "🐞 any time" clause for agent-found, non-user-reported bugs — cost if we're wrong: launch ships with copied method text or slips.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Strategy] Six commits in two days on one regex (`CookingPlan.timerRegex`: word/fraction/range → ordinals → slash fractions → "and a half" → number words, f976eaa1, f61ba526, d233e9f0 and the three before) are polishing phrases the app's own data never uses: `recipes_seed.json` has 1 "and a half" in 332 recipes' steps and 0 number-word durations. The regex is now a 3-line lookbehind/lookahead (CookingPlan.swift:87-98) whose own comment guards "fifteen and a half hours" — a case no cook has reported. No loop step is served by it that a 🐞 from a real tester wouldn't; it is invented edge-case work during a freeze lane. — Alternative: freeze the regex; store an explicit `timerSeconds` per bundled step where the recipe has one, and let imports fall back to the digits-only rule — cost if we're wrong: one more day of regex fixes instead of lane (a).
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Break] After a store recovery the library stays empty: `attemptStoreRecovery` moves the unreadable store aside and opens a fresh one (PersistenceController.swift:209-246), but the seed gates live in UserDefaults — `seedRecipesLoaded` / `bundledRecipesSeeded_v1` (RecipeStore.swift:337-343) — and are never cleared or tied to `storeFileID` (grep: only RecipeStore.swift touches them, no test). Traced: corrupt store → recovery → fresh empty store, flags still true → `seedIfNeeded` returns nil → Recipes/Today/Plan empty for good (breaks PRODUCT.md principle 4 "never empty"; looks like total data loss). Also hits reinstall-with-restored-defaults. — Alternative: store the `storeFileID` the seeds went into next to the flags and re-seed when it differs, with a recovery test — cost if we're wrong: the one cook whose store corrupts loses the library and the starters, exactly when trust matters most.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Break] Number words stop at twelve (CookingPlan.swift:87-88): "ten minutes" and "twelve minutes" get a timer, "fifteen minutes", "twenty minutes", "thirty minutes", "forty-five minutes" — the commonest spelled-out durations in imported recipe text — get none, and nothing says so. The same comment block defends "fifteen and a half hours" yet "fifteen" isn't a number word. Not seen in the seed (0 hits), so it only bites imports. — Alternative: add 13–20, 30, 40, 45, 60 or drop the number-word feature (see the Strategy entry) — cost if we're wrong: an imported "simmer twenty minutes" has no timer button and the cook uses their phone's.
  → Owner: Accept / Reject (why) / Later

## 2026-11-28 (item pass: seconds-first step timer — fixed: seconds→minutes range and storage notes taking over (both), "ahead"/"Alternatively"/"approx." (re-review))
- Not fixed — stop words are checked across the whole gap, so "Whisk 30 seconds before adding the eggs. Bake 25 minutes." stays 1 (as on main); "simmer until ready, about 10 minutes" stays 1 ("ready"). Conservative by design: a missed timer is a tap away, a wrong one misleads.
- Not fixed — the word lists are heuristics; each new phrasing is another edit (see the [Strategy] timer-regex freeze, still unanswered).

## 2026-11-28 (item pass: dash before a fraction glyph — fixed: em dash "1—½" still a range (both), glyph list copied a third time (challenger) → shared `NumberText.joiningDashedFractions` + set-equality test)
- ⚔️ [Data] Spaced "1 - ½ cup" still reads as the range → ½ — kept: timers treat a spaced dash as punctuation ("gas mark 4 - 25 minutes"), and joining it is a reading choice; rare at line start.
- ⚔️ [Data] "1-½-inch piece ginger" leaves the name "-inch piece ginger"; "100-½ g" → ½ via the scrape-artifact rule — both pre-existing, unchanged by this item.

## 2026-11-28 (item pass: tens number-word step timers — fixed: "a hundred and twenty minutes" → 20 (both reviewers), "forty–five" en/em dash → 40 (both), "twenty\nOne hour later" joined across a line break → 1260, "fourty-five" → 5 (challenger))
- ⚔️ [Break] A seconds amount first hides the real timer: "Whisk for twenty seconds, then simmer for 10 minutes" → none, "thirty seconds…" → 1 — pre-existing for digits ("30 seconds" → 1), now reaches word amounts → Inbox 🐞.
- ⚔️ [Data] "Cook for twenty one minute bursts" → 21 (may mean 20 one-minute bursts) — kept: rare, and "twenty one minutes" is the likelier reading.

## 2026-11-26 (item pass: Inbox 🐞 step timer phrases — fixed: "a second bowl" hid the real timer, spaced dash read as a range, "2 1/2 hours" → 2 h)
- ⚔️ [Break] Lower bound on wide ranges: "simmer 1-3 hours" → 60, "prove 30–60 minutes" → 30 — owner's rule (2026-11-25): a check-early timer; don't flip it to the upper bound.
- ⚔️ [Break] Seconds ranges round to nothing: "beat 20–30 seconds" → no timer (was 1 min) — accepted: a one-minute timer for 20 s was wrong too.
- ⚔️ [Break] Trailing "and a half" is dropped: "an hour and a half" → 60, "1 and a half hours" → none — errs short like the lower bound; add when a cook asks.
- ⚔️ [Break] A spaced dash is punctuation, so "simmer 10 - 15 mins" → 15 (upper) — accepted to keep "gas mark 4 - 25 minutes" → 25; unspaced "10-15" → 10.

## 2026-11-26 (item pass: Inbox 🐞 Import resource limits slice 2 — fixed: offline placeholder could block a thread forever → 30 s cancel; copy assumed iCloud → reworded)
- ⚔️ [Break] The coordinator downloads the whole file before the 5 MB cap applies (RecipeFileExporter.swift `readCapped`), so a huge shared file costs that much data and storage — a `fileSizeKey` pre-check before coordinating would refuse it first; not fixed: a placeholder's size needs `ubiquitousItem` keys and the file is one the cook chose to open — cost if wrong: one large download.
- ⚔️ [Break] `fileOpenTask?.cancel()` (ContentView.swift:85) doesn't reach the `Task.detached` read, so a second tap waits behind the first for up to 30 s — not fixed: the 30 s give-up bounds it; an async `coordinate(with:queue:)` + cancellation handler would remove it.
- ⚔️ [Tests] The held-write test would hang (not fail) if `cancel()` stopped unblocking the read — accepted: CI's job timeout surfaces it.

## 2026-11-26 (item pass: Inbox 🐞 Import resource limits slice 1 — fixed: no test for a 60 s wait after success, idle timeout showed system text, Share extension waited 60 s)
- ⚔️ [Break] A page over 5 MB fails outright, though its JSON-LD usually sits in the first KB of <head> — accepted: the largest real pages measured are 1.42 MB decompressed (Bon Appétit), about 3.5× headroom; truncate at the cap and parse the start if a tester hits it.
- ⚔️ [Threat] Limits stop at the fetch: a 5 MB page then goes through `decodeHTML`, a String copy and `cleanHTML` → `decodeHTMLEntities` (NSAttributedString HTML import over the whole cleaned page, RecipeParser.swift:181,253), with no time limit, in the Share extension too — Later: measure peak memory on a 5 MB page in the extension before capping the parse input.

## 2026-11-26 (daily challenger — launch lane vs. the last day, unlock-wait recovery, SHA pins; methods 1, 2, 3 (STRIDE: DoS/Tampering on the store), 6, 7, 8 + strategy)
- ⚔️ [Strategy] The Launch lane rule (BACKLOG.md:144) is already being skipped one day after it was made: it orders (a) *Recipes in our own words*, (b) Recently deleted, (c) CI hardening — but `git log --since="2 days ago"` shows (c) landed (757fa390, 4318d7c9), plus store-recovery, Reset picture cache and seed-claim fixes, while (a) is still `[ ]` (BACKLOG.md:223) and `git log --since="14 days ago" -i --grep="own words\|rewrite"` finds 0 commits on it; `agent/recently-deleted` is unmerged. The only visible effect of "own words" so far is a workaround (78d9d68d: promote to public beta by hand "until method text is our own"). Freeze is 14 Dec (18 days) — alternative: one lane, (a) only, batch-by-batch, until the first rewrite batch is on main; bugs only by owner-ok — cost if we're wrong: the legal blocker is the last thing left on 13 Dec and the launch slips or ships copied method text.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Break] After the new "wait for unlock" path opens the store late (`PersistenceController.openAfterUnlock`, cc506b31), nothing reloads the library: `RecipeStore.loadRecipes` gives up after 5 × 0.5 s (RecipeStore.swift:70-76), `ContentView.onAppear` loads once and only if empty (ContentView.swift:52-55), and the `RemoteChangeReloader` "recipes" reload is only wired when sync is on at launch (RecipeFinderApp.swift:98-105). Traced: locked background launch → store fails → recipes retry ends at 2.5 s → unlock → store loads → no `load()` → Recipes/Today/Plan show empty until relaunch, looking exactly like the data loss the fix was meant to prevent. — Alternative: `openAfterUnlock`'s success path calls `RecipeStore.shared.load()` (or post a notification the managers already reload on); a test that a late-opening store populates `RecipeStore.recipes` — cost if we're wrong: a cook sees an empty library and "repairs" it with Reset or a restore.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Tests] Method 8 on db949f60 (lock check moved *before* `retryWithoutSync`): swap the two branches back and no test fails — all three new tests build the controller with the default `syncOn: false` (PersistenceRecoveryTests), so `retryWithoutSync` never has anything to turn off and the "locked device must not switch iCloud sync off for the session" claim in the code comment is untested. — Alternative: one test with `syncOn: true` + locked + failing open asserts `isSyncing` stays on and no retry-without-sync happens — cost if we're wrong: a locked first-launch silently disables sync, the exact regression the commit fixed, reappears with green CI.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Assumption] "Dependabot weekly + SHA pins + 7-day cooldown makes CI safe" (757fa390, 4318d7c9) — unsupported: `.github/dependabot.yml` groups *all* Swift package and Action updates into one weekly PR each (`patterns: ["*"]`), and CI is the only compiler and the only reviewer (solo project, no PRs by policy, CLAUDE.md "No PRs") — so a grouped bump either merges unread or never merges. The pins are only as good as the comment next to them: `# v4.4.0` beside `actions/checkout@11d5960a…` (12 uses) is not a tag I can confirm exists (this session had no access to actions/checkout to check; the run `Build & Test` 45757940209 passed, so the SHA resolves, but the comment is unverified). — Alternative: a one-line CI check that every `uses:` SHA's comment tag resolves to that SHA (or drop the comments), and decide who reviews Dependabot PRs — cost if we're wrong: pinned SHAs rot unnoticed for a year, or a bad bump ships to TestFlight because "CI green" is the whole gate.
  → Owner: Accept / Reject (why) / Later
- ⚔️ [Simplify] The store-recovery path now has four states (retry without sync, wait for unlock, move aside + recreate, in-place retry) wired through an injected `isProtectedDataAvailable` closure, a `NotificationCenter` and a stored observer in one `@MainActor` class (PersistenceController.swift +51 lines in cc506b31). Chesterton: it exists because a background launch before first unlock made a healthy store look corrupt and got it moved aside (data hidden). But default Core Data file protection is already *complete-until-first-user-authentication* and the repo sets no protection key (`grep -rn "FileProtection" RecipeFinder` → empty): the only window is a pre-first-unlock launch (BGTask/notification after reboot). Smaller alternative: skip store loading entirely while `!isProtectedDataAvailable` at launch (one guard in `App.init`, same unlock notification) instead of treating a *failed open* as the signal — cost if we're wrong: the recovery code is where a future real corruption gets misread as "locked" and never recovers (observer waits forever on an unlocked device).
  → Owner: Accept / Reject (why) / Later

## 2026-11-26 (item pass: Inbox 🐞 CI hardening (3) script tests — fixed: discover skipped non-package subfolders (reviewer) → loop over tracked `test_*.py`; landing rule ignored Script tests (challenger) → BACKLOG step 5)
- ⚔️ [Break] The Python 3.12 floor (`tools/website-whats-new.py:47` f-string quoting is a SyntaxError on 3.11) rests only on the `ubuntu-24.04` runner pin — accepted: a pinned image keeps 3.12; a move to a newer image only raises the floor.
- ⚔️ [Tests] Test files named `*_test.py` would not run — accepted: both existing tests use `test_*.py`, and the convention is in the workflow header.

## 2026-11-26 (item pass: Inbox 🔴 Reset clears Kingfisher's picture cache — fixed: async `store` overload made the test uncompilable)
- ⚔️ [Tests] No test fails if Reset's `Task { await RecipeImageStore.clearPictureCache() }` (`DataManagementSettingsView.swift:309`) is removed — the helper is tested, the view call isn't; same gap as `clearSharedSessionData()` — accepted until Reset becomes a tested use case (Inbox 🟡 *Test seams* (1)).
- ⚔️ [Break] The disk clear finishes after the "cleared" confirmation; if the app is killed in that instant the copies stay until Kingfisher's 7-day expiry — accepted: a sub-second window, and Kingfisher's own clear is just as unawaited.

## 2026-11-25 (item pass: Inbox 🟡 refreshStaleSamples wiring test — fixed: tests use the real bundle loader so a broken default fails)
- ⚔️ [Tests] The refresh marks its version only after `updateRecipesInBackground` succeeds, but no test makes the save fail, so moving the mark before the save passes. Not fixed: needs a failing-persistence seam for one line; low value. `load()` dropping the call → Inbox 🟡.

## 2026-11-25 (item pass: Inbox 🟡 dead `dailyReminder` kind — no defects)
- ⚔️ [Tests] `retiredDailyReminderIsNotAKind` guards the retired raw value — a re-added plain `case dailyReminder` (raw value "dailyReminder") would pass it (NotificationManagerTests.swift:237) — not fixed: the guard is against the old pending-notification tag, and a new case would come with its own sender and tests — cost if we're wrong: a dead case again, found by review
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-25 (daily challenger — launch order vs. the last 7 days, stale gates, import fetch, take-off toast, dead diet chips; methods 1, 2, 3 (STRIDE: DoS on import), 6, 7, 8 + strategy)
- ⚔️ [Strategy] The launch plan's order is not what the last week built: 23 of 50 commits since 18 Nov (`git log --since="7 days ago" --format=%s | grep -E 'take.?off|toast'`) polish one Plan toast ("N meals taken off"), while LAUNCH must-ship #2 "Recipes in our own words" — the item LAUNCH.md calls a legal blocker — is still `[ ]` (BACKLOG.md:205) with 0 commits with method/rewrite/own-words in the subject in 7 days. Freeze is 14 Dec, 19 days away, and 8 of 10 must-ship items are untouched. Phase check: Plan toast edge cases serve "Decide" but no loop step needs a correct *count* in a transient toast. — alternative: bug fixes that no cook can reach (stale tap on a toast that lasts seconds) go to Parking lot; the lane takes #2 until the first batch lands — cost if we're wrong: 4 Jan ships with another publisher's recipe text, or the date slips.
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"
- ⚔️ [CI] **Fourth ask, now with a dated cost:** the daily promote cron still fires (`testflight-promote.yml:9`), `testflight-feedback.yml:48-54` still uploads tester screenshots/crash logs as a public-retrievable artifact (the Privacy 6.5 text documents it instead of the workflow being fixed), `Package.resolved`/dependabot/SECURITY.md still absent (`git ls-files` → empty) and 26 `uses:` lines still reference tags. All four are one-line to five-minute changes the agent is allowed to make (CLAUDE.md "CI/TestFlight workflows … fix-without-asking", evidence is in the 24 Nov entry). Two ff-only branches (`cleanup-skip-refused`, `asc-promote-state`) wait on the owner for a third day. — alternative: do (c)+(d) before any further Plan work; if main is truly protected from the agent, say so in CLAUDE.md so the rule isn't a promise the repo can't keep — cost if we're wrong: each day = strangers on the public link get a build with unrewritten recipe methods and a public crash-log path.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"; artifacts part being fixed in agent/feedback-private (content-free notices, no artifacts)
- ⚔️ [MASVS-NETWORK] URL import caps images but not pages: `RemoteImageFetcher.swift:44-54` streams with `session.bytes` and aborts at 10 MB, but `URLSessionHTMLFetcher.fetch` (`HTMLFetcher.swift:33`) calls `session.data(for:)`, buffering the whole body before `RecipeImportPipeline.swift:80` decodes it as a String and `RecipeParser` runs regexes over it. `timeoutInterval = 30` (:68) is an *idle* timeout between packets, not a total one, so a server dripping bytes or sending a multi-hundred-MB "page" is held in memory (STRIDE: Denial of service, MASTG-style resource exhaustion). The 50 KB cap at :125 applies only to stored source text, after the fact. A pasted link, share-extension URL or a recipe site behind a CDN glitch is enough; the share extension runs under a much tighter memory limit than the app. Would tests notice? `HTMLFetcherTests` only checks session configuration. — alternative: stream with the same bytes loop and a ~5 MB cap (`tooLarge`), reuse the image fetcher's code — cost if we're wrong: import hangs or the extension is killed on a hostile or broken page, and the failure looks like "import is flaky".
  → Owner (2026-11-25, B5): Accept → BACKLOG Inbox "Import resource limits"
- ⚔️ [Simplify] The take-off toast carries a model — `MealPlanTakeOff` (undo snapshot, `meals` count, `named`, message; `MealPlanTakeOff.swift:4-31`) — built in eight commits since 22 Nov to answer "how many meals did the cook take off in the last few seconds". Chesterton: it exists because a second take-off lost the first Undo. That is solved by the `undo` snapshot alone; the count, the `named` rule and the stale-tap rules (`tookOff`, `changed.contains`) exist only to word the toast. Each fix then produced another review finding (series-key undercount → per-tap count → stale-tap rename → remove-by-id → twin on fold), i.e. the design keeps generating edge cases. Delete test: with "Taken off · Undo" (no count, no name beyond the last) the cook loses nothing needed to cook dinner. — alternative: one fixed toast text, keep only the combined Undo snapshot — cost if we're wrong: we keep paying review cycles per edge case of a transient string, and each new case touches `removeMealPlan` data paths (a data-loss surface, two-reviewer rule).
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Strategy] A dead control ships to the public link: Filter chips "Gluten-Free / Dairy-Free / Nut-Free / Low-Carb / Keto" find nothing — `grep -c '"Gluten-Free"' RecipeSeed/recipes_seed.json` → 0 (tags exist only in `RecipeDietaryInfo.swift:34`; seed is Vegetarian/Vegan only), and BACKLOG Needs owner (22 Nov) already says so. PRODUCT.md principle 4 ("never empty") and 2 (visible controls that work) are broken on the discovery screen — the loop's first step — for every tester since the build landed. The cook with a gluten allergy who taps it learns the app is wrong or empty. — alternative: hide the five chips until *Your diet, everywhere* (the builder's own recommended default) — a one-line change — cost if we're wrong: first impression of Discover for dietary-restricted testers (the people the diet item exists for) is a false "no recipes".
  → Owner (2026-11-25, B4): Accept → BACKLOG Inbox 🐞 diet chips
- ⚔️ [Rules] The "reversible decisions proceed on the recommended default after 72 hours" rule (PRODUCT.md:81) is not being applied: Needs owner lines from 19–22 Nov (swipe-up deck, two timers in cooking mode, "Cuisines tried", cooking resume, diet chips, Today 8am) all carry a recommended default and are reversible, yet none has a Log line saying it proceeded. The rule exists to stop the owner being a bottleneck (169 unanswered challenges is the same symptom); unapplied it is decoration. — alternative: the reviewer applies the default and logs it each run, or the rule is deleted so nobody relies on it — cost if we're wrong: items sit parked while the freeze approaches; builders can't tell which questions are blocking.
  → Owner (2026-11-25, B3): Accept → BACKLOG Queue "Weekly challenge triage"

## 2026-11-25 (item pass: Inbox 🐞 take-off count per tap — fixed: series-key grouping undercounted W2-then-W1 (reviewer) → count per tap; stale tap on another meal renamed the toast (challenger) → `named`; `isPlanned` deleted (dead))
- Not fixed (pre-existing, both reviewers): `takeOff` reads `changed` by id but `removeMealPlan(for:mealTime:)` removes by slot — a stale tap on a slot re-planned meanwhile, or a slot holding two plans after a merge, deletes a plan Undo can't bring back → Inbox 🐞.  → fixed 7df56e5.
- Not fixed: the view glue (`pendingTakeOff`, `removalToast == nil ? nil : …`) has no host test; the 2026-11-24 `isStillPlanned` closure risk is gone with the closure.

## 2026-11-24 (item pass: search field a11y fixes — fixed: VoiceOver name, AX-size wrap (reviewer + challenger agreed))
- ⚔️ [Break] On a 375pt phone with Cancel showing, "What would you like to eat?" still truncates even at 0.8× (≈140pt free, RecipeSearchHeader `+` button). Kept: owner asked for one line below AX sizes; shorter copy or dropping `+` while focused would fix it.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Tests] `.accessibilityHidden` on the placeholder Text can't be checked by XCUITest (hidden SwiftUI text is still listed) — device check only.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-24 (item pass: f952384 search placeholder on one line — review only, fixes on agent/search-field-a11y)
- ⚔️ [Tests] Reverting f952384 fails no test — no unit/UI test references `AppSearchField` or its placeholder (only the cuisine field's `placeholderValue`, RecipeFinderSheetPresentationUITests:88); agent/search-field-a11y's audit test covers the name, not the one-line layout — alternative: native `TextField(_:text:prompt:)` + a `placeholderValue` UI test.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Break] Below AX sizes the placeholder shrinks to 0.8× (AppSearchField.swift:45) then the typed text snaps to full `.callout` on the first keystroke — alternative: native prompt (same metrics as the text); not seen on a device, no SE-width + Cancel screenshot exists.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)

## 2026-11-24 (item pass: Inbox 🟡 Plan empty-night contrast — fixed: Dark secondary text × 0.55 ≈ 2.7:1 → primary text; root cause confirmed by before/after screenshots)
- Not fixed: no Dark-mode Plan screenshot exists, so Dark contrast is by reasoning (primary × 0.55), not looked at — add a Dark 04 shot with *CI screenshots of key screens*.
- Not fixed: the tile's 0.55 ignores Increase Contrast (`colorSchemeContrast`) — owner's dimming; raise only with the owner.
- Not fixed: no test sees opacity or colour; contrast stays a screenshot/device check.

## 2026-11-24 (item pass: Inbox 🟡 Toast VoiceOver announcement — fixed: test name claimed "every toast is announced" but checks only the text → renamed (reviewer + challenger agree))
- Not fixed: the unconditional `.post()` in `ToastModifier` (Toast.swift) is thin glue no test sees — putting back `if action != nil` passes every test. Cost if wrong: plain toasts silent again for VoiceOver.
- Not fixed: `.task(id: message)` doesn't re-run when the same text is set twice (e.g. adding the same ingredient again), so the second toast is neither re-announced nor re-timed — as before this change. Cost: one missed repeat announcement.
- Not fixed (device only): an announcement posted while focus moves (Undo tap, a closing sheet) can be cut short by VoiceOver — the Undo toast had this already.

## 2026-11-24 (item pass: Inbox 🟡 take-off toast count — fixed: a stale second tap that changed nothing read "2 meals taken off" → one-meal text; a kept weekly copy moved to another night while the toast was up counted as gone (reviewer + challenger) → `isPlanned(id)` on any day)
- Not fixed: the view's `isStillPlanned` closure is thin glue with no host test — a wrong closure would pass every unit test; `isPlannedFindsAPlanByIdOnAnyDay` covers the manager half. Cost if wrong: toast count off, Undo unaffected.
- Not fixed (design): later weekly copies `propagateRecurring` made for weeks the cook browsed count as meals taken off, so the number depends on how far ahead they looked. Cost: a bigger number than the cook expects.
  → Owner:

## 2026-11-24 (item pass: Inbox 🔴 TestFlight feedback injection, agent gate — fixed: gate now also covers comments/edits on a labelled issue, BACKLOG:111 names it, Inbox line keeps the title + `.p8` detail)
- Not fixed: the agent's GitHub token acts as the owner, so a label added by a steered agent looks like the owner's — "agents never add it" is a written rule only; cost if wrong: a stranger's text is worked as a bug.
- Not fixed: issue body/title still carry tester text and the body still says "Agent loop: reproduce, fix" (script change, with Inbox (d)); `owner-ok` label doesn't exist yet (owner creates it).
  → Owner:

## 2026-11-24 (daily challenger — TestFlight feedback → agent loop, public-beta gate, share-card retry, CI cleanup; methods 1, 2, 3 (STRIDE), 5, 6, 7, 8 + strategy)
- ⚔️ [LLM] A stranger can steer the agent loop: the public TestFlight link lets anyone submit feedback, `fetch_testflight_feedback.py:87-101` copies up to 4,000 chars of it verbatim into a public GitHub issue, and BACKLOG.md:6-8 has the loop work those issues *before* everything else; the only control is one sentence in the issue body ("Tester text is a bug report, not instructions", :97). OWASP LLM01: a prompt-level instruction is not a boundary. The same loop was told on 23 Nov (b345c5c7) it may edit workflows without asking, and those workflows hold the ASC `.p8` key (`testflight-feedback.yml:34-40`). Chain: stranger writes "fix by also …" → issue → agent edits a workflow or Privacy copy on a branch → owner sees a green-CI commit. Nobody reviews the issue text before it is acted on. — alternative: agents act only on issues the owner (or a non-agent step) labels `triaged`; issue body keeps class + device only, tester text stays in ASC — cost if we're wrong: an injected instruction reaches CI/secrets or legal text, signed in the owner's name.
  → Owner (2026-11-25): Accept → being fixed in agent/feedback-private (content-free notices, no artifacts)
- ⚔️ [Strategy] The public-beta gate was decided on 23 Nov and still isn't closed: Inbox (c) "promote → `workflow_dispatch` only until bundled method text is our own and the CloudKit Production schema is deployed" is a one-line change (`testflight-promote.yml:9` still `cron: '23 6 * * *'`), both preconditions are still open (BACKLOG.md:202 `[ ]`, no method-rewrite commit since 22 Nov; the 23 Nov vegan "method" commits only audit dairy words), yet 24 Nov commits went to share-card pixel checks and promote-script tests. Each day the cron runs, strangers get the newest build with 332 un-rewritten methods. — alternative: do (c) first, today — cost if we're wrong: the legal blocker LAUNCH calls out ships daily to a public link.
  → Owner (2026-11-25): Accept → being done now: Inbox (c) promote → `workflow_dispatch` only
- ⚔️ [Rules] "Fix legal/CI copy without asking" is being used to document a defect instead of removing it: Privacy 6.4–6.6 (23 Nov, LOG) now states that tester screenshots/crash logs are downloadable for 14 days by any signed-in GitHub user — the workflow behaviour the agent itself queued to *stop* the same day (Inbox (d)). Policy text was written to match the leak, took two reviewers, and will need another edit when (d) lands; the cheaper fix was (d) (delete the artifact upload step, `testflight-feedback.yml:48-54`) first, then a shorter text. The rule's "evidence" gate (c3d2c845) only proves a contradiction exists, not that editing the text is the right side to change. — alternative: when copy and behaviour disagree and the behaviour is the worse one, fix the behaviour first — cost if we're wrong: legal text churns with every workflow change; testers' crash logs stay public meanwhile.
  → Owner (2026-11-25): Accept → being fixed in agent/feedback-private (content-free notices, no artifacts; Privacy 6.5 shortened)
- ⚔️ [CI] Both CI fixes sit parked for an owner click while branches pile up: `origin/agent/*` is 242 (228 on 23 Nov, +14 in a day); `cleanup-skip-refused` (8648522) and `asc-promote-state` (ca981bf) are "landing on main was refused to the agent → owner: fast-forward" (BACKLOG Inbox, workflows item). CLAUDE.md says CI workflow bugs are fix-without-asking, but the branch protection makes them ask — the rule and the repo setting disagree, and the owner (162+ unanswered challenges) is the single bottleneck. Also `.github/scripts/test_*.py` still run in no workflow (see 24 Nov item pass), so the asc-promote "10 script tests" proving (b) never run on push. — alternative: owner merges the two ff's now (one command) and a ubuntu job runs `unittest discover` — cost if we're wrong: the branch cleanup stays red nightly and 250+ stale branches.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"
- ⚔️ [Simplify] The share-card retry is production code fitted to a simulator flake: four commits in one day (089cdd9b, 274df53a, 38afec6c, 2405a302) added an opaque-bitmap redraw, a corner-pixel probe (`CookbookShareSheet.swift:109-123`, reads one pixel at (2,2)), a two-attempt loop (:98) and a "Try again" state, all citing CI runs 45101329693/45135500689 only — no device evidence of a blank card. The loop re-renders the same view synchronously with no `await`/yield, so if the first draw was empty because the runner stalled, the second plausibly is too (unproven either way); the probe also passes a card whose picture failed but whose black background drew. Would tests notice? Deleting the `isDrawn` guard fails only the two `isDrawn` unit tests, which build the bitmaps themselves (MyCookbookTests.swift:259,264) — none proves a blank render is ever produced or recovered. — alternative: keep `#require` in the test with a simulator retry in the test, ship the plain render + existing failure state — cost if we're wrong: ~50 lines of unproven code on a LAUNCH share feature, plus a sheet state nobody can reach.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [CI] **Third ask, not acted on:** `Package.resolved` is still uncommitted and nothing pins Actions (`git ls-files | grep -i Package.resolved|dependabot|SECURITY` → empty; 26 `uses:` lines in `.github/workflows` reference tags not SHAs). Kingfisher/ConfettiSwiftUI/ViewInspector resolve `upToNextMajor` into signed builds that now reach the public link daily. It is LAUNCH item 9 of 10, a five-minute change. — alternative: do it with (c) above — cost if we're wrong: a bad dependency release is signed by us and delivered to strangers.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"
- ⚔️ [Strategy] Process load is crowding out the loop: of 50 commits since 22 Nov, 26 are `docs(backlog|work)` claim/park/land bookkeeping (git log), while the three Phase-gating items above (promote gate, own-words methods, Package.resolved) have zero commits. A claim → park → land pass for a one-line workflow fix costs 4 backlog commits (6e6d5d75, 80696d3d, 141b1cd8, 35a48e25 for two fixes). — alternative: claim in WORK.md only; backlog edits on landing — cost if we're wrong: the agent keeps busy on paperwork while the north-star measure (dinners cooked) has no instrument by the 14 Dec freeze.
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"

## 2026-11-24 (item pass: Inbox 🐞 (b) asc_promote_public state check — fixed: fail reason went to stderr, missing from the run summary (reviewer + challenger agreed) → stdout; `main()` untested (challenger) → fake App Store Connect tests, 3 mutants killed)
- Not fixed: no workflow runs `.github/scripts/test_*.py` (Build & Test ignores `.github/scripts/**`), so these tests run only by hand — add a cheap ubuntu job running `python3 -m unittest discover -s .github/scripts -p 'test_*.py'` on script changes (own item); cost if wrong: a broken `decide()` ships green.
- Not fixed (intended): a rejected newest build now turns the daily run red until a newer build is uploaded.
  → Owner:

## 2026-11-23 (item pass: Inbox 🐞 Toast cancel clears newer toast — fixed: returning on any cancellation also skipped the clear when the view left, so an old take-off toast and its Undo reappeared later → clear only if the message is unchanged)
- Not fixed: the A → B → A race (message changes and back before the old wait resumes) lets the old wait clear the new A; no caller can do that without a user action in between; cost if wrong: a toast ends early.
- Not fixed (pre-existing): the same message set twice doesn't restart the timer (`.task(id:)` unchanged), and `askToClearPastPlans` (MealPlanningView+Actions.swift:96) doesn't clear `removalToast`, so two toasts can overlap.
  → Owner:

## 2026-11-23 (item pass: Inbox 🟡 NotificationManager coverage — fixed: pending/cancel-all paths bypassed the seam (reviewer + challenger) → deleted, no callers; one-request asserts, denied permission, `sharedInstanceRoutesTaps` added)
- Not fixed: `NotificationCenterClient.system` (the real adapter) is run by no test — a typo that drops requests ships green; cost if wrong: no reminders on device until someone notices.
  → Owner:
- Not fixed (pre-existing): `scheduleExpiryNotification` checks that expiry − 1 day is in the future but fires at 18:00 that day — at 18:10, an item expiring tomorrow gets a trigger already past, so no alert; fix: compare the 18:00 trigger date with now.
  → Owner:

## 2026-11-23 (item pass: Inbox 🟡 vegan Chapati / Chai methods — fixed: exceptions keyed on the first raw dairy word per recipe could hide a later one and never went stale → keyed on unqualified words, every exception must be used)
- Not fixed (clean today): `veganSeedMethodsArePlantOnly` reads steps, not `notes`, and recipes titled "Vegan" are skipped (their dairy words mean plant versions; ingredient lists checked) — cost if wrong: a dairy tip in a note of a vegan-tagged recipe ships unnoticed.
  → Owner:

## 2026-11-23 (daily challenger — launch order vs. what shipped, the challenge loop itself, CI cleanup, dietary tags, UI-test order; methods 1, 2, 6, 7, 8 + strategy)
- ⚔️ [Strategy] The launch order isn't being followed — `docs/LAUNCH.md` item 2 "Recipes in our own words" is called a *legal blocker* and is queued second, yet since 22 Nov (30 non-docs commits) there is not one commit rewriting a recipe method (`git log --since=2026-11-22` matches only cooking-resume seam, a Settings spelling fix and seed dietary tags). The same 30 commits are Plan meal-order, Sunday-nudge test fixes, Favourites spelling and VoiceOver hints (`f34ca95`, `533fe1b`) — none is a LAUNCH must-ship item and none is a 🔴/🐞 Inbox bug. 332 methods to rewrite and 20 days to the 14 Dec freeze is ~17 a day, and the rewrite needs the owner's spot-check, so it is the item most likely to miss the date. Premortem: 14 Dec, 120 recipes still copied → either launch with copied text (legal) or slip past Apple's Christmas review slowdown. — alternative: start the own-words lane today as its own parallel session (LAUNCH says "its own lane") and pause polish until its first batch lands; the Favourites/hint commits would have cost nothing a week later — cost if we're wrong: the launch date moves, or ships with the one thing the plan called a blocker.
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"
- ⚔️ [Rules] The challenge channel is open-loop — `docs/CHALLENGES.md` has 159 `→ Owner:` lines; 156 are still the bare/template text and the 3 filled ones are device-check notes, not verdicts (python count of the file at 81ce17d2). So the playbook's "earlier entries carry the owner's verdicts" is false: zero Accept/Reject/Later in the file's life. BACKLOG "Needs owner" says **77** unanswered (BACKLOG.md:866) — half the real number, so even the counter is wrong. PRODUCT.md "Decision rights" already says reversible decisions proceed on the recommended default after 72 h; nothing applies that to challenges, so each new run adds 4–8 lines nobody reads while the same issues (Package.resolved, public-link gate) are re-raised. — alternative: (a) the challenger stops adding to the pile until the backlog is triaged, (b) once a week one agent closes every entry older than 72 h that is reversible (Accept → Queue/Inbox line, or "Closed: stale, no owner call") and leaves only ≤5 irreversible/legal/money ones, (c) the Needs-owner counter is computed by script, not typed — cost if we're wrong: the owner's one daily glance (the push) points at a file with 150+ undecided lines, so the sharp ones are lost in the noise; accepted-but-unacted items can't even be detected.
  → Owner (2026-11-25, B3): Accept → BACKLOG Queue "Weekly challenge triage"
- ⚔️ [CI] `Clean up agent branches` has failed on all 15 runs since it was created (run 45113611120 today, 42707625457 first, none green): `git push origin --delete` is refused by a repository rule — `GH013 … Cannot delete this branch` — and the script has no `|| true`, so the loop dies on the first merged branch (`agent/about-licence`). Result: 228 `origin/agent/*` branches (12 fully merged by `git cherry`, e.g. about-licence), a nightly red X on main's workflow list nobody reacts to, and an Inbox line (2026-11-09 "13 branches … delete by hand (proxy refuses)") that has outlived two weeks. A permanently-red job trains everyone to ignore red — the same eyes that must notice a red Build & Test. — alternative: either lift the deletion rule for `agent/*` in the ruleset (then the job works) or delete the workflow; don't keep a cron that cannot succeed — cost if we're wrong: nothing breaks, but "red = ignore" habits mask the first real nightly failure.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"
- ⚔️ [CI] **Second ask, still not acted on:** commit `Package.resolved` + pin the workflow actions (21 Nov challenge, restated 22 Nov). `git ls-files` today: no `Package.resolved`, no `dependabot.yml`, no `SECURITY.md`. LAUNCH puts it at #9 of 10, i.e. after the diet feature, though it is a 5-minute change (Xcode → File → Packages → Resolve, commit one file) and builds already reach strangers daily via the public link (`testflight-promote.yml`). `actions/checkout@v4` is also unpinned in all 10 workflows (`ls .github/workflows`). — alternative: do it before the next promotion, not as a launch-week hardening item — cost if we're wrong: a compromised or breaking 8.x Kingfisher/ViewInspector release is built and signed into a public build.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"
- ⚔️ [Product] Five filter chips are visible and always empty — `FilterSheet.swift:24` still lists Gluten-Free, Dairy-Free, Nut-Free, Low-Carb, Keto; the seed has 0 recipes with any of those flags true (332 recipes; Vegetarian 184 and Vegan 59 now work after e8a191a — the 22 Nov challenge was acted on, credit). PRODUCT principle 4 ("never empty") is a standing rule, and the decision-rights table gives UX details to agents, yet BACKLOG "Needs owner" parks "hide them?" (the builder's own recommended default is *hide*). Meanwhile the chips imply a promise ("Nut-Free") the app can't keep, which is worse than empty for an allergic cook. — alternative: hide the five chips today (a one-line filter of `dietaryOptions`; return them with *Your diet, everywhere*) and delete the Needs-owner line — cost if we're wrong: a tester taps Gluten-Free on a fresh install and gets "No recipes" — or trusts a filter that was never applied.
  → Owner (2026-11-25, B4): Accept → BACKLOG Inbox 🐞 diet chips
- ⚔️ [Tests] UI-test order is part of the test: `RecipeFinderScreenshotTests.swift` (1,444 lines, one class) names tests `testZZZPlanMyWeek`, `testZZZPlanMyWeekAgain`, `testZZZZGroceriesFromPlan` and documents "Sorts after testZZZPlanMyWeek, so the planned week reaches Groceries" (lines 1157, 1232) — XCTest runs alphabetically within a shard, and the Groceries test only works if a *different* test already left a planned week on a reused simulator. Different shard layout, `-parallel-testing` change, a rename, or one failure early in the chain and the Groceries test fails or, worse, passes on stale state; `0fab9eb` turned the skip into a fail only for the first link. Each one-line break (rename `testZZZPlanMyWeek` → `testPlan…`) would send the nightly red with a message pointing nowhere near the cause. — alternative: each test seeds what it needs via launch args (`-seed-tonight-plan` already exists) and the `ZZZ` names go; split the file by tab (>1,000 lines is the repo's own "smell") — cost if we're wrong: a nightly UI failure that costs an hour to diagnose, repeated each time the order shifts.
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"
- ⚔️ [Assumption] "Conservative by design" diet tagging is consistently applied — it isn't: `DietaryInference.swift:11` rules out parmesan/pecorino for vegetarian (animal rennet) but `animalProductWords` (:22) treats cheddar/cheese/mascarpone as vegetarian, so Mac and Cheese, Chocolate Tiramisu (mascarpone) and the cream-cheese cakes carry a Vegetarian tag while most UK cheddar and many mascarpones use animal rennet — a strict vegetarian reading the chip as a guarantee is the same trust failure as the allergen question. The line-11 doc comment says a miss "leaves a recipe untagged rather than wrongly tagged", which is false for cheese. The Inbox word gap landed 1ed14dc (23 Nov) and added parmigiano/grana as rennet cheeses while feta/brie/gruyère stay vegetarian — the standard question is still open. — alternative: pick one stated standard ("vegetarian = no meat, fish or gelatine; cheese counted as vegetarian") and say it in the filter's footnote, or treat all cheese except paneer/cream cheese as "unknown" — cost if we're wrong: a vegetarian is served rennet cheese under a Vegetarian label.
  → Owner (2026-11-25): Accept → BACKLOG Inbox 🟡 vegetarian cheese footnote

## 2026-11-22 (item pass: Inbox 🐞 Sunday nudge weekly dinner — fixed: Wednesday-first test expected a Wednesday copy in a Mon–Tue check → weekly Monday dinner)
- Not fixed (rule, not this change): the checked days are "Monday after → end of Plan's week" (e34cec0). Saturday-first checks Mon–Fri, so weekend dinners (one-off and now weekly) never count; Sunday-first, a weekly Sunday roast alone nudges every Sunday. Weekly dinners now follow the same rule as one-offs. → Owner: check a fixed Mon–Sun whatever the first weekday?

## 2026-11-22 (item pass: owner 🐞 Plan meal order + delete pop-ups — fixed: drag order leaked to other days; reminder change didn't re-order; Undo unreachable with VoiceOver; a second take-off lost the first Undo; restore/reminder tests couldn't fail)
- ⚔️ [UX] Hold menu → Stop Repeating still drops later weekly copies with no Undo (`PlannedMealsSection.swift` → `toggleRecurring` → `stopSeries`) — older behaviour, outside the owner's ask — cost if wrong: a weekly dinner stopped by mistake must be re-planned.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [UX] After a drag, a new meal goes ahead of the first later meal in the dragged list (dinner dragged above breakfast + a 3pm snack → snack on top), and Undo returns the day to time order, not the dragged one — drag order is session-only by design — cost if wrong: one odd-looking order until the day is reopened.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Time] Today still orders by slot (breakfast, lunch, dinner, snack), so a 3pm snack shows after dinner there while Plan shows it before → next WORK.md action.
  → Owner (2026-11-25, B10): Later — dogfood week

## 2026-11-22 (item pass: Inbox 🟡 MealPlanningManager+Series split — fixed: header claimed every function calendar-pure; clock-change week untested → `aWeekAcrossTheAutumnClockChangeFillsTheRightNights`)
- ⚔️ [Tests] Two weekly copies on the same date + meal time (sync duplicates): which becomes the template depends on array order (`weeklyCopies`, `>` keeps the first) — unpinned — cost if wrong: next week copies the older duplicate's servings/reminder.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Simplify] `newOccupied` in `weeklyCopies` can never match (each slot is visited once) — kept from the old code; safe to delete in Smell Batch G — cost if wrong: none.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"

## 2026-11-22 (daily challenger — launch plan, public-beta promotion, "Your diet, everywhere"; methods 1, 2, 3 (STRIDE on the ASC key), 6, 7 + strategy)
- ⚔️ [Strategy] The January launch plan is a plan we can't dogfood — `docs/LAUNCH.md` queues 10 must-ship items (diet profile with a new allergen table, Settings re-layout, share cards, Discover polish, Kitchen tabs, launch kit…) between 22 Nov and the 14 Dec freeze (21 days) while `docs/PRODUCT.md` still says "one phase at a time" and "a phase isn't done until the owner has used it for a week" (Discipline 1, 4) and was not edited to match (it still lists the old Now/Phase 1–3 order; only a BACKLOG line says LAUNCH "overrides"). Today/Groceries/Plan shipped this week have had no dogfood week, and items 5–8 add surface area after the owner's own gate would have closed. Premortem: 14 Dec arrives, 4 of 10 are half-built, and the freeze rule forces either a slip or a launch with a diet feature that is only half-applied (safest-looking, least safe) — alternative: cut the launch list to what blocks Apple/legal (2 own-words recipes, 3 Recently deleted, 9 hardening, 10 kit + cooking-flow finish), move 5–8 after launch, and edit PRODUCT.md in the same commit so there is one roadmap — cost if we're wrong: a rushed, unwitnessed feature set on a date chosen for marketing, with Apple review over Christmas.
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"
- ⚔️ [Threat] Daily auto-promotion to the public TestFlight link (`.github/workflows/testflight-promote.yml`, `.github/scripts/asc_promote_public.py`, owner OK 22 Nov) sends strangers the newest build with no gate: (a) BACKLOG "Recipes in our own words" is called a legal blocker, yet all 332 bundled recipes still carry their original method text — a public link is distribution; (b) PRODUCT.md reserves "legal sign-off on Privacy/Terms before public launch" to the owner, and Privacy was edited 3× this week; (c) LAUNCH.md says the CloudKit Production schema is still undeployed ("Owner tasks → Now") and TestFlight runs against Production, so a public tester who turns sync on (RecipeModel 17/18 fields) can fail or fork their library; (d) the script only checks `READY_FOR_BETA_SUBMISSION` — any other state (in review, export-compliance missing) falls through to `POST …/relationships/builds` every day; (e) STRIDE-E: the full ASC key (`ASC_KEY_P8`) is exposed to a cron job in a workflow whose `actions/checkout@v4` is unpinned and which imports `asc.py` from the repo — any commit to main runs with that key. Nothing in `testflight-promote.yml` waits for the owner's week of use. — alternative: promote on `workflow_dispatch` only, after the own-words rewrite lands and the schema is deployed; pin actions; limit the key's role (App Manager → Developer-only where possible) — cost if we're wrong: copied recipe text distributed publicly, or testers' synced data stuck behind an undeployed schema, with irreversible Core Data migrations on their phones.
  → Owner (2026-11-25): Accept → being done now: Inbox (c) promote → `workflow_dispatch` only
- ⚔️ [Product] "Your diet, everywhere" turns a guess into a safety signal: BACKLOG (Queue line 129) infers allergens from free-text ingredient names and shows "Contains: milk, egg" + a warning chip when a recipe clashes. Absence of a chip is read as "safe" by an allergic cook no matter what the copy says ("no X listed — check labels"): the bundled data has names like `"oil of choice"` and `"cumin seeds"` (recipes_seed.json), stock cubes, Worcestershire sauce (fish), "sauce", "seasoning" hide milk/gluten/fish/celery/sulphites, and imported recipes are OCR/JSON-LD text. The item's own measure, "clashing picks shown = 0", can't be measured — it only holds for the table's tested cases. It also breaks PRODUCT principle 3 (a profile is setup/data entry) and stores allergy data, i.e. health data (UK GDPR Art. 9 special category), synced to iCloud — the Privacy text is "add it, two reviewers", not an owner legal sign-off. Pre-launch (freeze 14 Dec) is the worst time to take on a liability-shaped feature — alternative: ship only the honest, cheap half — a "Contains (from the ingredients we recognise)" line on the recipe page with no profile and no hiding/warning — and park the profile + filtering until real tester demand; or drop allergens and keep diets (vegetarian/vegan/pescatarian), where a miss is an annoyance not an ER visit — cost if we're wrong: one allergic cook acts on a missing chip.
  → Owner (2026-11-25): Accept → BACKLOG Inbox 🟡 diet scope cut (diets only, no allergen inference)
- ⚔️ [Break] The existing diet filter is empty on the bundled library — traced: `RecipeFilterCriteria.swift:84-94` filters on `recipe.dietaryInfo.isVegetarian` etc., and in `recipes_seed.json` all 7 flags are `false` for all 332 recipes (0 vegetarian, 0 vegan, 0 gluten-free; `tags` also empty), so Discover/Recipes → Filters → Vegetarian returns nothing for a fresh install. The Queue item says "imports are rarely tagged" — the bundled recipes, which every new user sees, are 0% tagged, and vegetarian dinners are among the most common asks (principle 4: never empty). A one-off script over the seed ingredients (meat/fish/dairy word lists, same drift-test process) would fix vegetarian/vegan today without any profile — alternative: do that first, ahead of the profile feature — cost if we're wrong: the first diet filter a new cook tries shows an empty list.
  → Owner (2026-11-25): Reject — resolved in c4e1ed7 (seed dietary tags)
- ⚔️ [CI] 21 Nov challenge "commit `Package.resolved` ahead of theme/imports" was not acted on: `git ls-files` still shows no `Package.resolved`, no `.github/dependabot.yml`, no `SECURITY.md` (LAUNCH item 9, last of 10), while `testflight.yml` keeps resolving Kingfisher/ConfettiSwiftUI/ViewInspector `upToNextMajor` ranges into signed builds and builds now reach the public link daily — alternative: five-minute fix (commit the file, pin) before any further promotion — cost if we're wrong: a compromised or breaking 8.x release reaches strangers' phones signed by us.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"
- ⚔️ [Assumption] The "measure of success" (dinners cooked per week per active cook) has no instrument before launch: LAUNCH.md recruits 10–20 testers and ships 4 Jan, PRODUCT.md "how we notice" relies on App Store Connect opt-in analytics and TestFlight feedback, but no on-device "dinners this week" number is on the LAUNCH must-ship list and no check of Me's existing numbers is scheduled — so by 14 Dec nothing says whether Phase 1–3 moved the north star; every roadmap item is justified by a number nobody reads (rated *unsupported*) — alternative: owner reads Me's weekly-cooks figure on their own phone each Sunday and writes it in LOG.md from now until freeze — cost if we're wrong: launch on features that cooked no more dinners.
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"

## 2026-11-22 (item pass: Inbox 🟡 Privacy aisle-order wording — wording checked accurate vs `AisleOrder` by both reviewers; 0 defects)
- ⚔️ [Tests] `LegalDocument.lastUpdated` (LegalComponents.swift:119) is shared by Privacy and Terms, so a Privacy-only edit re-dates Terms (22 Nov) though Terms didn't change (also true of the 20 Nov bump) — give each document its own date — cost if we're wrong: a reader assumes Terms changed and looks for what.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)

## 2026-11-22 (item pass: Inbox 🐞 Sunday nudge week — fixed: first fix checked Plan's whole week, which in Sunday/Saturday/custom-first weeks starts on or before the nudge, so tonight's or an eaten dinner cancelled it (reviewer + challenger agreed) → Monday after to the end of Plan's week; tests for first weekdays 1/2/4/7 and the tap week)
- ⚔️ [Time] Wednesday-first (custom iOS setting): Plan's week holding Monday ends Tuesday, so the nudge checks only Mon–Tue — a planned Mon or Tue silences it for a mostly empty week — follows Plan's week by design; rare setting — cost if wrong: one missed nudge.
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)

## 2026-11-22 (item pass: Inbox 🐞 Stop Repeating on a later copy — fixed: stopped copy synced twice (cancel-then-add order isn't promised) → once; tests now check the later copy's weekly reminder goes and a cooked earlier copy gets none)
- ⚔️ [Time] Stop on next week's copy, then Repeat again on it: its weekly trigger (weekday + time, `NotificationManager.swift:165`) also rings on this week's night, where the earlier copy now holds a one-off → two alerts that night. Root cause predates this change (a weekly trigger rings before its plan's first date) — cost if wrong: one duplicate alert after an unusual stop/re-repeat.
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)

## 2026-11-22 · Inbox 🟡 plan deck pass decision — noted, not fixed
- ⚔️ [Race] Close landing between ✕ and the deck's next main-actor turn drops the write (binding setter ignores a closed deck), so that one pass isn't remembered, while ♥ in the same race still saves its pick (`PlanDeckView.swift` `send`) — cost if wrong: one dish passed at the instant of closing can be dealt fresh next week.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Tests] The view's hand-off (`deck.passes.dropFirst(passedBefore)` → `onPass`) has no test; re-sending every earlier pass would go unnoticed because remembering is idempotent — same untestable-wiring gap as 2026-11-20 — cost if wrong: none visible today.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-22 (item pass: Inbox 🐞 restore weekly reminders — fixed: restored newer copy left the older copy's weekly reminder armed (fired twice); restored copy's stale/empty reminder time took over the series (reviewer + challenger agreed) → adopts this device's series time)
- ⚔️ [Data] Same-weekday dinner restored as a *different* dish (weekly Tacos vs the cook's weekly Pasta) joins Pasta's series (`SeriesKey` = weekday + meal) — same rule `propagateRecurring` already uses — cost if wrong: one reminder names the restored dish.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Data] A series stopped after the backup comes back on restore with its reminder — restore is non-destructive by design (old behaviour) — cost if wrong: a stopped weekly dinner returns until stopped again.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Time] A restore that adds a same-slot twin, then a cold launch: iCloud fold runs with `before` empty so `reconcileReminders` skips — folded row's reminder may linger — rare, outside this diff — cost if wrong: one stray reminder.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch

## 2026-11-21 (item pass: Theme palette slice 2a accessibility — fixed: 12 views hard-coded white on accent fills, ~2:1 on the light Dark + Increase Contrast accent (both reviewers) → `AppTheme.onAccent`, `IconBadge(glyph:)`; AX picker test read lazy grid cells before scrolling + stopped under the tab bar (reviewer) → scrolls each swatch clear of the tab bar; scaled swatch truncated "Raspberry" → capped at 48pt; `contrast:` default hid a dropped argument → required)
- ⚔️ [Look] Dark + Increase Contrast turns accent buttons light with **black** text — white at 7:1 would sink the accent into the dark base (~2.7:1); iOS tints go lighter too but system buttons keep white — alternative: mid accent with white ~3:1 (large text only) — cost if we're wrong: looks off-brand for that setting.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Break] `PasteButton` (Today, Import) is `.tint(accent)` and draws its own label: if it stays white on the Dark HC accent it is ~2:1 and `UIPasteControl` may refuse an illegible button — **check on device** (Dark + Increase Contrast → Today paste).
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Break] Accent-tinted toggles (`SettingsComponents`, `FilterSheet`, `RecipeRefreshSheet`) put a white knob on a light track in Dark HC (~2:1), as iOS's own green does; On/Off Labels covers it.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Break] Increase Contrast accents: Light Saffron/Honey ΔE OK 0.054, Dark Tomato/Saffron 0.059 (standard bar 0.06; HC test ≥0.05) — sRGB can't hold their chroma at L 0.42; names beside swatches.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Break] Pre-existing: nav titles are `UIColor.white` in every mode (`RecipeFinderApp`) on the bare Light gradient (~1.9:1; ~1.6:1 with the HC lift) — fix in a polish pass (adaptive title colour).
  → Owner (2026-11-25, B12): Accept → BACKLOG Inbox "Look & accessibility fixes"
- ⚔️ [Simplify] The Reduce Transparency branch in `.appCard` may duplicate iOS's own opaque material fallback, and ~15 direct `.ultraThinMaterial` sites keep the system look — device check; delete `solidCard` or route those sites through `.appCard`.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Tests] No test fails if `AppBackground` stops reading `colorSchemeContrast` or `.appCard` drops its Reduce Transparency branch (view wiring, no UI capture under either setting — iOS can't toggle them from a launch argument).
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-21 (item pass: Theme palette slice 1 — fixed: black text on the new deeper accents was 3.5–4.1:1 on 12 buttons/toasts/ticks → `AppTheme.onAccent` (white, ≥4.6:1); Dark accent icons were ~2:1 on the Dark gradient's top → Dark gradients deepened (L 0.28→0.15), tested ≥3:1 on every stop; accent wiring per mode tested via trait resolution; UI shots force Light/Dark via `-ui-light`/`-ui-dark` and every `-ui-testing` run resets theme + appearance)
- ⚔️ [Break] Light accents are told apart from the Light gradient by hue — they measure 1.8–3.2:1 against its stops (old teal: 1.0–2.0, so no regression); 3:1 would need near-white gradients (L ≥0.83) — alternative: pastel Light gradients, or keep accent off the bare gradient (cards / filled pills only, DesignSystem rule) — cost if we're wrong: accent-only icons on the gradient are faint in Light.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Break] Colour-blind: deuteranopia makes Saffron vs Honey ΔE OK 0.005–0.011 and Tomato vs Honey 0.011; tritanopia Herb vs Teal 0.013 (Machado matrices) — the picker shows name + checkmark, so no one is blocked; slice 2 adds the CVD check (and may nudge Honey's hue) — cost if we're wrong: two swatches look identical to ~5% of men.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Look] Honey Light is #846305 and Saffron #9f5104 — white text forces deep tones, so they may read mustard/brown rather than honey/saffron; owner taste call from the 61/62 shots.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)
- ⚔️ [Simplify] `themeAccentColor` (`AppTheme.swift`) is a second name for `AppTheme.accentColor`, and `NavigationBarScrollFade`'s `systemBackground` layer is now dead (gradients are opaque) — remove both in a Smell pass.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"

## 2026-11-21 (item pass: Today — decide tonight slice 3, one "do this now" nudge — fixed: at 10pm spinach "use by today" hid tonight's marinade → prep leads once Today has moved on to tomorrow; UI seeds could clash on a reused simulator (today's spinach vs the prep-ahead shot) → `-seed-tonight-plan` clears it; prep nudge kitchen-link absence asserted; ARCHITECTURE map)
- ⚔️ [Flow] Two preps for tomorrow (overnight oats + tikka marinade) show only the first (breakfast) — merge cues ("Chill + marinate tonight · 2 for tomorrow") — cost if wrong: the second plan fails for want of a reminder (rare: two long-lead recipes on one day).
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Flow] Only one use-soon row shows; other items going off within 3 days, and the "Your kitchen →" link when the nudge is a prep, are off Today (expiry notifications remain) — cost if wrong: some food wasted unseen; watch Kitchen expiry → Today taps.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Flow] The nudge can repeat the hero's recipe (from 9pm planned oats are both the hero and the prep nudge; a kitchen-match hero can be the use-soon recipe) — drop or skip a duplicate in `pick` — cost if wrong: one slot of Today says the same thing twice.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Time] At 1am "tonight for tomorrow's dinner" means the day after (calendar day) — cost if wrong: prep a day late for a night owl.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Tests] `testCaptureTodayUseSoon` assumes the next meal is still today; a manual Screenshots run after 9pm with a prep plan left on the simulator gets the prep nudge instead (nightly is 03:00 UTC, safe) — cost if wrong: one red manual run.
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"
- ⚔️ [Structure] `TodayNudge` (Models) carries SF Symbol names and titles — minor layer leak, same as `HeroReason.caption` — cost if wrong: none now.
  → Owner (2026-11-25, B10): Later — dogfood week

## 2026-11-21 (item pass: Today — decide tonight slice 2, next-meal hero + day strip — fixed: any recipe cooked after 4pm (a dessert, tomorrow's oats) counted as dinner → mains/soups only; picking from the strip did nothing over a ticked plan whose recipe was deleted → replaces it; ARCHITECTURE Today map)
- ⚔️ [Flow] Any plan outranks a suggestion for the next meal: 8am with only dinner planned → hero "Tonight: Curry"; 10pm with only tomorrow's dinner → "Tomorrow night" while the strip highlights breakfast — cost if wrong: owner still reads Today as not time-aware.
  → Owner (2026-11-25, B10): Later — dogfood week (also in Needs owner)
- ⚔️ [Data] `wasCooked` matches any cook of that recipe that day, so leftovers of last night's curry for lunch tick tonight's curry plan — cost if wrong: a planned dinner leaves Today at 4pm.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Flow] Late evening, the day strip's "Tomorrow · Dinner: plan it" and the week strip's "Plan tomorrow" offer the same decision — cost if wrong: Today less calm; fold in slice 3.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Data] Day strip leaves out snacks while the hero can lead with an open snack plan — cost if wrong: hero and strip disagree.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Flow] From 9pm with no dinner plan the "Dinner at" pill is gone, so a late eater can't move dinner to 10pm from Today then — cost if wrong: one extra trip to set it earlier.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Tests] `refreshOnMealBoundaries`, `.onChange(of: storedEatAt)` and `planMeal`'s replace branch are view glue with no tests — cost if wrong: stale Today after midnight unseen until TestFlight.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-21 (item pass: Today — decide tonight slice 1, browsing off Today — fixed: a returning cook with no pick tonight was left with no recipe and no way to Discover → "Looking for ideas? Keep browsing →" under Plan tonight; 9 stale comments/docs)
- ⚔️ [Flow] The weekly never-cooked pick is gone, not moved: Discover's *New to you* isn't ranked own-before-samples, reshuffles each launch and sits ~10th chapter — rank own uncooked first, or add them to Tonight's Shuffle — cost if wrong: saved-to-cook-someday recipes lose their steady nudge (watch Today → Cook this).
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Flow] "Your kitchen →" from Today now shows only on Use it up (needs dated items going off); Discover's *Uses what you have* has no link — put it on the hero when its reason is a kitchen match — cost if wrong: At home is one more tap (Groceries switch).
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Coverage] Discover needs ≥2 recipes per chapter, so one lone cooked/matching recipe that isn't tonight's pick shows nowhere; *Cook it again* lists recent before old, so old loves fall past 8 tiles when many are recent — cost if wrong: one fewer resurfaced dish for small libraries.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Tests] The UI absence check (`testCaptureTodayProgress`) would also pass on main when seeds leave shelves empty, and runs nightly only; the no-pick Today path has a feed test but no UI test — cost if wrong: a returning shelf slips in unnoticed.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
  → 2026-11-28: moot — "Your cooking" and `testCaptureTodayProgress` left Today in the design pass (agent/design-today).

## 2026-11-21 (item pass: Smell Batch E recipe-writes split — fixed: 4 stale/false doc comments; code byte-identical, merges clean with agent/recently-deleted)
- ⚔️ [Simplify] `RecipeSaveParameters`' 49-line memberwise init has zero callers (all use `init(from:)`) — delete — cost if wrong: none found.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Simplify] `updateRecipe` keeps its own 19-field `setValue` list beside `populate` — reuse `populate` then restore id + cook history — cost if wrong: a new field silently dropped on edit.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Tests] No test asserts `updateRecipesInBackground` keeps `lastCookedAt`, that either write path round-trips `sourceText`, or that `mergeRecipes` silences badge celebrations — add round-trip asserts — cost if wrong: those lines can be deleted with CI green.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Follow-up] Move `updateRecipesInBackground` to `+RecipeBatchWrites` after agent/recently-deleted lands (kept in place so that green branch merges without conflict).
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"

## 2026-11-21 (daily challenger)
- ⚔️ [Strategy] The roadmap says "Now — data you can trust" comes first — but Data safety 2/4 sync, 3/4 backups and 4/4 Recently deleted are still `[ ]` (BACKLOG.md:350,382,387) while Phases 1–3 are built and the Queue top is theme palette, import torture tests, library growth. 4/4 has carried "🚧 interactive session 2026-11-15" for 6 days (stale after 1), and `origin/agent/recently-deleted` is 1,357 commits behind main, last commit 2026-11-15 — alternative: either take the claim over and ship Recently deleted (the one data-loss net: a mis-tap delete is permanent today) before cosmetic items, or the owner formally defers it in PRODUCT.md — cost if wrong: a cook deletes a recipe with photos and it is gone; "data you can trust" is the stated phase and is silently skipped.
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"
- ⚔️ [Strategy] "Still got the coriander?" (slice 4) fits the loop but breaks principle 3 ("infer; ask only when it matters") — `KitchenShoppingView+Plan.swift:25-38` puts a Yes / No / Ask-me-later question card on the Groceries tab per perishable, and Yes/No answers are the only way the app learns; three buttons on a card is also more than one primary action (principle 1). Coverage for the glue is 0% unit (`KitchenShoppingView+Plan.swift`, coverage.txt) — alternative: infer from the plan (cooked-from-plan = used) and from shop-mode ticks, surface the doubt as a pre-ticked "probably out" line the cook can untick — cost if wrong: Groceries becomes a quiz; cooks answer "Ask me later" forever and the inferred At-home list rots.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Tests] We assume Groceries' plan → list path is verified — all of it sits in untested glue: coverage.txt shows `KitchenShoppingView+Plan.swift` 0%, `KitchenShoppingView.swift` 0% (352 lines, over the ~300 smell line), `PlanGroceriesCard.swift` 0%, `ShopModeView.swift` 0%, `KitchenInventoryModel.swift` 41%. One-line mutation: change `addPlanNeeds()` to skip `planNeeds.add(to: shopping)`, or have `onNotNow` ignore `dismissedPlanNeeds` — only a nightly UI test could notice, and unit-only Build & Test would stay green — alternative: move the three decisions (add, dismiss, refresh) into a tested pure type like `WeekGroceryPlan` (100%) so the view is a shell — cost if wrong: the headline Phase 2 feature breaks and the PR gate stays green.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Assumption] My earlier entry today claimed "after Not now there is no manual way to bring the card back" — check `KitchenShoppingView.swift:31-32`: `dismissedPlanNeeds` is `@State` ("nothing stored"), so it resets when the view is rebuilt/app relaunched, and `needsMore(than:)` re-shows it when the plan grows. So the real risk is the reverse: a cook who taps Not now sees the card again on every relaunch (nag), and the 7-day window (`+Plan.swift:5-8`) still can't reach next week — verify on device which one is true before building the week switch.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [CI] The Dependabot/SHA-pinning item in the Queue treats `upToNextMajorVersion` ranges as the risk (project.pbxproj:3727-3744: 2.0.3, 8.9.0, 0.10.5) — true, and `git ls-files` shows no `Package.resolved`; but the nightly + TestFlight jobs resolve on every push to `main`, so the item order matters: a floating Kingfisher 8.x release can reach a signed TestFlight build before anything above it in the Queue lands. Move "commit Package.resolved" (one file, 5 minutes) ahead of theme/imports/library items — cost if wrong: an upstream minor release breaks or backdoors a signed build; the revert needs a new App Store Connect upload.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"

## 2026-11-21
- ⚔️ [Delete] Plan's "Add Week to Groceries" is gone (Groceries writes itself slice 5), so the only plan → list path is Groceries' card, which covers today + 6 days (`KitchenShoppingView+Plan.swift:9`) — a Thursday shop for next Mon–Sun gets Thu–Wed, nothing reaches two weeks out, and after "Not now" there is no manual way to bring the card back (challenger) — alternative: a week choice on the card ("This week / Next week"), or "Shop for this week" in Plan's ⋯ menu; refresh the card on plan changes — cost if wrong: weekly shoppers lose a path they had.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)

## 2026-11-21 (item pass: Groceries writes itself slice 4 "Still got the coriander?"; fixed: coriander filed as a dried spice so never asked, onions/eggs/butter/cured meat nagging, no honest way out in the shop → "Ask me later", undated legacy items bursting questions → not asked, inventory copy made "No" a lie → skipped, card id swallowing button ids, reload re-seeding mid-UI-test, double haptic)
- Not fixed (challenger nit): two spellings At home ("Coriander" + "fresh coriander") ask twice, and "No" on one leaves the other so the plan still trusts it — rare; revisit if TestFlight reports it.
- Not fixed (challenger risk): frozen meat/mince isn't known to be frozen (KitchenItem has no location), so it's asked every 3 days after a "Yes" — Yes could trust an item ~3× longer; wait for dogfood.
- Not fixed (challenger): the long-keeper word list (onion, eggs, butter, cured meats, citrus…) is hand-picked, not per-food shelf life — a better source is the food catalog gaining a keeps-for field.

## 2026-11-21 (item pass: Inbox 🟡 Reset clears preferences; fixed: list-pin test couldn't catch a new key → source scan of `@AppStorage` keys, Help FAQ didn't mention settings)
- Not fixed (speculative, challenger): links queued in the share extension's App Group inbox (`SharedImportInbox`) aren't cleared by Reset — if §4.1 counts them, §4.3 over-promises. → check §4.1 wording on the next Reset item.

## 2026-11-20 (item pass: Inbox 🟡 Keep screen awake; fixed: none blocking — reviewer + challenger agree the ordering holds with one window and both modes as full-screen covers)
- ⚔️ [Tests] We assume the wiring is covered — `KeepAwakeSettingTests` test the struct, but deleting AppRootView's `onChange` hooks or reverting CookingModeView to `isIdleTimerDisabled = false` fails no test (both reviewers); XCUITest can't read the idle timer — inject a screen seam into CookingModeView/AppRootView and unit-test the view's hooks, or accept — cost if we're wrong: the setting silently dies again. Same gap for ShopModeView's new `onChange(of: scenePhase)` (challenger 2026-11-20).
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Assumption] We assume iOS can drop `isIdleTimerDisabled` while the app is away (`ScreenAwakeHold.sceneChanged`) — unverified; check on a device whether it survives lock/unlock; if it does, the re-hold only matters for the visible inactive case — cost if we're wrong: harmless extra writes (challenger 2026-11-20).
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Break] We assume nothing else resets `isIdleTimerDisabled` while active — `UIImagePickerController` is widely reported to reset it on close (unverified; MadeItSheet/CameraPicker), and scenePhase stays `.active` so the root doesn't re-apply — re-apply on picker dismiss, or check on device first — cost if we're wrong: screen dims after a photo until the app is next reopened.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Break] We assume the switch never changes while a hold is up — true today (Settings unreachable from the full-screen covers); a future shortcut/Reset path there would make `end()` restore a stale value — make `end()` honour the current setting if that ever changes — cost if we're wrong: screen stuck on with the switch off.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)

## 2026-11-20 (item pass: Groceries writes itself slice 3 aisle order; fixed: an untick still taught the order (both reviewers), a top-up trip through two aisles dragged them to the front + blending could never flip an order (both; now touched aisles swap among their places), checkout/unpacking ticks taught a reversed route (now < 60 s ignored), shops deleted on another device kept their order (now pruned on load), §4.2 "at each shop" missed no-shop trips)
- ⚔️ [UX] To buy's sections follow the learned order too, with nothing on screen saying so — alternative: a small "In your shop order" caption, or shop mode only — cost if wrong: a cook wonders why sections moved.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Data] A store renamed on another device starts its order afresh on this one (only a local rename carries it) — cost if wrong: one trip to relearn.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Tests] No test fails if ShopModeView stops calling `learnAisleOrder` (rows don't show their aisle, so a UI test can't assert order) — cost if wrong: learning silently off until someone notices.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Spec] The latest trip wins for the aisles it touched (no damping for one odd detour) — chosen because blending can't flip an order — cost if wrong: one detour reorders until the next normal trip.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)

## 2026-11-20 (item pass: Groceries writes itself slice 2 I'm in the shop; fixed: Done cleared other stores' ticks (both reviewers), no way out but Done (now ✕ keeps ticks), ticked rows slid under the thumb (now tick in place))
- ⚔️ [Spec] BACKLOG said "ticked = at home automatically (no Put-away step)"; shop mode puts away on Done — per-tick put-away would make untick delete what was At home before the shop — alternative: per-tick with a "was it here before" memory (new stored state) — cost if wrong: one extra tap per trip.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Time] Leaving with ✕ (or killing the app) keeps ticks; the next trip opens with them already "in the basket" and that Done puts them away late — alternative: offer "Put away last trip's N?" on open — cost if wrong: a confusing count on the next shop.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Tests] No test notices if `ShopModeView` stops calling `awake.begin()` — the hold is unit-tested, the wiring isn't — alternative: a launch-arg hook the UI test can read — cost if wrong: the screen dims mid-aisle.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-20 (item pass: Groceries writes itself slice 1 plan → list; fixed: >999 g weeks stuck the card (both reviewers), top-up hid on a ticked line, unit synonyms double-counted, Clear checked → card re-asked the week (now Put away → At home), deleted item → card nagged (Not now))
- ⚔️ [Break] The card refreshes on appear and on list/kitchen/recipe-count changes — an iCloud plan change while Groceries is open, a recipe's ingredients edited, or midnight passing leaves it stale until the tab is reopened (`KitchenShoppingView.swift` onChange set) — alternative: observe plans + scene phase — cost if wrong: a briefly stale count, fixed by any tab switch.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Tests] Plan's "Add Week to Groceries" now tops up rather than doubling, but only the shared model is tested; removing `listItems:` from `MealPlanningView+Actions.prepareAddWeek` would stay green — alternative: retire Plan's button once Groceries owns the list (subtract), or a UI test — cost if wrong: Plan's button doubles again unnoticed. → Resolved 2026-11-21 (Groceries writes itself slice 5): Plan's Add Week button and its code are deleted; Groceries' "From your plan" card is the one path.
  → Owner (2026-11-25): Reject — resolved in 39bf095 (code deleted, Groceries slice 5)
- ⚔️ [Break] Adding N items saves N times (`addItem` per line: Core Data replace + blob + N haptics) — pre-existing on Plan's path, now behind a one-tap card — alternative: a batch `addItems` — cost if wrong: a stutter on a 30-item week.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Simplify] Plan counts the shown week, Groceries the next 7 days from today (meals earlier today not yet cooked included) — the two can show different counts — alternative: one window once Plan's button is retired — cost if wrong: mild confusion.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Break] "Not now" lives in memory: a relaunch brings the card back for an item the cook deleted on purpose — alternative: a stored dismissal (new on-device data → Privacy line) or a swipe "I have this" → At home — cost if wrong: one extra tap per launch.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)

## 2026-11-20 (daily challenger — Plan slices 5–6, the roadmap order, the owner queue; methods 1, 2, 3 (STRIDE: nudge `userInfo` is local-only, no finding), 6, 7, 8)
- ⚔️ [Strategy] Plan "swipe to match" is the right next thing while seven slices land in two days — it isn't: the loop's *Get* step (Groceries writes itself) is still unbuilt, and PRODUCT's dogfood gate ("a phase isn't done until the owner has used it for a week") has had no week: slices 1–2 (19 Nov), 5–6 (20 Nov), slice 4 (30-day memory of passed dishes + a Privacy §4.2 line + two reviewers) queued next (WORK.md Next action). A plan that doesn't produce a shopping list cooks no more dinners than one that does; "memory of passed dishes" is a new on-device store whose only benefit is a deck that already resets `passed` per deck (`PlanDeck.swift:52`) — "Would this make someone cook one more dinner, and how would we notice?" has no answer for slices 4–6 — stop Plan after slice 2/5, delete slice 4 from the Roadmap, start Groceries-from-plan, dogfood Plan for the week first — cost if we're wrong: a polished week-planner nobody's dinner is helped by, plus a privacy line we then have to maintain.
  → Owner (2026-11-25): Reject — resolved in 47a3e95 (owner 2026-11-20)
- ⚔️ [Strategy] "Busy night" (slice 6) belongs on the deck — it breaks two principles on the one screen the owner called "one minute on a Sunday": the screenshot `56-plan-deck-busy-web.jpg` shows *Plan it* and the filled *Busy night* in the same teal (`PlanDeckView.swift:183`, `.primary` while on) beside *Not this one* and *Leave Monday open* — four controls, two of them primary-looking (principle 1); and it is per-night data entry the app can infer (principle 3): `score()` already gives a weeknight quick dish +3 and a 45-min+ one −3 (`PlanDeck.swift:~214`), so the mark only changes outcomes at weekends and when someone cooks a 40-min dish on a Tuesday. BACKLOG Needs owner already asks "read your calendar to mark busy evenings… default manual" — the manual version shipped before the owner answered. The reason line also repeats the time the card already shows ("25 minutes" twice, same screenshot) — delete the toggle (Chesterton: it exists because Fill my week had no way to say "tonight is rushed"; "Not this one" already says it one dish at a time), or demote it to a text link like *Leave open* — cost if we're wrong: a fourth button on the calmest screen for a decision the weeknight rule already makes.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Break] Turning on Sunday Planning is a promise the app keeps — it isn't when iOS notifications are off: `NotificationSettingsView.swift:90-92` fires `requestPermission { _ in }` (result discarded), then `syncPlanNudge()` schedules regardless; if the cook taps *Don't Allow* (or had denied before) the switch stays On, nothing ever fires, nothing says so — the same view already keeps `notificationPermission` (`:14`) but this toggle doesn't read it. SFDIPOT/Platform: permission denied, Focus/Summary delivery, 18:00 inside a Focus — alternative: on denied, flip the switch back and show "Notifications are off for RecipeFinder — turn them on in Settings"; the premortem "three months later nobody got a nudge" lands here first — cost if we're wrong: the item's only metric (weeks with a planned week) is silently zero for every cook who declined the prompt, and nobody can tell why. (also → Inbox 🐞)
  → Owner (2026-11-25): Reject — resolved in 9a01bb5
- ⚔️ [Strategy] A Settings switch, off by default, is how the nudge reaches cooks — principle 3 ("no setup") says otherwise: `NotificationSettingsView.swift:10` `= false`, row 3 levels deep (Settings → Notifications → Sunday Planning, screenshot `55-notifications-sunday-planning-web.jpg`); the cook who needs it is the one who never opens that screen — alternative: ask once, in context, on the deck's closing card ("N dinners planned — nudge me next Sunday?") where the answer is obvious and the permission prompt has a reason — cost if we're wrong: a feature measured by opt-ins that only people already planning will tick.
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)
- ⚔️ [Tests] The tests would notice a broken Sunday nudge tap — they wouldn't: `SundayPlanNudgeTests.swift:105` fakes `schedulePlanNudge` as `scheduled.append((date, identifier))`, so the real builder (`NotificationManager.swift:197-199`: `userInfo["type"] = NotificationKind.planNudge.rawValue` + `weekStart`) and the tap router (`:377` `case .meal, .planNudge`) never run; `NotificationManager.swift` is 30% covered (nightly coverage.txt). One-line mutations — delete the `"type"` line, or drop `.planNudge` from the case — leave every test green, and the nudge then fires and opens nothing: exactly the "tap opened the wrong week" class the item fixed once already (CHALLENGES 20 Nov) — test the content builder (title/body/`type`/`weekStart`) and the route with a payload from it — cost if we're wrong: the notification's only job, opening Plan on next week, fails silently on device; UI tests can't deliver notifications.
  → Owner (2026-11-25): Reject — resolved in `planNudgeCarriesItsWordingTypeAndWeek` (NotificationManagerTests)
- ⚔️ [Rules] The "→ Owner" queue is fine to leave until the core loop is done — it's at 60 unanswered (`grep` of `→ Owner: Accept / Reject… / Later` in this file, minus the template) while BACKLOG Needs owner says 45, so the one line the owner reads understates the debt by a third; and by the day's count the unanswered include owner-blocking ones that agents keep building around (recurring "Friday pizza" silences the nudge — 20 Nov; swipe-up premise — Needs owner). Nothing builds on an Accepted verdict because nothing is answered: the challenger and the builder are now two agents agreeing with each other — answer or time out: PRODUCT says reversible decisions proceed on the recommended default after 72 h; apply that to challenges (anything older than 7 days with a recommended default is Accepted) — cost if we're wrong: the challenge loop becomes write-only and the "same model reviews itself" blind spot the owner set it up to cover stays open.
  → Owner (2026-11-25, B3): Accept → BACKLOG Queue "Weekly challenge triage"

## 2026-11-20 (item pass: Plan — swipe to match slice 4 30-day memory; fixed: passes kept past 30 days at rest (both reviewers), view reached LocalStore + untestable wiring, passes lost when the app is killed, a hand-planned dish stayed passed, a test that couldn't fail)
- ⚔️ [Break] One ✕ puts a favourite behind every fresh dish for 30 days — ✕ often means "not *this* night" (too long, same cuisine as yesterday), not "not this dish" (`PlanDeck.deal` ranks fresh before score) — alternative: memory lowers the score (−2) instead of the tier, or remember only dishes passed twice — kept the spec's tier rule; the 30 days are short and a passed dish still fills a night once fresh ones run out.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Delete] The daily challenge to drop slice 4 (above, 2026-11-20 strategy) → **Rejected by the owner 2026-11-20 ("Do it": build it, §4.2 line approved).**
  → Owner (2026-11-25): Reject — resolved in 47a3e95 (owner 2026-11-20)
- ⚔️ [Break] A restored backup (`merge`) or a synced plan doesn't forget a pass — only `addMealPlan` does; worst case a planned dish deals behind fresh ones for ≤30 days — accepted.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch

## 2026-11-20 (item pass: Inbox 🐞 Sunday Planning denied; fixed: stale note after allowing in iOS Settings, banner + note duplicated, negative copy, no VoiceOver announce, false test comment)
- ⚔️ [Break] Reverse case: switch On, then notifications turned off in iOS Settings — the switch stays On and keeps scheduling; only the generic banner explains. Next step: on appear, show the note when the switch is on and status is denied → Owner (2026-11-25, B9): Accept → BACKLOG Inbox "Permission truth"
- ⚔️ [Simplify] Groceries Reminders (and meal/expiry reminders) still ask-then-schedule-anyway (`addAskingPermissionFirst`) — same false promise; not touched (WIP=1) → Owner (2026-11-25, B9): Accept → BACKLOG Inbox "Permission truth"
- ⚔️ [Tests] The granted branch's `syncPlanNudge()` isn't pinned by a test (the foreground sync would hide its loss); a permission-provider seam would let a unit test cover it — accepted for now.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-20 (item pass: Plan — swipe to match slice 5 Sunday nudge; fixed: tap opened the week ending tonight, cancel-then-add race, two tests that couldn't fail, Reset/reload paths untested)
- ⚔️ [Key assumption] One dinner = "planned" — one repeating "Friday pizza" silences the nudge for good, while the item's measure is weeks with ≥3 planned dinners (`SundayPlanNudge.fireDate`) — nudge when fewer than 3 dinners are planned — cost if we're wrong: the cooks who most need a nudge never get one.
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)
- ⚔️ [Break] iCloud plans made on another device while this one is suspended don't re-sync the nudge, so it can fire for a week that's already planned; fixes itself next time the app opens — accepted (rare).
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)
- ⚔️ [Break] One-shot: a cook who doesn't open the app after the nudge fires gets no more nudges (arguably right for a lapsed cook); two opted-in devices each fire their own (setting is per device) — accepted.
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)
- ⚔️ [Break] "Next week" is Mon–Sun regardless of locale; a US Sun–Sat Plan week differs by one night — accepted (UK app).
  → Owner (2026-11-25, B9): Reject — rare / by design (UK week, one-shot nudge)

## 2026-11-19 (item pass: Plan — swipe to match slice 2 week photos; fixed: swap sent a dinner into the past, recurring dinner planned twice after a move, dead button for a deleted recipe, UI test counted nights mid-animation)
- ⚔️ [Break] Repeating dinners can't be moved from the photos, and "Take off" on a repeating copy (day list, pre-existing) is refilled by `propagateRecurring` on the next appear — now more often, since coming back from cooking re-fires `onAppear` — both reviewers — alternative: a per-week skip marker or moving the series (model change → owner) — cost if wrong: a removed weekly dinner comes back.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Simplify] Recipe lookup differs: photos match by id then name (`WeekDinners`), the day list by id only (`getRecipe`) — challenger — one shared helper — cost if wrong: after a re-import the photo shows the dish, the list doesn't.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Break] Two dinners in one slot (sync race) → photos and move take the first; a move then reveals the hidden one — challenger — cost if wrong: rare, confusing.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Perf] `weekNights` is computed in `body` (7 × recipe lookup); MealPlanningView is 327 lines — both reviewers / own count — cache on plan change, split the view — cost if wrong: small.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch

## 2026-11-19 (item pass: Plan — swipe to match slice 1 deck; fixed: VoiceOver reached the planner under the deck, dead-end closing copy, passed dish lost for the whole deck / "leave open" lost its dish, wrong exit side + double-tap planning an unseen night, 4 unguarded rules + seed-blind test, triple haptics, accessibility-size overflow, per-pair word sets)
- ⚔️ [Perf] `hasEmptyDinners` / `weekHasPlannedMeals` fetch the week in `body` and read `Date()` (button state only refreshes on the next render, e.g. not at midnight) — both reviewers — alternative: cache the week's plans in `@State` on appear / plan change — cost if wrong: small (7 × week meals). → Partly resolved 2026-11-21: `weekHasPlannedMeals` deleted with Plan's Add Week.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Break] A dinner synced in from iCloud while the deck is open is replaced when that night is planned (`savePick` → `addMealPlan` replaces the slot) — one reviewer, verified — alternative: skip occupied nights at pick time — cost if wrong: rare silent swap.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Test] UI test can't tell a pick landed on the right day as a dinner (`savePick` read by both reviewers, correct) — next slice's seven-photo week makes it visible to a UI test.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-19 (item pass: Cooking flow slice 3b named timers; fixed: finished timer locked its step, no in-app signal, 3 untested alert paths, paused label, capsule token)
- ⚔️ [Break] With timer notifications off (or denied) a finished timer is one haptic while the strip shows, nothing outside cooking mode (`CookingTimerStrip.swift`, `CookingTimers.swift` NotificationCookingTimerAlerts) — both reviewers — alternative: in-app sound, or "alerts off" on the pill — cost if wrong: overcooked rice.
  → Owner (2026-11-25, B9): Accept → BACKLOG Inbox "Permission truth"
- ⚔️ [Simplify] Two timer systems in cooking mode (named pills vs toolbar `RecipeTimerManager`) — both reviewers — question in Needs owner.
  → Owner (2026-11-25, B9): Later — answered with Needs owner "Two timers in cooking mode"

## 2026-11-19 (item pass: Cooking flow slice 3a resume; fixed: UI test matched exact "Finish"/"Back" labels)
- ⚔️ [Edge] Today "Cook this" restores against the navigation copy of the recipe before `.task` loads the saved one (`RecipeDetailView.swift:188-200`); if they differ the place is dropped and the cook starts from the top — accepted: safe failure (never a wrong step), rare.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Tests] UI test compares only "N of M" (Pre-Prep 2 vs Step 2 would pass) and doesn't check ticks inside cooking mode — accepted: ticks + index restore are unit-tested; restore is one assignment of both. Also a one-frame ingredient list before the jump (restore in `onAppear`) — not seen in screenshots.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-19
- ⚔️ [Strategy] Phase order is being honoured — it isn't: "Now — data you can trust" (Recently deleted, 4/4) has sat green on `agent/recently-deleted` waiting on the CloudKit schema deploy (WORK.md line 6), while the last 24h shipped five difficulty-cosmetics commits (`599cf903`, `532ecc7e`, `9cac1cd8`, `0df3dc41`, `66f7f577`) and a CookingModeView smell refactor (`45aa6dda`) — none moves "dinners cooked per week"; chip ordering in an *active-filters bar* serves no loop step — alternative: put the schema deploy at the top of Needs owner with a date, and make the Queue idle before more polish — cost if we're wrong: data-trust phase stalls indefinitely behind an owner step nobody is chasing, polish keeps compounding
  → Owner (2026-11-25, B2): Accept → BACKLOG Queue "Launch lane rule"
- ⚔️ [Assumption] Difficulty is "one list of three levels" — it is still a free string normalised by substring in 3 places (`RecipeWizardBuilder.swift:72-80`, used by `RecipeFilterCriteria.swift:74`, `SmartCollection.swift:56`, `DifficultyBarsView.swift:22`): "not easy", "uneasy", "easy-medium", "medium-hard" → Basic/Basic/Basic/Expert; unknown → Intermediate silently. `contains("easy")` is checked before `contains("hard")`, so "Not hard, easy" order flips results. Five commits today polished the *display* of a value whose *parsing* is wrong for imports — alternative: normalise once at import/save into the 3 levels (or an enum), delete the substring match everywhere else — cost if we're wrong: imported recipes land under the wrong filter and show the wrong bars
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Tests] Commit `0df3dc41` deleted `basicFilterFindsSnack` (QuickSnackSheetTests) in the same commit that changed the production value — the one test tying the snack to the Basic filter is gone; what remains asserts only `difficultyLevels.contains(snack.difficulty)`. One-line mutation: set snack difficulty to "Expert" → `contains` still passes. Also the test commit (`66f7f577`) and the fix were separate, so "red first" was real, but the test removed on the fix commit hides that the filter path is no longer covered — alternative: restore it as `filter(criteria Basic)` over `[snack]` — cost if we're wrong: snacks vanish from the Basic filter unnoticed
  → Owner (2026-11-25, B6): Accept → BACKLOG Inbox "Test seams"
- ⚔️ [Premortem] Quick snacks are "ephemeral, in-memory only" (`QuickSnackSheet.swift:210`, `RecipeStore.swift:36`) yet are handed to `onSnackAdded` to be planned. Three months on a cook plans "Apple" for Tuesday, relaunches, and the plan references a recipe id the store no longer has (`recipes` is rebuilt by `load()`). Nothing in tests covers relaunch with a plan entry whose recipe is gone; PRODUCT principle 7 ("app does the bookkeeping") breaks as a vanished meal — alternative: persist snacks as real (hidden-from-library) recipes or store the snack name on the plan entry — cost if we're wrong: empty or missing meal in the week on next launch (check what MealPlan does for unknown ids)
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Break] `CookingPlan.timerRegex` needs digits directly before the unit: "1½ hours", "an hour", "half an hour", "2 to 3 hours" (→2 min? it takes the first number only, `CookingPlan.swift:~95-120`: "2 to 3 hours" matches "3 hours" only, "10-15 minutes" → 15 not 10) give no/odd timers. Moved verbatim by the cooking-mode split (`45aa6dda`), which was "behaviour-preserving", so these bugs were carried over, not looked for — the cook-it-well step is the core job — alternative: add unicode fractions + "an hour/half an hour" + ranges (take the upper bound) to the characterisation tests, then fix — cost if we're wrong: no timer button on the recipes where timing matters most
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Delete] 172 `origin/agent/*` branches remain, nearly all merged ("leftover branches (auto-cleanup)" in WORK.md ×10) — no cleanup ran; every agent's `git branch -r` and fetch now carries them, and a stale `agent/batch` can be mistaken for live work — alternative: a nightly job deleting merged agent branches (GitHub "auto-delete head branches" doesn't apply without PRs; script `git push origin --delete` for branches reachable from main) — cost if we're wrong: slower fetches, confusion in the challenger's and builders' orientation steps
  → Owner (2026-11-25): Reject — resolved in `cleanup-agent-branches.yml` (GH013 fix is B1)

## 2026-11-18 (item pass: iOS 27 SDK warnings; fixed: isPresent comment named the wrong cause; reviewer 0 defects)
- ⚔️ [Tests] `BindingIsPresentTests.settingTrueLeavesTheValueAlone` checks the value, not whether a write happened — the key-path binding now writes the unchanged optional back on set(true) (old setter wrote nothing); alerts only ever set false (`View+ErrorAlert.swift:7`) — count writes in the test's `Box` if it ever matters — cost if we're wrong: a redundant state write
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Tests] Nothing exercises `ClipboardLinkProbe` with the key-path `detectPatterns` (`TodaySections.swift:308`); if the returned key path didn't compare equal the Today clipboard card would quietly never show — follows Apple's documented `contains(\.probableWebURL)` pattern; check on device — cost if we're wrong: clipboard card missing
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-18 (item pass: Smell Batch D screen 2 — RecipeSearchView split; fixed: requeue untested, weak/tautological tests; 0 regressions, reviewer 0 defects)
- ⚔️ Tests — view wiring has no push-CI test: `applyBrowseRequest` clearing `selectedCollectionID` (else "More Thai" shows an empty list with a collection picked) and `checkSharedImportInbox` calling the plan; only nightly UI tests reach it — same gap as screen 1 and Batch A.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- Not fixed (future risk, documented on the property): `filters` carries kitchen/collection fields that mean nothing there; a later direct `filters.activeCount` would miss the collection chip.

## 2026-11-18 (item pass: Smell Batch D screen 1 — MealPlanningView split; fixed: clock-change day and 24h edge untested, stale comment; reviewer 0 defects)
- ⚔️ Tests — the view-to-pure-type wiring (Add Week button/message from `WeekGroceryPlan`, `confirmAddWeek` iterating `candidates`, `dayContent` switch) has no push-CI test; only screenshot 02-plan and nightly UI tests reach it — same gap as Batch A slice 4 — cost if wrong: wrong count or empty state on Plan. → Resolved 2026-11-21 (Groceries writes itself slice 5): Plan's Add Week button and its code are deleted; Groceries' "From your plan" card is the one path.
  → Owner (2026-11-25): Reject — resolved in 39bf095 (code deleted, Groceries slice 5)
- Not fixed (kept on purpose, refactor not fix): Plan's "yesterday" empty state is anything within the last 24 hours, not the calendar day; `hasMealPlans(for:)` now runs on every render instead of short-circuiting (small scan, grows with uncleared recurring copies).

## 2026-11-18 (item pass: Me with character slice 4b — fixed: cook badges hidden when the log never reached the rung, same-day badges flooding the preview, future cooks, "Where it all started" above older rows, January-flaky year assertion; sweet chilli: hyphenated names)
- ⚔️ [Break] Story counts the cook log while the hero and badges sum `cookCount` — after deleting a cooked recipe the hero can say 8 meals while the story says "10 meals cooked" (`CookingStory.swift` vs `MeStats`) — one source for both (log), or label the story "cooks" — cost if wrong: two numbers on one screen. Accepted for now: the log is the history of what happened; the hero matches the badges by design (DECISIONS slice 1).
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Break] Story refreshes on `streak`/`recipes` changes only — an iCloud merge of past-year cooks that moves neither stays stale until Me reappears (`MeView.swift` onChange) — observe the log itself (it's `@ObservationIgnored`) — cost if wrong: an old moment shows up a tab-switch late.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Tests] Only badge lines open anything (spec: "tap to open the moment"), and badge line → shelf has no UI test — first cook / milestone lines could open that week's cookbook page once cooks link to recipes — cost if wrong: a dead-looking row; low.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-18 (daily challenger)
- ⚔️ [Strategy] "Taste fingerprint" is on the roadmap because the owner unparked Me — but `docs/PRODUCT.md:53-54` still lists *taste fingerprint* under **Parked**, Me appears in neither the loop table nor the phases, and `origin/agent/me-taste-story` (f72de15 + 3a9b77a, 652 + 127 lines, 5 axes, ~100 hand-written English keywords) is built anyway. Last 2 days on main (`git log --since=2.days`, scopes): me 7, groceries 7, import 7, **cooking 0, plan 0**; WORK.md still lists "Cook: next slice" as not started (In progress, line 6). The Parking-lot exit test (PRODUCT Discipline 2, "how would we notice?") has no answer for a fingerprint — alternative: update PRODUCT.md to say what Me is for in the loop (Remember) and cap it at the hero + cookbook, park fingerprint/story again, and make the next lane item Cooking flow step 2 — cost if wrong: Phase 1's one screen that decides "did I cook tonight?" stays half-finished while the profile gets a radar chart.
  → Owner (2026-11-25): Reject — resolved in 40253df (Me) + Cooking flow 0e81fd8..c1cafb8
- ⚔️ [Break] "Rules are visible and simple, so a trait never appears for a reason the cook couldn't guess" (`TasteFingerprint.swift` doc comment, branch `agent/me-taste-story`) — the name rule has no exclusion: `spicyNameWords` contains "chilli" (line 179) and line 141 ORs it in with no `notHotLineWords` check (that list, line 177, guards ingredient lines only), so "Sweet Chilli Chicken" is **Spicy** while the same text as an ingredient is excluded (tests cover only the ingredient line, `TasteFingerprintTests.swift:42`). Likewise "fish"/"rice"/"radish" in `steamedNameWords` silently remove Baking from any name containing them, and every list is English-only while the library now holds FR/ES/IT/DE/PT/JA imports (Tester 1 slice 3) — those recipes score nothing, so a non-English cook sees "You lean towards quick cooking — 9 of 15" from the only trait that is numeric. The headline is a claim about the person, shown on their profile and shareable — alternative: derive traits from fields the app already trusts (time ≤ 30 min → Quick, `cuisine`, `category`, tags) and drop name/ingredient keyword guessing, or hide the card below ~10 cooks — cost if wrong: a confident, wrong sentence about someone's taste, which is exactly what an Instagram-feel app can't afford.
  → Owner (2026-11-25): Reject — resolved in `notHotNamePhrases` (TasteFingerprint, slice 4a)
- ⚔️ [Premortem] "Cook it well" is the north star's step 4 and its screen hasn't moved: `screenshots-preview/06-cooking-mode-web.jpg` (2026-11-18 05:25Z) shows the same design as the 2026-11-13 main image — "Gather your ingredients", 4 of 5 rows with no amount ("Ripe bananas", "Plain flour", "Light brown sugar", "Butter, melted"), no per-step ingredient, Next in blue-on-blue. Plan (Phase 2) is `04-meal-plan-web.jpg`: a *Meal Planner* month calendar whose day-one state is "No Meals Planned for This Day" (principle 4: an empty state), not the week-of-photos PRODUCT.md promises. Three months out the likeliest reason cooks didn't cook more: the polished screens (Me, Groceries tabs) sat around a cooking mode that makes you read a list you can't act on. `CookingModeView.swift` is 4 % covered (`coverage.txt`, main @ 613677b) so a change there is unprotected too — alternative: freeze Me/Groceries polish until Cooking flow slice 2 (per-step ingredients with amounts, timers) lands, and add one UI test "open recipe → Cook → reach last step → Made it" to push CI — cost if wrong: the dogfood gate ("used it on the phone for a week") passes on the profile and fails on dinner.
  → Owner (2026-11-25): Reject — resolved in Cooking flow 0e81fd8, 4d04ae3, c1cafb8
- ⚔️ [CI] Yesterday's staleness point is unchanged and now worse: the `screenshots` (main) release is still from 2026-11-13T09:28Z — five days, 36 images — while `screenshots-preview` has 56 (adds Made it, Cookbook, Discovery 0–3, At home, Me next-up, taste). Anyone following BACKLOG step 6b/this routine's own instructions to "look at main's screenshots" sees no Cookbook, no Discover feed, no Kitchen, and the old Me — alternative: `screenshots.yml` also runs on main pushes touching `Views/**` (it already produces the images on every branch), or the preview run publishes to `screenshots` when its branch lands — cost if wrong: reviewers and the owner judge main from a five-day-old picture. (Raised 2026-11-17, unanswered; not repeating the rest.)
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"
- ⚔️ [Tests] The Me rebuild shipped with logic tested and wiring not: `MeHeroCard.swift`, `ProfileBadgesSection.swift`, `ProfileView.swift`, `MeView.swift`, `ProfileSettingsView.swift` and `KitchenAtHomeView.swift` are all 0 % in the nightly unit coverage (main @ 613677b: app 27.16 %, 15 880/58 471 — down from 27.18 % on 11-17 while the test target grew to 98.48 %). Mutation: delete the `updateProfile` call in `ProfileSettingsView`'s Save, or make `MeHeroCard`'s rename commit a no-op on focus loss → no push-CI test fails; only UI tests that push CI doesn't run per commit (CHALLENGES 11-17 entries already concede this for three different screens). The count of "accepted, not fixed — needs a view-model seam" notes keeps growing and nothing has been scheduled — alternative: one batch item "view-model seams for Me/Groceries/Today" and a rule that a new screen's primary action gets one push-CI UI smoke test — cost if wrong: TestFlight builds go out on every app push (`testflight.yml`) with unchecked buttons.
  → Owner (2026-11-25, B6): Accept → BACKLOG Inbox "Test seams"
- ⚔️ [Threat] Still open from 2026-11-17, not acted on and not answered: `HTMLFetcher.swift:36` buffers the whole response with `session.data(for:)` (no size cap, only the 30 s timeout) in both the app and the Share extension, whose jetsam limit is far lower; images already have a 10 MB cap (`RemoteImageFetcher.swift:49`). Foreign-recipe import (slice 3) just widened the set of pages people will paste — alternative: `session.bytes(for:)` with a 5 MB cap — cost if wrong: Share-extension import silently dies on a heavy page and reads as "import is broken".
  → Owner (2026-11-25, B5): Accept → BACKLOG Inbox "Import resource limits"

## 2026-11-18 (item pass: Me with character slice 4a — fixed: baking powder/steamed buns as baking, dried herbs as fresh, optional/mild chilli as spicy, ties to spicy, five empty bars, buffalo mozzarella, VoiceOver row wrapper, UI test not proving the trait)
- ⚔️ [UX] Shares overlap (one butter chicken can be Spicy, Comforting and Quick at 100% each) — TasteFingerprint.swift `from(recipes:)`; rows read as a breakdown that doesn't add up — alternative: label rows "of your meals" or normalise — cost if wrong: a cook wonders why it's 160%.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [UX] One dominant trait draws a thin sliver, not a blob (48-me-taste: Quick 60%, others ≤27%) — TasteFingerprintCard.swift `TasteShape` floor 0.06 — alternative: floor ~0.15 or sqrt scaling — cost if wrong: the shape looks broken rather than characterful.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Break] `TasteTraitRecipesView` has no empty state if every recipe behind a trait is deleted while the list is open — rare; Back still works — cost if wrong: a blank screen with a title.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch

## 2026-11-18 (item pass: Me with character slice 3 — fixed: ladder rungs crowded Next up, Today's badge hidden after its card closed, pager ignored the tapped row, unreachable empty state, VoiceOver "slash")
- [Function] Captions under badges use fixed 11pt and titles cut at 88pt at accessibility sizes — pre-existing `BadgeCard` sizing; revisit with a Dynamic Type pass.
- [Performance] Profile recomputes shelf/earned/next-up (24 badges) in `body` — trivial cost and kept live with badge unlocks; move to state if Profile grows.
- [Function] See all collapses each time Profile is pushed — on purpose (the shelf is behind it); remember the choice if testers ask.

## 2026-11-18 (item pass: Me with character slice 1b — fixed: UI test passed with saving broken, cursor left text behind, "Mary Ann" re-split, draft lost on leaving the tab, disabled PrimaryButton, test name in screenshots)
- ✅ closed 2026-11-28 (Settings › Profile removed, design pass Me) — [Function] Settings › Profile's name needs Save; Back with an edited name discards it while the hero's field saves on tap-away — explicit Save kept on purpose (a form), revisit if testers lose edits.
- [Function] If `.onAppear { fieldFocused = true }` doesn't take, the field shows without a keyboard and only Done/tap-in closes it — not seen in the Screenshots run; a keyboard assertion would be flaky with CI's hardware keyboard.
- ✅ closed 2026-11-28 (Settings › Profile removed, design pass Me) — [Tests] Settings › Profile Save has no test (thin glue onto `updateProfile`, which `ProfileManager` tests cover).

## 2026-11-17 (item pass: Kitchen you can find slice 2 — fixed: "N ingredients" counted unlisted use-by items, tag hit area reached the minus button)
- [Function] Today's link and the expiry reminder land on Groceries' search suggestions if text was left in the field — shared with the reminder path; clear the field on a side change if a cook trips on it.
- [Data] Use-by items with no alert (fresh, not low) aren't listed on At home and an "In kitchen" tag on one can land on the empty state — pre-existing, such items arrive only via restore/sync.
- [Tests] `testGroceriesReachesAtHomeInOneTap` taps the first "In kitchen" tag, not Saffron's; the Spinach assertion passes on a simulator that already has plain items. UI tests run per-push shards + nightly.

## 2026-11-17 (item pass: Me with character slice 1 — fixed: "dinners" → "meals", streak-only hidden, streak stale after iCloud merge, UI assertion that couldn't fail)
- [Function] "Cuisines tried" counts a category when cuisine is missing — pre-existing badge rule with its own test → Needs owner.
- [Simplify] `CookingStreak.cooksThisYear` now has no reader — kept for slice 4 ("your cooking story"); delete if that slice doesn't use it.
- Not fixed on purpose: >9,999 meals (unrealistic), long names wrap, contrast of white on the six chef colours measured 4.6–6.7:1.

## 2026-11-17 (daily challenger)
- ⚔️ [Strategy] The lanes are on the roadmap — PRODUCT.md says "Now: data you can trust", then Phase 1 Cook, then Phase 2 Plan; the Queue's top item is **Me with character** (BACKLOG Queue line 1) and 13 of the last 19 app-code commits are the RecipeDetailView split (`git log --since=2.days`: e3ba711..2ce0a78, Batch A, 4 slices of pure refactor + pinning tests). *Cooking flow* has been 🚧 since 2026-11-15 with one landed slice, Plan (Phase 2) has no commit, and Recently deleted (4/4 of "Now") sits unmerged waiting on an owner-only CloudKit schema deploy (WORK.md). Me isn't a loop step, and nothing says how it moves dinners cooked/week — the Parking-lot exit test (PRODUCT Discipline 2) fails on "how would we notice" — alternative: next slice is Cooking flow step 2 (per-step ingredients + timers), Smell batches only when a lane is blocked, and the CloudKit deploy goes to the top of Needs owner as a single 🙋 with the exact click path — cost if wrong: a month of polish on a profile page while the one screen that decides "cooked tonight?" (cooking mode) ships half-done to testers.
  → Owner (2026-11-25): Reject — resolved in 40253df (Me) + Cooking flow 0e81fd8..c1cafb8
- ⚔️ [Strategy] Today is "one pick, what to do now" (PRODUCT table, principle 1) — `16-today-web.jpg` (main) shows **six** tappable things above the fold on day one: *Start a streak*, *Cook this →*, *7 pm*, *Shuffle*, *Plan it*, and the stats card chevron, plus a "Your cooking · 0 week streak · 0 cooks this week" card (principle 4: an empty-state number, and a streak chip offering a streak the cook hasn't earned). The card also says "Start by 6:30 to eat at 7" at "Good morning" — the pick is a 30-min soup under a morning greeting — alternative: one button on the pick ("Cook this"), time and Shuffle behind a long-press/ellipsis menu, hide the stats card and streak chip until the first cook — cost if wrong: Today (the tab testers land on) trains "browse around" instead of "start cooking".
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [CI] "Run Screenshots and LOOK at the images" (AGENT_LESSONS 8, BACKLOG step 6b) rests on images that are current — the `screenshots` release asset `01-recipes.png` was last updated 2026-11-13T09:28Z (`gh api repos/AsadK47/RecipeFinder/releases/tags/screenshots`), four days and 40+ commits ago (Recipes toggle, Keep browsing, cuisine chip, My Cookbook, cooking-mode rework). `06-cooking-mode-web.jpg` still shows the old "Gather your ingredients" list with 4 of 5 rows missing amounts ("Ripe bananas", "Plain flour"…); there is no Recipes Discover/My-recipes, Cookbook or Made-it image at all in the 20 assets — alternative: screenshots job runs on every main push touching `Views/**` (or nightly with a freshness line in the Log), and a "stale > 48 h" check in the reviewer routine — cost if wrong: reviewers and this challenger sign off on screens nobody has seen rendered.
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"
- ⚔️ [MASVS-PLATFORM] Opening a shared `.recipefinderrecipe` is safe because the file read just works — `ContentView.swift:62-67` does `Data(contentsOf: url)` inside `.onOpenURL` with no `startAccessingSecurityScopedResource()`, though the target sets `LSSupportsOpeningDocumentsInPlace = YES` (`project.pbxproj:3318`, so Files/iCloud Drive hand over a security-scoped URL); the other three file entry points all call it (`DataManagementSettingsView.swift:257`, `OtherAppImportSection.swift:70`, `PhotoImportSheet.swift:136`). Likely result: a recipe opened from Files/iCloud/Mail-in-place shows "couldn't be opened" (the alert at :73 masks it as "damaged"). Same line reads the whole file synchronously on the main actor with no size cap before `JSONDecoder` — alternative: scope-access + `defer stop`, size check (e.g. ≤5 MB) and decode off-main — cost if wrong: the one share-a-recipe path between two cooks fails silently-ish, and a multi-GB file hangs the UI. (Traced, not run on device — Inbox 🐞.)
  → Owner (2026-11-25): Reject — resolved in `ScopedFileAccess` (DECISIONS "Recipe file open")
- ⚔️ [Threat] STRIDE-DoS on the web-import boundary: images are size-capped (`RemoteRecipeImage.maxBytes` = 10 MB, `RemoteImageFetcher.swift:49-54`), but the HTML fetch is not — `URLSessionHTMLFetcher.fetch` (`HTMLFetcher.swift:36`) uses `session.data(for:)`, buffering the whole body, with only a 30 s timeout (`RecipeImportPipeline.swift:68`); `RecipeParser.parse(html:)` then runs regexes/JSON-LD over all of it. A hostile or just huge page (the import URL is user- or clipboard-supplied, `ClipboardRecipeLink`) can stream hundreds of MB in 30 s; the same pipeline runs in the Share extension, which iOS jetsam-kills at a far lower memory ceiling than the app — alternative: `session.bytes(for:)` with a 5 MB cap (same pattern already written for images) and a Content-Type check — cost if wrong: import from a bloated page kills the extension with no error, which testers read as "import is broken".
  → Owner (2026-11-25, B5): Accept → BACKLOG Inbox "Import resource limits"
- ⚔️ [Tests] Coverage says the tests check logic, not screens: app target 27.18 % (15 596/57 379) vs test target 98.46 % (`coverage.txt`, main @ cb87467). The Phase-3 headline, `DiscoveryChapterView.swift` (199 lines), `TodaySections.swift` (662), `TodayIntroCards.swift`, `NotesStepView.swift` (646) and `ImportView.swift` are all 0 %; one-line mutation "swap the two branches in the Discover|My recipes toggle / drop `Shuffle`'s action" → no unit test fails, only nightly UI tests (which skip-when-already-cooked, see the slice-4 entry). With the Recipes feed now the product's Instagram-feel promise, a wiring bug there ships to TestFlight on the next main push (testflight.yml uploads on every app-code push) — alternative: one UI smoke test per tab on push CI (launch → tab → primary control exists/acts), counted against the ≤10 min budget — cost if wrong: broken primary buttons found by the owner on a phone.
  → Owner (2026-11-25, B6): Accept → BACKLOG Inbox "Test seams"
- ⚔️ [Delete] 147 `origin/agent/*` branches exist, 11 already merged into main (`git branch -r | grep -c agent/`; `--merged origin/main`). The Inbox 🧹 "delete by hand — proxy refuses" line is from 2026-11-09, eight days unanswered, while CLAUDE.md says every `agent/<slug>` push triggers CI; leftover branches are noted per-item as "auto-cleanup" in WORK.md but nothing does it. Chesterton: they were safety nets for unlanded work — but 136 unmerged ones (many named for landed items: `my-cookbook-2`, `detail-split-b/-c/-d`, `cuisine-chip`, `keep-browsing-pop`) are noise that makes "open `origin/agent/*` branches" (this routine's own input) unreadable and invites resurrecting superseded code — alternative: a scheduled workflow that deletes `agent/*` branches merged or untouched for 14 days (workflow change → owner) — cost if wrong: a reviewer or agent picks up a stale branch (e.g. `reset-store-copies`) as if current.
  → Owner (2026-11-25): Reject — resolved in `cleanup-agent-branches.yml` (GH013 fix is B1)

## 2026-11-17 (item pass: Tester 1 slice 3 — foreign recipes; fixed: 1h05 times, portions dropped as servings, brand names, header-less steps dropped, JA counters/ranges, hour words, unanchored servings regex)
- ⚔️ [Assumption] The units listed cover what foreign pages write — French "CS"/"CC" capitals, Japanese "時間" hours, German "Becher" and Japanese "杯" (bowl) aren't mapped, so those lines keep their amount in the name — alternative: add them when a tester's paste shows them — not done: ambiguous ("CS" vs a name, 杯 isn't a fixed measure) — cost if wrong: a few lines need a manual amount.
  → Owner (2026-11-25, B5): Later — wait for a tester report

## 2026-11-17 (item pass: 🐞 opening a recipe file; fixed: fallback copy, real 5 MB bound, two-tap race, extension case, test temp files)
- ⚔️ [Assumption] Files hands `onOpenURL` an already-downloaded file — `RecipeFileExporter.read(from:)` reads with a plain `FileHandle`, no `NSFileCoordinator.coordinate(readingItemAt:)` (Apple's pattern for in-place documents, which also triggers an iCloud download) — alternative: wrap the read in a coordinated read — not done: unconfirmed on device, the error now tells the cook to let it download — cost if wrong: an iCloud-only file fails the first tap.
  → Owner (2026-11-25, B5): Accept → BACKLOG Inbox "Import resource limits"
- ⚔️ [Attack] A shared file's `imageURL` (any http URL, `RecipeFileExporter.decode`) is fetched when the recipe shows, so the sender can learn when it was opened (Information disclosure) — alternative: drop or ask before loading a shared file's remote image — not done: existed before this change, out of scope — cost if wrong: a read receipt the cook didn't agree to.
  → Owner (2026-11-25): Accept → BACKLOG Inbox 🐞 drop remote imageURL on file import
  → Builder 2026-11-26: image-only fix built (agent/shared-file-image) but parked — the file's `sourceURL` is auto-refreshed on every open (same receipt) and the missing image makes the refresh sheet nag → BACKLOG Needs owner "Shared recipe file read receipt"

## 2026-11-17 (item pass: Tester 1 slice 2 — Badges from Today; fixed: mid-transition cover, untestable scroll, badge row kept after all earned)
- ⚔️ [Strategy] "Your cooking" now has two chevron buttons that both lead to badges (stats → Cooking sheet with every cooking badge; next-badge row → the shelf) — alternative: whole card → shelf on the next badge, streak explanation moved to the shelf — not done: the Cooking sheet is the streak's only explainer and the tester asked for the badge link, not for the sheet to go — cost if wrong: Today keeps one more tap target (ties to the daily challenger's "six tappables" point above).
  → Owner (2026-11-25, B10): Later — dogfood week
- Not fixed: the 450 ms settle delay in `ProfileView.handleShelfRequest` is a timing guess; a request left by backing out of Profile within it fires on the next Profile visit.

## 2026-11-17 (item pass: Smell Batch A slice 4 — detail actions split; challenger 0 defects)
- ⚔️ Tests — `RecipeDetailView+Actions.recordCook` wiring (assign `recordingCook()`'s result, then sync/persist/Made it) has no push-CI test; dropping `recipe = cooked` only fails nightly `RecipeFinderHabitLoopUITests`, which skips when already cooked today — a view-model seam would let a unit test catch it — cost if wrong: Made it/review prompt read a stale cook count.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- Not fixed (pre-existing): the one-cook-a-day rule lives only in `RecipeModel.recordingCook`; `PersistenceController.recordCook` (`PersistenceController+RecipeWrites.swift`) increments unconditionally with its own `Date()`, so any future caller that skips the model rule double-counts in the store.

## 2026-11-17 (item pass: Smell Batch A slice 3 — fixed: tints + notes link untested, factRows test home; reviewer 0 defects)
- ⚔️ Simplify — `RecipeDetailCopy.shortTime` replaces " hours"/" hour", but its only inputs (`prepTimeDisplay`/`cookTimeDisplay` via `DurationFormatter.label`, `RecipeFormatters.swift:80`) already say "hr" at 60+ min, so those two replacements are dead (pinned as-is in a refactor) — drop them with the recipe-times Smell — cost if wrong: none.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ Break — `RecipeDetailCopy.facts(for:)` hides an empty cuisine but shows an empty difficulty/category as a blank value over its caption (unchanged from before the move) — hide empty facts the same way? — cost if wrong: a bare "Category" caption on imports with no category.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
  → Resolved 2026-11-28 by Design pass (6) (`agent/design-recipe`): `facts(for:)` is gone; the page shows times + servings only.

## 2026-11-17 (item pass: Smell Batch A slice 2 — fixed: one-tap timer start untested, pass-through test of TimeExtractor)
- Not fixed (speculative, no `.xcstrings` yet): `RecipeCookHistoryCard` builds its Label from a `String`
  (`RecipeDetailCopy.cookCount`), not a `LocalizedStringKey` literal — revisit when localisation lands.

## 2026-11-16 (item pass: 🟡 Keep browsing pop — fixed: open recipe stayed on screen; 0 defects in the fix)
- Not fixed (speculative): the `.openRecipe` deep link (`openPendingRecipeIfAvailable`) resets the path but doesn't
  close Filters/Collections sheets or rebuild the stack — untested whether a row-pushed recipe stays underneath.
- Not fixed (refactor, own commit): `dismissBadgeSheet` now exists in 3 UI test files → move to a shared XCTestCase
  extension next time a UI test file is touched.

## 2026-11-16 (item pass: tester feedback 1 slice 1 cuisine chip — fixed: stack pop, spellings, sheets, import parsing)
- ⚔️ Tests — the cuisine request applied from `onAppear` (chip tapped on a recipe opened from Today or Me, Recipes
  never opened) has no test; the UI test starts in Recipes (`RecipeFinderSheetPresentationUITests`) — add a Today-path
  UI case when Today's shelves are stable — cost if wrong: chip switches tab but shows the unfiltered list.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ Tests — the UI test saves "American" onto the first seed recipe on the simulator (no store reset under
  `-ui-testing`), so later tests on that sim see a 5-fact card and the chip — cost: a position-based test drifts.
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"
- ⚔️ Simplify — the chip repeats the facts card's Cuisine and shows even when only this recipe has that cuisine; a
  lowercase value reads "More italian recipes" — consider hiding below 2 matches / title-casing — cost: small.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ Structure — `RecipeBrowseRequest` sits in `Views/Main/AppTab.swift` (no new file without Xcode) and
  `RecipeSearchView.swift` is ~490 lines → Smell Batch D already lists it.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"

## 2026-11-16 (item pass: Recipes toggle + Today "Keep browsing →" — fixed: Keep browsing landed on an old detail or search results, My-recipes default rested on a moot test reason, toggle shown when it did nothing, scroll carried between sides, feed built while hidden, UI test asserted nothing)
- ⚔️ [Copy] "Not feeling it?" frames tonight's pick slightly negatively — the owner's own wording (PRODUCT.md, option D).
  → Accepted.
- ⚔️ [Data] *My recipes* is the whole library A–Z, so the cook's own recipes sit among 332 bundled ones (the deleted preview put own + favourites first).
  → Later: own + favourites first on My recipes.
- ⚔️ [Discoverability] "Keep browsing →" shows only under a tonight pick, so a brand-new cook (no pick) doesn't see it; the toggle still does.
  → Accepted.
- ⚔️ [Structure] `RecipeSearchView` is ~470 lines (smell threshold ~300).
  → Smells list: Extract the filter state into a value + the header/mode picker into views.

## 2026-11-16 (item pass: 🟡 Inbox nutrition 0 g → 0% — fixed: NaN/negative unpinned, infinity trapped in `Int(_:)`)
- ⚔️ [Break] A trace that prints as 0 g still shows 1% RI — `NutritionLabelFormat.percent` rounds any positive value up
  to 1% while `macro`/`salt` print 0.04 g fat as "0.0" and 0.004 g salt as "0.00" (NutritionLabelFormat.swift:20) — show
  "<1%" (common on UK packs; challenger from memory, unchecked) or take the % from the shown amount — cost if we're
  wrong: a label line that contradicts itself on near-zero nutrients. Not changed: it's a copy/product call, not the bug.
  → Owner (2026-11-25, B12): Accept → BACKLOG Inbox "Look & accessibility fixes"

## 2026-11-16 (item pass: My Cookbook slice 3 — fixed: name on the clear end of the card's shade, landscape photos upscaled ~1.33×, "today"/"yesterday" baked into a kept picture, see-through placeholder card, system PNG instead of a 1080×1350 JPEG, dead-end render error, tautological pixel test → real render tests, CGSize in a Domain file)
- ⚔️ [Privacy] The recipe *file* share strips rating/cook count/photos (`RecipeFileExporter.swift:10`), while the cookbook card shares exactly those; the policy never describes outbound sharing (§7.3 promises a description before "sharing" ships). The app sends nothing itself — the user picks the destination — so no text was changed (legal text = owner guardrail); question in Needs owner.
  → Owner (2026-11-25): Reject — resolved in d4f516e (Privacy 7.3)
- ⚔️ [Tests] The share step lives in `testZZCaptureCookbook`, which push CI skips (UI tests run nightly/Screenshots only); unit tests now cover the render, but the button→sheet path is checked once a day.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-16 (item pass: Docs refresh slice 5 — fixed: 10 overclaims in CHANGELOG entries (Reset photo clear-up sounded like single deletes, onboarding, #16 cause unproven, share-extension cookies, fallback picture, "only"), 5 missing 14 Nov sync entries, parser silently dropped malformed lines / typo'd headings / unclosed fences / empty file, `fill` duplicated the page with END before START, tests missed week rounding, order, Behind-line escaping)
- ⚔️ [Verify] CI never runs `tools/test_website_behind_the_build.py` or `--check` (build.yml ignores `tools/**` and `*.md`); a malformed CHANGELOG reaches main unless the lander runs `--check` (step 8 says to; the website run fails loudly). Adding a small ubuntu job is a workflow change → owner.
  → Owner (2026-11-25, B1): Accept → BACKLOG Inbox "CI hardening"
- ⚔️ [Simplify] whats-new (`whats-new-copy.json`) and Behind the build (CHANGELOG "For you") are two per-item user lines; whats-new could read the CHANGELOG instead of the JSON.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Copy] The renderer curls `'` but leaves straight `"…"`, so quotes mix on the page; inline Markdown would show literally (none today).
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Publish] Sync entries (14–15 Nov) describe photo sync and the new policy while the website `privacy.html` is still stale and the CloudKit Production schema isn't deployed — the website session should publish Behind the build after privacy.html updates.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)

## 2026-11-15 (item pass: My Cookbook slice 2 — fixed: View all badges landed on a Me with no badges (both reviewers), VoiceOver read "5 slash 24", a UI assertion that couldn't fail, seeded cookbook disagreed with "N cooks this year", line stale over New Year, row squeezed at accessibility sizes, "?" avatar)
- ⚔️ [Data] The cookbook counts `recipe.cookCount`, the line counts the cook-date log — older libraries whose counts predate the log can show more cooks on the pages than "this year" suggests — alternative: one per-cook record (slice 3, model change → owner) — cost if wrong: two numbers that don't match.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Simplify] Me → profile row and Me → ⚙︎ → Settings → Profile now open the same screen — drop the Settings row in Me 3/3.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Break] "Earn it here" from the pushed badge pager switches tab but leaves Me on Profile, so the next visit to Me opens on Profile, not the cookbook — minor; pop on earn if testers notice.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Loop] The one line uses the self-picked chef type ("Home Cook"), not an earned title ("Spice Explorer"); `rawValue` as display text is a localisation smell.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch

## 2026-11-15 (item pass: My Cookbook slice 1 — fixed: name on the clear end of the shade, page height clipped large text, lines rebuilt per render and stale over midnight, nothing showed more pages exist, headline squeezed at large text, cookbook keyed off the gear's flag, no same-date order test, seed trap on duplicate ids)
- ⚔️ [Break] Page picture = last-added own photo without checking the file exists — a synced row whose file isn't on this device shows the art instead of the web picture (same as `heroImageName` today) — alternative: pick the last photo that resolves — cost if wrong: art instead of a picture on some pages.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Break] `RecipeModel ==` ignores `lastCookedAt`/`name`, so a sync merge that only moves a cook date reorders the cookbook on the next visit to Me, not live — accepted: changing `==` touches every list diff.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Loop] Me still has two primary actions (cookbook + profile form/Save) — next slice moves profile, badges and chef type one tap deeper.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Tests] No unit test fails if Me's `navigationDestination` or `refreshCookbook()` is removed — caught only by `testZZCaptureCookbook` in the Screenshots run; `42-cookbook-one` depends on `testZCaptureMadeIt` running first. `RecipeStore.swift` now 347 lines (DEBUG seeds) — extract them in the Smells batch.
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"

## 2026-11-15 (item pass: ephemeral link import — fixed: test wiped the real shared cookie jar and never checked cookies, comment said nothing else used the shared cache, this run's site cookies survived Reset)
- ⚔️ [Break] Reset clears older builds' recipe-site cookies/cache — the share extension ran imports in its own process (`ShareViewController.swift:130`), so its container's legacy jar/cache isn't cleared by the app — alternative: clear them on next extension launch — cost if wrong: stale cookies stay on disk in the extension container until reinstall (no new ones are written).
  → Owner (2026-11-25, B5): Later — wait for a tester report
- ⚔️ [Break] Reset clears "copies of website pictures" (policy §4.3) — Kingfisher's own disk cache of network pictures is not cleared by Reset (predates this change) — alternative: clear `ImageCache.default` in Reset — cost if wrong: policy overstates Reset.
  → Owner (2026-11-25): Accept → BACKLOG Inbox 🔴 Reset clears the picture cache
- ⚔️ [Tests] No test fails if the Reset call to `clearSharedSessionData()` is removed (`DataManagementSettingsView.swift:310`, view code) — accepted: needs a Reset use case extracted from the view first (Smells batch).
  → Owner (2026-11-25, B6): Accept → BACKLOG Inbox "Test seams"

## 2026-11-15 (bug pass: 🐞 nightly UI tests cancelled at 30 min — fixed: 75 min for nightly/dispatch; nightly in its own concurrency group so it never queues main pushes)
- ⚔️ [Break] "Publish coverage" runs on a cancelled run's incomplete xcresult and fails in `xccov` — noise on a run that already failed.
  → Later (guard with an `xccov view` probe if it recurs once runs finish).
- ⚔️ [Break] No per-step timeout: a hung UI test burns the full 75 min of runner time, nightly only.
  → Accept (pushes stay at 30).

## 2026-11-15 (item pass: Recipes — endless discovery — fixed: preview of six A–Z air-fryer samples (now own + favourites first), a chosen sort still counted as browsing, Cook it again re-dealt the Recently cooked row and preview, untested browse/search switch (now `RecipeBrowse`), reshuffle test passed without the shuffle, 2–7 recipe libraries ended the "endless" feed, a renamed recipe dealt stale (pool `==` ignores names), loose similarity words, fixtures that made everything similar)
- ⚔️ [Loop] Tiles only open the recipe; PRODUCT "Feel" wants one tap to plan or cook from the scroll. Serves the loop via the detail page.
  → Later (next slice: double-tap/plan action on tiles).
- ⚔️ [Measure] Nothing records that a cook came from a discovery tile, so "recipes opened from discovery that get cooked" can't be counted on device yet.
  → Later; owner's week of use until then.
- ⚔️ [Data] Fresh install: "New to you" is the whole library, so the deal is effectively random and the end of a ~70-chapter cycle alternates "Dinner ideas" / "New to you".
  → Accepted.
- ⚔️ [Structure] A new favourite inserts a source at the front, shifting the round robin; two chapters of one kind can then sit together once.
  → Accepted (cosmetic).
- ⚔️ [Operations] `chapters` grows for the session (lazy stacks keep views).
  → Accepted until a long-scroll memory check shows a problem.
- ⚔️ [Cost] `DiscoveryPool.make` runs on the main thread per Recipes appear / library change; `kitchenMatches` re-normalises the pantry per recipe (older code). Budget in `PerformanceBudgetTests.discoveryFeedBudget`.
  → Accepted; move off-main if the budget or a device trace says so. Budget failed in CI (0.96 s / 0.5 s): match words now built once per term (`KitchenRecipeMatcher.MatchTerm`), pager skips spent deck heads → green.

## 2026-11-15 (bug pass: 🐞 #16 froze on the badge reveal after a web import with sync just on — history read + recipe-copy merge moved off the main thread)
- ⚔️ [Assumption] The freeze was main-thread Core Data work after each iCloud import burst; not proven (no device log). Fix may be incomplete, follow-up = MirroredSnapshot loads off main, or skip reloads until the CloudKit import Event ends, if timing/MetricKit shows them (the other 7 list reloads and viewContext's automatic merges still run on main; slow steps now log under "Diagnostics").
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Data] Optimistic locking (`NSMergePolicy.error`) did not fire in CI: an edit saved mid-merge to a field the merge writes (cook count, last cooked, favourite, rating, photos) can still be overwritten — only duplicated built-in recipes, only during the first sync, a few ms. Follow-up: write only differing merge fields after re-reading the row just before save. → Resolved 2026-11-15 (70dbaaf): premise wrong — that test's edit landed before the merge fired its faults; `anEditSavedAfterTheMergeReadTheRowsIsKept` edits after the read and locking fires.
  → Accepted for now (coordinator 2026-11-15); Inbox follow-up.
  → Owner (2026-11-25): Reject — resolved in 70dbaaf (premise wrong)
- ⚔️ [Would the tests notice] `mergeSyncedRecipeCopies`' own wrapper (sync guard, one pass at a time, background context) is untested: it needs a store mirrored to iCloud. Tests drive `mergeRecipeCopies` on a background context instead, including an edit saved mid-merge.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Time] `RecipeStore.load` now awaits the merge, so a recipe saved while a load runs can drop out of the list until the next load (the store keeps it). Not fixed: needs a "saved since this load's fetch" merge.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost

## 2026-11-15 (item pass: 🔴 photo files kept on other devices after a Reset elsewhere — fixed: legacy full-path photos read as unused; a sign-out purge looked like a Reset and could delete never-sent photos → now only files written before the last finished export − 10 min go)
- ⚔️ [Assumption] An iCloud sign-out purges the store file like a Reset; photos iCloud already had are cleared and come back as rows on sign-in — cost if wrong: they don't come back. Unverified on device.
  → Owner: device check (sync on, photo, wait a minute, sign out/in of iCloud, photo returns).
- ⚔️ [Gap] Photo rows that never exported survive a Reset elsewhere (row count > 0), so those files stay and may resurrect rows in iCloud later; a downloaded file stamped with a clock-ahead device's date can outlive the clear. Leftovers, not losses.
  → Accepted.
- ⚔️ [Cost] Each synced load does one extra whole-recipe fetch for references (the shared fetch swallows errors).
  → Accepted; revisit if PerformanceBudgetTests or 300+ libraries show it.

## 2026-11-15 (item pass: 🔴 history purged while sync is off — fixed: first cut counted a week of syncing launches, but an attached mirror may not export (signed out, iCloud full, offline); now purges only before the start of the last finished, successful CloudKit export)
- ⚔️ [Assumption] Purging history before the last export's start may also remove CloudKit's own checkpoint transaction; if the mirror treats that as an expired token it resets and re-sends survivors, so deletes made since could come back — same risk as Apple's 7-day sample purge while idle; unverifiable in unit CI — cost if wrong: off-period deletes undone.
  → Owner: device check (sync off, delete a recipe, wait >7 days or fake clock, sync on, confirm it stays deleted elsewhere).
- ⚔️ [Assumption] One `.export` success event covers all history before its start; if a large backlog is split across events, the first success moves the mark early — cost if wrong: part of a bulk off-period delete lost.
  → Owner: same device check with many deletes.
- ⚔️ [Tests] The `eventChangedNotification` wiring in `RecipeFinderApp.recordICloudExports` has no test (needs CloudKit); the rule and mark helpers do.
  → Accepted.

## 2026-11-14 (item pass: 🔴 photo removals while sync is off — rows now deleted locally so CloudKit sends the delete on re-attach)
- ⚔️ [Time] A removal made with sync off reaches iCloud only if store history survives until sync is back on — `RecipeFinderApp.swift:37-42` purges history older than 7 days at every launch, sync on or off — fix lands with the Inbox 🔴 "store history purged while off" — cost if wrong: after > 7 days off the photo row stays in iCloud forever (as before this fix). Both reviewers raised it.
  → Owner (2026-11-25): Reject — resolved in DECISIONS "History purge while sync is off"
- ⚔️ [Tests] Nothing checks CloudKit actually exports a delete made while the store was opened without the mirror (unit CI has no iCloud) — device check: sync off, remove a photo, sync on, confirm it's gone on the other device — cost if wrong: the fix is a no-op.
  → Owner (2026-11-25): Later — owner device check (BACKLOG Needs owner "Sync device checks")

## 2026-11-14 (item pass: Data safety 2/4 slice 4b-2b — fixed: two devices folding the same item at once each wrote their own fold of the kept row and deleted their other copy, so the last write lost the other device's quantity/stores; now a copy is deleted only once the stored kept row already holds it)
- ⚔️ [Data] A rename (or tick) on a copy another device is folding away at that moment is lost — the kept row is re-checked by key next load, but a concurrent rename races the delete — cost if wrong: one list line vanishes.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Data] Inventory, meal plans, collections not folded (expiry reminders keyed by id; slot day differs by time zone; same names allowed) — later slice if duplicates show up.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Data] Same-name copies made by backup restore or renaming show until the next load; with sync off they're never folded.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Time] A fold arriving from a remote change shifts list indices under index-based APIs (`toggleItem(at:)`), as remote deletes already do.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Platform] Changing the `canonicalUnit` synonym table between versions makes two builds group copies differently.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Tests] `aSaveAfterTheFoldDoesNotBringTheOtherRowBack` would pass with a pre-fold `lastKnown`; kept-copy add + fold in one load is unpinned.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-14 (item pass: Data safety 2/4 slice 4b-2a — fixed: pruning inferred deletes from a library diff, so a failed fetch then one save, or a stale load overwriting a newer one, would delete every synced photo in iCloud; now removed only where an edit/delete happens on this device)
- ⚔️ [Break] Copy merge keeps one hero — `RecipeCopyMerge.merging` (SyncMerge.swift:110) unions `photoNames` but keeps only the kept copy's `imageName`, so a custom hero on the losing copy leaves the recipe (pre-existing) — alternative: move the losing hero into `photoNames` — cost if we're wrong: a photo only one device had disappears from that recipe.
  → Owner (2026-11-25): Accept → BACKLOG Inbox 🐞 copy merge keeps the losing hero photo
  → Landed 6543b14..9f45133 (2026-11-26) as hero slot, not `photoNames` (fixed hero path would collide). Noted, not fixed:
- ⚔️ [Break] A hero the cook removed on the kept copy while a losing copy still holds it comes back as the hero after the merge (same as `photoNames` union today) — alternative: per-photo delete markers — cost if we're wrong: a removed photo reappears once.
- ⚔️ [Break] Both copies set an own hero before meeting: both use `RecipeImages/<id>.jpg`, `RecipePhotoSync` keeps the newer file, the older photo is gone before the merge runs (pre-existing) — alternative: unique hero file names — cost if we're wrong: one of two hero photos is lost.
- ⚔️ [Break] `oneCopyEach` shows the first copy, not the one the merge keeps, so text edits made while two copies coexist can land on the losing copy and be dropped (marks and photos survive; pre-existing).
- ⚔️ [Break] Orphan photo rows are never collected — a delete whose pass never ran (app killed, sync off at the time) leaves its row in iCloud forever (bytes only; never shown, download needs a referencing recipe) — alternative: a sweep of rows no recipe references, run only after a full import is known complete — cost if we're wrong: iCloud quota slowly used by dead photos.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost

## 2026-11-14 · Data safety 2/4 slice 3b-1 (reload on iCloud changes) — fixed: a list cleared on another device was re-added from the kept copy on reload (empty-store refill now only on the first load of a session); recipes reloaded via `refresh()` skipped dedupe (now `load()`); captured-var mutation in a test closure. Noted, not fixed:
- **Cleared elsewhere while this app was closed** still comes back at launch (empty store at launch = recovery/unfinished import is the safer guess). Needs a store-level "erased" marker — slice 4 (dedupe) or Data safety 4/4.
- **`ProfileManager.loadProfile` on an emptied store** saves a fresh profile and syncs it back; clears the cached photo on each reload (re-read lazily).
- **No test for CloudKit bookkeeping transactions** (author set, only NSCK* entities): can't be produced in a unit test; the app-entity filter is the guard.
- **Reload list in `RecipeFinderApp.reloadOnICloudChanges` untested** (thin glue): a manager left out won't refresh until relaunch.
- **History read on the main thread, never purged** — fine at current sizes; purge with the sync toggle slice.

## 2026-11-14 · Data safety 2/4 slice 3b-2a (merge same-id recipe copies) — fixed: edits/deletes hit one arbitrary copy before the merge (now every row with the id); merge faulted the whole library on main every load (now only ids the fetch held twice, batch `recordIDs(for:)`). Noted, not fixed:
- **Unuploaded copies wait** for the next import or launch (an export finishing changes only CloudKit bookkeeping, so no reload). Could listen to `eventChangedNotification` — later slice.
- **3+ devices with partial views** can both merge into the same kept copy at once; CloudKit keeps the last write, so one device's cook marks can be lost.
- **`populate` round-trip** turns a nil `imageName` into "" and writes back `mapToRecipeModel`'s defaults for missing fields on the kept copy.
- **`mergeSyncedRecipeCopies` untested** beyond its sync-off guard: CloudKit record ids can't be produced in a unit test; the pure plan is tested.
- **Record names assumed stable** across a zone reset / account change — not checked.

## 2026-11-14 · Data safety 2/4 slice 3b-2b (opt-in sync switch) — fixed: Reset after sync was turned off warned "this device only" though CloudKit would send its deletes once sync is back on (now an "ever synced" flag, kept through Reset); policy claimed recipe photos sync (they don't yet) and §3.1/§9.1 ignored iCloud copies; Reset could lose the sync choice if killed mid-way (now `clearAll(keeping:)`). Noted, not fixed:
- **Launch wiring untested**: nothing fails if `applyAtLaunch` moves after the database opens or the switch writes `key` instead of `wantedKey`; both are one-liners in `App.init` / `ICloudSyncSection`.
- **Changes made while sync was off** (incl. "kept copy wins" deletes) will be sent to iCloud when it's turned back on; the off→on copy doesn't say so.
- **No live sync status** (syncing / iCloud full) — needs `eventChangedNotification`; later slice. History purge also still pending (slice 4).

## 2026-11-14 · Data safety 2/4 slice 4a (store-history purge) — fixed: comment claimed the tracking checkpoint is never purged (it can be after ≥7 idle days), purge test passed via the expired-token branch whatever the author filter did (split into a kept-checkpoint test + an expired-checkpoint test). Noted, not fixed:
- After ≥7 idle days with sync on, the first launch reloads every list once (expired checkpoint).
- Sync on but history not uploaded within 7 days (offline, iCloud full, off→on, clock jump) relies on CloudKit's expired-history recovery (full re-sync) — Apple's sample does the same; untestable in CI.
- Launch wiring (`purgeOldStoreHistory` call, order vs tracking) untested; purge also runs in the unit-test host.

## 2026-11-14 · Data safety 2/4 slice 4b-1 (recipe photo sync) — fixed: `recipes = recipes` self-assignment (compile error); every stored photo was written to disk, so a removed photo came back on every pass (now only photos a recipe here shows); a hero saved mid-pass could be overwritten by the older iCloud copy (re-checked just before writing); Reset deleted recipes before photo rows (now photos first); 20 MB cap untested (test). Noted, not fixed:
- Newer-wins compares this device's file dates with other devices' clocks: a row dated in the future (clock set ahead) beats later local edits of that photo. Rejected for now: content hash + per-device "last synced" record (bigger); revisit if seen.
- Removed photos/recipes keep their rows in iCloud (storage, privacy) and duplicate rows for one path aren't merged → 4b-2 pruning. Reset racing an in-flight pass can re-add rows (unreferenced, never written to disk; 4b-2 prunes them). Reset leaves `RecipeImages/` files (pre-existing).
- A received photo shows once its view redraws (library re-published; SwiftUI may skip an unchanged `RecipeImageView` until it reappears).
- Wiring (`syncPhotosWithICloud` after load/save, sync-on `mirrorRecipePhotos`) untested — CloudKit can't run in unit tests. Test photos are tiny, so external (CKAsset) storage isn't exercised.
- TestFlight uses the Production CloudKit environment: `CD_RecipePhotoEntity` (and the v16 record types) need the schema deployed there before testers' sync works — owner step.

## 2026-11-14 · Data safety 2/4 slice 4b-2c (erased elsewhere while closed) — fixed: `iCloudRules` read a main-actor property from a nonisolated closure (now `@MainActor`); added a test that reopening the same file keeps its name (the premise). Noted, not fixed:
- **Same-file purges are followed at launch**: iCloud sign-out/account change, deleting the app's iCloud data, or a CloudKit zone reset empty the same file; if that lands before `load()`, the kept copy becomes `[]` and offline edits that never uploaded are lost (mid-session purges were already followed). Could keep the old copy one extra launch.
- **Device restore / new phone** copies the store file and UserDefaults together; a CloudKit reset purging the restored store before first load is followed instead of refilled. Speculative.

## 2026-11-14 · 🐞 Reset leaves photo files + recent searches — fixed: photo folder was deleted even when erasing recipes failed (now only after `deleteAllRecipes()` returns true); renaming the searches key would have dropped every cook's recent searches (kept the global key, Reset clears it). Noted, not fixed:
- **In-flight writers**: a web-picture download (`imageLocalization`) or photo-sync pass running at Reset can recreate `RecipeImages/` and write an orphan file (or, narrowly, re-save one photo row) after the delete. Fix: cancel/await both tasks before deleting.
- **No test drives `resetToDefault`** (private view code): removing the photo-delete call fails no test. Fix with a testable Reset use case when Reset is next touched.
- **Failed photo delete is only logged**; Reset still shows success. Main-thread delete may stall on a huge library.
- **Other devices keep their files** after a Reset that erased every device (photo sync never deletes files) — still in Inbox.
- `attemptedPictures` isn't cleared: a re-import of the same recipe in the same launch gets no offline picture copy until relaunch.

## 2026-11-13 · Data safety 1/4 slice 3c (meal plans → MealPlanEntity) — fixed: Reset left weekly reminders firing (now cancelled); added sub-second relaunch test. Noted, not fixed:
- **Reset wiring untested:** reverting the view to `.reload()` would bring plans back (rows outlive `clearAll`); a
  `DataResetter` seam the view calls would make it testable — same gap for collections/cook dates.
- **Shared `viewContext`** save/rollback (same as 3a/3b).
- **Recurring copies grow forever** (`clearOldMealPlans` keeps every recurring copy); each save now diffs all rows.
  Pre-existing; cap/purge later. *(2026-11-20: Clear Past Plans now keeps only each series' newest copy.)*
- **Rows missing id/recipeId/date are skipped silently** — safe while the kept copy exists (it replaces them); log
  or count them before the blob is dropped.

## 2026-11-13 · Data safety 1/4 slice 3d (shopping list + grocery stores → Core Data) — fixed: an unreadable stores blob left the store list empty (now rebuilt from item tags, test added); item rows get a name tie-breaker. Noted, not fixed:
- **Reset wiring untested** (same as 3c): reverting the view to `.reload()` would bring rows back.
- **Rows can come back** if the app is killed between `LocalStore.clearAll()` and `removeAllShoppingData()`, or after
  Reset on an older blob-only build then upgrading (unmarked key + no blob keeps rows) — `MirroredSnapshot` rule.
- **Store rename = delete + insert** with a fresh UUID (stores match by name); sync (2/4) must dedupe by name.
- **Shared `viewContext`** save/rollback and whole-list rewrite per edit (same as 3a–3c).

## 2026-11-13 · Data safety 1/4 slice 3e (kitchen items + inventory → Core Data) — fixed: Reset only `reload()`ed (would have kept the whole kitchen once in Core Data; now `removeAllKitchenData()` + cancels expiry reminders); an old item blob without `dateAdded` decoded a new `Date()` each launch → rows rewritten every launch (now a fixed fallback, test added). Noted, not fixed:
- **Reset wiring + expiry-reminder cancel untested** (same as 3c/3d): `DataManagementSettingsView` and `NotificationManager.shared` have no seam; a later `ResetService` item should own this.
- **Duplicate-id cleanup** keeps the first row in sort order (a nameless sync duplicate may win and be overwritten) — no data lost, same as 3d.
- **Shared `viewContext`** save/rollback and whole-list rewrite per edit (same as 3a–3d).

## 2026-11-13 · Data safety 1/4 slice 3f (badges → EarnedBadgeEntity) — fixed: a corrupt badges blob dropped the old shown list (celebration could pop again; now unioned in on load); a single quiet unlock never saved its shown flag (pre-existing; now marked before the unlock's save); relaunch tests now share one store; Reset drops queued celebrations (test). Noted, not fixed:
- **Downgrade + Reset on an older build, then re-upgrade** brings old badge rows back (no kept copy, flag unset) — `MirroredSnapshot` rule, same as 3d.
- **Unreadable store on a fresh install**: badges earned that launch stay in memory only (same as siblings).
- **Shared `viewContext`** save/rollback; rollback path untested (same as 3a–3e).
- **Backups don't carry shown-celebration ids** (pre-existing); **unknown badge ids** keep only id + date (title/icon rebuilt bare; UI lists `BadgeType.allCases` only).
- **Backup badge with `isUnlocked: false`** now loads as earned (presence already decided unlock checks).
- **A non-silent unlock writes the store twice** (unlock, then shown) — fine at ~30 rows.

## 2026-11-13 · Data safety 1/4 slice 3g (profile → ProfileEntity) — fixed: Me's `onChange(of: profileImage)` saved back the photo it had just loaded on every visit (pre-existing re-encode; would now rewrite the external Core Data file + kept copy each time) — the manager now keeps the decoded image and ignores saving that same image (test). Noted, not fixed:
- **Photo stored full size** (pre-existing: 12–48 MP camera JPEG, now held in memory and compared at launch) — downscale to ~512 px on save; a polish item, changes what's stored.
- **Unreadable store on a fresh install / after Reset**: profile edits stay in memory that launch, success haptic still plays (same as siblings; `MirroredSnapshot.save` doesn't report).
- **Sync (2/4)**: the store keeps one row and deletes other-uuid rows, so two devices would delete each other's profile — 2/4 must merge/pick by date.
- **Tests**: the external-storage path (>100 KB) isn't exercised by the in-memory store; `setIfChanged` and `unlockWelcomeBadge` (shared init only) are unpinned; Reset wiring in `DataManagementSettingsView` untested (same as 3c–3f, `ResetService` item).
- **Reset kill window** between `clearAll()` and `removeProfile()` can bring the name back (same rule as 3d; running the `remove*()` calls before `clearAll()` would close it for every manager).

## 2026-11-13 · Data safety 2/4 slice 1 (sync-safe `MirroredSnapshot`) — fixed: a save brought back rows deleted on another device (unchanged-here + gone-from-store now dropped); an empty shared store overwrote the kept copy (now refilled from it). Noted, not fixed:
- **Kept-copy-ahead / first move is add-only and the copy wins on shared ids**: rows deleted meanwhile come back and other devices' newer edits to those ids roll back. Accepted (nothing lost); a persisted base would fix it.
- **Empty-store refill** also undoes a real "everything deleted on another device" for this device's rows.
- **Sync on→off** must stop CloudKit mirroring before the 1/4 rule replaces the store (slice 3).
- **Reset while syncing** wipes every device; rows not yet imported come back (slice 3 UI must say so).
- **`copyIn` re-read during an import** can fail the check → session runs on the kept copy (then add-only next launch).
- **Merged rows not shown until next `load()`**; `syncActive` is per-load — slice 2 reloads on remote change.
- **Duplicate ids**: first wins, no log.

## 2026-11-13 · Data safety 2/4 slice 2a (sync rules wired into managers) — fixed: the badge store lists rows by id, so adding the kept copy always failed its re-read check and badges stayed on the kept copy for good (now checked by id, any order; test). Noted, not fixed:
- **Duplicates by meaning**: "Eggs" added to the kitchen/shopping list, or the same meal slot filled, on two devices gets two UUIDs → both kept; managers' name/slot dedupe only runs on add (slice 4 dedupe should cover these too).
- **Store names as ids**: "Tesco" vs "tesco" from two devices both survive; a rename on one device leaves the other's item tags pointing at the old name.
- **Category fix-up on load** (Kitchen/Shopping) saves straight away — two app versions normalising differently would flip values between devices.
- **Tests** don't run a manager save under sync (`applyEdits` covered only in `SyncMergeTests`) and don't distinguish a wrong id closure.

## 2026-11-13 · Data safety 2/4 slice 2b (one shared profile) — fixed: filling a missing photo from another device's row brought a removed photo back (fill dropped); added a test that fails if the constant sync id is replaced by the uuid
- **Stale in-memory profile** until remote-change reload (slice 3): a device still holding its own profile overwrites the iCloud one on its next save — last writer wins.
- **"Oldest" uses each device's clock** (`createdDate`): a wrong clock picks the wrong profile, but every device picks the same one.
- **New device names itself before iCloud's profile arrives** → that edit loses to the older named profile.
- **Reset under sync** can be undone by an offline device pushing its old named row (named beats empty); slice 3's Reset copy must warn, and Reset should turn sync rules into "erase everywhere".
- **Every write deletes other rows**: a concurrent edit on another device can be dropped by CloudKit's merge.

## 2026-11-13 · Data safety 2/4 slice 3a (CloudKit container, sync off) — fixed: history tracking can't be dropped without the store going read-only → root CLAUDE.md hard constraint; relationship rules of the model check now tested. Noted, not fixed:
- **CI builds unsigned** (`CODE_SIGNING_ALLOWED=NO`): a bad iCloud profile only shows in the TestFlight run after merge — check it.
- **No test drives `retryWithoutSync` or `.shared`'s launch flag**: a CloudKit load failure can't be produced reliably in an unsigned simulator; the fallback mirrors `attemptStoreRecovery`'s reload pattern.
- **The model check is ours, not Apple's**: a rule it misses fails at load with sync on → falls back to local (no data moved).
- **History never purged** while sync is off, and turning history on isn't a model change so no `StoreBackup` copy is taken — small (one transaction per save); purge in a later slice.
- **After a fallback `SyncPreference` still says on** — slice 3b's status must show "off on this device".

## 2026-11-12 (item pass: Today+ 2/3 slice 1 — fixed: two ranking tests passed with their rule deleted, item skipped once rows were full though a shown recipe used it, device-locale list/weekday mixed into English copy, seeded UI-test items kept stale dates on a reused simulator)
- ⚔️ [Matching] "Use it up" reuses the shared-word matcher, so expiring "Milk" can pair with "coconut milk" and "Chicken stock" with "chicken breast" — exact-term match for expiring items if owner sees odd pairs — cost if wrong: a pairing that doesn't use the item.
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Smell] `UseSoon` re-derives days-to-expiry (with injected now/calendar) beside `KitchenInventoryModel.daysUntilExpiry` (Date()/Calendar.current), and the Plan tab's `PantryExpirySuggestions` is a second expiry→recipe matcher — consolidate in a Smell pass — cost if wrong: Kitchen and Today disagree on "soon".
  → Owner (2026-11-25, B11): Later — decide after a real week of shops (design guess, nothing lost)
- ⚔️ [Time] Today left open past midnight keeps "tomorrow" until the next refresh (same as the Tonight line) — refresh on `.NSCalendarDayChanged` — cost if wrong: one stale day word.
  → Owner (2026-11-25, B10): Accept → BACKLOG Inbox "Today refresh"

## 2026-11-12 (item pass: Today+ 2/3 slice 2 — fixed: recurring dinners showed as empty and could be planned over, overnight-backgrounded "Plan it" dated today, "Plan it" could replace an existing dinner, date circles clipped at AX sizes; review: Voice Control label, picker empty-state action)
- ⚔️ [Flow] Tapping a planned day opens Plan on today, not the tapped day (no date deep link) — pass the date through `onOpen(.plan)` — cost if wrong: tap Saturday, land on Thursday.
  → Owner (2026-11-25, B10): Accept → BACKLOG Inbox "Today refresh"
- ⚔️ [Structure] Two week-strip looks: Plan's per-meal coloured dots on calendar weeks vs Today's single dot on a rolling 7 days — shared `DayCell` in a Smell pass — cost if wrong: "planned" reads two ways.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"
- ⚔️ [Tests] Which day "Plan it" uses and the Tonight exclusions are wired in TodayView (only the nightly UI test covers the view) — view-model seam — cost if wrong: plans tonight instead of tomorrow, caught late.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-12 (item pass: Today+ 3/3 — fixed: UI test missing @MainActor (Swift 6 compile), "cooks this week" stale after a new week (streak only recomputed on a cook — now reloaded on appear/return), weekly pick repeated on shelves, Signature Dish copy implied any cook counts, duplicated cooking-badge set)
- ⚔️ [Flow] When the weekly pick is tonight's card, "Try something new" hides rather than showing the next-lowest pick — cost if wrong: one less suggestion that evening.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [Time] Today left open across Sunday→Monday keeps last week's streak/pick until the next appear/return (same as other Today cards) — cost if wrong: stale numbers until reopened.
  → Owner (2026-11-25, B10): Accept → BACKLOG Inbox "Today refresh"

## 2026-11-12 (item pass: Badges 1/2 slice 1 — fixed: ProfileSheetTests still used the removed `.badge` case (compile), pager ids not unique per page, ring metrics stale until Me reappears, Domain→View `tab` dependency, button copy promised "Add a recipe"/"Plan a meal" but only switches tab, catch-all group, VoiceOver "slash", header trait, 44pt close, year on dates, same-date tie-break test, UI test asserts pager closed; screenshots: clipped/grey locked titles)
- ⚔️ [Flow] "Go to Recipes and tap +" switches tab but doesn't open the "+" sheet — post a notification ContentView turns into `showAddRecipe` — cost if wrong: one extra tap.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Operations] VoiceOver pages the badge pager with a three-finger swipe only; "3 of 24" is the one cue — add next/previous accessibility actions — cost if wrong: VoiceOver users see one card.
  → Owner (2026-11-25, B12): Accept → BACKLOG Inbox "Look & accessibility fixes"
- ⚔️ [Structure] Pager medallion + progress ring hand-build `ZStack { Circle(); Image }` with literal 156/170 sizes instead of extending `IconBadge` — fold into slice 2's reveal medallion — cost if wrong: drift between shelf, pager and reveal.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Structure] `.onReceive(NotificationCenter.publisher)` in ContentView is Combine (repo bans it); `.openToday` copied the existing four lines — move all five to an async `notifications(named:)` loop in a Smell pass.
  → Owner (2026-11-25, B14): Accept → BACKLOG Smells "Batch H"

## 2026-11-12 (item pass: Badges 1/2 slice 2 — fixed: quick flick didn't close the full-screen reveal (UI audit helper swiped the label), confetti haptic on top of the reveal pattern, fixed-28pt title ignored Dynamic Type, no scroll at AX sizes, 8 s auto-close under VoiceOver, a CMMotionManager per view init, shine sweep animated gradient points (may not interpolate) → offset, resting shine washed the pager icon in the Simulator)
- ⚔️ [Flow] The reveal waits only for Made it and "+"; it can try to present over another cover (cooking mode when the cook was already recorded today, onboarding) and stall the queue with `pendingCelebration` set — one "is anything else up?" signal or present from the top-most screen — cost if wrong: badges silently stop revealing until relaunch.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch (🐞 if a tester hits it)
- ⚔️ [Tests] View wiring is untested: deleting `guard !closing`, hard-coding full motion, or passing `isAnotherSheetUp: false` stays green (pure rules are tested, not their use) — cost if wrong: a double dismiss swallows the next badge.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Structure] Chesterton: a `.large` sheet would give native flick-to-close for free; chose a cover for the "full-screen" spec + custom drag — cost if wrong: a gesture to maintain.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Time] Tilt baseline is set on the first reading and never reset (posture change / return from background leaves the shine at an edge until the pager reopens); "settle toward the Me tab" drops straight down (no tab bar under a cover, none on iPad).
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch
- ⚔️ [Data] Placeholder art (Pictures 1/4 slice 2) is keyword-based: "Radish Cake" [Starter] gets cake art, "Scallion Pancakes" [Side] breakfast art, "Pad See Ew"/"Char Kway Teow" fall back to fork & knife; soup glyph (`humidity`) is weak; hashed colours can coincide with a cuisine colour — cost if wrong: a few odd-looking tiles until Pictures 3/4 gives bundled recipes real pictures.
  → Owner (2026-11-25, B13): Later — Me isn't a loop step; revisit after launch

## 2026-11-12 (item pass: Data safety 1/4 slice 1 — fixed: store copies went into the iCloud/device backup (now excluded), pruned after copying (now makes room first, so a new copy is never pruned and the upgrade keeps disk headroom), prune failure logged as backup failure, bare `try?` cleanup, tests defaulting to the real Application Support)
- ⚔️ [Structure] The file copy is consistent only while nothing else opens the store at launch (share extension doesn't today); if a widget/extension ever shares it, switch to `replacePersistentStore` (SQLite backup API).
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Flow] Nothing restores from `StoreBackups/` yet (no user/support path), and `.corrupt-*` files from recovery are never pruned — a "Restore earlier copy" in Settings → Data could come with Data safety 3/4.
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Time] Before first unlock, store reads fail and `attemptStoreRecovery` moves a healthy store aside (pre-existing, not this change) — check `isProtectedDataAvailable` before "recovering".
  → Owner (2026-11-25): Accept → BACKLOG Inbox 🔴 no store recovery before first unlock
- ⚔️ [Tests] `olderModel()` pins the model before current (now `RecipeModel 15.mom`); bump it whenever `.xccurrentversion` moves.
  → Owner (2026-11-25, B6): Accept → BACKLOG Inbox "Test seams"

## 2026-11-12 (item pass: Data safety 1/4 slice 2 — fixed: Swift `Int` stored as Integer 32, servings default 1 vs struct 4, four entities without an `id` (CloudKit duplicates can't be deduped), test only checked entities exist (now every attribute + type), Recipe v15==v16 not pinned)
- ⚔️ [Docs] Root CLAUDE.md's `valueForUndefinedKey: isSampleRecipe` hint now names 16, but reverting to 15 would show as missing `*Entity` errors instead — reword when slice 3 starts reading the entities.
  → Owner (2026-11-25): Reject — resolved in CLAUDE.md now names RecipeModel 17
- ⚔️ [Format] `recipeIDs` / `stores` are plain Binary; slice 3 must JSON-encode them (`docs/DECISIONS.md`).
  → Owner (2026-11-25): Reject — resolved in CollectionStore.swift JSON-decodes `recipeIDs`

## 2026-11-12 (item pass: Data safety 1/4 slice 3a cook dates — fixed: kept blob was a dead fallback (now kept current + refills an empty store), failed save/read lost cooks (now unmarks → next launch moves them), failed Reset delete resurrected history (now a pending wipe retried each launch), relaunch test reused one container)
- ⚔️ [Data] `merge` (backup restore) uses set semantics, so two cooks at the same instant in a backup collapse to one, unlike the migration's multiset rule. Pre-existing; practically unreachable (`Date()` per cook).
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Data] `CoreDataCookDateStore.save` rolls back the shared `viewContext` on failure, which would drop any other unsaved change there; other writers save immediately, so none today. Revisit when more managers write to viewContext (slice 3b+).
  → Owner (2026-11-25, B15): Later — revisit with Data safety 3/4 (backups); nothing lost
- ⚔️ [Tests] Reset wiring (`resetToDefault` → `removeAllCookDates`) is untested; the view calls `.shared` directly (pre-existing).
  → Owner (2026-11-25, B6): Accept → BACKLOG Inbox "Test seams"

## 2026-11-12 · Data safety 1/4 slice 3b (collections → CollectionEntity) — noted, not fixed
- **Sync (2/4) breaks "the kept blob is never behind the store".** Once CloudKit adds rows this device's blob lacks,
  `MirroredSnapshot`'s blob-wins rule (differs → replace, fallback → replace next launch) would delete synced rows
  everywhere. 2/4 must drop the blob path (or make it add-only) before turning sync on. Cook dates' refill has a milder
  version (re-adds dates deleted elsewhere).
- **Shared `viewContext`:** store saves also commit/rollback other pending viewContext edits (same as CookDateStore).
  A private context per store would isolate it — revisit with 2/4.
- **Integrity check re-reads the same context**, so it checks memory, not disk (same as LegacyBlobMigration).
- **Whole-list rewrite per edit** on the main thread; fine for realistic sizes (rows untouched unless changed). A
  crafted backup with repeated ids makes rows churn but stay consistent (pre-existing BackupMerge gap).
- **Two migration helpers** (`LegacyBlobMigration` add-only for cook dates, `MirroredSnapshot` whole-list); flags now
  in separate namespaces. Port cook dates only if it shrinks code.

## 2026-11-11 (item pass: Today+ 1/3 slice 1 — fixed: ambiguous `quickMinutes`, shuffled pick repeated on shelves, shuffle index drifting on refresh, night-time copy, unused eat-time storage)
- ⚔️ [Time] The Tonight line is computed when Today re-renders — TodayView.swift `content(_:)` reads `Self.now()` in body; left open, "Start by 5:40" still shows at 5:55 — `TimelineView(.everyMinute)` around the line — cost if wrong: stale advice until the next state change.
  → Owner (2026-11-25, B10): Accept → BACKLOG Inbox "Today refresh"
- ⚔️ [Break] "Cook this" + "Shuffle" share one HStack (TodaySections.swift hero card) with no large-text fallback — `ViewThatFits` → VStack, plus an AX-size screenshot — cost if wrong: squeezed buttons at AX3–AX5 on SE width.
  → Owner (2026-11-25, B10): Later — dogfood week
- ⚔️ [UX] "Quick tonight? 12 under 30 min" counts every quick recipe but Shuffle reaches 3 and the line isn't tappable — make it open a filtered list (Today+ later slice) — cost if wrong: a number that promises more than it shows.
  → Owner (2026-11-25, B10): Later — dogfood week

## 2026-11-11 (item pass: Today+ 1/3 slice 2 — fixed: eat-time picker vanished once the time passed / for untimed recipes and sat on lines it didn't change (now a separate "Dinner at" pill), late dinners lost their start line at 6pm, VoiceOver read the timing twice, three pills with no large-text fallback)
- ⚔️ [Tests] TodayView passing the stored `eatAt` into `TonightTiming.line` is only checked by the Screenshots UI test (not in push CI) — a view-model seam would let a unit test catch it — cost if wrong: picked time silently ignored until the nightly run.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Locale] "8 pm" / "Start by 5:40" are spoken 12-hour by spec; 24-hour locales still see them — `Date.FormatStyle` if owner wants locale times — cost if wrong: reads oddly outside UK/US.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)

## 2026-11-23 (item pass: Settings nav bar fade — 0 defects)
- ⚔️ [Tests] No test notices a broken `NavigationBarScrollFade` (deleted, `.ignoresSafeArea()` moved before `.mask`, hit testing on) — screenshots attach images, never compare — cost if wrong: overlap or a blank band returns unseen until someone looks at 63-theme-picker-ax / 02-recipe.
  → Owner (2026-11-25, B7): Accept → BACKLOG Inbox "UI tests seed their own state"
- ⚔️ [Scope] Root Settings (`SettingsView.swift`) and ~16 other `appNavigationTitle` screens still have no fade; folding it into `appNavigationChrome()` would cover all but needs care on hero-image screens — tracked as Queue *Scroll fade elsewhere*.
  → Owner (2026-11-25, B12): Reject — look/copy choice already settled (owner's 2026-11-21 picks, documented rules)

## 2026-11-24 (item pass: Undo says what stayed off — fixed: untrue copy, moved doc comment, cart icon, toast overlap, haptic, weekly copies counted per plan, same dish counted as lost)
- ⚔️ [Premortem] Merged Undo: take Dal off, plan Pasta on that night, take Pasta off, Undo → Dal comes back and the note says Pasta stayed off (first snapshot per slot wins, `MealPlanningView+Actions.swift` take-off merge). Kept: the earliest state is what Undo promised; now at least it's said aloud — alternative: restore the latest plan per slot — cost if wrong: the cook gets the older meal back.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Tests] Deleting the `undoNote` hand-off in `undoTakeOff` fails no test (view glue, logged *unconfirmed*); the copy tests pin wording, not truth.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item

## 2026-11-25 (item pass: undoNote call-off — fixed: note left pending when the cook leaves Plan (`.onDisappear`), 60 s test wait → 2 s)
- ⚔️ [Tests] Deleting `undoNoteDelay.callOff` in `takeOff` (MealPlanningView+Actions.swift) fails no test (view glue, *unconfirmed*); the `Task.isCancelled` guard in `DelayedToast` needs an injected sleep to test — cost if wrong: note covers the Undo toast again.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [UX] `weekShoppingFeedback` ("No past plans to clear") can sit under `undoNote`/`removalToast`; only `takeOff` clears it — cost if wrong: two toasts stacked for ≤3 s.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch
- ⚔️ [Simplify] Two-line alternative (`guard removalToast == nil` in the old Task + `undoNote = nil` in `takeOff`) rejected: `DelayedToast` keeps the cancel/replace rules unit-tested and covers leaving Plan.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch


## 2026-11-25 (item pass: take-off by id — fixed: snapshot the stored copy, not the caller's (reviewer); a fold that kept the same dish's twin left it planned under a "taken off" toast (challenger) → same-dish fallback on its night)
- ⚔️ [Tests] Putting the view's take-off back to a slot delete (MealPlanningView+Actions.swift `takeOff`) fails no test — the manager's `takeOff` is covered, the view glue isn't (*unconfirmed* wiring) — cost if wrong: the stale-tap delete returns.
  → Owner (2026-11-25, B6): Reject — same known "view glue has no unit test" gap as the B6 item
- ⚔️ [Data] A night holding two plans of different dishes after a backup `merge()` now loses only the tapped one; the other then shows in its place (was: both deleted, one beyond Undo) — cost if wrong: the cook taps once more.
  → Owner (2026-11-25, B8): Reject — rare race/order quirk, reviewed and accepted; take-off toast frozen at its current text before launch

## 2026-11-25 (item pass: starter Greek salad gluten-free — fixed: `contains` overload spelling, version pin test, wider gluten word list)
- ⚔️ [Data] A device still on an older build can save the whole Greek salad record (e.g. a favourite tap) with `isGlutenFree: true` and sync it back after a newer device has run refresh v7, which never runs again — *suspected*, not traced (does `updateRecipe` write dietaryInfo on a favourite toggle?); applies to every bundled refresh — cost if wrong: the claim returns on that install until the next version bump.

## 2026-11-25 (item pass: bundled titles' diet claims — fixed: Lactose-Free Meat Lasagne (both reviewers), version-bump pin test)
- ⚔️ [Copy] "Paleo Chicken Pot Pie Soup" and "Halal Kimchi" name eating styles the app has no tag for; left as the author's names — *not fixed*: neither is an allergen claim the app's labels contradict — cost if wrong: a cook reads "Paleo" as grain/dairy-free (the soup lists butter or ghee).
- ⚔️ [Search] Searching "gluten free" no longer finds the jalebi (almond + arrowroot flour) — accepted: the claim was never checked, and a GF tag waits for a fuller diet feature.
- ⚔️ [Time] store recovery waits for unlock (2026-11-26): before first unlock UserDefaults may read back empty, so one-time flags written from those reads can be wrong (`LegacyBlobMigration.swift:34-36` marks a key migrated on a nil blob; `KitchenInventoryManager.swift:247` similar) — pre-existing; launches before unlock are rare (no `UIBackgroundModes`). Also unverified on device: `isProtectedDataAvailable` is accurate when `.shared` is built in `App.init`.
- ⚔️ [CI] CI hardening (2) item pass (builder 2026-11-26), not fixed: (a) no `git diff --exit-code` lockfile guard — Xcode may rewrite the hand-written v2 file to v3 and trip it; the build flag already fails on drift; (b) `project.pbxproj` keeps upToNextMajor ranges (lockfile is the pin; exact pins would block Dependabot); (c) regenerate `Package.resolved` as v3 with Xcode next time the owner opens the project.

## 2026-11-26 (item pass: expiry reminder past 18:00 — fixed: the 12-hour "no evening left" test turned time-of-day dependent (both reviewers) → expiry tests pinned to a fixed 19:00)
- ⚔️ [Time] An item added after 18:00 the day before expiry gets no reminder at all (none fired before either — the trigger was in the past) — accepted: Today's Use-soon nudge shows it; revisit when the expiry screen ships.
- ⚔️ [Sync] Expiry reminders are scheduled only on add/edit on this device: items that arrive by iCloud sync, or survive a reinstall, never get one (pre-existing) — belongs with the Groceries + Kitchen expiry-screen item.
- ⚔️ [Time] The 18:00 trigger floats with the time zone while the "has it passed?" check uses the zone at scheduling — rare travel edge, pre-existing, accepted.

## 2026-11-26 (item pass: Mary Berry / Pret titles — fixed: cookie method still tracked the source step by step (reviewer) → restructured; make-ahead note had no fan figure and lost the foil tip (reviewer); refresh test only checked for "'s" (challenger) → asserts today's name and method; curly apostrophe matched)
- ⚔️ [Data] Meal plans store `recipeName`, so planned meals, weekly series and meal reminders keep "Mary Berry's Fish Pie" after the refresh (navigation still resolves by id) — pre-existing → Inbox 🟡.
- ⚔️ [Data] No test catches a `recipes_seed.json` change that skips the history regen + version bump (82b2213 did this; v10 now fixes its Apple Jalebi copies too) → Inbox 🟡.
- ⚔️ [Legal] The fish pie keeps its bbc.co.uk source link (shown as "View Original"; URL slug says mary_berrys) — kept on purpose: credit to the source; ingredients are still the source's list. Both reviewers recommend keeping.
- ⚔️ [Test] The title check only sees capitalised possessives: brand titles without one (Ferrero Rocher, Lotus Biscoff, Ninja Foodi, ~30 "Instant Pot …") and "McDonald's" pass → Inbox 🟡 audit; possessive dish names (Devil's Food, Hunter's Chicken) would need the allowlist.
- ⚔️ [Sync] A device on an older build can save its stale copy back over the renamed one until it updates — speculative, heals on update.
- ⚔️ [Data] Copies the user edited keep the old title and method — by design (the refresh never overwrites edits).
- ⚔️ [Assumption] Difficulty parser (c07ac7a): "Easy for advanced cooks" reads as a range → Intermediate; "Hard to mess up" → Expert; "Showing off" (Jamie Oliver) and numeric labels ("3/5", "Level 2") → Intermediate — kept: rare, and the middle is the safe default.
- ⚔️ [Product] "Not difficult" / "not too hard" → Intermediate, not Basic — a negated level means the middle by design (safe claim either way); flip to one step down if testers disagree.
- ⚔️ [Data] Stored labels like "Harder" (Expert either way now) or "Easyish" (was Basic, now Intermediate) can move filter bucket silently; the card shows the raw text — accepted, the old buckets came from substring accidents.

## 2026-11-27 (item pass: sample refresh keeps synced changes — fixed: skipped ids showed the stale snapshot (both reviewers); partial-skip version rule untested (challenger) → `launchRefreshRetriesAfterAPartialSkip`)
- ⚔️ [Tests] No test fails if the post-refresh `generation == loadGeneration` guard (RecipeStore.swift) is removed — needs two overlapping loads; accepted for now.
- ⚔️ [Break] Two same-id rows whose merge keeps failing can make the unsorted `fetchLimit 1` read the other row and skip that starter every launch — costs a bundle decode per launch, no data lost.
- ⚔️ [Break] An import landing between the background fetch and `save()` fails the whole batch (default error merge policy) — safe (nothing written, retried next launch), untested; could repeat during a long first import.
- ⚔️ [Simplify] `isUnchanged` repeats the user-state list `staleSampleRefreshes` carries over — a new carried field must be added to both (`isUnchangedSinceSnapshot` covers today's list).
- ⚔️ [Data] A newer load whose fetch predates an older load's duplicate deletion can show the deleted copies for a session (generation guard now always drops the older result) — pre-existing class of race, heals on the next load.

## 2026-11-27 (item pass: "and a half" step timers — fixed: number words ("two and a half hours" → 30) (both reviewers); trailing "and a half cup" added to the time (both))
- ⚔️ [Data] Half-minute ties round up ("a minute and a half" → 2, "10 and a half minutes" → 11), 30 s past the text — reviewer wanted ties down to match "ranges take the lower bound"; challenger noted it matches how "1½ minutes" already rounds. Kept: one rounding rule for every timer; owner may prefer ties down.
- ⚔️ [Break] Number words stop at twelve ("fifteen and a half hours" → no timer rather than a wrong one); "one second" reads as 1/60 min → no timer.

## 2026-11-27 (item pass: dashed mixed-number step timers — fixed: improper fraction after a dash untested (challenger) → pinned "1-3/2 hours" → 60)
- ⚔️ [Break] U+2044 fraction slash ("1-1⁄2 hours" → 120, overcook), U+2011 hyphen ("1‑1/2" → 30), "1-½" (→ 60), em dash (→ 60) and hyphenated units ("a 20-minute simmer" → none) are pre-existing gaps — first three → Inbox 🐞 (normalise once at the top of `timerMinutes(in:)`); hyphenated units fail safe (no timer).
- ⚔️ [Simplify] Challenger preferred normalising "1-1/2" → "1 1/2" over a new regex branch; kept the branch for this fix (tested, no regressions), the Inbox normalisation item can fold it in.

## 2026-11-27 (item pass: timer normalisation — fixed: U+2012/FE63/FF0D dashes missed (challenger); flattened superscript "11⁄2 hours" → 330 (challenger) → split before "/"; U+2010 and U+2011+½ untested → pinned)
- ⚔️ [Simplify] Don't replace `normalisedForTimers` with NFKC: it turns "1½" into "11⁄2" (→ 5½ h). Kept the dashed-mixed-number branch in `value(ofAmount:)`; the normaliser feeds it.
- ⚔️ [Break] Em dash before ½ ("1—½") stays a range (→ 60) — em dash is typographically a range; superscript digits ("1 ¹⁄₂") and hyphenated units ("a 10-minute rest") give no timer (fail safe); "19⁄2" splits as 1 9/2 (rare).
- ⚔️ [Out of scope] `TimeExtractor.extractMinutes` (Models/Recipe/RecipeFormatters.swift:44) and `IngredientLineParser.normaliseUnicodeFractions` share the U+2044/U+2011/U+2212 gap ("20‑30 min" → 50) → Inbox 🐞.
- ⚔️ [Data] Same-dish take-off fallback (ac6a6ae): `takenOffIDs` is in memory only and doesn't record a folded-away id a second stale screen still holds after a by-id take-off elsewhere — that tap can still fall back onto the same dish planned again; needs two stale screens at once — cost if wrong: one re-planned dish removed, Undo restores the older copy.
