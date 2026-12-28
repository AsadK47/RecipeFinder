"""Tests for tools/aisle-snapshot.py: what it copies, and how it reads the test run. No Swift needed."""
import contextlib, importlib.util, io, os, sys, tempfile, unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("aisle_snapshot", HERE / "aisle-snapshot.py")
snapshot = importlib.util.module_from_spec(spec)
spec.loader.exec_module(snapshot)

PASSED = '✔ Test "every bundled ingredient lands in the committed aisle" passed after 1.2 seconds.\n'
MOVED = """✘ Test "every bundled ingredient lands in the committed aisle" recorded an issue at Bundled.swift:141:25: Issue recorded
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


if __name__ == "__main__":
    unittest.main()
