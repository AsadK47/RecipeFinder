# Queue — done

Ticked Queue items moved unchanged from `BACKLOG.md` (2026-12-13) so agents read less each run.

- [x] **Large wizard: ~1,444 lines across `RecipeWizardView*` + `Wizard/` (target ≤1,000)** — ✅ `SuggestionChip` + hint loop in `NotesStepView` (6b7560c); ✅ 2026-12-21 01b6d2c4 `WizardField` (headline title + control) replaces 7 label stacks in BasicInfoStepView/RecipeNameStepView (Views wizard now 1,492 lines); ✅ 2026-12-21 a093af7b `WizardPhotoPlaceholder` (main + gallery empty photo tiles share one shape). ✅ 2026-12-21 closed: `WizardIntroSheet` was deleted 2026-11-11 (29850eb, docs/LOG.md:579); `BasicInfoStepView` (137 lines) reviewed — prep/cook already share `DurationPicker`, all 6 titles use `WizardField`, no copy left. Wizard stays 1,494 lines: the ≤1,000 target needs feature removal, not dedup — dropped.
- [x] **Swipes you can see and trust** (owner 2026-11-15, between phases; SHIP_BAR F4). (1) Every swipe-only action gets a visible
  control (principle 2) — ~~Kitchen and Pantry-alert delete, Stores delete~~ ✅ 2026-12-16 38460aed..f461b0f7 (Use soon ⋯ › Remove, Stores trash + confirm; At home aisle rows already had ⋯ › Remove); ~~Groceries row Pin~~ ✅ 2026-12-16 5978444f..5e8ebf38 (⋯ › Pin/Unpin; shared `RowMenuButton` 44 pt "More for X" on Groceries, At home and Use soon rows); long-press `contextMenu`s: ~~My Cookbook Share, IngredientRowView Edit amount, RecipeResultsList Delete~~ ✅ 2026-12-17 already twinned, no change (Share: MyCookbookView.swift:44–59 visible Share on each page; Edit amount: section pencil RecipeIngredientsSection.swift:76 opens the same editor — both call `beginEdit(section: .ingredients)`, RecipeDetailView+Content.swift:145/147; Delete: recipe page ⋯ › Delete Recipe, RecipeDetailToolbar.swift:50); ~~Plan ×3~~ ✅ 2026-12-17 097bb242..194d07c5 (Week dinner card + meal rows ⋯; Month rows ⋯ replaces the bin, Take off its last item, wording matches Week's); ~~collections ×2~~ ✅ 2026-12-17 c8737bb4..98126fdc (collection screen toolbar ⋯ › Rename / Recolour, Delete Collection; grid long-press kept, one shared delete alert); ~~the collection row's Remove from Collection~~ ✅ 2026-12-17 f2707990..69e6f6da (row ⋯ › Remove from Collection) — (1) done; left: (2).
  (2) UI tests for row swipe actions (Groceries, Kitchen, Pantry alerts) and the My Cookbook pager — today only the
  badge pager's swipe is tested. *Done when:* no action is swipe-only, those UI tests green, CI green.
- [x] **Your diet, everywhere** (owner 2026-11-22: "have we met the users' nutritional/dietary needs?"). Today: recipes
  carry 7 manual yes/no diet flags (default *no*, so imports are rarely tagged) and search has a diet filter; nothing
  else knows your diet. (1) **Profile:** Me → "How you eat": diets (vegetarian, vegan, pescatarian), avoid lists
  (pork, alcohol, beef; halal/kosher-friendly presets), allergies (the UK's 14 major allergens), dislikes. Stored on
  device + your iCloud like other preferences (Privacy text: add it, two reviewers). (2) **Inferred from ingredients:**
  a tested ingredient→allergen/diet table (dairy, gluten cereals, eggs, fish, crustaceans, molluscs, nuts, peanuts,
  sesame, soy, celery, mustard, lupin, sulphites + meat/pork/alcohol) marks what a recipe *contains*; never claims
  "free from" — the UI says "no X listed — check labels". (3) **Applied everywhere:** Today's pick, Discover, Plan
  deck, search hide or flag recipes that clash; recipe page shows a clear "Contains: milk, egg" line and a warning
  chip when it clashes with your profile; swaps suggest alternatives. *Measure:* clashing picks shown = 0. *Done
  when:* allergen table tested against FSA's list with ≥200 ingredient cases, profile + filtering tested, legal/
  wording reviewed by two reviewers, screenshots, CI green.
  **Left (audit 2026-12-04, owner: "food preferences doesn't seem fleshed out"):** built so far = You › Food
  preferences (5 diets, 14 allergens, typed dislikes) silently hiding recipes in Discover, Plan my week and the expiry
  strip (`FoodPreferenceMatcher`). Missing, in this order — ~~(A) **recipe page**~~ ✅ 2026-12-13 09025d24 (`RecipeDietNotice` + `RecipeDietCard`): "Contains: milk, egg" line from
  `FoodPreferenceMatcher.allergens(in:)` + a warning chip when it clashes with your preferences ("Has milk – you avoid
  this"), never "free from"; ~~(B) **Recipes tab search**~~ ✅ 2026-12-13 ba68460b: a "Fits you" filter chip (on when you have preferences) and the
  same clash mark on cards; ~~(C) **dislikes**~~ ✅ 2026-12-13 37ba1724: one-tap common chips (mushrooms, coriander, olives, blue cheese, anchovies,
  aubergine, spicy) above the text field; ~~(D) **why it's hidden**~~ ✅ 2026-12-13 54cc8375..0465afa1: Discover's chip shows "12 hidden" and opens them;
  (E) **swaps** on a clashing ingredient line (milk → oat milk, butter → olive oil) from a small tested table;
  (F) **household size** → default servings on Plan and Groceries (now used, so OK to collect). Pork / alcohol / beef
  avoid → Needs owner (2026-12-04). *Done when:* A–D landed with tests + screenshots before launch; E–F after launch. ✅ 2026-12-16 must-ship done: A–D + FSA table (`FSAAllergenTableTests`, 306 lines, 3c19ecdb); E–F after launch (LAUNCH.md).
- [x] **Large Class: `TodayView` (379 lines)** — 379→292: pure `TodaySnapshot` + `TodayFeed.shelves(excluding:)`, intro cards to `TodayIntroCards.swift` (46d38d1, d81af16).
- [x] **Batch A — Large Class: `RecipeDetailView+Content.swift` (745) + `RecipeDetailView` (398)** — Content 794→295,
  Detail 474→286 over 4 slices (e3ba711..2ce0a78): nutrition label, star rating, shop sheet, timer, cook history, facts
  card, notes → own views; copy in tested `RecipeDetailCopy`; actions → `RecipeDetailView+Actions.swift` +
  `RecipeModel.recordingCook`.
- [x] **Batch B — Duplicate Code: persisted managers.** — already done by Data safety 1/4: Collection, Kitchen,
  MealPlanning, ShoppingList, Badge (and Profile) share `MirroredSnapshot`; CookingStreak keeps `LegacyBlobMigration`
  on purpose (add-only cook dates, union on sync). Verified by builder 2026-11-17, no code change.
- [x] **Batch C — Duplicate Code: chip styling** — the 12×6 `Capsule().fill` chip was copied in 4 files (FilterChip,
  store picker, Clear All, Data cleared) → `.chipStyle(fill)` in `View+AppCard.swift` (e39fe71); other capsules differ
  on purpose.
- [x] **Batch D — Large Class: big screens** — `RecipeSearchView` (515), `CookingModeView`
  (392): extract subviews + move logic into tested pure functions. One branch per screen. **✅ Screen 1
  (0de6457..d52b80d):** MealPlanningView 440→278 — `WeekGroceryPlan`, `MealPlanDayContent` (+ tests),
  `MealPlanningView+Actions.swift`. `RecipeImportView` no longer exists. **✅ Screen 2 (2e7db80..eaaccc2):**
  RecipeSearchView 515→191 (+Content 124, +Actions 138) — `SharedImportPlan`, `RecipeLibraryFacets` (+ tests), one
  `filters` value for 11 filter states. **✅ Screen 3 (705446b..7f4580c):** CookingModeView 392→201 —
  `CookingModeParts.swift` (progress bar, checklist, nav row, finished card), timer parsing + session lines → `CookingPlan`.
- [x] **Batch E — Large Class: `PersistenceController+RecipeWrites` (445)** — 449→254: field mapping → `+RecipeSaveParameters` (147), seed + merge-restore → `+RecipeBatchWrites` (62) (c663219, 46d6749). `updateRecipesInBackground` moves to `+RecipeBatchWrites` after agent/recently-deleted lands.
- [x] **Large Class: `RecipeWizardView` (376 lines, limit ~300)** — 242 lines after Manual 2/3 slice 3 (14b1f63).
- [x] 🟡 `StepIngredientMatcher.partialAmountWords` lacks "quarter", "third", "last": "a quarter of the corn oil" shows the whole amount (batch 8 reworded around it). Add them with a test, plus a catalogue-wide test that runs the matcher over every bundled step (no test does today) (challenger 2026-12-10, own-words batch 8)
- [x] 🟡 Filters footnote — Vegetarian tag sits on rennet cheeses (cheddar, mascarpone) — state one standard in the filter footnote ("cheese counted as vegetarian") (owner 2026-11-25, CHALLENGES 160) — ✅ owner #41, 80354bb5
- [x] 🟡 Screenshot 13-web-search (main) — ✅ owner #33 2026-12-13 — the Ideas chips' blue text on the teal card is hard to read — use primary text on the chip fill (AGENT_LESSONS 6) (reviewer 2026-11-24)
- [x] 🟡 .github/scripts/fetch_testflight_feedback.py:16 — "no trace is left" overclaims (Apple keeps its copy) → "no public trace"; test names still say "variable", not "secret" (reviewer 2026-11-27)
- [x] **App vision reset** (owner 2026-11-29, approved "do it asap, don't wait for me"; vision in `docs/PRODUCT.md` › The app; why in `docs/DECISIONS.md`; supersedes Design pass tab layouts — **no other agent changes Today/Discover, Recipes, Plan or Me/You layout outside these slices**). Slices, one branch each, reviewed against PRODUCT.md: ✅ (A, landed 2f2fc78) tabs → Discover · Recipes · Plan · Groceries, feed moves to Discover with slim Tonight line, Recipes library only, Me tab → You avatar sheet (badges small, Settings inside); ✅ (B, landed ab8bc8c) Food preferences (diet, 14 UK allergens, dislikes, household size) in You + first-Discover skippable card + feed filter chip + Privacy Policy line (two reviewers); ✅ (C, landed 3ff6c19) Plan calendar (week grid + month, tap + to add, drag to move) + Add to plan half sheet from every recipe with Undo toast; ✅ (D, landed 3d96dc1) use-by estimates from bundled USDA FoodKeeper (CC0) + UK overrides, replacing `StillGotCheck.keepsDays` category guesses.
- [x] **Theme palette by colour theory** (owner 2026-11-21: "use colour theory to determine best colours").
  ✅ **Slice 1 landed** 1a5ba5a..a45fecd (builder 2026-11-21): 8 OKLCH food hues (Tomato, Saffron, Honey, Herb, Teal,
  Blueberry, Plum, Raspberry) in `Theme/ThemePalette.swift`, Light/Dark accents ≥4.5:1 under white text
  (`AppTheme.onAccent` on every accent fill), analogous gradients (±25°), Dark accent ≥3:1 on every Dark gradient stop,
  saved themes migrate (Gold/Yellow→Honey…), contrast table in `ThemePaletteTests`, shots 61-theme-*/62-today-*.
  ✅ **Slice 2a landed** 2c7ff3f..b3d81b7 (builder 2026-11-21): Increase Contrast (Light accent ≥7:1 white, gradient
  ≥7:1 black; Dark accent light with black `onAccent` ≥9.8:1), Reduce Transparency solid `.appCard`, one-column
  AX-size picker + VoiceOver names, shot 63-theme-picker-ax. ✅ **Slice 2b landed** 4533f2c..408dd08: colour-blind
  cue = a symbol on each swatch (owner 2026-11-21 chose symbols over re-tuning or deleting colours — neither separates
  them; tests: symbols distinct + exist).
- [x] 🐞 **Meal planning is buggy** (owner 2026-11-20) — landed 0acb4fd (see Log). Left: skip-one-week of a weekly meal → Needs owner.
- [x] **Build with Xcode 27 / iOS 27 SDK** — (owner yes 2026-11-18 to change the
  workflows; Apple ITMS-90725 on build 160: from April 2027 uploads must use the iOS 27 SDK; we build with 26.5).
  Select Xcode 27 in build.yml, testflight.yml and screenshots.yml (runner image's `/Applications/Xcode_27*.app`),
  fix new warnings/errors, keep iOS 17.5 deployment target. *Done when:* a TestFlight upload reports no ITMS-90725,
  CI green. Deadline: before Mar 2027. **Landed 6608835** (all app jobs on the `xcode-27` runner, Xcode 27.2 27B52,
  `.github/actions/select-xcode`). TestFlight build 163 uploaded and processed with Xcode 27.2 (run 44308178435).
- [x] **Kitchen you can find** — (owner 2026-11-17: "Kitchen still exists? No user will be able to find it?"). Today it
  hides in Groceries' ⋯ menu, yet it powers "Fits your kitchen", "Uses what you have" and use-it-up. Give Groceries
  a **To buy | At home** switch at the top (same pattern as Recipes' Discover | My recipes, remembers the choice);
  At home = the Kitchen list with add/expiry; Today's kitchen shelves and "In kitchen" tags link to it. Remove the
  ⋯ entry. First step of *Groceries writes itself* (ticked → at home stays its job). *Done when:* UI test reaches At
  home in one tap, screenshots, CI green. **Slice 1 landed** 6f924c9 (switch, At home view, routed reminders,
  Help/filter copy).
  **Slice 2 landed** f8960bb (Today "Your kitchen →" links, "In kitchen" tag → At home, At home counts use-by alerts).
- [x] **Me with character** — (owner 2026-11-16: "profile … super bland"; unparks *Me 2/3*, kept below as spec). Today Me
  is an empty circle, a First/Last-name form and 24 grey locked badges. (1) **Hero**: photo or initials on the chef-type
  colour, name inline (tap to edit — the form moves to Settings → Profile), chef type as a title, and one stats strip:
  dinners cooked · week streak · cuisines tried. (2) **My Cookbook up front**: latest dishes as a photo strip → the book.
  (3) **Badges, earned first**: earned medals + "Next up" (the 3 closest, with progress rings); the full shelf behind
  See all — no walls of locked circles. (4) **Taste fingerprint** + **Your cooking story** timeline from *Me 2/3*.
  New user: warm empty states with one action each ("Cook your first dinner"). *Done when:* stats/next-up/fingerprint
  logic tested, screenshots (new + seasoned cook), one reviewer + challenger, CI green. **✅ Slice 1 (3f6fb27..57fae8c):**
  hero above My Cookbook — photo/initials on `ChefType.heroColor`, name, chef type, trophies, stats strip meals cooked ·
  week streak · cuisines tried (`MeStats`, same counts as the badges; "meals" because every cook counts). **✅ Slice 1b
  (b65aa66..1acdedc):** name inline on the hero (tap → field, Done/return/tap away saves; `ProfileNameFormatter.rename`),
  name/photo form → Settings › Profile (`ProfileSettingsView`); Me › Profile = photo, badges, chef type. **✅ Slice 4b (7251e49..40253df):** "Your cooking story" timeline below
  Your taste (`CookingStory`: first cook, meal/streak rungs from the cook log, other badges by day). (2) cookbook strip
  polish: none needed (43-cookbook-many). **✅ Slice 4a (d87a483..0dd898f):** "Your
  taste" card below My Cookbook — 5-point shape + rows (spicy, comforting, quick, baking, fresh) from cooked recipes
  weighted by cooks (`TasteFingerprint`, keyword rules), row → that trait's recipes; hidden until a trait exists.
  **✅ Slice 3 (aafc4f8..82d238c):** Profile shelf = Earned
  (newest first) → Next up (3 closest, one per ladder, count under the ring; `BadgeType.closest` shared with Today) →
  See all opens the grouped shelf in place; pager swipes the tapped row; Today's deep link opens the full shelf when
  its badge is in neither row.
- [x] **Cooking flow** — (Phase 1 · Cook · owner 2026-11-14). Merges *Cooking mode upgrade* (below, kept as spec) with the
  ticking redesign. Ingredients: an empty circle on every row; tap anywhere on the row to tick (haptic), ticked rows dim
  and slide into "Got it" at the bottom; amount editing moves to the edit pencil / long-press; all ticked → "All set —
  start cooking?". Cooking mode: one step per screen, a big visible **Next** (tap-right / swipe / "next" are bonuses),
  progress bar, each step shows the ingredients it uses with amounts, timers from step text that stay visible on later
  steps (several named timers per the upgrade item), resume at the same step after leaving, last step → Made it.
  One-time pulse on the first circle; no hint text. **✅ Slice 2 step ingredients** (0e81fd8). **✅ Slice 3a resume**
  (7a3d86e, in memory this app session; across relaunch → Needs owner). **✅ Slice 3b named timers** (4d04ae3).
  **✅ Slice 4 last step → Made it** (c1cafb8). *Measure:* cooks started that reach Made it. *Done when:*
  step↔ingredient matching, resume state and timers tested; UI test ticks a row and steps through; screenshots; CI green.
- [x] **Made-it moment** ✅ e48fd5c — (Phase 1 · Cook→Remember). The simple core of Play 3/7 (`docs/PLAY.md` §7) without Spoons,
  levels or quests: a short celebration (cook #N, streak, stars, "add your photo"), distinct haptic, confetti, Reduce
  Motion respected; nudges a photo for My Cookbook. *Measure:* share of cooks with a rating/photo. *Done when:* summary
  content logic tested, screenshot, CI green.
- [x] **Groceries writes itself** ✅ 3f81c28 — (Phase 2 · Get). Merges *Groceries + Kitchen* and *Plan my week 3/3* (below, kept as
  spec). Planning a week builds the list — merged and scaled, minus what's at home, in the order you usually tick
  (learned). "I'm in the shop" mode: huge rows, one-thumb ticks, screen awake; ticked = at home automatically (no
  Put-away step); asks only when it matters ("Still got the coriander?"). Delete the duplicated Kitchen/Shopping views.
  *Measure:* planned weeks that produce a used list. *Done when:* list building/merging/scaling/aisle-learning tested,
  screenshots, net line count down, CI green.
  **✅ Slice 1 (6af5172..257c72b):** To buy shows "From your plan" — what the next 7 days of plans still need (scaled,
  merged by name + unit, minus At home and what's on the list, ticked = bought, ≤999 a line), one tap adds, Not now
  hides it until the plan needs more; Plan's Add Week tops up instead of doubling; Clear checked → **Put Checked Items
  Away** (bought one-offs → At home).
  **✅ Slice 2 (394cc1d..1505253):** "I'm in the shop" — full-screen big rows in aisle order, one tap ticks in place,
  screen awake, ✕ keeps the ticks, one **Done · put N away** moves this store's ticked one-offs At home (tick = at home
  lands on Done, not per tick — see `docs/DECISIONS.md`). **✅ Slice 3 (7402500..9dda50b):** aisle order learned per shop from shop-mode ticks (owner OK 2026-11-20, Privacy
  §4.2/4.3): each trip swaps the aisles it touched into the order walked; To buy and shop mode follow it.
  **✅ Slice 5 (2de1bde..39bf095):** one shared aisle header for To buy and At home (`GroceryCategoryHeader`); Plan's
  Add Week button + its copy gone (Groceries' card is the one plan → list path); net −150 lines.
  **✅ Slice 4 (ad7829d..3f81c28):** "Still got the coriander?" — To buy asks about perishables At home the next 7
  days' plan needs once they've been there longer than they keep (herbs 5 d, meat/fish 3, produce 7, dairy 10;
  long keepers never); Yes = fresh again, No = off At home + onto the list, ✕ = ask me later.
- [x] **Recipes — endless discovery** ✅ 2b6847f — (Phase 3 · Discover, pulled into Now by owner). The *Today feed* chapters (below, kept as spec; `docs/PLAY.md`
  §14) move here as how you browse below your library: "Because you loved…", "Under 30 minutes", "Uses what you have",
  "Cook it again", "New to you", "A trip to <cuisine>"; rotating layouts, no repeats until the pool is spent; absorbs
  *Recently cooked row*. Owner 2026-11-15: "We have enough recipes to loop. It's fun." — once the pool is spent it
  reshuffles (new chapter order and layouts, never the same recipe twice in a row); no "seen everything" end state.
  *Measure:* recipes opened from discovery that get cooked. *Done when:* chapter ranking +
  paging tested, perf budget for 300+ recipes, screenshots (scrolled 3 screens), CI green.
- [x] **Today — decide tonight** (Phase 3 · Decide). ✅ Slice 1 (22a48d0): browsing shelves + weekly pick off Today (Discover has them); "Looking for ideas? Keep browsing →" when there's no pick. ✅ Slice 2 (e981126..cd999ad): next-meal hero by the clock (tomorrow's breakfast from 9pm / once dinner is cooked) + day strip. ✅ Slice 3 (663ed23..86d5811): one "do this now" nudge replaces the prep-ahead rows + Use it up card. Plan-vs-suggestion ordering → Needs owner. **Owner feedback 2026-11-20:** "Today focuses on dinner and is not time aware;
  feels slightly cluttered but also doesn't have enough; questioning its usability." Builder proposal (owner 2026-11-20:
  keep in backlog, roadmap order unchanged): **Today — the next meal**: one hero for the next meal by the clock (breakfast/lunch/dinner, late
  evening → tomorrow's breakfast; planned meal first, else a pick + reason; Cook this / Shuffle), a one-line day strip
  (Breakfast ✓ · Lunch: soup · Dinner: plan it), and one "do this now" nudge (defrost / use it up) replacing the
  prep-ahead + use-soon cards; the rest moves to Recipes → Discover or Plan. Trim Today to tonight's pick (big picture, reason, Cook this,
  Shuffle), the time line, and what to do now (prep-ahead, use-it-up); move browsing to Recipes; absorbs *Pictures 4/4*.
  *Measure:* Today → Cook this taps. *Done when:* screenshots (morning/evening, new user), CI green, net lines down.
- [x] **Pictures 1/4 — Keep imported photos + nicer placeholders** (owner OK 2026-11-12:
  pictures are "a major thing that's lacking"). ✅ Slice 1 (6a77647): imported web pictures get a phone copy
  (`RecipeImages/web-<sha256(url)>.jpg`, recipe keeps the URL so refresh/export/backup still work), on save + launch,
  validated (https public hosts, 10 MB, ≤50 MP, ImageIO, JPEG ≤1600px). ✅ Slice 2 (9c2025b): placeholder — replace the
  plain gradient in `Components/Recipe/RecipePlaceholderView.swift` with illustrated art per category/cuisine (SF
  Symbols composition or a small bundled SVG/PDF set) so recipes without a photo still look finished; screenshots of
  placeholders. *Done when:* placeholder tests (category/cuisine → art mapping), screenshots looked at, CI green.
- [x] **Data safety 1/4 — Everything in Core Data, upgrades that can't lose data** (owner OK 2026-11-12, incl. Core
  Data model change). Move meal plans, shopping list, kitchen items/inventory, collections, badges, cooking streak and
  profile out of UserDefaults (`LocalStore` JSON blobs) into Core Data entities in a new model version (+ point
  `.xccurrentversion` at it and update every "RecipeModel N" mention in CLAUDE.md files in the same commit). One-time
  migration on launch: read each blob, write entities, verify counts, only then mark migrated (keep the old blobs for
  one release as a fallback). Before any store migration, copy the SQLite store (+ -wal/-shm) to
  `Application Support/StoreBackups/` (keep last 3). Design the new entities CloudKit-ready (all attributes optional or
  defaulted, no unique constraints, relationships optional with inverses) for Data safety 2/4. ✅ Slice 1 (4ec1589):
  `StoreBackup` copies the store before any migration (StoreBackups/, newest 3, excluded from device backup). ✅ Slice 2 (c50c771):
  `RecipeModel 16` adds CloudKit-ready `*Entity` per blob (id UUID each, JSON Binary arrays). ✅ Slice 3a (941868c):
  cook dates → `CookDateEntity` via generic `LegacyBlobMigration`. ✅ Slice 3b (f68fc84): collections →
  `CollectionEntity` via new generic `MirroredSnapshot` (whole-list blob ↔ entities, reuse it). ✅ Slice 3c (c32a754):
  meal plans → `MealPlanEntity` (Reset also cancels their reminders). ✅ Slice 3d (d29bbb9): shopping list + grocery
  stores → `ShoppingItemEntity`/`ShoppingStoreEntity`. ✅ Slice 3e (bf326cb): kitchen items + inventory →
  `KitchenItemEntity`/`InventoryItemEntity` (Reset now really empties them + cancels expiry reminders). ✅ Slice 3f (b48ec5a): badges → `EarnedBadgeEntity`
  (old two-key shape kept current via `MirroredSnapshot` blob closures). ✅ Slice 3g (e27d106): profile → `ProfileEntity`
  (six old keys kept current; Reset calls `removeProfile()`). *Done when:*
  migration tested per manager (incl. corrupt/missing blobs), store-backup tested, migration test from the shipped
  model, backup/restore round-trip still green, CI green.
- [x] 🔴 **Release blockers first** (readiness audit 2026-11-09 vs SHIP_BAR.md): work every Inbox line marked 🔴 before
  anything else. Audit result: 3 🔴 — all fixed 2026-11-10 (photo UUIDs, samples-only dedupe, restore merges state + streak), 14 🟡, 28 🟢; CI green.
- [x] **Sample recipes stop loading third-party photos** (🟡 privacy/copyright, owner OK 2026-11-09). ~164 bundled
  recipes hotlink hero images from recipe sites (`recipes_source_images.json`, applied in `BundledRecipeCatalogTests`),
  leaking the user's IP to those sites while browsing and showing others' copyrighted photos. Stop applying that
  mapping so bundled recipes have no remote `imageName` (the existing `RecipePlaceholderView` gradient shows instead);
  regenerate `recipes_seed.json` exactly as the drift test would; for existing installs, clear remote `imageName` on
  `isSampleRecipe` recipes the user hasn't given their own photo (part of the stale-sample refresh — regenerate history,
  bump `sampleRefreshVersion`). Keep "View original" links (credit). Never touch user-imported recipes' images.
  *Done when:* no bundled recipe has an http(s) image, refresh test for existing installs, Screenshots of the library,
  CI green.
- [x] **Manual 2/3 — Paste-and-type ingredients & steps** — one text box per section, one item per line, live preview (c5c4e39, cd2352f, 14b1f63). No numeric ingredient field remains, so no fraction bar. Line-count target moved to Smells.
- [x] **Manual 3/3 — Reorder, faster times, accessibility.** Hours+minutes times, servings 1–50 (4157d72); photo remove buttons 44pt + VoiceOver names, gallery keyed by photo (50b7eb4). Reorder N/A (text boxes).
- [x] **Import 1/5 — Keep the original import text** (owner OK incl. Core Data change, 2026-11-09). ✅ Slice 1 merged
  (9a6c119): model v15 + `RecipeModel.sourceText` persisted, backed up, migration-tested. ✅ Slice 2 (cad2d44): paste,
  photo OCR and share keep `sourceText`. ✅ Slice 3 (449dff9): link imports keep page text (≤50 KB). ✅ Slice 4 (9123388): ⋯ "Re-import from original" → router → per-field sheet, tested. ✅ Slice 5 (27d2243): `08-reimport-menu` screenshot (Screenshots workflow, DEBUG `-seed-reimport-recipe`). Original spec: New model version
  `RecipeModel 15` (copy 14, add optional String `sourceText` to the recipe entity, lightweight migration, point
  `.xccurrentversion` at 15, and update every "RecipeModel 14" mention in CLAUDE.md files to 15 in the same commit).
  `RecipeModel.sourceText: String?` (decodeIfPresent; included in backup/restore). Set it on every import path: link
  (cleaned page text, capped at 50 KB), paste, photo OCR, share extension. Recipe detail ⋯ menu: "Re-import from
  original" when `sourceText != nil` → run `RecipeTextImportRouter` on it → reuse the Refresh-from-source per-field
  accept sheet (`RecipeDiff`), personal data preserved. *Done when:* tests for 14→15 migration (store opens, data
  intact), Codable + backup round-trip with `sourceText`, router→diff path; screenshot of the menu; CI green.
- [x] **Import 2/5 — Low-confidence warning.** Pure `ImportQuality.assess(_ prefill:) -> (score: Double,
  missing: Set<Field>)` (fields: name, ingredients, steps, amounts, times); URL path uses the parser's confidence,
  text path scores from what was found (on-device AI result counts as high). In `RecipeWizardView`, when score < 0.6:
  a banner "We couldn't read this one well — check the highlighted parts" and a highlight on each missing field.
  *Done when:* `ImportQuality` tests (complete, partial, empty prefill), wizard banner screenshot, CI green.
- [x] **Import 3/5 — No dead ends when parsing fails.** Paste/photo no-recipe → "Start from this text" (b36649c, ccb2ea7); link failure → "Paste the recipe text instead" (ccb2ea7); DEBUG `-force-import-failure` + screenshots 10–12 (a14a5bb).
- [x] **Import 4/5 — Failed imports become test cases.** `Fixtures/ImportRegressions` (3 seed known-poor cases) + `ImportRegressionFixtureTests`; protocol step 4 updated (dac5fa8).
- [x] **Import 5/5 — Search the web for recipes** — ✅ 2026-11-10 (owner OK 2026-11-09, Paprika-style; no backend, no API).
  Import tab → "Search the web": query field → in-app browser (`WKWebView` via `UIViewRepresentable`; not
  `SFSafariViewController`, which can't hand back the page) on the user's engine — DuckDuckGo default, Google, BBC Good
  Food — chosen in Settings. Floating "Import this recipe" button runs the existing link importer on the current URL →
  review wizard (with 1/5–3/5 behaviour). "Recipe found ✓" badge when the page has JSON-LD Recipe data (pure detector,
  tested on HTML fixtures). Default (non-persistent) website data store; no tracking. Add one sentence to the in-app
  Privacy Policy section 5: searches and pages load directly from the site/engine the user chooses (owner OK for this
  legal-text change); log in the Needs owner list that the website privacy page needs the same sentence.
  *Done when:* engine URL builder + recipe detector tested, browser + badge screenshots, CI green.
- [x] **"Estimate missing amounts" for any recipe (future imports).** On recipes with missing amounts/times, offer an
  "Estimate amounts" action that fills them with the on-device model (iOS 26 FoundationModels — already used for
  import, see `RecipeTextInterpreting`), shown as a review sheet the user accepts or edits before saving; nothing
  leaves the device. Pre-iOS 26 / Apple Intelligence off → the action is hidden and the hint above still invites manual
  entry. Also run the same check right after an import so new recipes get the offer immediately. *Done when:*
  prompt/parse logic tested with the fake interpreter, review sheet in Screenshots, CI green.
- [x] 🐞 **Nightly UI test red: `RecipeFinderHabitLoopUITests.testCookingShowsRatingAndStreakChip`** (Build & Test
  schedule run 42554073688, 2026-11-09 03:00, after the "Made it" sheet merged). Find the failing assertion in that
  run's log / `test-results` artifact, fix the app or update the test to the new Made it flow (never weaken the
  intent: cook → sheet → Done → button disabled → rating shown → streak chip). UI tests only run nightly or on
  "Run workflow", so verify with a `workflow_dispatch` run on your branch. *Done when:* that test passes in CI.
- [x] **Web search redesign** (owner OK 2026-11-10). Import button only where it helps: hidden on search-engine result
  pages and while loading; green "Import this recipe ✓" pill when the page parses as a recipe (same check as the
  importer, not just JSON-LD); small grey "Try importing this page" on other pages (failure → existing "Paste the
  recipe text instead"); re-checked on every navigation. Look: Safari-style compact top bar (site name, tap to search),
  thin progress line, bottom bar back/forward/reload, frosted floating import pill that slides in with a haptic,
  start screen with suggestion chips + recent searches, app theme colours light/dark. *Done when:* button-state +
  recent-searches + site-name logic tested, screenshots (start, results, recipe page), CI green.
- [x] **Bug sweep (audit 2026-11-10)** — bugs 2–8 fixed (8d2091f); bug 1 (pantry expiry/quantity UI) moved into *Groceries + Kitchen* — the 8 likely bugs in `docs/archive/AUDIT-2026-11-10.md` §0 (pantry expiry/quantity
  UI, collection remove swipe, ½× servings → 0, week-to-groceries servings, unused shopping reminders toggle,
  one-slot share inbox, premature "Recipe saved", silent file-import failure). Test first for each. *Done when:*
  each has a failing-then-passing test (UI ones a screenshot), CI green.
- [x] **Tabs 1/3 — new structure** (owner OK 2026-11-10; plan in `docs/archive/AUDIT-2026-11-10.md` + chat 2026-11-10).
  Tabs become Today · Recipes · Plan · Groceries · Me. Import tab → "+" on Recipes (link, web search, paste,
  photo/PDF, other apps, manual) + one-time tip pointing at it; Settings → gear in Me (Me = profile, badges, streak,
  later diary/Spoons/impact). Today starts as a placeholder that 2/3 fills. *Done when:* tab routing + "+" sheet
  tested, every tab screenshot, existing UI tests updated (not weakened), CI green.
- [x] **Tabs 2/3 — Today.** Slices 1–4a (69c3b21, cec3f49, ff6e658, cce65ff): greeting + streak, Tonight hero (planned meal,
  else best kitchen match) whose "Let's cook" opens cooking mode, shelves Cook again / Fits your kitchen / Rediscover,
  new-user "Bring in your first recipe" + Starters; app opens on Today; Recipes' rediscovery card removed; screenshots
  16-today, 18-today-planned, 19-today-lets-cook; prep-ahead nudge for tomorrow's plans (marinate/soak/defrost…).
  ✅ Slice 4b (601c162): "Copied a recipe link?" card (PasteButton → link import) + 20-today-new-user.
  Moved out: New imports shelf → Needs owner; Spoons on Today → Spoons 1/2.
- [x] **Add flow 1/3 — One recipe screen for import review + create** — ✅ Slice 1 (29850eb): draft screen, tap-to-edit sheets, pinned Save, intro sheet deleted, screenshots 21/22 + 09/11 pass. ✅ Slice 2 (910a7f6): step headers + summary card removed (−138 lines). (owner 2026-11-10: importing and creating
  "sucks … needs to be rethought well"; OK'd this direction). After any import, and for "Create manually", show the
  recipe as it will look once saved (photo, title, time/servings chips, ingredients, steps — same look as
  `RecipeDetailView`); tap any part to edit it in place (name, photo, times, servings, ingredient and step text boxes);
  reader-struggled parts highlighted inline (Import 2/5 logic); one Save pinned at the bottom; Cancel asks only if
  changed. Replaces the long `RecipeWizardView` form for create + import review (keep focused single-section edits
  from detail working); delete `WizardIntroSheet` and step views it makes unused. *Done when:* draft/validation/save
  logic tested, screenshots (blank, imported, low-confidence), existing import UI tests updated, net lines down, CI green.
- [x] **Add flow 2/3 — Fewer taps to get there.** "+" sheet leads with one box: paste a link or recipe text (or tap
  "Paste" from the clipboard) — auto-detects link vs text; then Photo/PDF, Search the web, From another app, Start
  blank. Link/paste/photo go straight to the Add flow 1/3 screen with a loading state (no in-between sheets); share
  extension recipes open on the same screen. *Done when:* link-vs-text detection tested, tap count per path ≤ 3 to the
  recipe screen (note in Log), screenshots, CI green.
- [x] **Add flow 3/3 — Imports come out right.** Slice 1 (855b148): junk dropped, amounts/units split, steps kept out
  of ingredients. Slice 2 (911ec53): ingredient groups ("For the sauce") kept as `Ingredient.section` (no Core Data
  change), shown on recipe + draft screen, editable as "Title:" lines; 2 fixtures pin them.
- [x] **Today+ 1/3 — Tonight, decided** — ✅ Slice 1 (64206db): Shuffle, time line, "Cook this", bigger hero. ✅ Slice 2 (74f6597): "Dinner at 7 pm" pill (5–10pm), calmer layout. (owner 2026-11-11: "the Today page is lacking"; OK'd all 7 ideas, after Add
  flow). Big Tonight hero (photo, time, "Cook this") with **Shuffle** → 2–3 alternatives from plan / kitchen match /
  quick picks, never repeating the last cooked. Time-aware line under it: morning = prep/defrost for tonight's plan,
  afternoon = "Start by 5:40 to eat at 7" (from prep + cook time, eat-time setting default 19:00), evening = "Quick
  tonight? N under 30 min". Calmer layout: fewer stacked cards, bigger imagery, one accent per section.
  *Done when:* hero/shuffle/alternatives + time-line logic tested, screenshots (morning, afternoon, evening), CI green.
- [x] **Today+ 2/3 — Use it up + week at a glance.** Slice 1 (afea2cf): "Use it up" row. Slice 2 (25165c1): "This
  week" strip (filled dot = planned, ring = not; empty day → pick its dinner; planned day → Plan tab) + "Plan tomorrow"
  one-tap pick when tomorrow has no dinner; shots 30/31.
- [x] **Today+ 3/3 — Progress + something new.** ✅ 728ef17…9c8d7c5: "Your cooking" card + weekly "Try something new"; shots 32/33. Progress row: streak, cooks this week, next badge with progress bar
  (Spoons slot once Spoons 1/2 ships). "Try something new" card: one never-cooked recipe per week (stable for the week;
  uses taste profile once it exists). *Done when:* weekly pick (stable, never-cooked) + progress logic tested,
  screenshots, CI green. Note: Today looks flat without photos — Recipe pictures lifts it further.
- [x] **Badges 1/2 — Earning feels big, browsing feels alive** (owner OK 2026-11-11). ✅ slice 1 (1471585): pager,
  locked silhouette + ring + earn-here button, trophy shelf. ✅ slice 2 (b0b7a56, 089ac88): full-screen earn reveal
  (flip-in, shine sweep, badge-colour confetti, own haptic, settles on close) + tilt-to-shine on pager cards; shot 36.
- [x] **My Cookbook — made by cooking** ✅ 0adbf0b — (Phase 1 · Remember · owner 2026-11-14: "add cookbook"; absorbs *Me 1/3* + *Cooking diary*). A beautiful book of every dish the cook
  has made: their Made-it photo (else the recipe picture), date, rating, a line of notes ("for Mum's birthday"), who it
  was for. Builds itself from Made it — no entry. Page-turn / full-bleed layout; tap a page → cook it again. Lives at
  the top of Me (Me's character = your cookbook + one line "Spice Explorer · 34 dinners this year"; stats/badges one
  tap deeper). Shareable page image. *Done when:* page building from cook history tested, screenshots (empty →
  "Cook something and it lands here", 1 page, many), CI green. **✅ Slice 1 (53fb4b1):** one page per cooked dish
  (own photo, else recipe picture; "Made 3 times · 2 Nov"; stars), newest first, at the top of Me, page → recipe,
  empty page → Today. **✅ Slice 2 (dde3797):** Me = cookbook + one row ("Home Cook · 34 cooks this year", badges
  earned) → Profile (form, trophy shelf, chef type); View all badges opens the shelf. **✅ Slice 3 (0adbf0b):** share
  button on each page → 1080×1350 JPEG card + caption via the share sheet. Notes / "who it was for" need a per-cook
  record (model → Needs owner).
- [x] **Import from other apps** (owner OK 2026-11-09). Settings → Data → "Import from another app": Paprika
  (`.paprikarecipes` = zip of gzipped JSON), Mela (`.melarecipes`/`.melarecipe` JSON), and CSV (name, ingredients,
  instructions columns). Map into `RecipeModel` (photos where embedded), dedupe by name+ingredients, show a summary
  ("Imported 182, skipped 3 duplicates") and set `sourceText`. Pure parsers with fixtures under
  `RecipeFinderTests/Fixtures/OtherApps/` (hand-made samples, no third-party user data). *Done when:* parser tests
  per format, import summary screenshot, CI green.
- [x] **Import PDFs and multi-page photos.** Accept PDFs (share sheet + Files) and up to 5 photos at once: PDF text
  via PDFKit (`PDFDocument.string`), image-only pages via the existing Vision OCR; pages joined in order, then the
  normal text-import router. *Done when:* page-joining + PDF text extraction tested on fixtures, CI green.
- [x] **"Made it" moment.** Tapping *Made it* opens one celebratory sheet: "Cook #N", streak flame + weeks, tap-to-rate
  stars, optional photo (reuse `PostCookPhotoSheet` logic), and progress to the next cooking badge ("2 more to
  *Seasoned*"). Replaces the scattered rate/photo flow (docs/archive/CORE_LOOP_AUDIT.md "Track"). *Done when:* one sheet, rating +
  photo saved from it, badge progress text unit-tested, CI green.
- [x] **Refresh stale bundled recipes.** Sample recipes are seeded once (`RecipeStore.seedIfNeeded`), so devices keep
  pre-curation copies (e.g. old "鷄肉炒麵" with steps as ingredients). Add a versioned one-time refresh that replaces
  content of `isSampleRecipe` recipes the user hasn't edited with the bundled version, preserving favourite, rating,
  cook history, photos, tags. *Done when:* tested for edited vs unedited, version bump re-runs it, CI green.
- [x] **Recipe pictures** — replaced by the Pictures 1/4 → 4/4 series at the top of Queue (owner 2026-11-12).
- [x] **Site look — match the app's aesthetic** (owner request 2026-11-10; website builder does this next, before
  Site 3/6). Restyle every section on the rules above: frosted glass cards over the app gradient, app-style buttons,
  chips and icon badges, emoji swapped for icons drawn in the app's style. *Done when:* screenshots of each section
  sit next to the app screenshots and read as the same product, in light and dark.
- [x] **Site 1/6 — Banner + FAQ.** Top banner shows what's new (e.g. "New: import from PDFs and other apps", one line,
  edited in one place). FAQ section (accordion, `<details>`): Is it free? iPhone and iPad? Bring my Paprika/Mela/CSV
  recipes? Where are my recipes kept? Works offline? How do I get it / beta? Answers match the app today.
- [x] **Site 2/6 — Feature tour.** Replace the emoji grid with tabs (Save · Cook · Plan & shop · Organise), each with a
  short list and a real phone screenshot that swaps (screenshots from the app's nightly `screenshots` release, copied
  into `assets/screens/`). Keyboard and screen-reader friendly tabs.
- [x] **Site 5/6 — "A week with RecipeFinder" + Recipe of the day.** Scroll story Sun→Sat: save from a link, plan the
  week, shop by store, cook in cooking mode, "Made it" badge — each beat with a screenshot. Recipe of the day rotates
  daily (by date) through a small JSON of bundled recipes generated by a script in the app repo's `tools/` — name,
  time, cuisine, ingredient count only (no method text: see Needs owner on bundled method text).
- [x] **Site 6/6 — What's new page + playful polish.** `whats-new.html` built from the app repo's `CHANGELOG.md` +
  BACKLOG Log (script, user-facing lines only, newest week first). Confetti on notify sign-up (vanilla JS), a few food
  doodles, card hover motion. Proper 1200×630 share image, sitemap updated, Lighthouse ≥ 95 on all four scores.
- [x] ✅ 2026-12-16 19787efe..f29374b5 (owner feel check on device left) **Calmer cooking-mode motion** (owner 2026-11-22: animation "slightly aggressive in its speed"; no toggle —
  fix the defaults). Step changes use `.appSpring` (0.3 s) for full-screen moves; Material puts full-screen transitions
  at ≥375 ms and Apple's fluid-interface guidance favours critically damped springs. Use a new `.appPage` spring
  (~0.45 s, damping 1.0, no bounce) for step changes and the Done card, cross-fade + small slide instead of a full
  slide, and honour Reduce Motion (cross-fade only, already partly done). Entry: the planned "Get ready" step 0 (tester
  feedback) gives a calm start screen before step 1 instead of a new toggle. *Done when:* animation tokens documented
  in DesignSystem.md, UI test still steps through, owner says it feels right on device.
- [x] **Batch F — Swallowed errors: 64 `try?`** (82 on 2026-12-21) — audit each; user-triggerable paths surface or log the error
  (CLAUDE.md error rule). Data-only/optional reads may stay. Group by folder. Slice 1 ✅ 2026-12-21 bb4b2eb4 Views/Components/app
  (24 sites): photo manager now alerts + logs failed picks (`PhotoLoadMessage`); rest kept — `Task.sleep` ×11 (cancel ends the wait),
  file-attribute probes, `Tips.configure`, web-page HTML read (quiet try-anyway link by design). Slice 2 ✅ 2026-12-21 fbc4c69a
  Persistence/ (8): dietary + ingredient decode/encode and `BackupArchive` collections/cookDates log the error; `RecipePhotoSync` ×2 kept
  (missing file is the usual case; unreadable file retried next sync). Slice 3 ✅ 2026-12-21 d367b778 Models/ (19):
  13 optional-field decodes in `RecipeModel`/`ShoppingListModel` log a malformed field (local `tolerant`); 6 regex `try?` kept
  (constant or escaped patterns). Slice 4a ✅ 2026-12-21 05ec3a60 Utilities/ `SharedImportInbox` (3: encode, queue decode, recipe
  decode log the error) + `RecipeImageStore` (2: photo-file delete logs non-missing failures). Slice 4b ✅ 2026-12-21 ee356d66 Utilities/ rest: Paprika gzip + Paprika/Mela
  JSON/nameless entries log the reason (`OtherAppFields.object`); kept — 22 constant-pattern regexes, `HapticManager` `Task.sleep` ×7,
  FileHandle close, NSDataDetector, zip EOCD probe, HTML-entity decode (falls back to visible raw text); `LocalStore`/`NutritionDatabase`
  were grep false positives (comment, `Entry?`). Slice 4c ✅ 2026-12-21 5d198c70 malformed JSON-LD block
  (RecipeParser+StructuredData.swift) logs `.debug` (block index, error `<private>`, no page text). Batch F done.
