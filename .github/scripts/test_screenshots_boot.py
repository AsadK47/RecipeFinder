"""Screenshots boots every device through the prepare action (build first, then boot-simulator.sh).

Its own inline boot (short quiet list, boot before build) took down 51667494842, 51673766392, 51679306145, 51683914144
and 51685674628 (2026-12-24); the first 3 runs through prepare (`device=check`) all booted.
"""
import json
import pathlib
import re
import shutil
import subprocess
import unittest

GITHUB = pathlib.Path(__file__).resolve().parents[1]
WORKFLOW = GITHUB / "workflows" / "screenshots.yml"
ACTION = GITHUB / "actions" / "prepare" / "action.yml"

DEVICES = {"devices": {
    "com.apple.CoreSimulator.SimRuntime.iOS-27-0": [
        {"name": "iPhone 18 Pro", "udid": "FIRST"},
        {"name": "iPhone 18 Pro Max", "udid": "MAX"},
        {"name": "iPad Pro 11-inch (M5)", "udid": "IPAD11"},
        {"name": "iPad Pro 13-inch (M5)", "udid": "IPAD13"},
    ]}}


class ScreenshotsBootTests(unittest.TestCase):
    def test_every_device_goes_through_prepare(self):
        text = WORKFLOW.read_text()
        self.assertNotIn("simctl boot ", text)
        step = text.split("uses: ./.github/actions/prepare", 1)
        self.assertEqual(len(step), 2)
        before = step[0].rsplit("      - ", 1)[1]
        self.assertNotIn("if:", before, "prepare is skipped for some device")
        self.assertRegex(step[1].split("      - ", 1)[0], r"device: \$\{\{")

    def test_step_caps_leave_the_job_time_to_publish(self):
        text = WORKFLOW.read_text()
        job, *caps = [int(m) for m in re.findall(r"timeout-minutes: (\d+)", text)]
        self.assertGreaterEqual(job, sum(caps) + 5)


@unittest.skipUnless(shutil.which("jq"), "needs jq")
class DevicePickTests(unittest.TestCase):
    def pick(self, device, devices=DEVICES):
        names = re.search(r"case \"\$DEVICE\" in\n(.*?)\n\s*esac", ACTION.read_text(), re.S)
        self.assertIsNotNone(names, "the prepare action picks no device by name")
        query = re.search(r"jq -r --arg name \"\$NAME\" '([^']+)'", ACTION.read_text())
        script = f'case "$DEVICE" in\n{names.group(1)}\nesac\njq -r --arg name "$NAME" \'{query.group(1)}\''
        out = subprocess.run(["bash", "-c", script], env={"DEVICE": device, "PATH": "/usr/bin:/bin:/usr/local/bin"},
                             input=json.dumps(devices), capture_output=True, text=True)
        return out.returncode, out.stdout.strip()

    def test_each_device_name_finds_its_simulator(self):
        for device, udid in {"check": "FIRST", "iphone": "MAX", "ipad": "IPAD13"}.items():
            with self.subTest(device=device):
                self.assertEqual(self.pick(device), (0, udid))

    def test_a_missing_device_is_empty_not_another_one(self):
        only_first = {"devices": {"r": [{"name": "iPhone 18 Pro", "udid": "FIRST"}]}}
        for device in ("iphone", "ipad"):
            with self.subTest(device=device):
                self.assertEqual(self.pick(device, only_first), (0, ""))

    def test_an_unknown_device_fails(self):
        self.assertNotEqual(self.pick("watch")[0], 0)


if __name__ == "__main__":
    unittest.main()
