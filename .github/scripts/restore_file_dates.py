"""Stamp each tracked file with the time main's history last changed it, so a cached Xcode build folder only
recompiles what really changed after a fresh checkout. Walks first-parent history with merge diffs (-m): a
file a merge brought in gets the merge's time, not the older branch commit's, which a cached build may
already be newer than (run 49315728193 skipped a merged UI test that way)."""
import os, subprocess, sys


def restore(repo="."):
    out = subprocess.run(["git", "log", "-m", "--first-parent", "--format=@%ct", "--name-only"],
                         cwd=repo, capture_output=True, text=True, check=True).stdout
    seen, ts = set(), None
    for line in out.splitlines():
        if line.startswith("@"):
            ts = int(line[1:])
        elif line and line not in seen:
            seen.add(line)
            path = os.path.join(repo, line)
            if os.path.isfile(path):
                os.utime(path, (ts, ts))


if __name__ == "__main__":
    restore(sys.argv[1] if len(sys.argv) > 1 else ".")
