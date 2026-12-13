# RecipeFinder — product strategy (owner OK 2026-11-14)

The north star every agent, review and challenge checks work against. Short on purpose; change it only with the owner.

## North star
**Dinner, sorted.** RecipeFinder helps people decide what to eat, get what they need, cook it well and remember it.
Measure of success: **dinners cooked per week per active cook.** Every item says how it moves that number, or it waits.

## The app — five tabs, one job each (owner 2026-11-29 vision reset; Settings tab owner 2026-12-10, final — no avatar)
Simple and obvious beats clever. Research behind it (recipe-app layouts, planners, onboarding, shelf life):
`docs/DECISIONS.md` › App vision reset.

🔁 **Find → Plan → Get → Cook → Find**

| Tab | Its one job | What's on it |
|---|---|---|
| **Discover** (opens first; was Today) | Find something you want to cook | Endless photo feed (moved from Recipes), tailored by your food preferences. If tonight is planned, one slim "Tonight: X · Cook" line at the top — nothing else above the food |
| **Recipes** | All your recipes | One plain grid/list of every recipe you have, search on top, filters, favourites and collections; with food preferences set, a "Fits you" filter (on by default) shows the dishes that suit you, and with it off a card says what clashes ("Has milk"). No feed |
| **Plan** | Your week on a calendar | A week calendar (Mon–Sun, "‹ 30 Nov – 6 Dec ›" + a Month button), tonight highlighted; tap a day's + to pick a recipe; move a meal by dragging. Every entry is dinner unless you choose otherwise |
| **Groceries** | Get what you need | To buy (writes itself from the plan, Shop mode) and At home, where fresh food gets a use-by date guessed from its typical life — change it or pick "No date" |

**Settings** (fifth tab, last; owner 2026-12-10: "move the profile to its own tab and just call it Settings" — final, don't re-argue): a plain grouped list like iOS Settings: a **Profile** row first (photo, name; opens what You held — Food preferences, cooking history, badges), then the settings groups. No avatar or profile button on any tab's title bar.

**Key flows**
- *Plan a recipe:* on any recipe, **Add to plan** → a half sheet of the next 14 days with what's already planned → tap a
  day → done, with an Undo toast; Breakfast / Lunch / Dinner / Snack sits on top, set to the recipe's own meal. From
  Plan: tap a day's + → the same meal choice, search / recent / favourites → tap one.
- *Food preferences:* never asked at launch. The first time Discover opens, one skippable card: "Tailor your
  suggestions". Choices filter the feed and show as a chip ("Without: nuts, dairy · 12 hidden ›" opens the hidden recipes,
  each with its reason; ✕ beside it shows everything this time). Never claim a recipe is
  allergen-safe — "Always check labels."
- *Use-by:* adding fresh food sets an estimate from USDA FoodKeeper (public domain) with UK adjustments, cautious end
  of the range, shown as "about 5 days"; a printed date always wins; food with no match takes its aisle's typical figure (cautious end for chilled aisles), and frozen food gets no date.

## Principles (every screen)
Research behind them, as an 11-rule checklist with sources: [`docs/DESIGN-RESEARCH.md`](DESIGN-RESEARCH.md).
1. **One primary action per screen**, obvious within a second.
2. **Every action has a visible control; gestures are bonuses** (e.g. ♥ / ✕ buttons beside swipe, a Next button beside tap-right).
3. **No setup, no data entry** — infer; ask only when it matters.
4. **Never empty** — every screen has something good to do, even on day one.
5. **Fast, and works everywhere — great signal or none.** Uses the internet freely, never depends on it for the core job.
6. **Big pictures, few words** — food sells itself.
7. **One gesture means done; the app does the bookkeeping.**

## Standing decisions (carried over from the retired ROADMAP; changing one is an owner call)
- **Free** (2026-11-03): everything ships to everyone, bundled recipes included; the goal is adoption and retention.
  Revisit only once there are users: a one-time Pro unlock or tip jar for what proves popular — never a subscription.
- **No accounts** (2026-11-04): single-user, no sign-in; the Profile is on-device data, not an account.
- **The cook's own iCloud, not our backend:** private libraries sync through the CloudKit private database — we never
  hold the data and never become its controller. A backend is considered only for a future public/social layer.

## Roadmap — one phase at a time
- **Now — data you can trust:** iCloud sync (Data safety 2/4) → backups with photos (3/4) → Recently deleted (4/4).
- **Phase 1 — Cook it well:** Cooking flow → Made-it moment → My Cookbook.
- **Phase 2 — Decide & get:** Plan (swipe to match + week of photos + fill my week) → Groceries writes itself.
- **Phase 3 — Discover:** the endless feed is the Discover tab (vision reset 2026-11-29).
  *Feel (owner 2026-11-15):* as compelling as Instagram, for food — big photo-first feed, instant, always something
  new — but every scroll leads towards cooking: one tap to plan or cook, and the habit loop rewards meals made, not
  time spent scrolling.
- **Wrapped:** skipped for 2026 (owner 2026-11-15: a few weeks of history makes a thin card); revisit for Dec 2027.
- **Between phases:** quality — screenshots, Settings tidy-up, smells, polish. Bug fixes (🐞, TestFlight, Inbox) any time.

## Parked (not deleted — revisit when the loop feels effortless)
Play extras (Kitchen Bites, Cooking Path, quests, mascot, Spoons + shop, daily-streak rework), badge tiers (taste
fingerprint + cooking story shipped in Me with character, 2026-11-18), video import, "Make a picture", guided tour, Widget + Live Activity. **Dropped:** Dinner Jackpot
(gambling mechanics; pulls against calm and useful).

## Discipline
1. **One phase at a time.** Nothing from a later phase starts early (bug fixes excepted).
2. **New ideas go to BACKLOG.md → Parking lot** with one line: *which loop step does it serve?* The test to leave the
   Parking lot: **"Would this make someone cook one more dinner this week — and how would we notice?"** No answer to
   the second half → it stays parked.
3. **How we notice** (the app sends nothing to us): App Store Connect App Analytics (Apple's opt-in sessions and
   retention), TestFlight feedback (filed automatically as GitHub issues), the owner's own week of use, and on-device
   numbers the cook sees themselves ("4 dinners this week").
4. **Dogfood gate:** a phase isn't done until the owner has used it on their phone for a week and said it feels right.
5. **Subtract as you go:** each phase removes something — a screen, a setting, a duplicated view — so the app stays calm.
6. **The daily challenger also asks: does this change serve the loop, or is it creep?**

## Decision rights (owner = CEO; owner 2026-11-14: "I want to be the CEO making strategic decisions")
**The owner decides** — and only these: changes to this document (north star, loop, phase order, parking-lot
promotions); money (pricing, paid services, spending); legal sign-off on Privacy/Terms before public launch; launch
timing and App Store listing; brand and names; repo visibility; anything irreversible or outward-facing (deleting user
data paths, public posts, accounts, entitlements/capabilities). Plus device-only steps (TestFlight on their phone,
Mac-only tools).
**Agents decide everything else** within this document and BACKLOG guardrails — UX details, code, tests, CI, docs,
process improvements, wording that matches agreed behaviour — and record why in WORK.md Decisions. Don't ask the owner
about these; do them well and report.
**Batch, don't interrupt:** owner questions go to BACKLOG → Needs owner as a multiple-choice line with a recommended
default. The weekly CEO digest (Monday) collects them. **Reversible decisions proceed on the recommended default after
72 hours without an answer** (say so in the Log); irreversible / money / legal ones wait.

## Review effort scales with risk
- **Two independent reviewers + a check against the code/source:** anything touching data (storage, sync, deletion,
  migration), privacy/legal text, money, security trust boundaries (imports, shared files, web view), or user-facing
  claims.
- **One reviewer + the daily challenger:** ordinary UI, copy matching agreed behaviour, tests, docs, tooling.
