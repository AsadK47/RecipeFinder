"""Tests for sim-labels.sh (picks the launchd labels to boot out of the simulator). Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_sim_labels.py'"""
import os
import subprocess
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sim-labels.sh")

LIST = """PID\tStatus\tLabel
412\t0\tcom.apple.jetpackassetd
-\t0\tcom.apple.ap.promotedcontentd
88\t0\tcom.apple.email.maild
91\t0\tcom.apple.spotlightknowledged.updater
92\t0\tcom.apple.spotlightknowledged
93\t0\tcom.apple.backboardd
94\t0\tUIKitApplication:com.apple.mobilemail[1a2b][rb-legacy]
"""


def run(*names):
    return subprocess.run(["bash", SCRIPT, *names], input=LIST, capture_output=True, text=True, timeout=30)


class SimLabelsTests(unittest.TestCase):
    def test_matches_a_name_under_any_prefix(self):
        out = run("jetpackassetd", "promotedcontentd", "maild").stdout.split()
        self.assertEqual(out, ["com.apple.jetpackassetd", "com.apple.ap.promotedcontentd", "com.apple.email.maild"])

    def test_name_matches_the_last_parts_only(self):
        out = run("spotlightknowledged").stdout.split()
        self.assertEqual(out, ["com.apple.spotlightknowledged"])
        out = run("spotlightknowledged.updater").stdout.split()
        self.assertEqual(out, ["com.apple.spotlightknowledged.updater"])

    def test_unknown_name_is_reported_not_failed(self):
        result = run("backboardd", "nosuchd")
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout.split(), ["com.apple.backboardd"])
        self.assertIn("nosuchd", result.stderr)

    def test_app_instances_are_never_picked(self):
        self.assertEqual(run("mobilemail").stdout.split(), [])


if __name__ == "__main__":
    unittest.main()
