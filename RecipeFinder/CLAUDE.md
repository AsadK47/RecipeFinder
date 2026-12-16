# App code conventions

Applies to everything under `RecipeFinder/` (Views, Components, Models, Persistence, Services, Utilities).

## Hard constraints
These are non-negotiable. Violations are bugs, not style choices. Combine, `try!`, `print()` and `NavigationView` fail Script tests (`tools/source-traps.json`).

- **MUST NOT** use Combine — use `async`/`await` only.
- **MUST NOT** force-unwrap (`!`) or force-try (`try!`).
- **MUST NOT** use `print()` in shipping code — use `AppLogger.logger(category:)`.
- **MUST NOT** store secrets (API keys, tokens) in `UserDefaults`, Core Data, or plain files — Keychain only.
- **MUST** use `NavigationStack` — `NavigationView` is banned.
- **MUST** use `XcodeWrite` (not `Write`) when creating new Swift files.

## Swift & SwiftUI
- PascalCase types, camelCase members.
- `@State private` for local state (internal only when a same-type `+Actions`/`+Content` file needs it); prefer value types; `@MainActor` on UI-facing types.
- `async`/`await` only — no Combine. Swift 6 strict concurrency; no force-unwrap or force-try.
- Verify unfamiliar/new APIs via `DocumentationSearch` (Liquid Glass, FoundationModels, etc.) — don't guess.
- Comments explain *why*, not *what*.

## Design system
Visual language + shared UI tokens live in `RecipeFinder/DesignSystem.md` (living doc — update it when you make a styling call). Cards → `.appCard()`, dates shown → `BritishDate` (day before month on every device, SHIP_BAR F10), inputs → `.textFieldStyle(.plain)` + `.appInputField()`; never `.roundedBorder` or a hand-rolled opaque fill on a frosted card. To match an existing element, read its modifiers and reuse the token — don't approximate.

## Design principles

**SOLID:** SRP (one type, one reason to change), OCP (extend via new types, not modifying working code), LSP (subtypes must be substitutable), ISP (small focused protocols), DIP (depend on protocols not concrete types).

**Foundational:** YAGNI (build what's needed now), DRY (one home for every piece of logic — before writing a parser, formatter, matcher or view, grep for prior art and extend it; a near-copy is a bug), KISS (simplest solution for actual cases), SoC (separate UI from logic from persistence), Boy Scout (leave files better than found).

**Design:** Composition over inheritance. CQS — a function either returns a value or changes state, not both. Law of Demeter — talk to direct collaborators only. Fail fast — surface invalid state immediately.

## Security
- Keychain only for secrets. Never `UserDefaults`, Core Data, or unencrypted filesystem.
- Debug-only constants inside `#if DEBUG`.
- Validate at trust boundaries only (user input, URL imports, OCR output).
- No network calls that send recipe data or identifiers without explicit consent.
- Pin new Swift Package dependencies to a specific version.

## Error handling
- Failures must be visible to the user — no silent `catch {}` or bare `try?` in user-triggerable paths.
- Typed errors (`enum` conforming to `LocalizedError`).
- Optimistic UI with rollback: append first, persist async, roll back and alert on failure.
- `throws` / `async throws` — don't mix throwing and non-throwing paths for the same operation.

## Observability
- `AppLogger.logger(category:)` only — no `print()` in shipping code.
- `debug` for dev noise, `info` for user-visible events, `error` for failures to investigate.
- Log once at the failure site.

## Technical debt
- Refactors require a test proving behaviour-preservation — write the test first.
- When touching a manager or view, add the protocol seam or extract the pure function. Don't add to the debt.
- Name smells and fixes with refactoring.guru's catalogue (e.g. Primitive Obsession → Replace Data Value with Object;
  Long Method → Extract Method) so findings and commits are concrete. A refactor is its own commit — never mixed with a
  feature or bug fix. GoF patterns are tools, not goals: prefer Swift's value types, protocols and closures.

## Performance
- No non-trivial work in `body` or properties it reads — compute once on data change, store in `@State`.
- Memoize hot pure functions with `MemoCache`, not `nonisolated(unsafe) static var`.
- Guard regressions with `PerformanceBudgetTests`.

## Dependency Injection
- Depend on protocols, inject concrete types through initialisers.
- Singletons OK as composition-root defaults (`init(storage: .shared)`), but code under test must accept injected fakes.

## UX checklist (every view touched)
- **Research rules** in `docs/DESIGN-RESEARCH.md` (speed, motion timing, choice, calm) — cite the rule number in reviews.
- **Empty states** are actionable — always include a button, never dead-end copy.
- **Primary actions** are visible — overflow menu is for rare/secondary actions only.
- **Toolbar:** apply `.toolbarBackground(.hidden, for: .navigationBar)` with `backgroundGradient`.
- **Sheets:** wrap content in `.sheetScaffold("Title")` (`Components/Sheets/SheetScaffold.swift`: NavigationStack + `AppBackground` + nav chrome; `.sheetScaffold()` when the content shows its own heading); close a viewer with `.sheetCloseButton()` (✕; `SheetCloseButton` in a hand-drawn header), cancel an editor with `.sheetCancelButton()` beside its Save. Forms also need `.scrollContentBackground(.hidden)`. Data-carrying sheets use `.sheet(item:)` (Identifiable value), never `.sheet(isPresented:)` + a separately-set `@State` the content reads — that renders stale on first present.
- **Nav title:** `.inline` everywhere — `.large` breaks visual rhythm.
- **`NavigationView` is banned** — use `NavigationStack`.
- **New files** via `XcodeWrite` (not `Write`) so Xcode registers them.
