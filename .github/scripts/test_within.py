"""Tests for within.sh (time limit for a CI step's slow command). Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_within.py'"""
import os
import subprocess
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

    def test_quick_command_logs_no_processes(self):
        result = run("10", "Quick step", "--", "true", env={"WITHIN_LOAD_EVERY": "5"})
        self.assertNotIn("busiest processes", result.stdout)

    def test_missing_separator_is_a_usage_error(self):
        result = run("5", "No separator", "true")
        self.assertEqual(result.returncode, 2)


if __name__ == "__main__":
    unittest.main()
