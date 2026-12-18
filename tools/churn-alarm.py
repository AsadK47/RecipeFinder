#!/usr/bin/env python3
"""Churn alarm (Kaizen c, AGENT_LESSONS 43): three `fix(<scope>)` commits in 7 days mean the spec is wrong.

Prints the scopes with 3+ `fix(<scope>)` commits on main in the last 7 days as one `::warning::`. With `--branch`,
it also fails (exit 1) when the commits this branch adds on top of main make a scope reach 3 with a `fix(<scope>)`
of their own while the branch touches no test file — write the cases table and tests first, then fix.
Run from the repo root: python3 tools/churn-alarm.py [--branch] [--base origin/main]
"""
import argparse, re, subprocess, sys
from collections import Counter
from datetime import datetime, timedelta, timezone

WINDOW = timedelta(days=7)
LIMIT = 3
FIX = re.compile(r"^fix\(([^)]+)\)!?:")
LOG_FORMAT = "--format=%cI%x09%s"


def fix_scope(subject):
    m = FIX.match(subject)
    return m.group(1).strip().lower() if m else None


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
    return Counter(s for when, subj in commits if now - when <= WINDOW and (s := fix_scope(subj)))


def hot_scopes(commits, now):
    return {s: n for s, n in counts(commits, now).items() if n >= LIMIT}


def is_test_path(path):
    name = path.rsplit("/", 1)[-1]
    return path.startswith(("RecipeFinderTests/", "RecipeFinderUITests/")) or (name.startswith("test_") and name.endswith(".py"))


def branch_problems(main_commits, branch_commits, changed_paths, now):
    if any(is_test_path(p) for p in changed_paths):
        return []
    total = counts(main_commits, now) + counts(branch_commits, now)
    mine = {fix_scope(s) for _, s in branch_commits} - {None}
    return [f"fix({s}) makes {total[s]} fixes in that scope in 7 days and this branch changes no test — write the "
            "cases table and tests first, then fix (AGENT_LESSONS 43)" for s in sorted(mine) if total[s] >= LIMIT]


def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--branch", action="store_true", help="also gate this branch's own fix commits")
    ap.add_argument("--base", default="origin/main")
    args = ap.parse_args(argv)
    now = datetime.now(timezone.utc)
    try:
        base = git("merge-base", args.base, "HEAD").strip() if args.branch else args.base
    except subprocess.CalledProcessError:
        # A shallow fetch that stops before the fork point: nothing to compare, so say so rather than guess.
        print(f"::warning::churn alarm skipped: no merge base with {args.base} in the fetched history")
        return 0
    main_commits = parse(git("log", "--first-parent", "--since=8 days ago", LOG_FORMAT, base))
    hot = hot_scopes(main_commits, now)
    if hot:
        listed = ", ".join(f"fix({s})×{n}" for s, n in sorted(hot.items(), key=lambda kv: (-kv[1], kv[0])))
        print(f"::warning::churn alarm, main in 7 days: {listed} — the next fix in one of these starts with a cases "
              "table and tests (AGENT_LESSONS 43)")
    if not args.branch:
        return 0
    branch_commits = parse(git("log", LOG_FORMAT, f"{base}..HEAD"))
    changed = git("diff", "--name-only", f"{base}..HEAD").split()
    problems = branch_problems(main_commits, branch_commits, changed, now)
    for p in problems:
        print(f"::error::{p}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
