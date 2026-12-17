#!/usr/bin/env python3
"""Every workflow step that pipes a command into `tee` sets pipefail, so the command's failure fails the step.

GitHub's default `bash -e {0}` shell has no pipefail: `python3 x.py | tee log` exits with tee's status, so a failed
command ends green (testflight-capabilities-check.yml, challenger 2026-12-16). A step passes when its script contains
`set -o pipefail` (also inside a `bash -c '…'`) or its `shell:` names pipefail or is plain `bash` (GitHub runs that as `bash -eo pipefail`).
Run from the repo root: python3 tools/workflow-pipefail-check.py   (exit 1 and one line per problem)
"""
import glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEE_PIPE = re.compile(r"(?<!\|)\|&?\s*tee\b")
PIPEFAIL = re.compile(r"set -o pipefail|^\s*shell:.*pipefail|^\s*shell:\s*bash\s*$", re.M)


def steps(text):
    """Step texts under `jobs:` — a step starts with `- ` at 6 spaces and runs to the next one or the next job."""
    out, in_jobs = [], False
    for line in text.splitlines():
        if re.match(r"^jobs:\s*(#.*)?$", line):
            in_jobs = True
            continue
        if not in_jobs:
            continue
        if re.match(r"^  [A-Za-z0-9_-]+:\s*(#.*)?$", line):
            out.append(None)
        elif re.match(r"^      - ", line):
            out.append(line + "\n")
        elif out and out[-1] is not None:
            out[-1] += line + "\n"
    return [s for s in out if s is not None]


def code_lines(step):
    return "\n".join(l for l in step.splitlines() if not l.lstrip().startswith("#"))


def problems_in(path, text):
    problems = []
    for step in steps(text):
        code = code_lines(step)
        if TEE_PIPE.search(code) and not PIPEFAIL.search(code):
            name = re.search(r"name:\s*(.+)", step)
            problems.append(f"{path}: step '{name.group(1).strip() if name else '?'}' pipes into tee without "
                            "set -o pipefail — a failed command ends green")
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
