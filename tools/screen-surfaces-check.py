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
    "material": (re.compile(r"\b(?:ultraThin|thin|regular|thick|ultraThick|bar)Material\b|\bMaterial\.\w+|\.background\(\.bar\b|\.glassEffect\("),
                 "hand-drawn Material surface — use .appCard() / .appCard(in:)"),
    "system-background": (re.compile(r"\b(?:secondary|tertiary)?[sS]ystem(?:Grouped)?Background\b|\bsystemGray\d\b"),
                          "UIKit system background or grey — use AppBackground() or .appCard()"),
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


def block_comment_start(line):
    """Index of a `/*` outside a string literal, else -1."""
    in_string = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_string:
            i += 2
            continue
        if c == '"':
            in_string = not in_string
        elif not in_string and line.startswith("/*", i):
            return i
        i += 1
    return -1


def problems_in(path, text, allowed=frozenset(), used=None):
    """`path:line rule — message` for each hand-drawn surface in one Swift file's text.
    Allowlist entries that excused something are added to `used`, so stale ones can be reported."""
    found = []
    in_block_comment = False
    for number, raw in enumerate(text.splitlines(), 1):
        line = raw
        if in_block_comment:
            if "*/" not in line:
                continue
            line = line.split("*/", 1)[1]
            in_block_comment = False
        start = block_comment_start(line)
        if start >= 0:
            before, after = line[:start], line[start + 2:]
            in_block_comment = "*/" not in after
            line = before + (after.split("*/", 1)[1] if not in_block_comment else "")
        line = code_part(line)
        for rule, (pattern, message) in RULES.items():
            if not pattern.search(line):
                continue
            if (path, rule) in allowed:
                if used is not None:
                    used.add((path, rule))
            else:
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
    used = set()
    for rel in files:
        with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
            errors.extend(problems_in(rel, f.read(), allowed, used))
    for path, rule in sorted(allowed - used):
        errors.append(f"allowlist excuses {path} ({rule}), which no longer has one — drop the line")
    for e in errors:
        print(f"::error::{e}" if os.environ.get("GITHUB_ACTIONS") else e)
    print(f"screen surfaces: {len(files)} files scanned, {len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
