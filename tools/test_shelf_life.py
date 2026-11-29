"""Tests for tools/shelf-life.py. Run from the repo root: python3 -m unittest tools/test_shelf_life.py"""
import importlib.util, json, os, unittest

_spec = importlib.util.spec_from_file_location(
    "shelf_life", os.path.join(os.path.dirname(os.path.abspath(__file__)), "shelf-life.py"))
shelf_life = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(shelf_life)

with open(shelf_life.SOURCE, encoding="utf-8") as _f:
    SOURCE = json.load(_f)
TABLE = shelf_life.build(SOURCE)


def entry(name, subtitle=None):
    return next(e for e in TABLE["entries"] if e["name"] == name and e.get("subtitle") == subtitle)


class BuildTests(unittest.TestCase):
    def test_committed_json_is_current(self):
        with open(shelf_life.OUTPUT, encoding="utf-8") as f:
            self.assertEqual(f.read(), shelf_life.render(TABLE), "run python3 tools/shelf-life.py")

    def test_records_source_and_licence(self):
        self.assertIn("CC0", TABLE["licence"])
        self.assertIn("catalog.data.gov/dataset/fsis-foodkeeper-data", TABLE["sourceURL"])

    def test_takes_the_cautious_end_of_the_fridge_range(self):
        self.assertEqual(entry("Chicken parts", "legs or thighs")["days"], 1)  # FoodKeeper 1–2 days
        self.assertEqual(entry("Cilantro")["days"], 14)                        # fridge 2–3 weeks, not counter 1–2

    def test_uk_eggs_keep_three_to_four_weeks(self):
        eggs = entry("Eggs", "in shell")
        self.assertEqual(eggs["fridge"], [21, 28])
        self.assertEqual(eggs["days"], 21)

    def test_cupboard_foods_use_the_cupboard_figure(self):
        self.assertEqual(entry("Potatoes")["days"], 30)
        self.assertEqual(entry("Onions", "yellow, white, red, etc.")["days"], 30)
        self.assertEqual(entry("Rice", "white or wild")["days"], 730)

    def test_pack_date_foods_get_the_short_end_of_their_group(self):
        milk = entry("Milk", "plain or flavored")
        self.assertTrue(milk["packDate"])
        self.assertEqual(milk["days"], 7)

    def test_leaves_out_baby_food_frozen_and_leftovers(self):
        groups = {e["group"] for e in TABLE["entries"]}
        self.assertNotIn("Baby Food", groups)
        self.assertNotIn("Food Purchased Frozen", groups)
        self.assertFalse(any("leftover" in e["name"].lower() for e in TABLE["entries"]))
        self.assertFalse(any("freezer" in e for e in TABLE["entries"]))

    def test_every_entry_has_at_least_a_day(self):
        self.assertTrue(all(isinstance(e["days"], int) and e["days"] >= 1 for e in TABLE["entries"]))

    def test_counter_hours_are_not_a_shelf_life(self):
        self.assertIsNone(shelf_life.to_days(2, "Hours"))

    def test_skip_words_match_whole_words(self):
        self.assertEqual(entry("Radishes")["days"], 10)

    def test_uk_mozzarella_is_a_soft_cheese(self):
        self.assertIn("mozzarella", entry("Cheese", "soft such as brie, bel paese, goat")["keywords"])
        self.assertNotIn("mozzarella", entry("Cheese", "shredded; cheddar, mozzarella, etc.")["keywords"])

    def test_category_fallback_is_cautious_for_chilled_groups(self):
        fallback = TABLE["categoryFallback"]
        self.assertEqual(fallback["Meat"], 3)      # lower quartile of fresh meat
        self.assertEqual(fallback["Produce"], 3)   # lower quartile of fresh produce
        self.assertEqual(fallback["Bakery"], 3)    # median: the lower quartile is a cream pie's day
        self.assertNotIn("Other", fallback)
        self.assertNotIn("Frozen", fallback)

    def test_converts_units_to_days(self):
        self.assertEqual(shelf_life.to_days(2, "Weeks"), 14)
        self.assertEqual(shelf_life.to_days(1, "Months"), 30)
        self.assertEqual(shelf_life.to_days(2, "Years"), 730)
        self.assertEqual(shelf_life.to_days(None, "Indefinitely"), shelf_life.INDEFINITELY)
        self.assertIsNone(shelf_life.to_days(None, "When Ripe"))


if __name__ == "__main__":
    unittest.main()
