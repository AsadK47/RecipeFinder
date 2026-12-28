# RecipeFinder

Privacy-first, offline-first iOS recipe manager (SwiftUI, iOS 17.5+, Swift 6).
Open source (AGPL-3.0) — © Asad Khan. GitHub: https://github.com/AsadK47/RecipeFinder

## Hard constraints
These are non-negotiable. Violations are bugs, not style choices.

- **MUST** answer concisely: lead with the result/answer; cut preamble, recaps, and reasoning the user didn't ask for. Detail only on request. **Precision beats all, no exceptions** (owner 2026-12-13): every claim names its number, file:line, run id, screenshot or date; every spec names exact values (pt, ms, colour token, copy string, count); never "some", "a few", "soon", "roughly", "should work", "looks fine" without the figure or proof. **Act, don't ask** (owner 2026-11-25): when research plus at least one independent reviewer agree a change is worthwhile, do it and report — no "want me to…?". Ask only for irreversible or destructive steps, money, the guardrails below, or a real either/or that is the owner's taste. **The owner's taste call is final** (owner 2026-12-10): when they say how something should look or work, do it — no counter-argument, no "but PRODUCT.md says"; update PRODUCT.md to match, and reviewers/challenger check only correctness and safety, never re-argue the choice.
- **MUST** write user-facing copy (README, website, App Store, in-app text) positively and open-ended: say what it does and why it helps — no "no X, no Y" lists and no limiting words ("only", "just", "built around one…") that box the product in and age badly when it grows. Any copy (incl. Privacy/Terms) that is dangerous, untrue or contradicts the app or another doc is fixed as soon as it's found, without waiting for the owner (owner 2026-11-23); legal/privacy fixes still get two reviewers, and when they agree on the need the agent picks the wording and ships it (owner has no solicitor — never suggest one or ask; owner 2026-11-29). CI/TestFlight workflows and iCloud sync bugs are also fix-without-asking (owner 2026-11-23) — only with evidence, not good intent: the Log line names the proof (deductive: the code/text shows the contradiction or failure; inductive: run IDs, logs, repeated observations); no evidence → don't change it. New model versions, entitlements and signing still ask.
- **MUST** run `BuildProject` + `RunAllTests` before committing; unfinished state goes in `WORK.md`.
- **MUST** keep one task in *active editing* at a time (WIP=1): never "also refactor" B while doing A — record B as the next `WORK.md` action. While a pushed branch waits on CI, the next item may start on its own branch (owner OK 2026-11-10); independent batches may run in parallel sessions. Nothing merges until its CI is green. *(verify before any batch edit; a wrong premise × N files is the expensive failure)*
- **MUST** use `XcodeWrite` (not `Write`) when creating new Swift files. *(source: Xcode requires explicit project file registration; retire if Claude Code auto-registers)*
- **MUST NOT** point `.xccurrentversion` at anything older than `RecipeModel 17`. If the app crashes with `valueForUndefinedKey: isSampleRecipe`, this file was clobbered — restore it to `RecipeModel 17.xcdatamodel`. **MUST NOT** remove `NSPersistentHistoryTrackingKey` (`CloudSyncStore`): a store opened without it after having it goes read-only. *(update this number whenever the Core Data model version increments)*

## Topic docs (loaded automatically by directory)
- `docs/PRODUCT.md` — **product north star**: the loop, each tab's one job, roadmap phases, parked list. Read before choosing or shaping any feature; new ideas go to BACKLOG Parking lot.
- `RecipeFinder/CLAUDE.md` — Swift/SwiftUI rules, design principles, security, DI, UX checklist. Read when editing any app source file.
- `RecipeFinderTests/CLAUDE.md` — Testing framework, conventions, coverage. Read when editing tests.
- `docs/ENGINEERING.md` — index of practices: where each rule lives, its evidence and its check. Read before changing process or adding a rule.
- `docs/ARCHITECTURE.md` — map of layers, DI seams, Core Data/migrations, iCloud sync, import, share extension, CI. Read before touching an unfamiliar area.
- **Agent skills** (`.claude/skills/`, from mattpocock/skills, MIT): config in `docs/agents/` — issue tracker (GitHub via `gh api`), triage labels (`owner` = ready for agent), domain docs; `GLOSSARY.md` holds the project's words — use them in names, tests and issues.

## Apple Developer
- Paid individual Apple Developer account (Asad Khan); TestFlight is live — `testflight.yml` uploads a build on every app-code push to `main`.
- No company entity: the legal owner is Asad Khan as an individual — never add a company name or number. Contact: `recipefinderuk@gmail.com`.

## Architecture
Clean Architecture — dependencies point inward:
- **Presentation** (`Views/`, `Components/`) — SwiftUI only. No direct Core Data / `LocalStore` / URLSession.
- **Domain** (models, use cases, protocols) — pure Swift, Foundation only. Testable. (Some legacy files still import SwiftUI — see `docs/ARCHITECTURE.md`; add no more.)
- **Data** (`Persistence/`, `Services/`) — Core Data, `LocalStore` (UserDefaults), URLSession. Implements Domain protocols.

Views observe managers through `@Environment` protocol seams (e.g. `@Environment(\.recipeStore)`), not
`.shared` singletons directly — each manager is an `@Observable` conforming to a `*ing`/`*Managing`
protocol with an `EnvironmentKey` defaulting to `.shared`. Data-layer reads (`PersistenceController.shared`)
and view-*owned* instances (`@StateObject … = RecipeImporter()`) are exempt. Files > ~300 lines are a
smell — extract.

## Build & CI
Run verification fastest-first; stop and fix at the first failure before proceeding.
1. `XcodeRefreshCodeIssuesInFile` — type-check a single file (seconds); run after every edit
2. `RunSomeTests <SuiteName>` — run the directly affected test suite after adding/changing logic
3. `BuildProject` — full compile; run before marking any task done
4. `RunAllTests` — full suite; run ONCE before committing, or when a change plausibly affects unrelated areas. Do NOT re-run it per slice/iteration.

**Per slice/iteration:** `BuildProject` + `RunSomeTests <affected suite>` is enough. Reserve `RunAllTests` for the pre-commit gate. CI catches anything missed on push.

**Cloud sessions (claude.ai/code, scheduled agents):** no Xcode, so the Xcode tools above don't exist and GitHub CI is the compiler — push a branch, read its "Build & Test" run with the GitHub MCP tools, fix, repeat. Create Swift files with `Write` and register them in `project.pbxproj` by mirroring a sibling's four entries (PBXBuildFile, PBXFileReference, group child, Sources phase); Script tests' `tools/source-traps-check.py` fails if one is missing.

**When the AI agent produces a wrong result, don't conclude "the LLM isn't capable enough" — attribute the failure to a layer first.** Work through these five in order: (1) task not clearly defined, (2) insufficient context, (3) misconfigured environment, (4) missing verification, (5) loss of state between sessions.

| Failure | Layer | Likely cause |
|---|---|---|
| Force-unwrap or `try?` in new code | Task definition | Swift 6 / no-force rules not stated |
| Combine creeping back in | Task definition | `async/await` only rule not stated |
| Test hits real `UserDefaults` | Task definition | DI requirement not stated |
| Agent re-implements existing utility | Insufficient context | Skipped `XcodeGrep` for prior art |
| New file not found by Xcode | Misconfigured env | Used `Write` instead of `XcodeWrite` |
| Core Data crash `valueForUndefinedKey: isSampleRecipe` | Misconfigured env | `.xccurrentversion` reverted off RecipeModel 17 |
| SwiftUI view crashes on empty data | Missing verification | Empty-state path not covered by a test |
| Verification skipped or simpler fix chosen near session end | Context pressure | Agent sensed low context → rushed finish; write WORK.md Decisions before this happens |

## Session start checklist
1. Read `WORK.md` — if it has content, resume from "Next action" without repeating completed work.
2. If `WORK.md` is empty, orient via `git log --oneline -10`, `docs/PRODUCT.md` and the `BACKLOG.md` Roadmap before starting work.
3. `git status` — no unexpected staged/unstaged changes from a prior partial run.
4. Check `.xccurrentversion` points at `RecipeModel 17` if Core Data was recently touched.

## Session end checklist
1. Update `WORK.md` Decisions — options rejected, tradeoffs accepted, constraints discovered; when an item lands, move its entry to `docs/DECISIONS.md`.
2. Update In Progress with exact file / function / state (specific enough to resume cold).
3. Set Next action to a single concrete step.
4. `git status` — commit completed work or leave a clean working tree.

If the task looks like it will exceed ~60% of the context window, run this checklist now — not when context is nearly full.

## Session handoff
Write **`WORK.md`** (repo root) **before context pressure builds** — not after. The Decisions section captures *why* key choices were made (options rejected, tradeoffs); compaction preserves code but silently drops this reasoning, and the next session will "fix" deliberate decisions without it. When an item lands, move its Decisions entry (newest first) to `docs/DECISIONS.md` — the durable record — and drop its In progress line, so WORK.md stays a short handoff (20 KB cap: `tools/handoff-size.py`).

## Harness decay
When a new failure class appears or a convention changes, update the relevant section in the same commit — stale documentation is worse than none.

**Replace or refine, don't append.** When a failure tempts you to "add a new rule," first ask whether an existing rule should be sharpened instead. Each CLAUDE.md file has a line budget: root ≤100, RecipeFinder/ ≤100, RecipeFinderTests/ ≤50. Exceeding budget is a signal to consolidate, not to keep adding. **Mistake-proof before documenting:** each `AGENT_LESSONS.md` entry ends `Check:` (the test/CI/script that now catches it), `Check: queued — <Inbox item>` or `No check:` (why not); once its check lands, the lesson moves to `docs/archive/` in the monthly prune, leaving a numbered `→ archived` stub so references stay valid.

## Commit messages & branch policy
No PRs (solo project). Code changes — interactive sessions and the scheduled agent loop alike — go on an `agent/<slug>` branch (CI runs on that pattern); `main` is fast-forwarded only to a commit whose CI is green, so unbuilt code never reaches TestFlight (2026-11-09, after an unbuilt layout fix shipped twice). Parallel lanes land in batches via `agent/batch` (owner 2026-11-15; steps in `BACKLOG.md` step 7). Docs/backlog-only commits may go straight to `main`. The agent loop's protocol is in `BACKLOG.md`. Every app-code push to `main` builds and uploads a TestFlight build, so only push work that builds and passes tests. UI tests run nightly; check that run when touching UI.

**Commit in logical units.** One verified-green area per commit (build + affected tests, full suite before committing), not one tiny diff at a time.

Subjects: conventional-commit only, saying *what* changes, not why. No body, no Co-Authored-By, no preamble.
`fix(import): fix grey text in ImportView header`

## Git / auth
SSH key (ed25519) added to GitHub as Auth + Signing Key. Commit signing via:
```
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/id_ed25519.pub
git config --global commit.gpgsign true
```
