# Domain docs

Single context: one `GLOSSARY.md` at the repo root. Decisions (the skills' "ADRs") live in **`docs/DECISIONS.md`**,
newest first — there is no `docs/adr/` folder; a skill that would write `docs/adr/NNNN-*.md` adds a
`## <date> · <title>` entry to `docs/DECISIONS.md` instead. Product decisions are in `docs/PRODUCT.md`.

## Before exploring, read
- `GLOSSARY.md` — the project's words for its concepts.
- `docs/DECISIONS.md` entries for the area you're touching; `docs/ARCHITECTURE.md` for the layer map.

## Use the glossary's vocabulary
Name concepts in issues, tests, types, commits and proposals with the glossary's term, not a synonym it lists under
*Avoid*. A concept missing from the glossary is either invented language (reconsider) or a gap (add it with
`/domain-modeling`).

## Flag decision conflicts
If output contradicts a `docs/DECISIONS.md` entry or `docs/PRODUCT.md`, say so explicitly:
> _Contradicts DECISIONS 2026-12-10 (Settings tab), but worth reopening because…_
Owner taste calls are final (CLAUDE.md) — never reopen those.
