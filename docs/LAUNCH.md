# January launch plan

Owner 2026-12-10: **no launch date — launch when the app is in its best position**, i.e. every must-ship item below is done and `SHIP_BAR.md` passes. (The earlier 4 Jan 2027 target is dropped.)
This file sets the order of work until launch; `BACKLOG.md` → Roadmap points here. What blocks a release is defined
in `SHIP_BAR.md`.

## Gates (in order, no dates)
1. Every must-ship item below done, plus the owner's 2026-12 design items in BACKLOG Inbox (Settings tab + audit, Profile, Plan week).
2. **Feature freeze** — after this only bugs, copy and App Store assets.
3. Full test pass: UI tests, fresh-install check, testers on the latest build for at least a week.
4. Owner approves App Store text and screenshots → submit to App Review, release set to *manual*.
5. Release; launch posts (see Marketing).

## Must ship (in order; bugs and Inbox 🔴/🐞 always go first)
1. ✅ **Cooking flow** — one step per screen, timers, resume, "Get ready" step 0, calmer motion (Phase 1 finish).
2. **Recipes in our own words** — rewrite every built-in recipe's method (legal blocker; owner 2026-12-10: top priority).
3. **Recently deleted** — built and green; lands once the owner deploys the CloudKit schema.
4. **Settings tidy-up** (Me 3/3) — audit, then the new layout with search and row values.
5. **Your diet, everywhere** — "How you eat" profile, allergens inferred from ingredients, applied to picks.
6. **Share a recipe as a card** + App Store rating prompt after Made it (Growth loops slices 1 and 5).
7. **Discover polish** — "Pick one for tonight" cards, scroll-to-top, keep position.
8. ✅ **Kitchen you can find** — To buy | At home on Groceries.
9. **Supply-chain + CI hardening** — locked package versions, pinned actions, SECURITY.md.
10. **Launch kit** — App Store screenshots, description, keywords, privacy label, press kit page.

## After launch (in rough order)
Smart search → Ask the kitchen · Theme palette + accessibility · Import torture tests · Groceries by recipe and
"Use soon" · Plan skip-a-week · Growth loops 2–4 (shared recipe web page, Made-it share, invite) · Friends' kitchen
(owner call) · Xcode 27 / iOS 27 SDK (**hard deadline March 2027**).

## Owner tasks
- ✅ 2026-11-25: CloudKit schema deployed to Production for RecipeModel 17 (all 11 `CD_` record types). Unblocks item 3.
- ✅ 2026-11-25: model 18 `deletedAt` added by hand in Development (`CD_Recipe.CD_deletedAt`, Date/Time) and deployed to
  Production, so `agent/recently-deleted` can land without another owner step.
- **When ready:** recruit testers (friends who cook, LinkedIn, r/TestFlight) — drafts in `docs/TESTER-POSTS.md`; five
  who really cook beat twenty who open it once. Public promotion is manual now, so run it before posting.
- **At gate 4:** approve the App Store text and screenshots agents prepare; confirm price (free).
- **At release:** post on LinkedIn, Product Hunt, Hacker News (Show HN), r/iosapps; email the website waitlist.

## Marketing
Lead with the magic moment: paste a messy link → clean recipe with a picture, then the endless Discover scroll.
Short screen recordings (15 s) for TikTok/Reels/LinkedIn; story: "private by design, open source, made for home
cooks". Keywords: recipe keeper, meal planner, grocery list, recipe organiser.
