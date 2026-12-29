# Testing conventions

Applies to everything under `RecipeFinderTests/`.

## Hard constraints
These are non-negotiable. Violations are bugs, not style choices.

- **MUST** use Swift Testing (`@Suite`, `@Test`, `#expect`) for all new tests — no new XCTest.
- **MUST NOT** use shared `UserDefaults`, the app's real Core Data store, or network in unit tests — inject fakes (`MealPlanningManager` via `TestManagers.mealPlanning`, which fakes badges and notifications). Core Data: `PersistenceController(inMemory: true)`, or a SQLite file in a fresh `temporaryDirectory` folder when the test needs a real file (relaunch, migration, backup, recovery). Exceptions (never schedule, prompt or write data): `PersistenceControllerTests.sharedStoreLoadsImmediately` (reads `.shared`'s load state), `NotificationRequestTests.sharedInstanceRoutesTaps` (building `.shared` sets the real center's delegate, as the app does). New tests make isolated defaults with `try #require(UserDefaults(suiteName: UUID().uuidString))`, not `!` or `?? .standard` (older sites: Inbox 🟡; new `!` sites, key-path calls in `#expect` and `Date()` beside `Calendar.current` fail Script tests — `tools/source-traps.json`).

## Framework
Swift Testing (`@Suite`, `@Test`, `#expect`) for all new/migrated tests. No new XCTest — migrate XCTest files opportunistically. UI tests stay XCUITest.

## Workflow
Red → green → refactor. Write the failing test first. TDD required for all logic; not required for pure UI layout or thin glue.
**Bug fixes (incl. TestFlight feedback):** the reproducing test must be *seen* failing on the unfixed code (run it
before the fix, or on a branch with the fix reverted). If no test reproduces it, say so in the commit log and the issue,
label the fix *unconfirmed*, and leave the issue open until the device or MetricKit confirms it — never "fixed".

## Conventions
- Parameterise data-driven cases with `@Test(arguments: [...])`; a long mixed list ends in its type, `] as [(String, Double)])` (`tools/source-traps-check.py` fails one without).
- One behaviour per test. Arrange–Act–Assert. Name the behaviour, not the method.
- Pyramid: many unit tests, targeted integration tests, small set of UI tests for critical flows.
- UI tests: call `checkpoint(app, "…")` before each critical tap/wait (kept only on failure); no per-step screenshots. Wrap every add/delete/clear/save tap in `assertVisibleChange` (SHIP_BAR F3, 1 s); UI tests skip push CI — dispatch Build & Test on the branch before landing.

## Coverage
**100% of logic-bearing code.** Accepted exemptions (note with a comment in the test file):
- Apple framework internals (Vision inference, URLSession, CoreData) — test your code against them via protocol seams.
- Pure UI layout (`body` with no logic).
- Thin glue (one-liner with no branches or transformation).
