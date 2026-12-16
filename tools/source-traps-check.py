#!/usr/bin/env python3
"""Kaizen (a) check (docs/ENGINEERING.md): Swift traps and the pbxproj gate.

1. pbxproj gate — every tracked `*.swift` under RecipeFinder/, RecipeFinderTests/ and RecipeFinderUITests/ is in its
   target's Sources build phase (an unregistered test file never runs; an unregistered app file breaks the build),
   and no Sources entry names a Swift file that isn't in the repo (a deleted file left registered can't build).
   RecipeShareExtension/ is a synchronised folder, so Xcode registers its files itself.
2. Traps — the patterns in tools/source-traps.json (the trap list's only home), matched in code with comments and
   string literals skipped. Excuse a file in tools/source-traps-allowlist.txt as `<path> <trap> — <reason>`.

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
    """(line number, code) per line, with comments and string-literal contents removed."""
    in_block = in_multi = False
    for number, line in enumerate(text.splitlines(), 1):
        out, i, in_string = [], 0, False
        while i < len(line):
            if in_block:
                end = line.find("*/", i)
                if end < 0:
                    i = len(line)
                else:
                    in_block, i = False, end + 2
                continue
            if in_multi:
                end = line.find('"""', i)
                if end < 0:
                    i = len(line)
                else:
                    in_multi, i = False, end + 3
                continue
            c = line[i]
            if in_string:
                if c == "\\":
                    i += 2
                    continue
                if c == '"':
                    in_string = False
                    out.append('"')
                i += 1
                continue
            if line.startswith('"""', i):
                in_multi, i = True, i + 3
                out.append('""')
                continue
            if c == '"':
                in_string = True
                out.append('"')
            elif line.startswith("//", i):
                break
            elif line.startswith("/*", i):
                in_block, i = True, i + 2
                continue
            else:
                out.append(c)
            i += 1
        yield number, "".join(out)


def trap_problems(path, text, traps, allowed=frozenset(), used=None):
    """`path:line trap — message` for each trap matched in one Swift file's code."""
    found = []
    lines = list(code_lines(text))
    code = "\n".join(c for _, c in lines)
    for trap in traps:
        if not path.startswith(tuple(trap["scope"])):
            continue
        if trap["also_regex"] and not trap["also_regex"].search(code):
            continue
        for number, line in lines:
            if not trap["regex"].search(line):
                continue
            if (path, trap["id"]) in allowed:
                if used is not None:
                    used.add((path, trap["id"]))
                break
            found.append(f"{path}:{number} {trap['id']} — {trap['message']}")
    return found


def load_allowlist(text, ids):
    """{(path, trap)} from `<path> <trap> — <reason>` lines; a line without a known trap or a reason is an error."""
    allowed, errors = set(), []
    for number, line in enumerate(text.splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split(None, 2)
        if len(parts) < 3 or parts[1] not in ids or not parts[2].lstrip("—- ").strip():
            errors.append(f"source-traps-allowlist:{number} needs `<path> <{'|'.join(sorted(ids))}> — <reason>`")
            continue
        allowed.add((parts[0], parts[1]))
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
    for m in re.finditer(r"isa = PBXNativeTarget;.*?buildPhases = \((.*?)\);.*?\bname = (\w+);", pbxproj, re.S):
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


def tracked_swift_files():
    out = subprocess.run(["git", "ls-files", "-z", "*.swift"], cwd=ROOT, capture_output=True, check=True).stdout
    return sorted(p for p in out.decode("utf-8").split("\0") if p)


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
    used = set()
    for rel in scanned:
        with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
            errors.extend(trap_problems(rel, f.read(), traps, allowed, used))
    for path, trap in sorted(allowed - used):
        errors.append(f"source-traps-allowlist excuses {path} ({trap}), which no longer has one — drop the line")
    for e in errors:
        print(f"::error::{e}" if os.environ.get("GITHUB_ACTIONS") else e)
    print(f"source traps: {len(scanned)} files scanned, {len(traps)} traps, {len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
