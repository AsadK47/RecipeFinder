#!/usr/bin/env python3
"""Runs the grocery list's suites on Linux, so a changed buy name, aisle or list rule shows before the push (AGENT_LESSONS 100, 110, 118).

They are BundledAisleSnapshotTests and LIST_SUITES below.
Copies the app's grocery files, the suites, the seed and the committed snapshot into a Swift package kept in
~/.cache/recipefinder, with stand-ins (tools/aisle-snapshot/) for what Linux lacks, and runs `swift test` there.
Exit 0: every suite passed. Exit 1: only the snapshot moved, its lines are printed. Exit 2: a suite didn't build, or another test failed.
Swift: $SWIFT, else `swift` on the PATH, else 6.0.3 is downloaded once (784 MB) to ~/.cache/recipefinder.
CI still decides. On a Mac, run the suites in Xcode instead.
Run from anywhere: python3 tools/aisle-snapshot.py [--accept]   (--accept writes the moved lines to the repo's snapshot)
"""
import argparse, hashlib, os, re, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "tools" / "aisle-snapshot"
CACHE = Path.home() / ".cache" / "recipefinder"

SWIFT_NAME = "swift-6.0.3-RELEASE"
SWIFT_URL = f"https://download.swift.org/swift-6.0.3-release/ubuntu2404/{SWIFT_NAME}/{SWIFT_NAME}-ubuntu24.04.tar.gz"
SWIFT_SHA256 = "33e923609f6d89ee455af0a017ae4941ce16878c4940882cbf6a1656de294e8b"

TSV = "RecipeFinderTests/Fixtures/AisleCorpus/bundled-aisles.tsv"
# A build error naming a type that isn't found: add the file that declares it here.
APP_FILES = [f"RecipeFinder/{name}.swift" for name in (
    "Models/DietaryInfo/DietaryInfo",
    "Models/KitchenInventory/KitchenInventoryModel",
    "Models/KitchenInventory/KitchenItem",
    "Models/KitchenInventory/SetUseBy",
    "Models/KitchenInventory/ShelfLife",
    "Models/KitchenInventory/UseByDate",
    "Models/MealPlanning/MealPlanModel",
    "Models/MealPlanning/WeekGroceryPlan",
    "Models/MealPlanning/WeekShoppingSummary",
    "Models/Recipe/Ingredient",
    "Models/Recipe/IngredientDescriptors",
    "Models/Recipe/IngredientNameFormatter",
    "Models/Recipe/RecipeDietaryInfo",
    "Models/Recipe/RecipeFormatters",
    "Models/ShoppingList/AisleOrder",
    "Models/ShoppingList/ShopTrip",
    "Models/ShoppingList/ShoppingListEdits",
    "Models/ShoppingList/ShoppingListModel",
    "Persistence/Managers/KitchenInventoryManager",
    "Persistence/Managers/KitchenInventoryManaging",
    "Persistence/Managers/ShoppingListManager",
    "Utilities/Data/Constants",
    "Utilities/Data/FoodsList",
    "Utilities/Helpers/AppLogger",
    "Utilities/Helpers/BackupAmountDecoding",
    "Utilities/Helpers/MemoCache",
    "Utilities/Helpers/String+Trimming",
    "Utilities/Recipe/AmountRange",
    "Utilities/Recipe/AnimalNamedFood",
    "Utilities/Recipe/CategoryClassifier",
    "Utilities/Recipe/DietaryInference",
    "Utilities/Recipe/DryStock",
    "Utilities/Recipe/EnglishPlural",
    "Utilities/Recipe/JarredPreserve",
    "Utilities/Recipe/FoodsBesideGarlic",
    "Utilities/Recipe/IngredientAutocompleteEngine",
    "Utilities/Recipe/IngredientLineParser",
    "Utilities/Recipe/IngredientNormalizer",
    "Utilities/Recipe/IngredientWordMatcher",
    "Utilities/Recipe/KindOfFood",
    "Utilities/Recipe/NoLongerDry",
    "Utilities/Recipe/PlainFoodAisle",
    "Utilities/Recipe/RecipeShoppingList",
    "Utilities/Recipe/SaltAndPepper",
    "Utilities/Recipe/SeasoningLine",
    "Utilities/Recipe/ShoppingListGrouping",
    "Utilities/Recipe/UnitConversion",
)]
# Kept at their repo paths: the suite finds the seed and the snapshot from its own #filePath.
TEST_FILES = [
    "RecipeFinderTests/Models/WeekGroceryPlanTests.swift",
    "RecipeFinderTests/Models/ShoppingListEditsTests.swift",
    "RecipeFinderTests/Persistence/ShoppingListFromRecipeTests.swift",
    "RecipeFinderTests/Utilities/Recipe/BundledAisleSnapshotTests.swift",
    "RecipeFinderTests/Utilities/Recipe/RecipeShoppingListTests.swift",
    "RecipeFinder/RecipeSeed/recipes_seed.json",
    TSV,
]


def shown_name(suite, source):
    """How `swift test` prints a suite: its quoted display name if `source` gives it one, else its type's name."""
    named = re.search(rf'@Suite\(("[^"\n]*")[^\n]*\)\s+(?:@\w+\s+)*(?:final\s+)?(?:struct|class|enum|actor)\s+{suite}\b', source)
    return named.group(1) if named else suite


def list_suites():
    """Each list suite's type, with the name its run prints. A file that has moved is reported by `lay_out`."""
    files = [ROOT / f for f in TEST_FILES if f.endswith("Tests.swift") and "Snapshot" not in f]
    return {f.stem: shown_name(f.stem, f.read_text() if f.is_file() else "") for f in files}


LIST_SUITES = list_suites()


def lay_out(package):
    """Makes `package` hold the current files and no others, writing only what changed so Swift rebuilds only that."""
    wanted = {str(f.relative_to(TEMPLATE)): f for f in TEMPLATE.rglob("*") if f.is_file()}
    wanted |= {f"Sources/RecipeFinder/{Path(f).name}": ROOT / f for f in APP_FILES}
    wanted |= {f: ROOT / f for f in TEST_FILES}
    for folder in ("Sources", "RecipeFinder", "RecipeFinderTests"):
        for old in (package / folder).rglob("*"):
            if old.is_file() and str(old.relative_to(package)) not in wanted:
                old.unlink()
    for name, source in wanted.items():
        target, content = package / name, source.read_bytes()
        if not target.is_file() or target.read_bytes() != content:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(content)


def verdict(code, output):
    """("same", []), ("moved", the moved lines) or ("broken", what failed, or the last lines when nothing is named)."""
    lines = [line.strip() for line in output.splitlines() if not line.startswith(("◇", "✔", "↳", " "))]
    issues = [line for line in lines if re.search(r" recorded an issue (at|with \d+ arguments?) ", line)]
    errors = [line for line in lines if re.search(r"\berror: ", line) and line not in issues]
    found = re.search(r"AISLE-SNAPSHOT-BEGIN\n(.*?)\n[^\n]*AISLE-SNAPSHOT-END", output, re.S)
    moved = [line[line.index(line.strip()):] for line in found.group(1).splitlines()] if found else []
    lists_passed = all(f"Suite {shown} passed after " in output for shown in LIST_SUITES.values())
    # Another issue (a seed cut short) or a crash means the new lines can't be trusted.
    if moved and len(issues) == 1 and not errors and lists_passed:
        return "moved", moved
    if code == 0 and lists_passed and '"every bundled ingredient lands in the committed aisle" passed after ' in output:
        return "same", []
    return "broken", list(dict.fromkeys(errors + issues)) + moved or output.splitlines()[-20:]


def find_swift():
    named = os.environ.get("SWIFT") or shutil.which("swift")
    if named:
        return named
    home = CACHE / SWIFT_NAME
    if not (home / "usr/bin/swift").is_file():
        install_swift(home)
    return str(home / "usr/bin/swift")


def install_swift(home):
    print(f"Downloading {SWIFT_NAME} (784 MB, once)…", flush=True)
    CACHE.mkdir(parents=True, exist_ok=True)
    archive, unpacked = CACHE / f"{SWIFT_NAME}.tar.gz", CACHE / f"{SWIFT_NAME}.partial"
    try:
        subprocess.run(["curl", "-sSfL", "--retry", "3", "-o", archive, SWIFT_URL], check=True)
        with open(archive, "rb") as file:
            found = hashlib.file_digest(file, "sha256").hexdigest()
        if found != SWIFT_SHA256:
            raise OSError(f"{SWIFT_URL} has SHA-256 {found}, not {SWIFT_SHA256}: not unpacked")
        shutil.rmtree(unpacked, ignore_errors=True)
        unpacked.mkdir()
        subprocess.run(["tar", "xzf", archive, "-C", unpacked, "--strip-components=1"], check=True)
        unpacked.rename(home)
    finally:
        archive.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--accept", action="store_true", help="write the moved lines to the repo's snapshot")
    accept = parser.parse_args().accept
    if sys.platform != "linux":
        print(f"On a Mac, run BundledAisleSnapshotTests and {', '.join(LIST_SUITES)} in Xcode.", file=sys.stderr)
        return 2
    package = CACHE / f"aisle-snapshot-{hashlib.sha256(str(ROOT).encode()).hexdigest()[:8]}"  # one per checkout
    try:
        swift = find_swift()
        lay_out(package)
        run = subprocess.run([swift, "test"], cwd=package, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    except (OSError, subprocess.CalledProcessError) as error:
        print(f"The suites didn't run: {error}", file=sys.stderr)
        return 2
    result, lines = verdict(run.returncode, run.stdout)
    if result == "same":
        print("Nothing moved: every bundled ingredient has the buy name and aisle in the snapshot, and the list suites passed.")
        if subprocess.run(["git", "diff", "--quiet", "HEAD", "--", TSV], cwd=ROOT).returncode:
            print(f"But {TSV} isn't committed: CI sees the old one until it is.")
        return 0
    print("\n".join(lines))
    if result == "broken":
        print("The suites didn't pass, see above. A type not found: add its file to APP_FILES, or a stand-in to a Stubs.swift.", file=sys.stderr)
        return 2
    if accept:
        shutil.copyfile(package / TSV, ROOT / TSV)
        print(f"Written to {TSV}: read the git diff, then commit it with the change.")
    else:
        print("Meant? Run again with --accept, then commit the snapshot with the change.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
