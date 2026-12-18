"""Tests for tools/churn-alarm.py. Run from the repo root: python3 -m unittest tools/test_churn_alarm.py"""
import importlib.util, os, unittest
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
        self.assertEqual(alarm.fix_scope("fix(plan): keep undo"), "plan")

    def test_scope_is_lowercased_and_breaking_bang_allowed(self):
        self.assertEqual(alarm.fix_scope("fix(Plan)!: drop undo"), "plan")

    def test_other_types_and_unscoped_fixes_are_ignored(self):
        for s in ("feat(plan): add", "fix: no scope", "test(plan): fix flaky", "docs: fix(plan) typo", "prefix(plan): x"):
            self.assertIsNone(alarm.fix_scope(s), s)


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
        for path in ("RecipeFinderTests/PlanTests.swift", "RecipeFinderUITests/PlanUITests.swift",
                     ".github/scripts/test_within.py", "tools/test_churn_alarm.py"):
            self.assertEqual(alarm.branch_problems(alarm.parse(self.MAIN), alarm.parse(branch), [path], NOW), [], path)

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


if __name__ == "__main__":
    unittest.main()
