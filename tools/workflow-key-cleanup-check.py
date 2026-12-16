#!/usr/bin/env python3
"""Every workflow step that writes an App Store Connect key (`AuthKey_*.p8`) removes it even when a command fails.

A step passes when it sets `trap 'rm -f "$KEY_PATH"' EXIT`, or when a later step in the same job runs with
`if: always()` and `rm -f "$ASC_KEY_PATH"`. An `rm` at the end of the step's script is skipped as soon as an earlier
command fails (BACKLOG Inbox, reviewer 2026-11-22).
Run from the repo root: python3 tools/workflow-key-cleanup-check.py   (exit 1 and one line per problem)
"""
import glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WRITES_KEY = re.compile(r'KEY_PATH="[^"]*AuthKey_[^"]*\.p8"')
TRAP = re.compile(r"""trap\s+'rm -f "\$KEY_PATH"'\s+EXIT""")
ALWAYS = re.compile(r"^\s*if:\s*always\(\)\s*$", re.M)
RM_ENV_KEY = re.compile(r'rm -f "\$ASC_KEY_PATH"')


def jobs_and_steps(text):
    """[[step text, …] per job] — jobs at 2-space indent under `jobs:`, steps start with `- ` at 6 spaces."""
    jobs, in_jobs = [], False
    for line in text.splitlines():
        if re.match(r"^jobs:\s*$", line):
            in_jobs = True
            continue
        if not in_jobs:
            continue
        if re.match(r"^  [A-Za-z0-9_-]+:\s*$", line):
            jobs.append([])
        elif jobs and re.match(r"^      - ", line):
            jobs[-1].append(line + "\n")
        elif jobs and jobs[-1]:
            jobs[-1][-1] += line + "\n"
    return jobs


def problems_in(path, text):
    problems = []
    for steps in jobs_and_steps(text):
        for i, step in enumerate(steps):
            if not WRITES_KEY.search(step) or TRAP.search(step):
                continue
            if any(ALWAYS.search(s) and RM_ENV_KEY.search(s) for s in steps[i + 1:]):
                continue
            name = re.search(r"name:\s*(.+)", step)
            problems.append(f"{path}: step '{name.group(1).strip() if name else '?'}' writes AuthKey_*.p8 without "
                            "trap 'rm -f \"$KEY_PATH\"' EXIT or a later `if: always()` rm -f \"$ASC_KEY_PATH\" step")
    return problems


def main():
    problems = []
    for path in sorted(glob.glob(os.path.join(ROOT, ".github", "workflows", "*.yml"))):
        with open(path, encoding="utf-8") as f:
            problems += problems_in(os.path.relpath(path, ROOT), f.read())
    for p in problems:
        print(p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
