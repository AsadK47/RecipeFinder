"""Tests for tools/churn-alarm.py. Run from the repo root: python3 -m unittest tools/test_churn_alarm.py"""
import importlib.util, io, os, subprocess, tempfile, unittest
from contextlib import redirect_stdout
from datetime import datetime, timedelta, timezone

_spec = importlib.util.spec_from_file_location(
    "churn_alarm", os.path.join(os.path.dirname(os.path.abspath(__file__)), "churn-alarm.py"))
alarm = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(alarm)

NOW = datetime(2026, 12, 18, 10, 0, tzinfo=timezone.utc)


def log(*rows):
    """rows of (days ago, subject) → `git log --format=%cI%x09%s` text."""
    return "".join(f"{(NOW - timedelta(days=d)).isoformat()}\t{s}\n" for d, s in rows)


class ScopeTests(unittest.TestCase):
    def test_fix_scope_is_read(self):
        self.assertEqual(alarm.fix_scopes("fix(plan): keep undo"), ["plan"])

    def test_scope_is_lowercased_and_breaking_bang_allowed(self):
        self.assertEqual(alarm.fix_scopes("fix(Plan)!: drop undo"), ["plan"])

    def test_two_scopes_count_each(self):
        self.assertEqual(alarm.fix_scopes("fix(plan, groceries): x"), ["plan", "groceries"])

    def test_other_types_and_unscoped_fixes_are_ignored(self):
        for s in ("feat(plan): add", "fix: no scope", "test(plan): fix flaky", "docs: fix(plan) typo", "prefix(plan): x"):
            self.assertEqual(alarm.fix_scopes(s), [], s)


class HotScopesTests(unittest.TestCase):
    def test_three_fixes_in_seven_days_is_hot(self):
        text = log((0, "fix(plan): a"), (3, "fix(plan): b"), (6.9, "fix(plan): c"), (1, "fix(groceries): d"))
        self.assertEqual(alarm.hot_scopes(alarm.parse(text), NOW), {"plan": 3})

    def test_a_fix_older_than_seven_days_does_not_count(self):
        # The 22-27 Nov fix(plan) run (AGENT_LESSONS 43) only counts while it is inside the window.
        text = log((0, "fix(plan): a"), (3, "fix(plan): b"), (7.1, "fix(plan): c"))
        self.assertEqual(alarm.hot_scopes(alarm.parse(text), NOW), {})

    def test_two_fixes_are_not_hot(self):
        self.assertEqual(alarm.hot_scopes(alarm.parse(log((0, "fix(ci): a"), (1, "fix(ci): b"))), NOW), {})

    def test_malformed_lines_are_skipped(self):
        text = "not a log line\n" + log((0, "fix(ci): a"), (1, "fix(ci): b"), (2, "fix(ci): c"))
        self.assertEqual(alarm.hot_scopes(alarm.parse(text), NOW), {"ci": 3})


class BranchGateTests(unittest.TestCase):
    MAIN = log((1, "fix(plan): a"), (2, "fix(plan): b"))

    def test_third_fix_without_a_test_fails(self):
        branch = log((0, "fix(plan): c"))
        problems = alarm.branch_problems(alarm.parse(self.MAIN), alarm.parse(branch), ["RecipeFinder/Views/Plan/X.swift"], NOW)
        self.assertEqual(len(problems), 1)
        self.assertIn("fix(plan)", problems[0])
        self.assertIn("AGENT_LESSONS 43", problems[0])

    def test_third_fix_with_a_test_passes(self):
        branch = log((0, "fix(plan): c"))
        for path in ("RecipeFinderTests/PlanTests.swift", "RecipeFinderUITests/PlanUITests.swift"):
            self.assertEqual(alarm.branch_problems(alarm.parse(self.MAIN), alarm.parse(branch),
                                                   ["RecipeFinder/Views/Plan/X.swift", path], NOW), [], path)

    def test_app_fix_with_only_a_script_test_fails(self):
        # An unrelated tools/test_*.py edit doesn't cover a Swift fix (challenger 2026-12-18).
        branch = log((0, "fix(plan): c"))
        problems = alarm.branch_problems(alarm.parse(self.MAIN), alarm.parse(branch),
                                         ["RecipeFinder/Views/Plan/X.swift", "tools/test_x.py"], NOW)
        self.assertEqual(len(problems), 1)

    def test_script_fix_with_a_script_test_passes(self):
        main = log((1, "fix(tools): a"), (2, "fix(tools): b"))
        self.assertEqual(alarm.branch_problems(alarm.parse(main), alarm.parse(log((0, "fix(tools): c"))),
                                               ["tools/x.py", "tools/test_x.py"], NOW), [])

    def test_ci_scope_only_warns(self):
        main = log((1, "fix(ci): a"), (2, "fix(ci): b"), (3, "fix(ci): c"))
        self.assertEqual(alarm.branch_problems(alarm.parse(main), alarm.parse(log((0, "fix(ci): d"))),
                                               [".github/workflows/build.yml"], NOW), [])

    def test_branch_fixes_count_towards_the_three(self):
        branch = log((0, "fix(cook): a"), (0, "fix(cook): b"), (0, "fix(cook): c"))
        self.assertEqual(len(alarm.branch_problems([], alarm.parse(branch), ["RecipeFinder/X.swift"], NOW)), 1)

    def test_branch_without_a_fix_in_a_hot_scope_passes(self):
        branch = log((0, "feat(plan): c"), (0, "fix(groceries): d"))
        self.assertEqual(alarm.branch_problems(alarm.parse(self.MAIN + log((3, "fix(plan): e"))), alarm.parse(branch),
                                               ["RecipeFinder/X.swift"], NOW), [])

    def test_hot_scope_on_main_alone_does_not_fail_a_branch(self):
        main = log((1, "fix(plan): a"), (2, "fix(plan): b"), (3, "fix(plan): c"))
        self.assertEqual(alarm.branch_problems(alarm.parse(main), [], ["RecipeFinder/X.swift"], NOW), [])


class IsTestPathTests(unittest.TestCase):
    def test_test_paths(self):
        for p in ("RecipeFinderTests/A.swift", "RecipeFinderUITests/B.swift", "tools/test_x.py", "a/b/test_y.py"):
            self.assertTrue(alarm.is_test_path(p), p)

    def test_non_test_paths(self):
        for p in ("RecipeFinder/Tests.swift", "tools/x.py", "BACKLOG.md", "tools/latest_test.py"):
            self.assertFalse(alarm.is_test_path(p), p)


class MainAgainstARepoTests(unittest.TestCase):
    """main() on a real repo: what git hands it (ranges, merges, dates) reaches the gate."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.cwd = os.getcwd()
        os.chdir(self.dir.name)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.email", "t@example.com")
        self.git("config", "user.name", "t")
        self.git("config", "commit.gpgsign", "false")
        self.commit("base", "README")

    def tearDown(self):
        os.chdir(self.cwd)
        self.dir.cleanup()

    def git(self, *args):
        return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout

    def commit(self, subject, path):
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
        with open(path, "a") as f:
            f.write(subject + "\n")
        self.git("add", path)
        self.git("commit", "-q", "-m", subject)

    def run_main(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = alarm.main(["--branch", "--base", "main"])
        return code, out.getvalue()

    def test_third_untested_fix_fails_and_counts_main_after_the_fork(self):
        self.commit("fix(plan): a", "RecipeFinder/A.swift")
        self.git("checkout", "-q", "-b", "agent/x")
        self.git("checkout", "-q", "main")
        self.commit("fix(plan): b", "RecipeFinder/B.swift")  # lands after the branch forked
        self.git("checkout", "-q", "agent/x")
        self.commit("fix(plan): c", "RecipeFinder/C.swift")
        code, out = self.run_main()
        self.assertEqual(code, 1, out)
        self.assertIn("fix(plan) makes 3 fixes", out)

    def test_lane_merged_into_main_counts(self):
        self.git("checkout", "-q", "-b", "lane")
        self.commit("fix(plan): a", "RecipeFinder/A.swift")
        self.commit("fix(plan): b", "RecipeFinder/B.swift")
        self.git("checkout", "-q", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge lane", "lane")
        self.git("checkout", "-q", "-b", "agent/y")
        self.commit("fix(plan): c", "RecipeFinder/C.swift")
        self.assertEqual(self.run_main()[0], 1)

    def test_batch_of_gated_lanes_passes(self):
        self.commit("fix(plan): a", "RecipeFinder/A.swift")
        for lane, f in (("l1", "B"), ("l2", "C")):
            self.git("checkout", "-q", "-b", lane, "main")
            self.commit(f"fix(plan): {f}", f"RecipeFinder/{f}.swift")
        self.git("checkout", "-q", "-b", "agent/batch", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge l1", "l1")
        self.git("merge", "-q", "--no-ff", "-m", "merge l2", "l2")
        self.assertEqual(self.run_main()[0], 0)

    def test_fix_with_a_swift_test_passes(self):
        self.commit("fix(plan): a", "RecipeFinder/A.swift")
        self.commit("fix(plan): b", "RecipeFinder/B.swift")
        self.git("checkout", "-q", "-b", "agent/z")
        self.commit("test(plan): cases", "RecipeFinderTests/Plan Cases é.swift")
        self.commit("fix(plan): c", "RecipeFinder/C.swift")
        self.assertEqual(self.run_main()[0], 0)


if __name__ == "__main__":
    unittest.main()
