"""Tests for testflight_notes.notes: testers read only app changes. Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_testflight_notes.py'"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from testflight_notes import EMPTY, notes  # noqa: E402


class NotesTests(unittest.TestCase):
    def test_app_feat_and_fix_become_lines(self):
        self.assertEqual(
            notes(["feat(plan): fill the week for me", "fix(cook): keep both rows"]),
            "• New: Fill the week for me\n• Fixed: Keep both rows",
        )

    def test_unscoped_and_breaking_subjects_count(self):
        self.assertEqual(notes(["fix!: show the timer once"]), "• Fixed: Show the timer once")

    def test_other_types_are_dropped(self):
        self.assertEqual(notes(["docs(backlog): tick item", "refactor(plan): split view", "chore: bump"]), EMPTY)

    def test_internal_scopes_are_dropped(self):
        # Real subjects from main that reached public testers as "Fixed:" lines (reviewer 2026-11-22).
        subjects = [
            "fix(ci): read beta group builds without unsupported include",
            "fix(tests): run the Reset preferences test on the main actor",
            "fix(test): avoid nested require in HTMLFetcher cache test",
            "fix(ui-tests): annotate typeSecure @MainActor",
            "fix(build): clear iOS 27 SDK Sendable and deprecation warnings",
            "fix(tools): stop seed-history on a shallow clone",
            "fix(feedback): print the retired-id count",
            "feat(tests): slice 4 HTMLFetcher + sign-in and import UI tests",
            "fix(CI): upper-case scope",
        ]
        self.assertEqual(notes(subjects), EMPTY)

    def test_mixed_scope_keeps_app_part(self):
        self.assertEqual(
            notes(["fix(debug,import): frost import tiles in dark mode"]), "• Fixed: Frost import tiles in dark mode"
        )

    def test_test_only_subject_is_dropped(self):
        self.assertEqual(notes(["fix(profile): rename the cookbook card in the screenshot test"]), EMPTY)
        self.assertEqual(notes(["fix(cooking): run checklist line tests on the main actor"]), EMPTY)

    def test_test_clause_is_cut_from_a_mixed_subject(self):
        cases = {
            "fix(theme): accent text follows Increase Contrast on every accent fill and AX picker test scrolls":
                "• Fixed: Accent text follows Increase Contrast on every accent fill",
            "fix(settings): show Sunday Planning off while denied and wait for the refresh in its UI test":
                "• Fixed: Show Sunday Planning off while denied",
            "fix(me): test chef type saves on tap, match spoken header, drop dead profile sheet":
                "• Fixed: Match spoken header, drop dead profile sheet",
            "fix(import): widen private address ranges and test the redirect wiring":
                "• Fixed: Widen private address ranges",
            "fix(recipes): one illustration rule for lists and detail, stable art cache key, tests through app paths":
                "• Fixed: One illustration rule for lists and detail, stable art cache key",
        }
        for subject, expected in cases.items():
            with self.subTest(subject=subject):
                self.assertEqual(notes([subject]), expected)

    def test_words_containing_test_are_kept(self):
        self.assertEqual(notes(["fix(recipes): show the latest and fastest picks"]),
                         "• Fixed: Show the latest and fastest picks")

    def test_empty_input_says_nothing_new(self):
        self.assertEqual(notes([]), EMPTY)
        self.assertEqual(notes(["", "   "]), EMPTY)


if __name__ == "__main__":
    unittest.main()
