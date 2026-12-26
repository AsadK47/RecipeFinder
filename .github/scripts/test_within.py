"""Tests for within.sh (time limit for a CI step's slow command). Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_within.py'"""
import os
import subprocess
import tempfile
import time
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "within.sh")


def run(*args, env=None):
    return subprocess.run(["bash", SCRIPT, *args], capture_output=True, text=True, timeout=60,
                          env={**os.environ, **(env or {})})


class WithinTests(unittest.TestCase):
    def test_fast_command_passes_and_reports_its_time(self):
        result = run("5", "Quick step", "--", "true")
        self.assertEqual(result.returncode, 0)
        self.assertRegex(result.stdout, r"Quick step: \d+s")

    def test_failing_command_keeps_its_exit_code(self):
        result = run("5", "Failing step", "--", "bash", "-c", "exit 3")
        self.assertEqual(result.returncode, 3)

    def test_hung_command_is_stopped_with_a_named_error(self):
        start = time.monotonic()
        result = run("1", "Boot simulator", "--", "sleep", "30")
        self.assertEqual(result.returncode, 124)
        self.assertLess(time.monotonic() - start, 15)
        self.assertIn("::error::Boot simulator still running after 1s", result.stdout)

    def test_hung_pipeline_child_is_stopped_too(self):
        start = time.monotonic()
        result = run("1", "Build", "--", "bash", "-c", "sleep 30 | cat")
        self.assertEqual(result.returncode, 124)
        self.assertLess(time.monotonic() - start, 15)

    def test_slow_command_logs_the_busiest_host_processes(self):
        result = run("10", "Test", "--", "sleep", "3", env={"WITHIN_LOAD_EVERY": "1"})
        self.assertEqual(result.returncode, 0)
        self.assertIn("Test busiest processes at ", result.stdout)
        self.assertRegex(result.stdout, r"%CPU")

    def test_simulator_processes_are_told_apart_from_the_hosts(self):
        # cloudd, dasd and securityd run on the host and in the simulator, and the logs of 2026-12-26 showed only the
        # name. The simulator's live in a runtime (…/RuntimeRoot/…) or its device folder (…/CoreSimulator/Devices/…).
        with tempfile.TemporaryDirectory() as bindir:
            runtime = "/Library/Developer/CoreSimulator/Volumes/iOS_24A434/iOS 27.0.simruntime/Contents/Resources/RuntimeRoot"
            table = (" %CPU    RSS COMM\n"
                     f" 97.5  20608 {runtime}/System/Library/PrivateFrameworks/CloudKitDaemon.framework/cloudd\n"
                     " 41.0  15552 /System/Library/PrivateFrameworks/CloudKitDaemon.framework/cloudd\n"
                     "  9.0   9000 /Users/runner/Library/Developer/CoreSimulator/Devices/5F0C/data/RecipeFinder\n"
                     "  2.9   8000 /Library/Developer/PrivateFrameworks/CoreSimulator.framework/CoreSimulatorService\n")
            with open(os.path.join(bindir, "ps"), "w") as f:
                f.write(f"#!/usr/bin/env bash\ncat <<'EOF'\n{table}EOF\n")
            os.chmod(os.path.join(bindir, "ps"), 0o755)
            result = run("4", "Test", "--", "sleep", "3",
                         env={"WITHIN_LOAD_EVERY": "1", "PATH": bindir + os.pathsep + os.environ["PATH"]})
        names = [line.split()[-1] for line in result.stdout.splitlines() if line[:1] == " "][1:5]
        self.assertEqual(names, ["sim:cloudd", "cloudd", "sim:RecipeFinder", "CoreSimulatorService"], result.stdout)
        self.assertIn("busiest: sim:cloudd=97.5% cloudd=41.0%", result.stdout)

    def test_quick_command_logs_no_processes(self):
        result = run("10", "Quick step", "--", "true", env={"WITHIN_LOAD_EVERY": "5"})
        self.assertNotIn("busiest processes", result.stdout)

    def test_slow_command_leaves_one_annotation_at_half_its_limit(self):
        # A wedged host lost the whole log twice on 2026-12-18 (50192088242, 50204036148); annotations survived.
        result = run("4", "Build", "--", "sleep", "3", env={"WITHIN_LOAD_EVERY": "60"})
        self.assertEqual(result.returncode, 0)
        warnings = [line for line in result.stdout.splitlines() if line.startswith("::warning title=Build slow::")]
        self.assertEqual(len(warnings), 1, result.stdout)
        self.assertRegex(warnings[0], r"Build at \d+s of 4s, load .*; busiest: \S")

    def test_quick_command_leaves_no_annotation(self):
        result = run("10", "Quick step", "--", "true")
        self.assertNotIn("::warning", result.stdout)

    def test_missing_separator_is_a_usage_error(self):
        result = run("5", "No separator", "true")
        self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
