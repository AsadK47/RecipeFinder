#!/usr/bin/env python3
"""Writes RecipeFinder/RecipeSeed/legacy_seed_fingerprints.json: a fingerprint of every built-in recipe as the builds of
16 Sept to 3 Nov 2026 seeded it (owner #47), so the app can tell an untouched copy from one the cook edited.

Compiles each distinct TextRecipeParser + IngredientLineParser + seed file in that range (git history) with
tools/legacy-seed/main.swift and the app's LegacySeedText.swift. Those builds are fixed, so this never needs to run
again unless LegacySeedText changes. Needs the full git history and Swift ($SWIFTC, else `swiftc` on the PATH).
"""
import json, os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SEED = "RecipeFinder/RecipeSeed/recipes_seed.json"
FOLDER = "RecipeFinder/Utilities/Recipe"
PARSERS = [f"{FOLDER}/TextRecipeParser.swift", f"{FOLDER}/IngredientLineParser.swift"]
FIRST, LAST = "c8f95558", "147e0168"  # the seed's first commit, and the last before bundled ids (12834413)


def git(*args):
    return subprocess.run(["git", "-C", str(ROOT), *args], capture_output=True, check=True).stdout


def builds():
    """One commit per distinct set of parsers and seed, oldest first."""
    seen, found = set(), []
    for commit in git("rev-list", "--reverse", f"{FIRST}^..{LAST}").decode().split():
        blobs = tuple(git("rev-parse", f"{commit}:{path}").decode() for path in (*PARSERS, SEED))
        if blobs not in seen:
            seen.add(blobs)
            found.append(commit[:8])
    return found


def seeded(commit, folder):
    """The recipes that build would have saved."""
    work = Path(folder) / commit
    work.mkdir()
    for path in (*PARSERS, SEED):
        (work / Path(path).name).write_bytes(git("show", f"{commit}:{path}"))
    for path in (ROOT / "tools/legacy-seed/main.swift", ROOT / FOLDER / "LegacySeedText.swift"):
        shutil.copy(path, work)
    swiftc = os.environ.get("SWIFTC") or "swiftc"
    built = subprocess.run([swiftc, "-swift-version", "5", "-o", str(work / "seed"), *map(str, work.glob("*.swift"))],
                           capture_output=True, text=True)
    if built.returncode:
        sys.exit(f"{commit} doesn't build:\n{built.stdout}{built.stderr}")
    return json.loads(subprocess.run([work / "seed", work / "recipes_seed.json"], capture_output=True, check=True).stdout)


def main():
    with tempfile.TemporaryDirectory() as folder, ThreadPoolExecutor(3) as pool:
        commits = builds()
        runs = list(pool.map(lambda commit: seeded(commit, folder), commits))
    prints = sorted({recipe["fingerprint"] for run in runs for recipe in run})
    target = ROOT / "RecipeFinder/RecipeSeed/legacy_seed_fingerprints.json"
    target.write_text(json.dumps(prints, indent=0) + "\n")
    print(f"{len(commits)} builds, {sum(map(len, runs))} recipes, {len(prints)} fingerprints")
    if len(sys.argv) > 1:  # keep what each build seeded, to look at
        Path(sys.argv[1]).write_text(json.dumps(dict(zip(commits, runs)), ensure_ascii=False))


if __name__ == "__main__":
    main()
