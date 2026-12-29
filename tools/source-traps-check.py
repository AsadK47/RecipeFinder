#!/usr/bin/env python3
"""Kaizen (a) check (docs/ENGINEERING.md): Swift traps and the pbxproj gate.

1. pbxproj gate — every tracked `*.swift` under RecipeFinder/, RecipeFinderTests/ and RecipeFinderUITests/ is in its
   target's Sources build phase (an unregistered test file never runs; an unregistered app file breaks the build),
   and no Sources entry names a Swift file that isn't in the repo (a deleted file left registered can't build).
   RecipeShareExtension/ is a synchronised folder, so Xcode registers its files itself.
2. Traps — the patterns in tools/source-traps.json (the trap list's only home), matched in code with comments and
   string literals skipped. Excuse a file in tools/source-traps-allowlist.txt as `<path> <trap> ×<count> — <reason>`;
   the count is the file's matching lines today and may only go down.
3. Launch switches — a UI-test launch argument ("-ui-…", "-seed-…") typed as a string outside LaunchArgument*.swift.
4. Test tables: a long `@Test(arguments: [` list of mixed rows with no type, which Xcode can give up on.

Run from the repo root: python3 tools/source-traps-check.py   (exit 1 and one line per problem)
"""
import json, os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRAPS_FILE = os.path.join(ROOT, "tools", "source-traps.json")
ALLOWLIST = os.path.join(ROOT, "tools", "source-traps-allowlist.txt")
PBXPROJ = os.path.join(ROOT, "RecipeFinder.xcodeproj", "project.pbxproj")
NATIVE_TARGETS = ("RecipeFinder", "RecipeFinderTests", "RecipeFinderUITests")


def load_traps():
    with open(TRAPS_FILE, encoding="utf-8") as f:
        traps = json.load(f)["traps"]
    for trap in traps:
        trap["regex"] = re.compile(trap["pattern"])
        trap["also_regex"] = re.compile(trap["also"]) if trap.get("also") else None
    return traps


def code_lines(text):
    """(line number, code) per line, with comments and string-literal contents removed. Handles nested block
    comments, raw strings (#"…"#), multi-line strings and string interpolation (its code is kept)."""
    out, i, n = [], 0, len(text)
    stack = [["code", None]]  # frames: ["code", paren depth or None], ["block", depth], ["str", hashes, multi]
    opener = re.compile(r'(#*)("""|")')
    while i < n:
        frame, c = stack[-1], text[i]
        if frame[0] == "block":
            if text.startswith("/*", i):
                frame[1] += 1
                i += 2
            elif text.startswith("*/", i):
                frame[1] -= 1
                i += 2
                if frame[1] == 0:
                    stack.pop()
            else:
                if c == "\n":
                    out.append(c)
                i += 1
        elif frame[0] == "str":
            hashes, multi = frame[1], frame[2]
            escape = "\\" + "#" * hashes
            closer = ('"""' if multi else '"') + "#" * hashes
            if text.startswith(escape, i):
                i += len(escape)
                if i < n and text[i] == "(":
                    stack.append(["code", 0])
                    i += 1
                elif i < n:
                    if text[i] == "\n":
                        out.append("\n")
                    i += 1
            elif text.startswith(closer, i):
                stack.pop()
                out.append('"')
                i += len(closer)
            else:
                if c == "\n":
                    out.append(c)
                    if not multi:
                        stack.pop()  # an unterminated one-line string ends with its line
                i += 1
        else:
            m = opener.match(text, i) if c in '#"' else None
            if text.startswith("//", i):
                end = text.find("\n", i)
                i = n if end < 0 else end
            elif text.startswith("/*", i):
                stack.append(["block", 1])
                i += 2
            elif m:
                stack.append(["str", len(m.group(1)), m.group(2) == '"""'])
                out.append('"')
                i = m.end()
            else:
                if frame[1] is not None and c == "(":
                    frame[1] += 1
                elif frame[1] is not None and c == ")":
                    if frame[1] == 0:
                        stack.pop()  # end of an interpolation: back inside the string
                        i += 1
                        continue
                    frame[1] -= 1
                out.append(c)
                i += 1
    for number, line in enumerate("".join(out).split("\n"), 1):
        yield number, line


def trap_problems(path, text, traps, allowed=frozenset(), counts=None):
    """`path:line trap — message` for each trap matched in one Swift file's code. An allowlisted (path, trap) may
    have up to its count of matching lines; `counts` collects the count found for each allowlisted pair."""
    found = []
    lines = list(code_lines(text))
    code = "\n".join(c for _, c in lines)
    for trap in traps:
        if not path.startswith(tuple(trap["scope"])):
            continue
        if trap["also_regex"] and not trap["also_regex"].search(code):
            continue
        hits = [number for number, line in lines if trap["regex"].search(line)]
        key = (path, trap["id"])
        if key in allowed:
            if counts is not None:
                counts[key] = len(hits)
            if len(hits) > allowed[key]:
                found.append(f"{path}:{hits[0]} {trap['id']} — {len(hits)} sites, the allowlist excuses ×{allowed[key]}: "
                             f"{trap['message']}")
            continue
        found.extend(f"{path}:{number} {trap['id']} — {trap['message']}" for number in hits)
    return found


# A UI-test launch switch spelled as a string: the app and the UI tests read and send them from `LaunchArgument`
# (RecipeFinder/Utilities/Helpers/LaunchArgument.swift, in both targets), so a renamed switch can't leave one side behind.
# Flagged: any of the enum's own raw values, and any string with a switch-like prefix (a new switch not yet in the enum).
LAUNCH_ARGUMENT_HOME = ("RecipeFinder/Utilities/Helpers/LaunchArgument.swift",
                        "RecipeFinderTests/Utilities/Helpers/LaunchArgumentTests.swift")
LAUNCH_ARGUMENT_PREFIX = re.compile(r'"-(?:ui|seed|show|force|fake|import)-(?:[a-z]|\\\()')


def launch_argument_values():
    """The `case x = "-…"` raw values in LaunchArgument.swift."""
    with open(os.path.join(ROOT, LAUNCH_ARGUMENT_HOME[0]), encoding="utf-8") as f:
        return set(re.findall(r'^\s*case \w+ = "(-[^"]+)"', f.read(), re.M))


def launch_argument_problems(path, text, values=frozenset()):
    """One problem per line that types a launch switch as a string outside LaunchArgument(Tests).swift."""
    if path in LAUNCH_ARGUMENT_HOME:
        return []
    exact = re.compile("|".join(re.escape(f'"{v}"') for v in sorted(values))) if values else None
    return [f"{path}:{n}: launch switch typed as a string — use LaunchArgument (.list / .isPassed)"
            for n, line in enumerate(text.splitlines(), 1)
            if LAUNCH_ARGUMENT_PREFIX.search(line) or (exact and exact.search(line))]


# Xcode can give up on the type of a long list of mixed rows inside `@Test(arguments:)` ("unable to type-check this
# expression in reasonable time"), which Linux Swift builds (AGENT_LESSONS 83). It gave up on 11 rows of 5 parts with
# numbers, on 17 rows of 4 and on 15 rows of 2 holding lists; other tables as long do build, so this errs on the safe side.
MIXED_ROWS, MIXED_PARTS, LIST_ROWS = 10, 4, 15


def split_top_level(code):
    """`code` split at the commas outside any bracket, blank pieces dropped."""
    pieces, depth, start = [], 0, 0
    for i, c in enumerate(code):
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == "," and depth == 0:
            pieces.append(code[start:i])
            start = i + 1
    return [piece.strip() for piece in pieces + [code[start:]] if piece.strip()]


def closing_bracket(code, opening):
    """The index of the bracket that closes the one at `opening`, or None."""
    depth = 0
    for i in range(opening, len(code)):
        if code[i] in "([{":
            depth += 1
        elif code[i] in ")]}":
            depth -= 1
            if depth == 0:
                return i
    return None


def untyped_table_problems(path, text):
    """One problem per long, mixed `@Test(arguments: [` list with no type, in the unit tests."""
    if not path.startswith("RecipeFinderTests/"):
        return []
    problems = []
    code = "\n".join(line for _, line in code_lines(text))
    for test in re.finditer(r"@Test\(", code):
        end = closing_bracket(code, test.end() - 1)
        arguments = [re.sub(r"^arguments:\s*", "", a) for a in split_top_level(code[test.end():end])] if end else []
        zipped = [part for a in arguments if a.startswith("zip(") for part in split_top_level(a[4:-1])]
        for argument in arguments + zipped:
            if not argument.startswith("[") or closing_bracket(argument, 0) != len(argument) - 1:
                continue  # a name, or a list followed by its type
            rows = [[re.sub(r"^\w+:\s*", "", part) for part in split_top_level(row[1:-1])]
                    for row in split_top_level(argument[1:-1]) if row.startswith("(")]
            numbers = any(re.match(r"-?\.?\d", part) for row in rows for part in row)
            lists = any(part.startswith("[") for row in rows for part in row)
            parts = max(map(len, rows), default=0)
            if (len(rows) >= MIXED_ROWS and parts >= MIXED_PARTS and numbers) or (len(rows) >= LIST_ROWS and lists):
                line = code.count("\n", 0, test.start()) + 1
                problems.append(f"{path}:{line} untyped-test-table — {len(rows)} rows of {parts} parts with no type, which "
                                "Xcode can give up on: end the list with `] as [(String, Double, …)]`, or move it to a "
                                "typed `private static let` (AGENT_LESSONS 83)")
    return problems


def allowlist_problems(allowed, counts):
    """Allowlist lines whose count is now too high (the baseline only shrinks) or that excuse nothing."""
    problems = []
    for (path, trap), limit in sorted(allowed.items()):
        found = counts.get((path, trap), 0)
        if found == 0:
            problems.append(f"source-traps-allowlist excuses {path} ({trap}), which no longer has one — drop the line")
        elif found < limit:
            problems.append(f"source-traps-allowlist excuses ×{limit} in {path} ({trap}), which now has ×{found} — "
                            f"lower the count to ×{found}")
    return problems


def load_allowlist(text, ids):
    """{(path, trap): count} from `<path> <trap> ×<count> — <reason>` lines; anything else is an error."""
    allowed, errors = {}, []
    for number, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 3)
        count = re.fullmatch(r"×([1-9]\d*)", parts[2]) if len(parts) > 2 else None
        if len(parts) < 4 or parts[1] not in ids or not count or not parts[3].lstrip("—- ").strip():
            errors.append(f"source-traps-allowlist:{number} needs `<path> <{'|'.join(sorted(ids))}> ×<count> — <reason>`")
            continue
        allowed[(parts[0], parts[1])] = int(count.group(1))
    return allowed, errors


def sources_phases(pbxproj):
    """{phase id: set of file names in that Sources build phase}."""
    start = pbxproj.find("/* Begin PBXSourcesBuildPhase section */")
    end = pbxproj.find("/* End PBXSourcesBuildPhase section */")
    section = pbxproj[start:end] if start >= 0 and end > start else ""
    return {m.group(1): set(re.findall(r"/\* (.+?) in Sources \*/", m.group(2)))
            for m in re.finditer(r"(\w{24}) /\* Sources \*/ = \{(.*?)\n\t\t\};", section, re.S)}


def target_phases(pbxproj):
    """{target name: Sources phase id} for each PBXNativeTarget."""
    found = {}
    for m in re.finditer(r'isa = PBXNativeTarget;.*?buildPhases = \((.*?)\);.*?\bname = "?([^";\n]+)"?;', pbxproj, re.S):
        phase = re.search(r"(\w{24}) /\* Sources \*/", m.group(1))
        if phase:
            found[m.group(2)] = phase.group(1)
    return found


def pbxproj_problems(pbxproj, swift_paths, targets):
    """Unregistered Swift files per target folder, and Sources entries with no such file in the repo."""
    phases = sources_phases(pbxproj)
    names_in_repo = {os.path.basename(p) for p in swift_paths}
    problems = []
    for target, phase_id in targets.items():
        if phase_id not in phases:
            problems.append(f"{target}: no Sources phase {phase_id} in project.pbxproj")
            continue
        registered = phases[phase_id]
        for path in swift_paths:
            if path.startswith(target + "/") and os.path.basename(path) not in registered:
                problems.append(f"{path} is not in the {target} target's Sources — register it in project.pbxproj")
        for name in sorted(registered):
            if name.endswith(".swift") and name not in names_in_repo:
                problems.append(f"{target} Sources lists {name}, but there's no such file — remove its entries")
    return problems


# Tracked files, plus new ones not yet added (so a local run before `git add` sees an unregistered file).
LIST_COMMANDS = (["git", "ls-files", "-z", "*.swift"],
                 ["git", "ls-files", "-z", "--others", "--exclude-standard", "*.swift"])


def tracked_swift_files():
    paths = set()
    for command in LIST_COMMANDS:
        out = subprocess.run(command, cwd=ROOT, capture_output=True, check=True).stdout
        paths.update(p for p in out.decode("utf-8").split("\0") if p)
    return sorted(paths)


def main():
    traps = load_traps()
    with open(ALLOWLIST, encoding="utf-8") as f:
        allowed, errors = load_allowlist(f.read(), {t["id"] for t in traps})
    swift = tracked_swift_files()
    with open(PBXPROJ, encoding="utf-8") as f:
        pbxproj = f.read()
    targets = target_phases(pbxproj)
    missing = [t for t in NATIVE_TARGETS if t not in targets]
    if missing:
        errors.append(f"project.pbxproj has no Sources phase for {missing} — update NATIVE_TARGETS")
    errors.extend(pbxproj_problems(pbxproj, swift, {t: targets[t] for t in NATIVE_TARGETS if t in targets}))
    scanned = [p for p in swift if p.startswith(("RecipeFinder/", "RecipeFinderTests/", "RecipeFinderUITests/",
                                                 "RecipeShareExtension/"))]
    if len(scanned) < 300:
        errors.append(f"scanned {len(scanned)} Swift files — expected the app and its tests")
    counts = {}
    switches = launch_argument_values()
    if len(switches) < 10:
        errors.append(f"read {len(switches)} switches from {LAUNCH_ARGUMENT_HOME[0]} — expected the enum's cases")
    for rel in scanned:
        with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
            text = f.read()
            errors.extend(trap_problems(rel, text, traps, allowed, counts))
            errors.extend(launch_argument_problems(rel, text, switches))
            errors.extend(untyped_table_problems(rel, text))
    errors.extend(allowlist_problems(allowed, counts))
    for e in errors:
        print(f"::error::{e}" if os.environ.get("GITHUB_ACTIONS") else e)
    print(f"source traps: {len(scanned)} files scanned, {len(traps)} traps, {len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
