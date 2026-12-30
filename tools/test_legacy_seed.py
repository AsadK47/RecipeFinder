"""The committed fingerprints stay as tools/legacy-seed.py wrote them: FNV-1a hex, sorted, one per seeded text."""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRINTS = ROOT / "RecipeFinder/RecipeSeed/legacy_seed_fingerprints.json"


class LegacySeedTests(unittest.TestCase):
    def test_fingerprints_are_whole(self):
        prints = json.loads(PRINTS.read_text())
        self.assertEqual(len(prints), 643)
        self.assertEqual(prints, sorted(set(prints)))
        self.assertTrue(all(0 < int(p, 16) < 1 << 64 for p in prints))


if __name__ == "__main__":
    unittest.main()
