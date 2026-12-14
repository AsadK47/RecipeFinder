#!/usr/bin/env python3
"""F1 check (SHIP_BAR.md): screens draw one backdrop and one card surface.

Every screen backdrop is `AppBackground()` and every card, bar or pill surface is `.appCard()` /
`.appCard(in:)` (RecipeFinder/DesignSystem.md). A Material fill, a UIKit system background colour or a
`Color.x.ignoresSafeArea()` backdrop drawn by hand in `Views/` or `Components/` drifts from the theme and
skips the solid card that `.appCard()` draws under Reduce Transparency.

Allowed exceptions live in tools/screen-surfaces-allowlist.txt as `<path> <rule> — <reason>`.
Run from the repo root: python3 tools/screen-surfaces-check.py   (exit 1 and one line per problem)
"""
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCAN_DIRS = ("RecipeFinder/Views", "RecipeFinder/Components")
ALLOWLIST = os.path.join(ROOT, "tools", "screen-surfaces-allowlist.txt")

RULES = {
    "material": (re.compile(r"\b(?:ultraThin|thin|regular|thick|ultraThick)Material\b"),
                 "hand-drawn Material surface — use .appCard() / .appCard(in:)"),
    "system-background": (re.compile(r"\b(?:secondary|tertiary)?[sS]ystem(?:Grouped)?Background\b"),
                          "UIKit system background colour — use AppBackground() or .appCard()"),
    "backdrop": (re.compile(r"\bColor(?:\.\w+|\([^)]*\))(?:\.opacity\([^)]*\))?\s*\.ignoresSafeArea\("),
                 "hand-drawn screen backdrop — use AppBackground()"),
}


def code_part(line):
    """The line without a trailing // comment (a // inside a string literal stays)."""
    in_string = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_string:
            i += 2
            continue
        if c == '"':
            in_string = not in_string
        elif not in_string and line.startswith("//", i):
            return line[:i]
        i += 1
    return line


def problems_in(path, text, allowed=frozenset()):
    """`path:line rule — message` for each hand-drawn surface in one Swift file's text."""
    found = []
    in_block_comment = False
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw
        if in_block_comment:
            if "*/" not in line:
                continue
            line = line.split("*/", 1)[1]
            in_block_comment = False
        if "/*" in line:
            before, after = line.split("/*", 1)
            in_block_comment = "*/" not in after
            line = before + (after.split("*/", 1)[1] if not in_block_comment else "")
        line = code_part(line)
        for rule, (pattern, message) in RULES.items():
            if (path, rule) not in allowed and pattern.search(line):
                found.append(f"{path}:{number} {rule} — {message}")
    return found


def load_allowlist(text):
    """{(path, rule)} from `<path> <rule> — <reason>` lines; a line without a reason is an error."""
    allowed, errors = set(), []
    for number, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 2)
        if len(parts) < 3 or parts[1] not in RULES or not parts[2].lstrip("—- ").strip():
            errors.append(f"allowlist:{number} needs `<path> <{'|'.join(RULES)}> — <reason>`")
            continue
        allowed.add((parts[0], parts[1]))
    return allowed, errors


def swift_files():
    for scan in SCAN_DIRS:
        for folder, _, names in os.walk(os.path.join(ROOT, scan)):
            for name in sorted(names):
                if name.endswith(".swift"):
                    yield os.path.relpath(os.path.join(folder, name), ROOT)


def main():
    with open(ALLOWLIST, encoding="utf-8") as f:
        allowed, errors = load_allowlist(f.read())
    files = sorted(swift_files())
    if len(files) < 50:
        errors.append(f"scanned {len(files)} Swift files under {SCAN_DIRS} — expected the app's views")
    for rel in files:
        with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
            errors.extend(problems_in(rel, f.read(), allowed))
    for path, rule in sorted(allowed):
        if not os.path.exists(os.path.join(ROOT, path)):
            errors.append(f"allowlist names {path} ({rule}), which no longer exists — drop the line")
    for e in errors:
        print(f"::error::{e}" if os.environ.get("GITHUB_ACTIONS") else e)
    print(f"screen surfaces: {len(files)} files scanned, {len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
