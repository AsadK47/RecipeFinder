"""Tests for boot-simulator.sh with a fake xcrun. Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_boot_simulator.py'

UI shard 2 of 50567314245 (job 156031051308, 2026-12-20): the log printed "Quieting: …" at 01:58:39 and then nothing
until prepare's 22-min step cap at 02:16:44 — one `launchctl bootout` never returned and `quiet`'s `wait` had no
limit. The other four jobs of that run quieted in 78-120 s.
"""
import os
import subprocess
import tempfile
import textwrap
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SCRIPT = os.path.join(HERE, "boot-simulator.sh")
SIM = "5F0C2D1E-AAAA-4BBB-8CCC-0123456789AB"

FAKE_XCRUN = textwrap.dedent("""\
    #!/usr/bin/env bash
    # simctl spawn SIM launchctl list|disable|bootout …; simctl boot|bootstatus SIM
    if [ "$2" = spawn ] && [ "$4" = launchctl ]; then
      case "$5" in
        list) printf 'PID\\tStatus\\tLabel\\n1\\t0\\tcom.apple.modelcatalogd\\n2\\t0\\tcom.apple.chronod\\n' ;;
        bootout) case "$6" in */com.apple.modelcatalogd) exec sleep 600 ;; esac ;;
      esac
    fi
    exit 0
    """)


class BootSimulatorTests(unittest.TestCase):
    def run_script(self, limit):
        tmp = tempfile.mkdtemp()
        bindir = os.path.join(tmp, "bin")
        os.makedirs(bindir)
        xcrun = os.path.join(bindir, "xcrun")
        with open(xcrun, "w") as f:
            f.write(FAKE_XCRUN)
        os.chmod(xcrun, 0o755)
        sysctl = os.path.join(bindir, "sysctl")   # macOS sysctl; the Linux one has no vm.loadavg
        with open(sysctl, "w") as f:
            f.write("#!/usr/bin/env bash\necho '{ 1.00 1.00 1.00 }'\n")
        os.chmod(sysctl, 0o755)
        env_file = os.path.join(tmp, "github_env")
        open(env_file, "w").close()
        env = dict(os.environ, PATH=bindir + os.pathsep + os.environ["PATH"], SIM=SIM, HIT="true",
                   SIM_DIR=os.path.join(tmp, "nodevice"), GITHUB_ENV=env_file, SETTLE_LIMIT="0",
                   QUIET_LIMIT=str(limit), WITHIN_LOAD_EVERY="600")
        result = subprocess.run(["bash", SCRIPT], cwd=ROOT, env=env, capture_output=True, text=True, timeout=60)
        with open(env_file) as f:
            return result, f.read()

    def test_a_hung_bootout_is_cut_and_the_boot_carries_on(self):
        result, github_env = self.run_script(limit=3)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("SIM_READY=true", github_env)
        self.assertIn("::warning", result.stdout)
        self.assertIn("Quiet services cut at 3s", result.stdout)
        self.assertNotIn("sleep 600", subprocess.run(["ps", "-Ao", "args"], capture_output=True, text=True).stdout)


if __name__ == "__main__":
    unittest.main()
