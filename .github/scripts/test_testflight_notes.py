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
            "fix(lint): swiftlint warnings",
            "feat(website): new hero",
            "fix(scripts): x", "fix(deps): x", "fix(docs): x", "fix(debug): x", "fix(release): x", "fix(readme): x",
        ]
        self.assertEqual(notes(subjects), EMPTY)

    def test_mixed_scope_keeps_app_part(self):
        self.assertEqual(
            notes(["fix(debug,import): frost import tiles in dark mode"]), "• Fixed: Frost import tiles in dark mode"
        )

    def test_subject_mentioning_tests_is_dropped_whole(self):
        # Cutting the test clause garbled real subjects ("Sharpen, darken", "Show salt"; reviewer 2026-12-13).
        subjects = [
            "fix(profile): rename the cookbook card in the screenshot test",
            "fix(cooking): run checklist line tests on the main actor",
            "fix(theme): accent text follows Increase Contrast on every accent fill and AX picker test scrolls",
            "fix(me): sharpen, darken and test the shared cookbook card",
            "fix(import): widen private address ranges and test the redirect wiring",
            "fix(debug,import): gate dev test-account to UI testing; frost import tiles in dark mode",
            "feat(sharing): add RecipeFileExporterTests — 12 checks covering round-trip",
            "fix(ui): stop UI-tests flaking",
            "fix(import): Test Kitchen pages parse",
            "fix(badges): hold the reveal open during the screenshot run",
            "fix(discover): split DiscoveryPool expressions for the Xcode 27 type checker",
            "fix(sync): isolate iCloud rules to the main actor",
        ]
        self.assertEqual(notes(subjects), EMPTY)

    def test_words_containing_test_are_kept(self):
        self.assertEqual(notes(["fix(recipes): show the latest and fastest picks, Contest cake"]),
                         "• Fixed: Show the latest and fastest picks, Contest cake")

    def test_empty_scope_is_an_app_change(self):
        self.assertEqual(notes(["fix(): keep timers", "fix(,): keep rows"]), "• Fixed: Keep timers\n• Fixed: Keep rows")

    def test_empty_input_says_nothing_new(self):
        self.assertEqual(notes([]), EMPTY)
        self.assertEqual(notes(["", "   "]), EMPTY)


if __name__ == "__main__":
    unittest.main()
