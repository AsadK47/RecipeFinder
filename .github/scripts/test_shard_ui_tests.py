"""Tests for shard-ui-tests.py (deals the UI tests to the CI shards). Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_shard_ui_tests.py'

On 2026-12-26 its times were six weeks old: 9 named tests that were gone, 55 tests counted as the 30 s default, and it
planned 572 s for shards that took up to 1,066 s, so 5 were cut mid-suite in 51901872186, 51907807250 and 51923350124.
"""
import importlib.util
import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".github/scripts/shard-ui-tests.py"
SHARDS = 4
MOST_UNTIMED = 5
SLOW_HOST = 1.2     # the slowest of 39 shards took 1.18 times its tests' median times
START_UP = 190      # listing the tests and starting the runner on that host (160485935778); 47-82 s on a healthy one

spec = importlib.util.spec_from_file_location("shard_ui_tests", SCRIPT)
sharding = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sharding)

TIMES = "SECONDS in .github/scripts/shard-ui-tests.py"


def tests_in_source():
    found = set()
    for path in (ROOT / "RecipeFinderUITests").rglob("*.swift"):
        current = None
        for line in path.read_text().splitlines():
            if declared := re.match(r"(?:@?\w+ )*(?:class|extension) (\w+)", line):
                current = declared[1]
            elif test := re.match(r"\s+(?:@?\w+ )*func (test\w*)\(\)", line):
                found.add(f"{current}/{test[1]}")
    return found


def deal(tests, shard):
    with tempfile.NamedTemporaryFile("w", suffix=".json") as listing:
        json.dump({"values": [{"identifier": f"RecipeFinderUITests/{t}()"} for t in tests]}, listing)
        listing.flush()
        done = subprocess.run([sys.executable, SCRIPT, listing.name, str(shard), str(SHARDS)],
                              capture_output=True, text=True, check=True)
    picked = [arg.removeprefix("-only-testing:RecipeFinderUITests/") for arg in done.stdout.split()]
    return picked, [int(n) for n in re.search(r"shards ~\[(.+?)\]", done.stderr)[1].split(",")]


class ShardUITestsTests(unittest.TestCase):
    def test_every_ui_test_runs_in_exactly_one_shard(self):
        tests = tests_in_source()
        dealt = [test for shard in range(1, SHARDS + 1) for test in deal(tests, shard)[0]]
        self.assertGreater(len(tests), 50)
        self.assertEqual(sorted(dealt), sorted(tests))

    def test_every_timed_test_still_exists(self):
        gone = sorted(set(sharding.SECONDS) - tests_in_source())
        self.assertEqual(gone, [], f"renamed or deleted tests: rename or delete their lines in {TIMES}")

    def test_few_tests_are_untimed(self):
        untimed = sorted(tests_in_source() - set(sharding.SECONDS))
        self.assertLessEqual(len(untimed), MOST_UNTIMED, f"{untimed} have no time: refresh {TIMES} (its docstring says how)")

    def test_longest_shard_fits_its_time_limit_on_a_slow_host(self):
        workflow = (ROOT / ".github/workflows/build.yml").read_text()
        limit = int(re.search(r'within\.sh (\d+) "UI tests"', workflow)[1])
        longest = max(deal(tests_in_source(), 1)[1])
        self.assertLessEqual(longest * SLOW_HOST + START_UP, limit,
                             f"a {longest} s shard can be cut at {limit} s: trim slow UI tests or raise the limit")

    def test_workflow_runs_every_shard_and_stops_it_before_the_step_cap(self):
        workflow = (ROOT / ".github/workflows/build.yml").read_text()
        ui = workflow[workflow.index("\n  ui:"):]
        self.assertIn(f"SHARDS: {SHARDS}\n", ui)
        self.assertIn(f"shard: {list(range(1, SHARDS + 1))}".replace("[", "[ ").replace("]", " ]"), ui)
        step = ui[ui.index("- name: UI tests"):]
        cap = int(re.search(r"timeout-minutes: (\d+)", step)[1]) * 60
        self.assertLess(int(re.search(r'within\.sh (\d+) "UI tests"', step)[1]), cap)

    def test_times_are_the_median_pass_in_the_job_logs(self):
        line = "2026-12-26T10:00:00Z Test Case '-[RecipeFinderUITests.PlanTests testPlan]' {} ({} seconds).\n"
        with tempfile.NamedTemporaryFile("w", suffix=".log") as log:
            log.writelines(line.format(*run) for run in [("passed", "20.4"), ("passed", "90.0"), ("passed", "31.2"),
                                                         ("failed", "300.0")])
            log.flush()
            self.assertEqual(sharding.median_times([log.name]), {"PlanTests/testPlan": 31})


if __name__ == "__main__":
    unittest.main()
