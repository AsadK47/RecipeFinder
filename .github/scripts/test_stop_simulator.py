"""Tests for stop-simulator.sh (kills the simulator after a failed test step). Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_stop_simulator.py'"""
import os
import shutil
import subprocess
import tempfile
import time
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "stop-simulator.sh")
SIM = "5F0C2D1E-AAAA-4BBB-8CCC-0123456789AB"


def alive(proc):
    return proc.poll() is None


class StopSimulatorTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        root = os.path.join(self.tmp, "iOS.simruntime", "RuntimeRoot", "usr", "libexec")
        os.makedirs(root)
        self.daemon_bin = os.path.join(root, "fakesimd")
        shutil.copy(shutil.which("sleep"), self.daemon_bin)
        self.env_file = os.path.join(self.tmp, "github_env")
        self.procs = []

    def tearDown(self):
        for proc in self.procs:
            if alive(proc):
                proc.kill()
            proc.wait()
        shutil.rmtree(self.tmp)

    def start(self, args):
        proc = subprocess.Popen(args)
        self.procs.append(proc)
        return proc

    def run_script(self, parent_marker=""):
        # The parent's command line carries the patterns too: the script must spare its own ancestors.
        cmd = f'bash "{SCRIPT}" # {parent_marker}'
        return subprocess.run(["bash", "-c", cmd], capture_output=True, text=True, timeout=60,
                              env={**os.environ, "SIM": SIM, "GITHUB_ENV": self.env_file})

    def test_kills_runtime_daemons_and_device_processes_only(self):
        daemon = self.start([self.daemon_bin, "120"])
        app = self.start(["bash", "-c", f"exec -a /Devices/{SIM}/data/RecipeFinder sleep 120"])
        bystander = self.start(["sleep", "120"])
        time.sleep(0.5)
        result = self.run_script(parent_marker=f"RuntimeRoot/ launchd_sim {SIM}")
        self.assertEqual(result.returncode, 0, result.stderr)
        time.sleep(0.5)
        self.assertFalse(alive(daemon), "simulator runtime daemon survived")
        self.assertFalse(alive(app), "process on the device survived")
        self.assertTrue(alive(bystander), "an unrelated process was killed")

    def test_marks_the_simulator_stopped_and_annotates(self):
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        with open(self.env_file) as handle:
            self.assertIn("SIM_STOPPED=true", handle.read())
        self.assertIn("::notice title=stop simulator::before:", result.stdout)
        self.assertIn("::notice title=stop simulator::after", result.stdout)


if __name__ == "__main__":
    unittest.main()
