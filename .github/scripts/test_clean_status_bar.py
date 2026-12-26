"""Tests for clean-status-bar.sh with a fake xcrun. Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_clean_status_bar.py'

Screenshots 51759565014, 51803488287, 51816254876, 51824374001, 51885164314, 51891486017, 51903941722 and
51909763148 (2026-12-25 and 26) were cut at 2 min in one `simctl status_bar` call, on a host at load 220 to 448, before any shot was taken.
"""
import os
import pathlib
import re
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SCRIPT = ROOT / ".github" / "scripts" / "clean-status-bar.sh"
WORKFLOW = ROOT / ".github" / "workflows" / "screenshots.yml"

# Logs each call, then does what BEHAVIOUR says for that call: ok, fail or hang (the last one repeats).
FAKE_XCRUN = """#!/usr/bin/env bash
echo "$*" >> "$CALLS"
set -- $BEHAVIOUR
n=$(wc -l < "$CALLS"); [ "$n" -gt $# ] && n=$#
case "${!n}" in hang) exec sleep 600 ;; fail) exit 1 ;; esac
"""


class CleanStatusBarTests(unittest.TestCase):
    def run_script(self, behaviour):
        with tempfile.TemporaryDirectory() as tmp:
            xcrun = os.path.join(tmp, "xcrun")
            with open(xcrun, "w") as f:
                f.write(FAKE_XCRUN)
            os.chmod(xcrun, 0o755)
            calls = os.path.join(tmp, "calls")
            env = dict(os.environ, PATH=tmp + os.pathsep + os.environ["PATH"], SIM="SIM-1", CALLS=calls,
                       BEHAVIOUR=behaviour, TRY_LIMIT="1", TRY_PAUSE="0")
            result = subprocess.run(["bash", str(SCRIPT)], cwd=ROOT, env=env, capture_output=True, text=True, timeout=60)
            with open(calls) as f:
                return result, f.read().splitlines()

    def test_one_call_is_enough_when_it_works(self):
        result, calls = self.run_script("ok")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(calls, ["simctl status_bar SIM-1 override --time 9:41 --batteryState charged "
                                 "--batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3"])

    def test_a_stuck_try_is_cut_and_the_next_one_sets_it(self):
        result, calls = self.run_script("hang ok")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(len(calls), 2)

    def test_a_failed_try_is_followed_by_another(self):
        result, calls = self.run_script("fail ok")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(len(calls), 2)

    def test_the_step_fails_when_no_try_works(self):
        result, calls = self.run_script("hang fail hang")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(len(calls), 3)
        self.assertIn("::error::Status bar not set after 3 tries", result.stdout)


class StatusBarStepTests(unittest.TestCase):
    def test_the_step_cap_leaves_every_try_its_time(self):
        step = WORKFLOW.read_text().split("- name: Clean status bar\n", 1)[1].split("\n      - name:", 1)[0]
        self.assertIn("run: .github/scripts/clean-status-bar.sh", step)
        cap = int(re.search(r"timeout-minutes: (\d+)", step).group(1)) * 60
        text = SCRIPT.read_text()
        tries = int(re.search(r"^TRIES=(\d+)", text, re.M).group(1))
        limit = int(re.search(r"TRY_LIMIT:-(\d+)", text).group(1))
        pause = int(re.search(r"TRY_PAUSE:-(\d+)", text).group(1))
        # 158 s: the longest a loaded host took to start the step (51759565014).
        self.assertGreaterEqual(cap, tries * limit + (tries - 1) * pause + 158)


if __name__ == "__main__":
    unittest.main()
