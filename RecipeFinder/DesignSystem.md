# RecipeFinder — Design System (living doc)

The app's visual language and the shared tokens that enforce it. **Update this
whenever a styling decision is made or a "why does X look different from Y" bug
is fixed** — that's the point of it. Keep it short and current.

## The aesthetic
Frosted, translucent surfaces floating over the theme's background gradient.
Nothing should read as an opaque white/grey block on the gradient. Cards and
inputs **blend** into the glass via translucent fills, not solid fills.

## Tokens — use these, never hand-roll a surface
| Token | Use for | Definition |
|---|---|---|
| `.appCard()` | any card / tile / section container; `elevated: true` for stand-alone cards (drop shadow); `.appCard(in: Circle())` / `Capsule()` for icon buttons and pills | `Theme/View+AppCard.swift` — `.ultraThinMaterial`; solid `AppTheme.solidCard` under Reduce Transparency. The only card surface (`GlassCard` removed); bars and pills too — `tools/screen-surfaces-check.py` (script-tests) fails on a Material, system background colour or `Color.x.ignoresSafeArea()` backdrop in Views/Components (SHIP_BAR F1). |
| `.appInputField()` | any text field / menu-style input on a card | `Theme/View+AppInputField.swift` — translucent `white.opacity(dividerOpacity)` fill + a 0.5pt `dividerColor` hairline border, radius 12. Pair with `.textFieldStyle(.plain)`. |
| `.shimmering(active:)` | loading skeleton sweep | `Components/Recipe/Shimmer.swift` |
| `LibraryContent(tryAgainIdentifier:)` | around any screen's recipes and its "No recipes" empty state: shows loading or Try again until the library is read | `Components/Layout/UnreadLibraryView.swift` |
| `.refreshesLibrary()` | pull to refresh on a screen's recipes, never a bare `.refreshable`: a failed one keeps them and shows a toast with Try again | `Components/Layout/UnreadLibraryView.swift` |
| `AppBackground()` | every screen backdrop (`ZStack { AppBackground(); content }`); sheets use `.sheetScaffold(title)` + `.sheetCloseButton()` (✕, viewers) or `.sheetCancelButton()` (editors with a Save) (`Components/Sheets/SheetScaffold.swift`) instead; a screen with its own header closes with `SheetCloseButton` (44 pt frosted ✕) | `Theme/ThemeStore.swift` — themed gradient, ignores safe area |
| `AppTheme.accentColor` | the user's theme colour (Light/Dark variants) | reads `ThemeStore.shared` (single source; Observation re-renders readers on change). Palette in `Theme/ThemePalette.swift` (OKLCH); `ThemePaletteTests` is the contrast table — change numbers there, not by eye |
| `AppTheme.onAccent` | text / icons on an accent fill (buttons, toasts, ticks, initials) | `Theme/AppTheme+Colors.swift` — white, black under Dark + Increase Contrast (light accents); never hard-code `.white` on an accent fill |
| `PrimaryButton` | every action capsule, in three sizes (Screen rule 2, `PrimaryButtonTests`): `.large` 50 pt for a screen's one primary (Today's Cook this), `.regular` 44 pt (default), `.compact` 32 pt pill (44 pt to hit); `variant: .secondary` for lesser actions (frosted `.appCard(in: Capsule())`); `isLoading:` for a spinner; `PrimaryButtonLabel` for a `ShareLink` label or inside a Button that keeps its own label; never hand-fill an accent capsule (`ScreenRulesTests` scans) | `Components/Buttons/PrimaryButton.swift` |
| `RowMenuButton` | a list row's trailing ⋯ menu: 18 × 36 glyph, 44 × 44 to hit without growing the row, VoiceOver "More for <item>"; every swipe action also lives in it (SHIP_BAR F4) | `Components/Buttons/RowMenuButton.swift` |
| `IconBadge` | SF Symbol in a circle — `.tinted` (tint @ 0.15 behind tint icon) or `.solid` (tint fill, white icon — `glyph: AppTheme.onAccent` on an accent tint); never hand-build `ZStack { Circle(); Image }` | `Components/Layout/IconBadge.swift` |
| `CollectionDot` | a collection's 28pt colour dot with white glyph | `Components/Layout/IconBadge.swift` — wraps `IconBadge(.solid)` |
| `AppTheme.destructiveFill` | destructive CTA fill (e.g. "Remove recipe"); always pair with `.foregroundStyle(.white)` | `Theme/AppTheme+Palette.swift` — fixed deep red, white text ≥4.5:1 in both modes |
| `.importHighlight(_:)` / `ImportQualityBanner` | flag wizard sections an import couldn't read (fixed orange 2pt outline; reads on every gradient) | `Views/Recipes/Wizard/ImportQualityBanner.swift` |
| `ChefType.heroColor` | Me hero avatar backdrop (initials / person symbol in white) | `AppTheme.chef*` in `Theme/AppTheme+Palette.swift` — deep tones, white ≥4.6:1 |
| `AppTheme.subtleFill` / `.subtleStroke` | chip / secondary-button fills, and dividers / outlines / grabbers — instead of `Color.white.opacity(...)`, which vanishes in Light | `Theme/AppTheme+Colors.swift` — dark = white 0.15 / 0.3, light = black 0.06 / 0.12 |
| `.appSpring` / `.appSnappy` / `.appGentle` / `.appPage` | motion: default UI spring 0.3 s / small controls 0.25 s / larger layout moves 0.4 s / full-screen page changes (cooking steps, the Done card) — 0.45 s, critically damped, no bounce (Material ≥375 ms for full-screen moves). A cooking step cross-fades in with a 24 pt slide from the side you're heading to; Reduce Motion cross-fades only (0.25 s ease) — `CookingStepMotion` (`CookingStepMotionTests`). Never hand-tune a `.spring(response:dampingFraction:)` | `Theme/AppTheme+Constants.swift` |

## Hard rules (violations are the bugs we keep re-fixing)
- **Never** keep a per-view theme copy (`@AppStorage("appTheme")`, a `selectedTheme`
  parameter) or pass `colorScheme` into a colour helper in shared modifiers — read
  `AppTheme.accentColor` / `AppBackground()`, and use `AppTheme.adaptive(light:dark:)`
  for light/dark colours. Per-view copies drifted (22 sites stayed teal).
- **Never** `.textFieldStyle(.roundedBorder)` — it paints an opaque white box that
  clashes with frosted cards. Use `.textFieldStyle(.plain)` + `.appInputField()`.
- **Never** hand-roll a card/field background (`Color.white.opacity(...)`,
  `secondaryBackground`, bare `.ultraThinMaterial`, `Color(.systemGray6)`). Route
  through `.appCard()` / `.appInputField()` so surfaces can't drift.
- Chips/pills (suggestions, tags) are a **separate** element class — a small
  `secondaryBackground` pill is fine; don't confuse them with input fields. Small 12×6 capsule chips with a colour fill use
  `.chipStyle(fill)` (`View+AppCard.swift`). A short set of equal-width choice chips sits in `ColumnsLayout` (adaptive 120–200 pt), not
  `LazyVGrid`, which left its first row out of VoiceOver on Food preferences (2026-12-14).
- Form section content stacks are `VStack(alignment: .leading)` **and** full
  width, or narrow controls (menus, steppers) drift to centre while wide ones
  (segmented pickers) look left-aligned. See the Details section.

## Screen rules (owner 2026-11-28: "follow good design"; brief https://claude.ai/artifact/DdVvTnCTQzwadNJmoB8972)
Every screen is held to these; a review cites the number. Sources: Apple HIG (Buttons, Layout), NN/g (heuristics,
progressive disclosure, button states), Laws of UX; detail in `docs/DESIGN-RESEARCH.md`.
1. **One job, one filled button.** Each screen names its job and its one primary action (`PrimaryButton` filled);
   everything else is secondary (frosted) or plain text. Destructive is never primary.
2. **Rank by style, not size.** Three sizes only — large (the one primary), regular (44 pt), compact (32 pt pill).
   Equal-rank controls in a row share height and width. Every tap target ≥ 44×44 pt.
3. **The job sits in the top third** (exception, owner 2026-12-07 mock-up: Plan's Fill the week for me sits under the day's meals — the food is the job there); ≤ 3 controls side by side; rare options one tap deeper (a menu ≤ 7 items).
4. **Say each fact once per screen,** and give each fact one home in the app (streak → Profile header, week → Plan).
5. **Past is read-only and quiet.** Days, meals or items you can't act on are hidden, collapsed into one line
   ("Last week: 4 cooked →") or dimmed, never drawn as dead tiles. Exception (owner 2026-12-07): Plan's day strip
   keeps every day of the week; a past day looks like any other and only one that had a meal is dimmed (done).
6. **No empty zeros.** "0 / 0", "0 week streak", "0/5 completed" are hidden until they're non-zero; an empty
   section is one invitation with one button. Exception (owner #45, 2026-12-14): Groceries › Stores keeps "Your
   Stores" with a secondary-text "No stores yet" row — the add field directly above is the invitation.
7. **Calm colour.** Accent and neutrals only; status colour always comes with words ("Use in 2 days"). No
   multi-colour icon sets. Settings tiles are all `SettingsIconTile` in the accent (no colour parameter); aisle icons
   (Groceries headers, Add ingredients) are the accent too.
8. **Data over labels.** The value is prominent, the label small ("12 recipes", not "Recipes: 12"). No label that
   restates its header.
9. **Consistency.** Titles match tab names (tab roots draw `ScreenTitleHeader`, centred); pushed screens and sheets use
   inline nav titles; ✕ closes viewers, Cancel/Save for editors; sentence
   case; one section-header style; one card style per list. `ScreenRulesTests` scans the source for 7 and 9.

## Lessons (dated — newest first)
- **2026-12-13 — Every screen wears the app background.** Owner taste, final: Profile on Apple's grouped colours went
  black at night, unlike every other screen. Profile, My Cookbook and Milestones draw `AppBackground()` with
  `.appCard()` cards and the transparent bar (`appNavigationTitle` + `NavigationBarScrollFade`); `groupedCard` /
  `groupedBackground` are deleted and `ScreenRulesTests.noGroupedSurfaces` fails on any grouped surface.
- **2026-12-11 — Profile layout.** Centred header (92 pt photo, name or "Add your name", "Cooking since October
  2026"), one stats row with the number big and the label small, the accent kept for accents (avatar ring, Edit).
  Sections top to bottom: My Cookbook photo row, Badges as four medals, Your taste, Milestones (latest three, no
  badges), Food preferences row last — each titled with `ProfileSectionHeader` (title3 bold outside the card, "See
  all" in accent) over one `.appCard()`. Dates British on every device via `BritishDate` ("23 Nov", "23 November
  2026" spoken). (Its opaque grouped surfaces were replaced 2026-12-13, above.)
- **2026-12-10 — Tab titles are centred.** Owner taste, final: leading titles looked shifted once the avatar went.
  `ScreenTitleHeader` centres the title; a sheet's ✕ overlays the right with equal room kept on both sides.
  `ScreenRulesTests.tabTitlesAreCentred` guards it. (Replaces the 2026-11-29 leading rule below.)
- **2026-12-10 — Settings is a tab; no avatar.** The owner disliked the avatar top right on every tab: the profile
  and settings are now the fifth tab, Settings (`gearshape`): a grouped list like iOS Settings, Profile row first.
  The title row is the title alone.
  `ScreenRulesTests.settingsIsATab` and `testSettingsIsTheLastTab` guard it.
- **2026-12-04 — Title row = title (+ You until 2026-12-10).** A tab's ⋯ beside the avatar read as two look-alike circles (owner
  2026-12-03). Tab actions sit on the tab's own controls row: Recipes' Filter beside search (Collections inside
  Filters), ⋯ ending Groceries' To buy / At home row and Plan's Week / Month row. `ScreenTitleHeader`'s trailing slot
  is for a sheet's ✕. `testTabActionsSitBelowTheTitleRow` guards it.
- **2026-12-03 — Overflow is •••, never ☰.** Testers took a tab menu's ☰ for Settings. Tab menus use `CircleMenuButton`
  (default `ellipsis`, Apple's More); `CircleButton` draws a square 44 pt (scaled) circle so a short glyph isn't squat.
  Settings is its own tab (owner 2026-12-10). `ScreenRulesTests.overflowIsMore` guards it.
- **2026-11-29 — Tab titles sit leading, the You avatar trailing.** With a screen menu and the avatar both top right,
  a centred title had ~160 pt between symmetric gutters and "Groceries" wrapped. `ScreenTitleHeader` puts the title on
  the leading side (Apple's pattern beside an account avatar) and showed the avatar on the tab roots (avatar replaced by the Settings tab 2026-12-10).
- **2026-11-21 — Increase Contrast flips Dark accents light.** Under Increase Contrast Light accents go deeper
  (white ≥7:1) and Dark accents go *lighter* with black text — so a hard-coded `.white` on an accent fill read ~2:1
  on 12 views. Accent fills always pair with `AppTheme.onAccent`.
- **2026-11-21 — Themes are solved, not picked.** Eight food-named hues ~45° apart in OKLCH; accents share one
  perceived lightness per mode, deep enough for white text; gradients stay ±25° of the hue. Dark gradients are deep
  (L 0.28→0.15) so accent icons/ticks still stand out ≥3:1 on them. Text on an accent fill is `AppTheme.onAccent`,
  never `.adaptiveForegroundColor()` (black on the deeper accents failed AA on 12 buttons/toasts).
- **2026-11-12 — Text in a horizontal scroll needs its own width.** A horizontal `ScrollView` proposes infinite width,
  so a `lineLimit(2)` title never wraps and is clipped by the tile's frame ("Kitchen Veterar" on the trophy shelf).
  Put `.frame(width:)` on the `Text` itself. Locked/disabled text uses `adaptiveForegroundColor(opacity:)`, never a
  fixed grey — fixed grey vanished on the blue end of the gradient.
- **2026-11-08 — A transparent nav bar needs a scroll fade.** With `.toolbarBackground(.hidden)`
  and a transparent bar appearance, scrolled content showed straight through the floating
  toolbar buttons (recipe detail). Fix: put `NavigationBarScrollFade()` above the ScrollView in
  the screen's ZStack — it repaints `AppBackground` over the bar only, so it's invisible at rest.
  Its first build masked from below the bar (stack frame was safe-area-inset), blanking content instead —
  `.ignoresSafeArea()` must come AFTER `.mask` (wrapping the masked layer); before it, the mask stays in safe-area
  coordinates. Check layout fixes with the Screenshots workflow (02-recipe) before merging.
  `SettingsScreen` has it built in (2026-11-23: AX-size theme picker text overlapped the title).
- **2026-09-24 — A translucent fill alone isn't a visible boundary on a gradient.**
  `white.opacity(0.1)` read fine on the darker blue but vanished on the light teal,
  so the notes field looked like unstyled floating text. Fix: keep the translucent
  fill but add a 0.5pt `dividerColor` hairline border — legible on any hue, and not
  the opaque box we were avoiding. When judging a surface, picture it on BOTH ends
  of the gradient, not just where the screenshot happened to land.
- **2026-09-24 — Cards need internal padding + one content stack.** The notes card
  had its `Divider()`/summary as siblings of the card (not in the content `VStack`)
  and no `.padding()`, so content sat flush to the edges. Every `.appCard()` wraps a
  single padded stack.
- **2026-09-24 — Match by reading, not guessing.** Making the wizard inputs
  "look like the title field" took 3 tries because I *approximated* the material
  (opaque grey → grey+border) instead of opening the reference view and copying
  its exact treatment. **To match an existing element: read its modifiers first,
  extract a token, reuse it.** The title field was `white.opacity(dividerOpacity)`
  translucent with no border — once read, one token fixed the whole page.
- **2026-09-24 — One editor, presented modularly.** Duplicate editors for the
  same data = drift. Single canonical editor (`RecipeWizardBuilder` save path),
  shown focused per section. See the recipe wizard.
- **2026-10-09 — Never colour content *text* with the brand accent on a frosted/
  gradient surface.** `accentColor` (teal) text on a `.appCard()`/the
  teal gradient is near-invisible (e.g. the servings "2.0x", shopping store name,
  refresh-diff value). **Rule:** content Text → `.primary` / `adaptiveForegroundColor()`
  / `adaptiveSecondaryForeground()`. Keep the colour on an *icon* beside it, or make
  the text a **filled pill** (white on an accent `Capsule`/`Circle`). Same "picture it
  on both ends of the gradient" test — now applied to text colour, not just fills.
