# RecipeFinder architecture

Last checked against code: 2026-11-16. Lists below name what exists today; the grep next to each finds the current set.

A map of how the app is put together, for developers and agents. Rules and conventions live elsewhere — this
doc links to them rather than repeating them:

- [`CLAUDE.md`](../CLAUDE.md) — hard constraints, build/verify order, branch policy, Core Data version guardrail
- [`RecipeFinder/CLAUDE.md`](../RecipeFinder/CLAUDE.md) — Swift/SwiftUI rules, error handling, DI, UX checklist
- [`RecipeFinderTests/CLAUDE.md`](../RecipeFinderTests/CLAUDE.md) — Swift Testing conventions and coverage
- [`docs/PRODUCT.md`](PRODUCT.md) — what each tab is for and the roadmap
- [`RecipeFinder/DesignSystem.md`](../RecipeFinder/DesignSystem.md) — visual tokens

## Where to start reading

| File | Why |
|---|---|
| `RecipeFinder/RecipeFinderApp.swift` | `@main` app: launch order, iCloud reload wiring, history purge; `AppRootView` (onboarding vs. main UI) |
| `RecipeFinder/Views/Main/ContentView.swift` | Root `TabView` (iPhone) / `NavigationSplitView` (iPad), "+" sheet, `.recipefinderrecipe` file opening |
| `RecipeFinder/Views/Main/AppTab.swift` | The five tabs (Discover, Recipes, Plan, Groceries, Settings) and notification → tab routing |
| `RecipeFinder/Persistence/Core/PersistenceController.swift` | Core Data stack, store options, load (recovery in `+Recovery`) |
| `RecipeFinder/Utilities/Managers/RecipeStore.swift` | The recipe library: load, seed, save, delete |
| `RecipeFinder/Persistence/Core/MirroredSnapshot.swift` | How every non-recipe list (plans, groceries, kitchen…) is stored and synced |
| `RecipeFinder/Utilities/Recipe/RecipeImportPipeline.swift` | Web import core shared with the share extension |

## Layers and DI seams

```
 Presentation   Views/, Components/            SwiftUI only
      │  @Environment(\.recipeStore), \.mealPlanning, …  (protocol seams)
      ▼
 Managers       Utilities/Managers/, Persistence/Managers/ (+ MadeItPresenter)    @Observable, @MainActor
      │  *Storing protocols / PersistenceController
      ▼
 Data           Persistence/Core (Core Data, CloudKit), LocalStore (UserDefaults), Services/ (URLSession, Vision)

 Domain logic   Models/, Utilities/Recipe/   value types and pure enums, used by every layer
```

- **Environment seams.** Each manager is an `@Observable` class behind a protocol with an `EnvironmentKey`
  defaulting to `.shared`: `recipeStore: RecipeStoring`, `badges: BadgeManaging`, `profile: ProfileManaging`,
  `kitchen: KitchenInventoryManaging`, `mealPlanning: MealPlanningManaging`, `collections: CollectionManaging`,
  `shopping: ShoppingListManaging`, `cookingStreak: CookingStreakTracking`, `cookingTimers: CookingTiming`,
  `madeItPresenter: MadeItPresenting` (current set: `grep -rn "extension EnvironmentValues" RecipeFinder`). Tests
  and previews override them with `.environment(\.key, fake)`.
- **Store seams.** Managers take a `LocalStore` and a store protocol in `init` (e.g.
  `CollectionManager(storage:collectionStore:)`); production uses `CoreData*Store` (`CoreDataCollectionStore`,
  `CoreDataMealPlanStore`, `CoreDataShoppingListStore`, `CoreDataKitchenStore`, `CoreDataProfileStore`,
  `CoreDataCookDateStore`, `CoreDataEarnedBadgeStore`). Every list-store protocol refines `StoreFileIdentifying` (`RecipeStoring`, the manager seam, does not).
- **Service seams.** `HTMLFetching` (`Services/HTMLFetcher.swift`), `RecipeImageTextRecognizing` (Vision OCR),
  `RecipeTextInterpreting` (on-device model), `RecipeBackupStore` (backup).
- **`LocalStore`** (`Utilities/Managers/LocalStore.swift`) wraps `UserDefaults`; every key is namespaced `rf.<key>`
  so `clearAll()` only removes keys it wrote.
- **Pure logic** sits in value types and enums (`TodayFeed`, `SyncMerge`, `ImportQuality`, `RecipeImportStore`…) so it
  is testable without views. Some Domain files still `import SwiftUI` — list them with
  `grep -l "import SwiftUI" RecipeFinder/Models -r RecipeFinder/Utilities/Recipe`; that list must not grow.

## Launch sequence

`RecipeFinderApp.init` (skipped entirely when hosting unit tests):

1. `SyncPreference.applyAtLaunch(in: .shared)` — before anything touches the database (see iCloud sync).
2. `DiagnosticReporter.shared.start()`, TipKit, UIKit appearance.
3. `reloadOnICloudChanges()` — only when `PersistenceController.shared.isSyncing`.
4. `purgeOldStoreHistory()` — `HistoryPurgeRule.cutoff` decides how much persistent history to drop.

`AppRootView` shows `OnboardingView` until `hasCompletedOnboarding` is set, then `ContentView`, which calls
`RecipeStore.load()` on appear while the library is empty. Launch tab is `AppTab.launchDefault` (`.discover`).

## Core Data model and migrations

- Model: `RecipeFinder/Models/RecipeModel.xcdatamodeld`. Current version: whatever `.xccurrentversion` names (root
  `CLAUDE.md` guardrail holds the floor). Versions are `RecipeModel` (v1), `RecipeModel 2`, ….
- Entities (as of v17): `Recipe`, `RecipePhotoEntity` (added in v17), `CollectionEntity`, `MealPlanEntity`,
  `ShoppingItemEntity`, `ShoppingStoreEntity`, `KitchenItemEntity`, `InventoryItemEntity`, `ProfileEntity`,
  `CookDateEntity`, `EarnedBadgeEntity`. `Recipe` attribute names are in `PersistenceController.RecipeKey`.
- Container: `NSPersistentCloudKitContainer(name: "RecipeModel")`, always — the CloudKit mirror is attached or not
  per launch (below).
- **Migration is lightweight only**: `NSMigratePersistentStoresAutomaticallyOption` +
  `NSInferMappingModelAutomaticallyOption` in `PersistenceController.configureStore`. There are no mapping models and
  no staged migration.
- `CoreDataMigrationTests` tests v9 and v12–v16 stores migrating to current with no data loss. The supported floor is
  v6 (all-Binary `ingredients`), but v6–v8, v10 and v11 have no test; v1–v5 (pre-baseline Transformable) are
  documented as not migrating, with no test asserting it.
- `CloudSyncStore.problems(in:)` lists anything CloudKit would reject (unique constraints, required attributes
  without defaults, non-optional / ordered / inverse-less / Deny relationships); `CloudSyncStoreTests.theShippedModelIsOneCloudKitAccepts`
  asserts it is empty for the shipped model.
- **Before a migration**, `StoreBackup` copies the SQLite file, sidecars and the large-photo folder
  `.RecipeModel_SUPPORT` (`_EXTERNAL_DATA`) to `Application Support/StoreBackups/store-*` (newest 3 kept, excluded from
  device backup; a failed photo-folder copy keeps the database copy).
- **On load failure**, `PersistenceController` first checks the device is unlocked (locked → leave the store and reopen
  it on `protectedDataDidBecomeAvailable` or the next `didBecomeActive` while unlocked, re-applies the sync switch, then runs `whenStoreOpensLate` actions — `RecipeStore` and every list manager reload, the iCloud reloader starts), then retries without the CloudKit mirror (`retryWithoutSync`), then
  moves the unreadable store aside as `<store>.corrupt-<timestamp>` (its photo folder as `.RecipeModel_SUPPORT.corrupt-<timestamp>`) and opens a fresh one — it never deletes it.
- **Guardrail:** root [`CLAUDE.md`](../CLAUDE.md) forbids pointing `.xccurrentversion` below `RecipeModel 17` and
  removing `NSPersistentHistoryTrackingKey`. Adding a model version: add a new `.xcdatamodel`, bump
  `.xccurrentversion`, add a `CoreDataMigrationTests` case, update that CLAUDE.md line and this
  doc's entity list.

### Lists stored beside recipes

Recipes are read/written directly through `PersistenceController+RecipeFetch` / `+RecipeWrites` (single writes) / `+RecipeBatchWrites` (seed, merge-restore), with the field mapping in `+RecipeSaveParameters`. Every other list
goes through **`MirroredSnapshot<Value>`**: rows live in Core Data entities, and a JSON "kept copy" of the whole
list stays in `LocalStore` as a fallback. The kept copy is written first; if the store can't be read the manager
runs on the kept copy. A collection whose recipe list can't be read takes it from the kept copy, with sync on too
(`CollectionStoring.repairUnreadableLists`). `CookingStreakManager` uses the older one-shot `LegacyBlobMigration` instead.

## iCloud sync

- **Switch.** `SyncPreference` (Settings) stores `iCloudSyncWanted`; `applyAtLaunch` copies it to
  `iCloudSyncEnabled`, which this launch runs with. Changing the switch takes effect next launch; `SyncStatus`
  explains this in Settings. `iCloudSyncEverOn` is set once and never cleared.
- **Store.** `CloudSyncStore.configure` always enables persistent history tracking and remote-change notifications,
  and attaches `NSPersistentCloudKitContainerOptions("iCloud.com.asadkhan.recipefinder")` only when sync is on.
  `PersistenceController.isSyncing` reports whether the mirror is actually attached.
- **Spotting other devices' edits.** `PersistenceController+RemoteChanges.takeOutsideChanges()` reads persistent
  history on a background context and reports changes not written by this app. `RemoteChangeReloader` observes the
  coordinator and reloads every manager (recipes, collections, plans, shopping, kitchen, badges, streak, profile).
- **History purge.** `HistoryPurgeRule` keeps 7 days of history, and once sync has ever been on, never purges past
  the start of the last successful CloudKit export (recorded from `eventChangedNotification`).
- **`SyncRules`** (`MirroredSnapshot.SyncRules.iCloudRules`) flip each list from "kept copy wins" to "store wins":
  saves apply this device's edits on top of the store (`SyncMerge.applyEdits`), and a kept copy is only ever added to
  the store (`SyncMerge.addKeptCopy`), never replaces it. Rows with different ids that mean the same thing (e.g. the
  same grocery added on two devices) fold into the lowest-ranked row (`SyncMerge.foldSameThing`); a top-up of a grocery that's bought or hidden by the store filter (`ShoppingListModel.topUpNumber`) folds only with the same top-up.
- **Built-in recipe duplicates.** Bundled recipes have fixed ids on every device; `RecipeCopyMerge` folds the copies,
  keeping the one with the lowest CloudKit record name and merging cooks, favourite, rating, photos and *Add to my recipes* (`isSampleRecipe` off if any copy is).
  `RecipeStore.load()` runs `mergeSyncedRecipeCopies` then `RecipeCopyMerge.oneCopyEach`.
- **`RecipePhotoSync`.** Photos are files under `Documents/RecipeImages/`; CloudKit only syncs the store, so each
  photo is copied into a `RecipePhotoEntity` row (path + JPEG, external storage). Newer wins per path. Rows are deleted
  only for photos an edit/delete on this device stopped showing (`removedPaths`); it never deletes files or recipes.
  Driven from `RecipeStore+RemoteImages.syncPhotosWithICloud()` via `PersistenceController.mirrorRecipePhotos`
  (sync on) or `removeRecipePhotoRows` (sync off, so deletes reach iCloud when sync resumes).
- **`ErasedPhotoCleanup`** removes local photo files after a Reset on another device, only when the remembered store
  file now has zero photo rows and no recipe references a photo.

### Reset / erase rules

- Settings → Reset (`ResetSettingsView.resetToDefault`): `PersistenceController.deleteAllRecipes()` batch-
  deletes photo rows then recipes; `LocalStore.clearAll(keeping: SyncPreference.keptThroughReset)` + `clearPreferences()` (global `@AppStorage`
  settings, every `PreferenceKey` case; `LocalStoreTests` refuses a literal `@AppStorage` key, so a new one must be a case); photo files are
  deleted only if the recipes really went; `RecipeStore.load()` re-seeds; then each manager's `removeAll…` runs.
- `MirroredSnapshot.removeAll()` records `wipePending.<key>`, retried on each `load()` until the store is emptied, so a
  failed delete never brings data back.
- `SyncStatus.resetErasesEveryDevice(everSynced:)` drives the warning copy: a store that is, was or will be mirrored
  can carry the erase to every device.

## Import pipeline

Entry points: the "+" sheet (`Views/Import/ImportView.swift`, a paste box plus `AddRecipeOption`: photo/PDF,
web search, another app, start blank), Today's clipboard card, the share extension, and `.recipefinderrecipe` files.

```
link ──► RecipeImportPipeline.fetchAndParse ──► RecipeParser.parse ──► ExtractedRecipeData
                                                                           │ RecipeImportBuilder
text / OCR / PDF ──► RecipeTextImportRouter ──► interpreter or TextRecipeParser ──► wizard prefill
                                                                           ▼
                                                     RecipeModel ──► RecipeStore.add ──► RecipeImportStore.outcome
```

- **Web.** `RecipeImportPipeline` (Foundation-only, no singletons) fetches through `HTMLFetching`, caps manual redirects (injected
  fetchers only — production URLSession follows its own), and requires a name and ingredients. `RecipeParser.parse` tries structured strategies in order —
  JSON-LD, WP Recipe Maker, Microdata, RDFa, DOM lists — then free-text heuristics. Page text is kept capped at 50 KB.
  `RecipeImporter` is the `ObservableObject` UI wrapper; `AddRecipeImportFlow` is the one-sheet "Reading…" → draft UI.
- **Text, photos, PDFs.** `VisionRecipeImageTextRecognizer` (Vision OCR) and `MultiPageRecipeReader` (≤5 photos or a PDF)
  produce text; `RecipeTextImportRouter` sends it to `FoundationModelsRecipeInterpreter` (iOS 26+, on-device) or falls
  back to `TextRecipeParser`. Results always go through the wizard for review.
- **Other apps.** `OtherAppRecipeImport.swift`: `PaprikaRecipeParser`, `MelaRecipeParser`, `CSVRecipeParser`, then
  `OtherAppImportPlanner` skips duplicates.
- **Review and save.** `ImportQuality.assess` scores what was read and the wizard highlights missing fields;
  `RecipeImportStore.outcome` decides error vs. first-import badge after `RecipeStore.add`. After each library load,
  `RecipeStore` keeps an on-device copy of web pictures (`RecipeImageLocalizer`).

## Share-extension handoff

- Target `RecipeShareExtension/` (`ShareViewController.swift`), App Group `group.com.asadkhan.recipefinder` in both
  entitlements.
- For a URL, the extension runs `RecipeImportPipeline` itself. If `SharedImportInbox.isCompleteRecipe` passes it
  queues the `ExtractedRecipeData`; otherwise it queues the raw URL. Shared text containing a link is handled as that URL; other text is queued as text.
- `SharedImportInbox` (`Utilities/Managers/`, compiled into both targets) keeps a queue in App Group defaults and also
  drains the older single-slot keys.
- The app drains it in `RecipeSearchView.checkSharedImportInbox()` (`RecipeSearchView+Actions.swift`, on appear and on
  `willEnterForeground`), with the routing and save gate in the pure, tested `SharedImportPlan`:
  extracted recipes are built with `RecipeImportBuilder` and saved (duplicates by name and recipes missing ingredients or steps skipped, with a toast); the
  first URL or text opens (URL → import sheet, text → wizard) and the rest are re-queued. It is the Recipes tab's
  view, so with Discover as the launch tab a share is picked up once Recipes is opened.

## Discover and Settings (vision reset 2026-11-29; Settings tab 2026-12-10)

- `Views/Main/DiscoverView.swift` is the whole Discover tab: `DiscoveryFeedModel` (chapters from the pure
  `DiscoveryPool` / `DiscoveryPager`, rebuilt on library/kitchen change, paged as you scroll) under Recently cooked,
  and above them one `DiscoverTonightLine` when `TonightDinner.toCook` finds tonight's open planned dinner.
- Recipes (`RecipeSearchView`) is the library only: search, filters, favourites, collections — no feed or mode.
- Settings is the last tab (`SettingsTabView`, `Views/Settings/SettingsView.swift`): a grouped list, Profile row first
  (pushes `YouView` via `ProfileRoute` on a `NavigationPath` — photo, name, stats, My Cookbook, Badges medals,
  Your taste, Milestones, Food preferences), then the settings groups. No avatar on any tab; "View all badges" selects the tab with
  `badgesRequest`, which pushes Profile on Badges. `ScreenTitleHeader` is the title alone.
- Shared picking rules (quick recipes, kitchen matches) are `RecipePicks`.

## Bundled recipes and art (`RecipeFinder/RecipeSeed`)

- `recipes_seed.json` — the bundled collection, decoded by `BundledRecipeCatalog.load()`. It is generated off-device
  by `BundledRecipeCatalogTests` from `recipes_source.json` plus human-reviewed `recipes_curated.json`.
- `recipes_seed_history.json` (from `tools/seed-history.py`) lets the sample refresh tell untouched old copies from
  edited ones; bump `BundledRecipeCatalog.sampleRefreshVersion` when shipped fixes should reach existing installs
  (`historyChangeBumpsRefreshVersion` pins the seed and history files' hashes to the version, so a changed seed or regenerated history fails until all move).
- `legacy_seed_fingerprints.json` (from `tools/legacy-seed.py`) knows the text builds before 3 Nov 2026 seeded under random ids. On the first launch
  `RecipeStore.moveLegacyBuiltIns` moves those copies to their bundled ids (`LegacyBuiltIns`), replacing text only on an exact match.
- `readLibrary()` returns nil when the library can't be read; `RecipeStore` retries, keeps what is shown, and sets `couldNotReadLibrary`
  (`UnreadLibraryView`; Plan's picker and collections go through `LibraryContent`, Plan itself through `PlanWeek.Action`). A failed pull to refresh shows a toast with Try again (`refreshesLibrary()`). An unread library is never seeded. Backup reads through `wholeLibrary()`, which throws `BackupError.unreadLibrary`;
  a restore writes its recipes in one save or throws `BackupError.unsavedRecipes` with none written. A row that can't be decoded is counted
  in `BackupExport.recipesLeftOut`, and a restore repairs it from the backup's copy (`repairedModel`). Built-ins a
  backup holds under a random id from before 3 Nov 2026 get their bundled ids first (`LegacyBackupCopies`), and so does an edited one nothing flagged, known by the text it shares with a shipped version.
- `SeedRecipeProvider` holds starter recipes with fixed UUIDs. `RecipeStore.seedIfNeeded` seeds starters into an
  empty library and the bundled collection once per store file (flags `seedRecipesLoaded`, `bundledRecipesSeeded_v1`,
  tied to `seededStoreFileID`: a fresh file after `attemptStoreRecovery` seeds again).
  A lost flag doesn't seed again while the offer record below, or a bundled recipe in the library, shows it was seeded; Reset asks for a full
  seed (`requestFullSeed`).
  Recipes added to the bundle later reach existing installs through `seedBundledAdditions` (RecipeStore+BundledAdditions):
  ids never offered to the install (LocalStore `offeredBundledRecipeIDs`) are seeded once, so a deleted one stays
  deleted; with sync on it waits for a whole library. Adding a bundled recipe needs no flag or version bump.
  When a starter changes, add its old copy to `SeedRecipeProvider.shippedVersions` (the starters' history) and bump
  `sampleRefreshVersion` so untouched copies on existing installs pick it up.
- `RecipeArt/<recipe id>.jpg` — illustrations made with `tools/RecipeArt` and compressed by
  `tools/bundle-recipe-art.py`. `BundledRecipeArt` resolves them as a display fallback via the `bundled-art:` prefix:
  never stored on a recipe and never synced; the recipe's own image or photos win.

## CI and TestFlight

All in `.github/` (`ls .github/workflows` for the current set; each YAML's header says what it does). CI is the compiler for cloud sessions (see root `CLAUDE.md`).

| Workflow | Trigger | Does |
|---|---|---|
| `build.yml` "Build & Test" | push to `main` / `agent/**`, PRs (docs/tools paths ignored), nightly 03:00, manual | Unit tests (UI tests skipped); UI tests in 4 shards nightly/manual only (`.github/scripts/shard-ui-tests.py`, dealt by test times that `test_shard_ui_tests.py` keeps current). On `main`, a `gate` job skips tests when the same commit already passed and only compiles to refresh the build cache. |
| `testflight.yml` | push to `main` touching app/extension/project files (not `*.md`), manual | Archive, upload to App Store Connect (build number = run number), then set "What to Test" (`testflight_notes.py`: app feat/fix only — internal scopes and test/toolchain wording left out; `set_whats_new.py` waits up to 60 min for Apple to list the build). Uploads run one at a time; the wait doesn't hold up the next one |
| `coverage.yml` | nightly, manual | Unit tests with coverage; publishes to the `coverage` release on `main` |
| `screenshots.yml` | manual | Captures App Store screenshots to the `screenshots` / `screenshots-preview` releases; `device=check` is a quick look at a branch, preview release only; a new Pro Max or iPad boots twice to lose its widgets (`RESTART_FRESH`) |
| `testflight-feedback.yml` | hourly, manual | Files a content-free notice per TestFlight feedback as a GitHub issue (`fetch_testflight_feedback.py`) |
| `testflight-capabilities-check.yml` | manual | Reads the app's capabilities in App Store Connect (`asc_capabilities.py`) |
| `cleanup-agent-branches.yml` | daily, manual | Deletes merged `agent/*` branches |
| `tools-build.yml` | push to `tools/RecipeArt/**`, manual | Builds the RecipeArt tool |
| `script-tests.yml` "Script tests" | push to `main` / `agent/**` or PR touching any `*.py`, `CHANGELOG.md`, `WORK.md`, `BACKLOG.md` or another path in its `paths:` list, manual | ubuntu, ~10 s: compiles every tracked `.py`, runs every tracked `test_*.py`, `website-behind-the-build.py --check`, `handoff-size.py` and the other `tools/*-check.py` gates (Python 3.12+) |

- `.github/actions/prepare` — composite action shared by unit, UI and coverage jobs: quiets the runner, restores
  file dates and the DerivedData cache, boots a cached simulator then builds (an uncached one boots after the build; boot logic in
  `.github/scripts/boot-simulator.sh`). Only `main` writes caches; it seeds a booted simulator for each new Xcode/runtime/device
  key even when its gate skips the tests. Each slow stage runs under
  `.github/scripts/within.sh` (named time limit) and callers cap the step with `timeout-minutes` below the job's, so a
  hang fails with its log kept.
- `.github/actions/select-xcode` — every app job (Build & Test, Coverage, Screenshots, TestFlight) runs on the
  `xcode-27` runner and selects the newest release `Xcode_27*.app` (App Store uploads need the iOS 27 SDK); it fails
  if none is installed. The DerivedData cache key includes the Xcode build, so an Xcode update means one cold build.
- `testflight.yml` does not wait for Build & Test; safety comes from the branch policy in root `CLAUDE.md` (`main` is
  fast-forwarded only to a commit already green on its `agent/` branch).
