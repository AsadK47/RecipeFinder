#!/usr/bin/env python3
"""Turn commit subjects into tester-friendly "What to Test" lines: user-facing feat/fix commits only.

Public testers read these, so commits about CI, tests, build warnings or the repo's own tools are left out, and so
is any subject that mentions tests: cutting a test clause out of a sentence garbles it ("sharpen, darken and test the
card"), and a missing line reads better than a broken one.

Reads subjects on stdin (one per line, newest first), writes the notes to stdout.
"""
import re
import sys

PATTERN = re.compile(r"^(feat|fix)(?:\(([^)]*)\))?!?:\s*(.+)$")
# Scopes that never change what a tester sees. A subject with several scopes stays if any is an app scope.
INTERNAL_SCOPES = {"ci", "build", "test", "tests", "ui-tests", "tools", "feedback", "debug", "scripts", "deps", "docs",
                   "lint", "release", "website", "readme"}
# Wording about tests or the toolchain: "test", "tests", "testing", "test-account", "UI-tests",
# "RecipeFileExporterTests", "screenshot run", "Xcode 27 type checker", "main actor"; not "latest" or "fastest".
TEST_WORD = re.compile(r"\b[Tt]est|[a-z]Tests?\b|\bTEST|\b[Ss]creenshot|\bXcode\b|type checker|main[ -]actor|MainActor")
EMPTY = "Behind-the-scenes improvements — nothing new to test."


def is_internal(scope):
    if scope is None:
        return False
    scopes = {s.strip().lower() for s in scope.split(",") if s.strip()}
    return bool(scopes) and scopes <= INTERNAL_SCOPES


def notes(subjects):
    lines = []
    for subject in subjects:
        match = PATTERN.match(subject.strip())
        if not match or is_internal(match.group(2)) or TEST_WORD.search(match.group(3)):
            continue
        text = match.group(3).strip()
        kind = "New" if match.group(1) == "feat" else "Fixed"
        lines.append(f"• {kind}: {text[:1].upper()}{text[1:]}")
    return "\n".join(lines) if lines else EMPTY


if __name__ == "__main__":
    print(notes(sys.stdin.read().splitlines()))
