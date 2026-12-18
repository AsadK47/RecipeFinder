#!/usr/bin/env python3
"""Churn alarm (Kaizen c, AGENT_LESSONS 43): three `fix(<scope>)` commits in 7 days mean the spec is wrong.

Prints the scopes with 3+ `fix(<scope>)` commits on main in the last 7 days as one `::warning::`. With `--branch`,
it also fails (exit 1) when a `fix(<scope>)` this branch adds brings main + branch to 3+ in that scope with no test
change — write the cases table and tests first, then fix. A fix touching app code (RecipeFinder/,
RecipeShareExtension/) needs a change under RecipeFinderTests/ or RecipeFinderUITests/; any other fix any test file.
`ci` only warns: a workflow fix is proven by its run ids (CLAUDE.md evidence rule), often with no unit test to write.
Branch commits are its own first-parent line, so `agent/batch` (merges of lanes already gated) isn't counted twice.
Run from the repo root: python3 tools/churn-alarm.py [--branch] [--base origin/main]
"""
import argparse, re, subprocess, sys
from collections import Counter
from datetime import datetime, timedelta, timezone

WINDOW = timedelta(days=7)
LIMIT = 3
WARN_ONLY = {"ci"}
FIX = re.compile(r"^fix\(([^)]+)\)!?:")
LOG_FORMAT = "--format=%cI%x09%s"
APP = ("RecipeFinder/", "RecipeShareExtension/")
SWIFT_TESTS = ("RecipeFinderTests/", "RecipeFinderUITests/")


def fix_scopes(subject):
    """`fix(plan): …` → ["plan"]; `fix(plan, groceries): …` → both; anything else → []."""
    m = FIX.match(subject)
    return [s.strip().lower() for s in m.group(1).split(",") if s.strip()] if m else []


def parse(text):
    """`%cI<TAB>%s` lines → [(datetime, subject)]; anything else is skipped."""
    out = []
    for line in text.splitlines():
        when, sep, subject = line.partition("\t")
        if not sep:
            continue
        try:
            out.append((datetime.fromisoformat(when), subject))
        except ValueError:
            continue
    return out


def counts(commits, now):
    return Counter(s for when, subj in commits if now - when <= WINDOW for s in fix_scopes(subj))


def hot_scopes(commits, now):
    return {s: n for s, n in counts(commits, now).items() if n >= LIMIT}


def is_test_path(path):
    name = path.rsplit("/", 1)[-1]
    return path.startswith(SWIFT_TESTS) or (name.startswith("test_") and name.endswith(".py"))


def has_needed_test(changed_paths):
    if any(p.startswith(APP) for p in changed_paths):
        return any(p.startswith(SWIFT_TESTS) for p in changed_paths)
    return any(is_test_path(p) for p in changed_paths)


def branch_problems(main_commits, branch_commits, changed_paths, now):
    if has_needed_test(changed_paths):
        return []
    total = counts(main_commits, now) + counts(branch_commits, now)
    mine = {s for _, subj in branch_commits for s in fix_scopes(subj)} - WARN_ONLY
    return [f"fix({s}) makes {total[s]} fixes in that scope in 7 days and this branch changes no test — write the "
            "cases table and tests first, then fix (AGENT_LESSONS 43)" for s in sorted(mine) if total[s] >= LIMIT]


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def main(argv=None, now=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--branch", action="store_true", help="also gate this branch's own fix commits")
    ap.add_argument("--base", default="origin/main")
    args = ap.parse_args(argv)
    now = now or datetime.now(timezone.utc)
    # Every commit on main, lane merges included (batch landings put fixes on a merge's second parent).
    main_commits = parse(git("log", "--no-merges", "--since=8 days ago", LOG_FORMAT, args.base))
    hot = hot_scopes(main_commits, now)
    if hot:
        listed = ", ".join(f"fix({s})×{n}" for s, n in sorted(hot.items(), key=lambda kv: (-kv[1], kv[0])))
        print(f"::warning::churn alarm, main in 7 days: {listed} — the next fix in one of these starts with a cases "
              "table and tests (AGENT_LESSONS 43)")
    if not args.branch:
        return 0
    try:
        fork = git("merge-base", args.base, "HEAD").strip()
    except subprocess.CalledProcessError:
        print(f"::warning::churn alarm skipped: no merge base with {args.base} in the fetched history")
        return 0
    branch_commits = parse(git("log", "--first-parent", "--no-merges", LOG_FORMAT, f"{args.base}..HEAD"))
    changed = [p for p in git("diff", "-z", "--name-only", f"{fork}..HEAD").split("\0") if p]
    problems = branch_problems(main_commits, branch_commits, changed, now)
    for p in problems:
        print(f"::error::{p}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
