#!/usr/bin/env python3
"""Turn commit subjects into tester-friendly "What to Test" lines: user-facing feat/fix commits only.

Public testers read these, so commits about CI, tests, build warnings or the repo's own tools are left out, and a
clause about tests ("… and AX picker test scrolls") is cut from an app change.

Reads subjects on stdin (one per line, newest first), writes the notes to stdout.
"""
import re
import sys

PATTERN = re.compile(r"^(feat|fix)(?:\(([^)]*)\))?!?:\s*(.+)$")
# Scopes that never change what a tester sees. A subject with several scopes stays if any is an app scope.
INTERNAL_SCOPES = {"ci", "build", "test", "tests", "ui-tests", "tools", "feedback", "debug", "scripts", "deps", "docs"}
TEST_WORD = re.compile(r"\btests?\b", re.IGNORECASE)
CLAUSE_SEPARATOR = re.compile(r"(, | and )")
EMPTY = "Behind-the-scenes improvements — nothing new to test."


def is_internal(scope):
    if scope is None:
        return False
    scopes = {s.strip().lower() for s in scope.split(",") if s.strip()}
    return bool(scopes) and scopes <= INTERNAL_SCOPES


def without_test_clauses(text):
    """Drops the ", "/" and "-separated clauses that mention a test; a one-word clause stays with the one before it."""
    pieces = CLAUSE_SEPARATOR.split(text)
    clauses = [["", pieces[0]]]  # [separator before it, clause]
    for separator, clause in zip(pieces[1::2], pieces[2::2]):
        if len(clause.split()) < 2:
            clauses[-1][1] += separator + clause
        else:
            clauses.append([separator, clause])
    kept = [c for c in clauses if not TEST_WORD.search(c[1])]
    if not kept:
        return ""
    return kept[0][1] + "".join(separator + clause for separator, clause in kept[1:])


def notes(subjects):
    lines = []
    for subject in subjects:
        match = PATTERN.match(subject.strip())
        if not match or is_internal(match.group(2)):
            continue
        text = without_test_clauses(match.group(3).strip()).strip()
        if text:
            kind = "New" if match.group(1) == "feat" else "Fixed"
            lines.append(f"• {kind}: {text[:1].upper()}{text[1:]}")
    return "\n".join(lines) if lines else EMPTY


if __name__ == "__main__":
    print(notes(sys.stdin.read().splitlines()))
