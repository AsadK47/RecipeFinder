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
import time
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


# A new device writes its default home screen, widgets included, during its first boot. Each call is logged with the
# number of widgets the device has at that moment.
FRESH_XCRUN = textwrap.dedent("""\
    #!/usr/bin/env python3
    import os, plistlib, sys
    state = os.path.join(os.environ["SIM_DIR"], "data", "Library", "SpringBoard", "IconState.plist")
    call = sys.argv[2]
    if call == "spawn":
        print("PID\\tStatus\\tLabel\\n1\\t0\\tcom.apple.chronod")
        call = sys.argv[5] if sys.argv[5] == "bootout" else ""
    widgets = 0
    if os.path.exists(state):
        with open(state, "rb") as f:
            widgets = sum("gridSize" in i for i in plistlib.load(f)["iconLists"][0])
    if call:
        with open(os.environ["CALLS"], "a") as f:
            f.write(f"{call} {widgets}\\n")
    if call == "bootstatus" and not os.path.exists(state):
        os.makedirs(os.path.dirname(state))
        with open(state, "wb") as f:
            plistlib.dump({"iconLists": [["com.apple.Maps", {"gridSize": "small", "elements": []}]]}, f)
    """)


class FreshDeviceTests(unittest.TestCase):
    """Screenshots 51704202021 (2026-12-25): a new Pro Max had 0 widgets to strip before its first boot, then
    WidgetRenderer_Default took 83-99 % at load 325-636 and the status bar step timed out."""

    def calls(self, **settings):
        tmp = tempfile.mkdtemp()
        bindir = os.path.join(tmp, "bin")
        os.makedirs(bindir)
        for name, text in {"xcrun": FRESH_XCRUN, "sysctl": "#!/usr/bin/env bash\necho '{ 1.00 1.00 1.00 }'\n"}.items():
            with open(os.path.join(bindir, name), "w") as f:
                f.write(text)
            os.chmod(os.path.join(bindir, name), 0o755)
        log = os.path.join(tmp, "calls")
        env = dict(os.environ, PATH=bindir + os.pathsep + os.environ["PATH"], SIM=SIM, SIM_DIR=os.path.join(tmp, "device"),
                   CALLS=log, GITHUB_ENV=os.path.join(tmp, "github_env"), SETTLE_LIMIT="0", ICONS_LIMIT="3", **settings)
        result = subprocess.run(["bash", SCRIPT], cwd=ROOT, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        with open(log) as f:
            lines = f.read().splitlines()
        return [line for i, line in enumerate(lines) if i == 0 or line != lines[i - 1]]

    def test_a_new_device_restarts_without_the_widgets_its_first_boot_added(self):
        self.assertEqual(self.calls(HIT="false", RESTART_FRESH="true"),
                         ["boot 0", "bootstatus 0", "shutdown 1", "boot 0", "bootout 0", "bootstatus 0"])

    def test_a_cached_device_boots_once(self):
        self.assertEqual(self.calls(HIT="true", RESTART_FRESH="true"), ["boot 0", "bootout 0", "bootstatus 0"])

    def test_a_new_device_boots_once_unless_asked_to_restart(self):
        self.assertEqual(self.calls(HIT="false"), ["boot 0", "bootstatus 0", "bootout 1"])


class WallpaperTests(unittest.TestCase):
    """PosterBoard starts 16 wallpaper extensions at every boot (probe 52032548503, 2026-12-27)."""

    def test_the_wallpaper_service_is_booted_out(self):
        tmp = tempfile.mkdtemp()
        bindir = os.path.join(tmp, "bin")
        os.makedirs(bindir)
        log = os.path.join(tmp, "bootouts")
        xcrun = """#!/usr/bin/env bash
case "$5" in
  list) printf 'PID\\tStatus\\tLabel\\n1\\t0\\tcom.apple.PosterBoard\\n2\\t0\\tcom.apple.SpringBoard\\n' ;;
  bootout) echo "$6" >> "$BOOTOUTS" ;;
esac
"""
        for name, text in {"xcrun": xcrun, "sysctl": "#!/usr/bin/env bash\necho '{ 1.00 1.00 1.00 }'\n"}.items():
            with open(os.path.join(bindir, name), "w") as f:
                f.write(text)
            os.chmod(os.path.join(bindir, name), 0o755)
        env = dict(os.environ, PATH=bindir + os.pathsep + os.environ["PATH"], SIM=SIM, HIT="true", BOOTOUTS=log,
                   SIM_DIR=os.path.join(tmp, "nodevice"), GITHUB_ENV=os.path.join(tmp, "github_env"), SETTLE_LIMIT="0")
        result = subprocess.run(["bash", SCRIPT], cwd=ROOT, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue(os.path.exists(log), "Nothing was booted out: " + result.stdout)
        with open(log) as f:
            self.assertEqual(sorted(f.read().split()), ["system/com.apple.PosterBoard", "user/foreground/com.apple.PosterBoard"])


class OverloadedHostTests(unittest.TestCase):
    """13 of the 123 test jobs of 2026-12-24 to 26 left "Host settle" at load 230 to 441 and never started a test."""

    def run_script(self, load="1.00", ps=None, sysctl=None, sleep=None, **settings):
        tmp = tempfile.mkdtemp()
        bindir = os.path.join(tmp, "bin")
        os.makedirs(bindir)
        for name, text in {"xcrun": "#!/usr/bin/env bash\nexit 0\n", "sysctl": sysctl or f"#!/usr/bin/env bash\necho '{{ {load} 1.00 1.00 }}'\n",
                           **({"ps": ps} if ps else {}), **({"sleep": sleep} if sleep else {})}.items():
            with open(os.path.join(bindir, name), "w") as f:
                f.write(text)
            os.chmod(os.path.join(bindir, name), 0o755)
        env = dict(os.environ, PATH=bindir + os.pathsep + os.environ["PATH"], SIM=SIM, HIT="true",
                   SIM_DIR=os.path.join(tmp, "nodevice"), GITHUB_ENV=os.path.join(tmp, "github_env"), **settings)
        result = subprocess.run(["bash", SCRIPT], cwd=ROOT, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def test_a_host_that_stays_loaded_names_its_busiest_processes(self):
        output = self.run_script(load="441.00", SETTLE_LIMIT="3")
        self.assertRegex(output, r"Host settle: \d+s, 1-min load 441")
        self.assertRegex(output, r"::warning title=Host settle::load 441 after \d+s; busiest: \S+=[\d.]+%")
        self.assertIn("Simulator ready", output)

    def test_a_process_list_that_hangs_does_not_hold_up_the_job(self):
        start = time.monotonic()
        output = self.run_script(load="441.00", ps="#!/usr/bin/env bash\nexec sleep 40 >/dev/null\n", SETTLE_LIMIT="0", BUSIEST_LIMIT="2")
        self.assertLess(time.monotonic() - start, 30)
        self.assertIn("::warning title=Host settle::load 441 after", output)
        self.assertIn("Simulator ready", output)

    def test_the_process_list_limit_is_in_seconds_however_slow_the_host(self):
        """Job 160803280786 (load 335): counting 120 one-second sleeps took 476 s of prepare's 22 min."""
        listing = os.path.join(tempfile.mkdtemp(), "listing")
        start = time.monotonic()
        output = self.run_script(load="441.00", ps=f"#!/usr/bin/env bash\ntouch {listing}\nexec /bin/sleep 60 >/dev/null\n",
                                 sleep=f"#!/usr/bin/env bash\n[ -e {listing} ] && exec /bin/sleep 5\nexec /bin/sleep \"$@\"\n",
                                 SETTLE_LIMIT="0", BUSIEST_LIMIT="5")
        self.assertLess(time.monotonic() - start, 22)
        self.assertIn("::warning title=Host settle::load 441 after", output)

    def test_a_settled_host_carries_on_at_once(self):
        output = self.run_script(load="1.00", SETTLE_LIMIT="300")
        self.assertRegex(output, r"Host settle: [01]s, 1-min load 1\n")
        self.assertNotIn("::warning title=Host settle", output)

    def test_the_load_is_noted_as_it_falls(self):
        """All 123 jobs waited the full 300 s for a load under 8; how it fell was never logged, so no better limit could be picked."""
        falling = os.path.join(tempfile.mkdtemp(), "loads")
        with open(falling, "w") as f:
            f.write("403.61\n220.10\n96.40\n7.90\n")
        output = self.run_script(sysctl=f"#!/usr/bin/env bash\necho \"{{ $(head -1 {falling}) 1.00 1.00 }}\"\nsed -i.bak 1d {falling}\n",
                                 SETTLE_LIMIT="60", SETTLE_EVERY="1")
        self.assertRegex(output, r"(?m)^::notice title=Host settle::seconds:load [01]:403 [12]:220 [2-4]:96 [3-6]:7$")
        self.assertRegex(output, r"Host settle: [3-6]s, 1-min load 7\n")

    def test_a_load_that_cannot_be_read_does_not_stop_the_job(self):
        output = self.run_script(sysctl="#!/usr/bin/env bash\nexit 1\n")
        self.assertRegex(output, r"Host settle: \d+s, 1-min load unknown")
        self.assertIn("Simulator ready", output)


if __name__ == "__main__":
    unittest.main()
