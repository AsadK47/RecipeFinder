"""Screenshots boots every device through the prepare action (build first, then boot-simulator.sh).

Its own inline boot (short quiet list, boot before build) took down 51667494842, 51673766392, 51679306145, 51683914144
and 51685674628 (2026-12-24); the first 3 runs through prepare (`device=check`) all booted.
"""
import json
import os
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
        steps = [s for s in re.split(r"\n(?=      - )", text) if "uses: ./.github/actions/prepare" in s]
        self.assertEqual(len(steps), 1)
        self.assertNotRegex(steps[0], r"(?m)^\s+(- )?if:", "prepare is skipped for some device")
        self.assertIn("device: ${{ inputs.device || 'iphone' }}", steps[0])

    def test_devices_main_never_caches_restart_without_their_widgets(self):
        self.assertIn("RESTART_FRESH: ${{ inputs.device == 'iphone' || inputs.device == 'ipad' }}", ACTION.read_text())

    def test_step_caps_leave_the_job_time_to_publish(self):
        text = WORKFLOW.read_text()
        job, *caps = [int(m) for m in re.findall(r"timeout-minutes: (\d+)", text)]
        self.assertGreaterEqual(job, sum(caps) + 5)


@unittest.skipUnless(shutil.which("jq"), "needs jq")
class DevicePickTests(unittest.TestCase):
    def pick(self, device, devices=DEVICES):
        """Runs the action's own lines, from the case on the device to the empty check, with a fake xcrun."""
        step = ACTION.read_text().split("- name: Pick simulator\n", 1)[1].split("\n    - name:", 1)[0]
        self.assertIn("DEVICE: ${{ inputs.device }}", step)
        lines = re.search(r'case "\$DEVICE" in\n.*?(?=\n\s*XCODE=)', step, re.S)
        self.assertIsNotNone(lines, "the prepare action picks no device by name")
        script = "xcrun() { printf '%s' \"$JSON\"; }\n" + lines.group(0) + '\necho "$SIM"'
        out = subprocess.run(["bash", "-eo", "pipefail", "-c", script], capture_output=True, text=True,
                             env={"DEVICE": device, "JSON": json.dumps(devices), "PATH": os.environ["PATH"]})
        return out.returncode, out.stdout.strip()

    def test_each_device_name_finds_its_simulator(self):
        for device, udid in {"": "FIRST", "check": "FIRST", "iphone": "MAX", "ipad": "IPAD13"}.items():
            with self.subTest(device=device):
                self.assertEqual(self.pick(device), (0, udid))

    def test_a_missing_device_fails_instead_of_using_another(self):
        only_first = {"devices": {"r": [{"name": "iPhone 18 Pro", "udid": "FIRST"}]}}
        for device in ("iphone", "ipad"):
            with self.subTest(device=device):
                code, output = self.pick(device, only_first)
                self.assertNotEqual(code, 0)
                self.assertIn("::error::no simulator", output)

    def test_an_unknown_device_fails(self):
        self.assertNotEqual(self.pick("watch")[0], 0)


if __name__ == "__main__":
    unittest.main()
