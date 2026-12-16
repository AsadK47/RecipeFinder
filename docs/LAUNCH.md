# January launch plan

Owner 2026-12-10: **no launch date — launch when the app is in its best position**, i.e. every must-ship item below is done and `SHIP_BAR.md` passes. (The earlier 4 Jan 2027 target is dropped.)
This file sets the order of work until launch; `BACKLOG.md` → Roadmap points here. What blocks a release is defined
in `SHIP_BAR.md`.

## Gates (in order, no dates)
1. SHIP_BAR.md met (0 🔴, 0 F-codes, 0 user-visible 🟡) and every must-ship item below done, plus the owner's 2026-12 design items in BACKLOG Inbox (Settings tab + audit, Profile, Plan week).
2. **Feature freeze** — after this only bugs, copy and App Store assets.
3. Full test pass: UI tests, fresh-install check, testers on the latest build for at least a week.
4. Owner approves App Store text and screenshots → submit to App Review, release set to *manual*.
5. Release; launch posts (see Marketing).

## Must ship (owner 2026-12-10: "launch when ready but as soon as possible"; in order; bugs and Inbox 🔴/🐞 first)
1. ✅ **Recipes in our own words** — all 332 bundled methods rewritten (legal blocker; done 2026-12-10, 05b7e59).
2. ✅ **Settings tab + Settings audit**.
3. ✅ **Profile redesign** (black background fix queued).
4. ✅ **Plan week — day strip** + Month dots.
5. ✅ **Your diet, everywhere** — slices A–D + FSA allergen table (2026-12-16, 3c19ecdb).
6. **Launch kit** — App Store screenshots, description, keywords, privacy label, press kit page. Text, keywords,
   privacy label and age rating drafted in [`APP-STORE.md`](APP-STORE.md) (2026-12-13); screenshots wait on the
   Showcase seed; press page is the website session's.
Done before the cut: ✅ Cooking flow · ✅ Kitchen you can find.

## Moved to after launch (owner 2026-12-10)
Recently deleted · Share a recipe as a card + rating prompt · Discover polish · rest of Supply-chain + CI hardening ·
Your diet E–F (swaps, household size).

## After launch (in rough order)
**First (owner 2026-12-14):** (1) **Household plan** — share the week plan and Groceries list with one partner via
iCloud sharing (`CKShare`); both edit; no server or account. Needs a new Core Data model version + shared store, so it
waits for the owner's yes on the model version and entitlement (CLAUDE.md guardrail), and Privacy Policy §4 text first.
(2) **Week ring + Sunday recap** — ring on Plan fills per "Made it" on a planned dinner (4 of 5 = 80%); Sunday 18:00
recap "4 dinners cooked — best week yet"; no guilt copy for a missed night. Mock-up approved by the owner first
(AGENT_LESSONS O1). Then:
Smart search → Ask the kitchen · Theme palette + accessibility · Import torture tests · Groceries by recipe and
"Use soon" · Plan skip-a-week · Growth loops 2–4 (shared recipe web page, Made-it share, invite) · Friends' kitchen
(owner call) · Xcode 27 / iOS 27 SDK (**hard deadline March 2027**).

## Owner tasks
- ✅ 2026-11-25: CloudKit schema deployed to Production for RecipeModel 17 (all 11 `CD_` record types). Unblocks item 3.
- ✅ 2026-11-25: model 18 `deletedAt` added by hand in Development (`CD_Recipe.CD_deletedAt`, Date/Time) and deployed to
  Production, so `agent/recently-deleted` can land without another owner step.
- **When ready:** recruit testers (friends who cook, LinkedIn, r/TestFlight) — drafts in `docs/TESTER-POSTS.md`; five
  who really cook beat twenty who open it once. Public promotion runs daily at 06:23 UTC; run it by hand before posting if a newer build landed since.
- **At gate 4:** approve the App Store text and screenshots agents prepare; confirm price (free).
- **At release:** post on LinkedIn, Product Hunt, Hacker News (Show HN), r/iosapps; email the website waitlist.

## Marketing
Lead with the magic moment: paste a messy link → clean recipe with a picture, then the endless Discover scroll.
Short screen recordings (15 s) for TikTok/Reels/LinkedIn; story: "private by design, open source, made for home
cooks". Keywords: recipe keeper, meal planner, grocery list, recipe organiser.
