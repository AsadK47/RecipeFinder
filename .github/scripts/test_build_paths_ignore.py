"""Build & Test runs when a script it uses changes: every `.github/scripts/<name>` that build.yml, its actions or
those scripts call is negated (`'!.github/scripts/<name>'`) in each paths-ignore list of build.yml.

Reviewer 2026-12-18: sim-labels.sh (called by boot-simulator.sh) wasn't negated, so an edit to it alone skipped
Build & Test and reached main unrun.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "build.yml"
SCRIPTS = ROOT / ".github" / "scripts"
SCRIPT_REF = re.compile(r"\.github/scripts/([A-Za-z0-9_.-]+)")


def used_scripts():
    """Script names build.yml reaches: directly, through .github/actions, and through the scripts it calls."""
    sources = [WORKFLOW, *sorted((ROOT / ".github" / "actions").glob("*/action.yml"))]
    seen = set()
    pending = [path.read_text() for path in sources]
    while pending:
        for name in SCRIPT_REF.findall(pending.pop()):
            if name in seen or name.startswith("test_"):
                continue
            seen.add(name)
            script = SCRIPTS / name
            if script.is_file():
                pending.append(script.read_text())
    return seen


def paths_ignore_lists(text):
    """Each paths-ignore block's entries, quotes and comments stripped."""
    lists = []
    for block in re.findall(r"paths-ignore:\n((?:\s+- .*\n)+)", text):
        lists.append([re.sub(r"\s+#.*$", "", line.split("- ", 1)[1]).strip().strip("'\"")
                      for line in block.splitlines()])
    return lists


class BuildPathsIgnoreTests(unittest.TestCase):
    def test_finds_the_scripts_build_uses(self):
        names = used_scripts()
        self.assertIn("boot-simulator.sh", names)   # from the prepare action
        self.assertIn("sim-labels.sh", names)        # only from boot-simulator.sh

    def test_has_push_and_pull_request_lists(self):
        self.assertEqual(len(paths_ignore_lists(WORKFLOW.read_text())), 2)

    def test_every_used_script_is_negated_in_each_list(self):
        for entries in paths_ignore_lists(WORKFLOW.read_text()):
            self.assertIn(".github/scripts/**", entries)
            for name in sorted(used_scripts()):
                with self.subTest(script=name):
                    self.assertIn(f"!.github/scripts/{name}", entries)


if __name__ == "__main__":
    unittest.main()
