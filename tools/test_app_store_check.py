"""Tests for tools/app-store-check.py. Run from the repo root: python3 -m unittest tools/test_app_store_check.py"""
import importlib.util, os, unittest

_spec = importlib.util.spec_from_file_location(
    "app_store_check", os.path.join(os.path.dirname(os.path.abspath(__file__)), "app-store-check.py"))
check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check)


def doc(**overrides):
    values = {"name": "RecipeFinder: Dinner, Sorted", "subtitle": "Save, plan, shop and cook",
              "promotional": "Plan your week.", "keywords": "meal,planner,grocery", "description": "Dinner, sorted."}
    values.update(overrides)
    return "\n".join(f"<!-- field: {k} max={check.REQUIRED[k]} -->\n```text\n{v}\n```\n" for k, v in values.items())


class AppStoreCheckTests(unittest.TestCase):
    def test_committed_listing_passes(self):
        with open(check.DOC, encoding="utf-8") as f:
            self.assertEqual(check.problems(f.read()), [])

    def test_clean_doc_passes(self):
        self.assertEqual(check.problems(doc()), [])

    def test_over_limit_fails(self):
        self.assertIn("subtitle: 31 characters, limit 30", check.problems(doc(subtitle="x" * 31)))
        self.assertIn("keywords: 101 characters, limit 100", check.problems(doc(keywords="k" * 101)))

    def test_missing_field_fails(self):
        text = doc().replace("<!-- field: promotional", "<!-- gone: promotional")
        self.assertIn("promotional: missing", check.problems(text))

    def test_wrong_declared_limit_fails(self):
        text = doc().replace("field: name max=30", "field: name max=50")
        self.assertIn("name: max=50 but App Store Connect allows 30", check.problems(text))

    def test_limiting_words_fail(self):
        self.assertTrue(any("limiting word 'only'" in p.lower() for p in check.problems(doc(description="Only recipes."))))
        self.assertTrue(any("limiting word 'just'" in p.lower() for p in check.problems(doc(promotional="Just cook."))))

    def test_no_x_no_y_list_fails(self):
        found = check.problems(doc(description="No ads, no accounts."))
        self.assertTrue(any("'no X, no Y' list" in p for p in found))

    def test_keyword_spaces_repeats_and_title_words_fail(self):
        self.assertIn("keywords: spaces or empty entries waste characters", check.problems(doc(keywords="meal, list")))
        self.assertIn("keywords: repeated ['meal']", check.problems(doc(keywords="meal,list,meal")))
        self.assertIn("keywords: already in name/subtitle ['dinner', 'plan']",
                      check.problems(doc(keywords="dinner,plan,list")))


if __name__ == "__main__":
    unittest.main()
