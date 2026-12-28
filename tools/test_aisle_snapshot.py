"""Tests for tools/aisle-snapshot.py: what it copies, and how it reads the test run. No Swift needed."""
import contextlib, importlib.util, io, os, subprocess, sys, tempfile, unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("aisle_snapshot", HERE / "aisle-snapshot.py")
snapshot = importlib.util.module_from_spec(spec)
spec.loader.exec_module(snapshot)

SUITES = "".join(f"✔ Suite {shown} passed after 1.2 seconds.\n" for shown in snapshot.LIST_SUITES.values())
PASSED = SUITES + '✔ Test "every bundled ingredient lands in the committed aisle" passed after 1.2 seconds.\n'
FAILED = ('✘ Test "A collection keeps a clause" recorded an issue with 1 argument name → "Butter" at '
          "ShoppingListEditsTests.swift:391:9: Expectation failed: names == [name]")
MOVED = SUITES + """✘ Test "every bundled ingredient lands in the committed aisle" recorded an issue at Bundled.swift:141:25: Issue recorded
↳ 1 bundled ingredient line(s) changed aisle
AISLE-SNAPSHOT-BEGIN
- zest\tZest\tOther\tOther
+ zest\tZest\tProduce\tProduce
AISLE-SNAPSHOT-END
"""


class Files(unittest.TestCase):
    def test_every_file_it_copies_is_in_the_repo(self):
        missing = [f for f in [*snapshot.APP_FILES, *snapshot.TEST_FILES] if not (snapshot.ROOT / f).is_file()]
        self.assertEqual(missing, [], "moved or renamed: update the lists in tools/aisle-snapshot.py")

    def test_the_list_suites_are_the_ones_it_copies(self):
        self.assertEqual(list(snapshot.LIST_SUITES), ["WeekGroceryPlanTests", "ShoppingListEditsTests",
                                                      "ShoppingListFromRecipeTests", "RecipeShoppingListTests"])

    def test_a_suite_is_looked_for_under_the_name_its_run_prints(self):
        self.assertEqual(snapshot.LIST_SUITES["WeekGroceryPlanTests"], '"WeekGroceryPlan"')
        self.assertEqual(snapshot.LIST_SUITES["RecipeShoppingListTests"], "RecipeShoppingListTests")
        for source, shown in {
            '@Suite("Week plan")\nstruct PlanTests {': '"Week plan"',
            '@MainActor\n@Suite("Week plan", .serialized)\n@MainActor\nfinal class PlanTests {': '"Week plan"',
            '@Suite("Other")\nstruct OtherTests {}\n\nstruct PlanTests {': "PlanTests",
            '@Suite(.serialized)\nstruct PlanTests {': "PlanTests",
        }.items():
            self.assertEqual(snapshot.shown_name("PlanTests", source), shown, source)

    def test_no_two_app_files_share_a_name(self):
        names = [Path(f).name for f in snapshot.APP_FILES] + ["Stubs.swift"]
        self.assertEqual(len(names), len(set(names)))


class LayOut(unittest.TestCase):
    def test_copies_the_app_and_leaves_unchanged_files_alone(self):
        with tempfile.TemporaryDirectory() as folder:
            package = Path(folder)
            snapshot.lay_out(package)
            copied = package / "Sources/RecipeFinder/CategoryClassifier.swift"
            self.assertEqual(copied.read_bytes(),
                             (snapshot.ROOT / "RecipeFinder/Utilities/Recipe/CategoryClassifier.swift").read_bytes())
            self.assertFalse(copied.is_symlink())
            os.utime(copied, (1, 1))
            snapshot.lay_out(package)
            self.assertEqual(copied.stat().st_mtime, 1, "an unchanged file must keep its build")

    def test_resets_a_rewritten_snapshot_and_drops_a_file_no_longer_listed(self):
        with tempfile.TemporaryDirectory() as folder:
            package = Path(folder)
            snapshot.lay_out(package)
            (package / snapshot.TSV).write_text("rewritten by the last run")
            stale = package / "Sources/RecipeFinder/Gone.swift"
            stale.write_text("struct Gone {}")
            snapshot.lay_out(package)
            self.assertEqual((package / snapshot.TSV).read_bytes(), (snapshot.ROOT / snapshot.TSV).read_bytes())
            self.assertFalse(stale.exists())


class Verdict(unittest.TestCase):
    def test_passes_when_the_snapshot_test_passed(self):
        self.assertEqual(snapshot.verdict(0, PASSED), ("same", []))

    def test_fails_when_the_snapshot_test_never_ran(self):
        self.assertEqual(snapshot.verdict(0, "✔ Test run with 0 tests passed.\n")[0], "broken")

    def test_shows_the_moved_lines(self):
        self.assertEqual(snapshot.verdict(1, MOVED),
                         ("moved", ["- zest\tZest\tOther\tOther", "+ zest\tZest\tProduce\tProduce"]))

    def test_a_move_beside_another_issue_is_broken(self):
        small = '✘ Test "every bundled ingredient lands in the committed aisle" recorded an issue at Bundled.swift:117:9: Expectation failed: (fresh.count → 80) > 1_000'
        self.assertEqual(snapshot.verdict(1, small + "\n" + MOVED)[0], "broken")
        self.assertIn(small, snapshot.verdict(1, small + "\n" + MOVED)[1])

    def test_names_a_failed_case_of_a_list_suite(self):
        self.assertEqual(snapshot.verdict(1, PASSED + FAILED + "\n"), ("broken", [FAILED]))

    def test_a_move_beside_a_failed_list_test_shows_both_and_is_not_accepted(self):
        self.assertEqual(snapshot.verdict(1, FAILED + "\n" + MOVED),
                         ("broken", [FAILED, MOVED.removeprefix(SUITES).splitlines()[0],
                                     "- zest\tZest\tOther\tOther", "+ zest\tZest\tProduce\tProduce"]))

    def test_fails_when_a_list_suite_never_ran(self):
        for name, shown in snapshot.LIST_SUITES.items():
            self.assertEqual(snapshot.verdict(0, PASSED.replace(f"Suite {shown} ", "Suite Other "))[0], "broken", name)

    def test_a_thrown_error_doesnt_hide_the_other_failures(self):
        thrown = '✘ Test "One" recorded an issue at A.swift:1:2: Caught error: Boom()'
        passing = '◇ Passing 1 argument line → "error: none" to "Two"'
        self.assertEqual(snapshot.verdict(1, "\n".join([passing, thrown, FAILED])), ("broken", [thrown, FAILED]))

    def test_a_move_beside_a_crash_or_a_suite_that_never_ran_is_broken(self):
        crash = "A.swift:86: Fatal error: Index out of range"
        result, lines = snapshot.verdict(1, MOVED + crash + "\n")
        self.assertEqual((result, crash in lines), ("broken", True))
        self.assertEqual(snapshot.verdict(1, MOVED.removeprefix(SUITES))[0], "broken")

    def test_a_build_error_is_shown_once_each(self):
        error = "A.swift:1:2: error: cannot find 'Foo' in scope\n"
        self.assertEqual(snapshot.verdict(1, error * 3 + "Compiling\n"), ("broken", [error.strip()]))

    def test_another_failure_with_the_snapshot_unmoved_is_broken(self):
        self.assertEqual(snapshot.verdict(1, PASSED)[0], "broken")


class ExitCode(unittest.TestCase):
    """1 means lines moved, so a crash (Python's own exit code is 1 too) has to be 2."""

    def run_main(self, folder, **patches):
        with contextlib.ExitStack() as stack:
            errors = stack.enter_context(contextlib.redirect_stderr(io.StringIO()))
            for name, value in {"CACHE": Path(folder), **patches}.items():
                stack.enter_context(mock.patch.object(snapshot, name, value))
            stack.enter_context(mock.patch.object(sys, "platform", "linux"))
            stack.enter_context(mock.patch.object(sys, "argv", ["aisle-snapshot.py"]))
            return snapshot.main(), errors.getvalue()

    def test_a_listed_file_that_moved_is_named(self):
        with tempfile.TemporaryDirectory() as folder:
            code, errors = self.run_main(folder, APP_FILES=["RecipeFinder/Gone.swift"], find_swift=lambda: "swift")
        self.assertEqual(code, 2)
        self.assertIn("RecipeFinder/Gone.swift", errors)

    def test_a_download_with_another_checksum_is_not_unpacked(self):
        with tempfile.TemporaryDirectory() as folder:
            archive = Path(folder) / "swift.tar.gz"
            archive.write_bytes(b"not Swift")
            with mock.patch.dict(os.environ, {"SWIFT": ""}), mock.patch("shutil.which", return_value=None):
                code, errors = self.run_main(folder, SWIFT_URL=archive.as_uri())
            self.assertEqual(code, 2)
            self.assertIn("SHA-256", errors)
            self.assertEqual([f.name for f in Path(folder).iterdir()], ["swift.tar.gz"])


class Runs(unittest.TestCase):
    """`main` against a made-up repo and a made-up `swift test`, which rewrites its own snapshot as the suite does."""

    def run_main(self, *arguments, code, output, edited=False):
        with tempfile.TemporaryDirectory() as folder, contextlib.ExitStack() as stack:
            repo, cache = Path(folder) / "repo", Path(folder) / "cache"
            tsv = repo / snapshot.TSV
            tsv.parent.mkdir(parents=True)
            tsv.write_text("committed")
            for command in (["init", "-q"], ["add", "."], ["-c", "user.name=t", "-c", "user.email=t@example.com",
                                                          "-c", "commit.gpgsign=false", "commit", "-qm", "t"]):
                subprocess.run(["git", *command], cwd=repo, check=True)
            if edited:
                tsv.write_text("edited")
            real_run = subprocess.run

            def run(command, **options):
                if command != ["swift", "test"]:
                    return real_run(command, **options)
                self.assertEqual(options["cwd"].parent, cache)
                (options["cwd"] / snapshot.TSV).write_text("fresh")
                return subprocess.CompletedProcess(command, code, stdout=output)

            for name, value in {"ROOT": repo, "CACHE": cache, "APP_FILES": [], "TEST_FILES": [snapshot.TSV],
                                "find_swift": lambda: "swift"}.items():
                stack.enter_context(mock.patch.object(snapshot, name, value))
            stack.enter_context(mock.patch.object(sys, "platform", "linux"))
            stack.enter_context(mock.patch.object(sys, "argv", ["aisle-snapshot.py", *arguments]))
            stack.enter_context(mock.patch.object(subprocess, "run", run))
            shown = stack.enter_context(contextlib.redirect_stdout(io.StringIO()))
            stack.enter_context(contextlib.redirect_stderr(shown))
            return snapshot.main(), shown.getvalue(), tsv.read_text()

    def test_nothing_moved(self):
        code, shown, tsv = self.run_main("--accept", code=0, output=PASSED)
        self.assertEqual((code, tsv), (0, "committed"))
        self.assertNotIn("isn't committed", shown)

    def test_nothing_moved_against_a_snapshot_still_to_commit(self):
        code, shown, _ = self.run_main(code=0, output=PASSED, edited=True)
        self.assertEqual(code, 0)
        self.assertIn("isn't committed", shown)

    def test_a_move_is_shown_and_the_snapshot_left_alone(self):
        code, shown, tsv = self.run_main(code=1, output=MOVED)
        self.assertEqual((code, tsv), (1, "committed"))
        self.assertIn("+ zest", shown)

    def test_accept_writes_the_move(self):
        code, _, tsv = self.run_main("--accept", code=1, output=MOVED)
        self.assertEqual((code, tsv), (1, "fresh"))

    def test_accept_writes_nothing_when_the_run_is_broken(self):
        code, _, tsv = self.run_main("--accept", code=1, output="A.swift:1:2: error: no\n")
        self.assertEqual((code, tsv), (2, "committed"))


if __name__ == "__main__":
    unittest.main()
