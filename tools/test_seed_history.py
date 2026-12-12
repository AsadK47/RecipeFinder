"""Tests for tools/seed-history.py. Run from the repo root: python3 -m unittest tools/test_seed_history.py"""
import json, os, subprocess, sys, tempfile, unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "seed-history.py")
SEED = "RecipeFinder/RecipeSeed/recipes_seed.json"
OUT = "RecipeFinder/RecipeSeed/recipes_seed_history.json"


def git(cwd, *args):
    subprocess.run(["git", "-c", "commit.gpgsign=false", "-c", "user.name=t", "-c", "user.email=t@t", *args],
                   cwd=cwd, check=True, capture_output=True)


def recipe(name):
    return {"id": "r1", "name": name, "instructions": [name]}


class SeedHistoryTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.full = os.path.join(self.tmp.name, "full")
        os.makedirs(os.path.join(self.full, os.path.dirname(SEED)))
        git(self.full, "init", "-q")
        for name in ["Old", "Middle", "Today"]:
            with open(os.path.join(self.full, SEED), "w") as f:
                json.dump([recipe(name)], f)
            git(self.full, "add", SEED)
            git(self.full, "commit", "-q", "-m", name)

    def tearDown(self):
        self.tmp.cleanup()

    def run_script(self, cwd):
        return subprocess.run([sys.executable, SCRIPT], cwd=cwd, capture_output=True, text=True)

    def test_full_clone_writes_every_earlier_version(self):
        result = self.run_script(self.full)
        self.assertEqual(result.returncode, 0, result.stderr)
        with open(os.path.join(self.full, OUT)) as f:
            names = [r["name"] for r in json.load(f)]
        self.assertEqual(names, ["Old", "Middle"])

    def test_shallow_clone_exits_non_zero_and_writes_nothing(self):
        shallow = os.path.join(self.tmp.name, "shallow")
        git(self.tmp.name, "clone", "-q", "--depth", "1", "file://" + self.full, shallow)
        result = self.run_script(shallow)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("shallow", result.stderr)
        self.assertFalse(os.path.exists(os.path.join(shallow, OUT)))


if __name__ == "__main__":
    unittest.main()
