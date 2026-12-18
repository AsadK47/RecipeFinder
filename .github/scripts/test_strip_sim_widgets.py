"""Tests for strip_sim_widgets.py (empties the cached simulator's home-screen widgets before boot). Run from the repo
root: python3 -m unittest discover -s .github/scripts -p 'test_strip_sim_widgets.py'"""
import contextlib
import io
import os
import plistlib
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "strip_sim_widgets.py")

WIDGET = {"iconType": "custom", "gridSize": "medium", "containerBundleIdentifier": "com.apple.mobilecal",
          "elements": [{"extensionBundleIdentifier": "com.apple.mobilecal.CalendarWidgetExtension",
                        "kind": "com.apple.CalendarWidget.UpNext"}]}
FOLDER = {"listType": "folder", "displayName": "Utilities",
          "iconLists": [["com.apple.compass", {"gridSize": "small", "extensionBundleIdentifier": "com.apple.x.W",
                                               "kind": "k"}]]}
STATE = {
    "iconLists": [[WIDGET, "com.apple.mobilesafari", FOLDER], ["com.apple.Preferences"]],
    "buttonBar": ["com.apple.mobilephone"],
    "todayViewWidgets": [{"extensionBundleIdentifier": "com.apple.PhotosReliveWidget", "kind": "relive"}],
}


def run(sim_dir):
    return subprocess.run([sys.executable, "-I", SCRIPT, sim_dir], capture_output=True, text=True, timeout=30)


def write_state(sim_dir, state, fmt):
    sb = os.path.join(sim_dir, "data", "Library", "SpringBoard")
    os.makedirs(sb)
    path = os.path.join(sb, "IconState.plist")
    with open(path, "wb") as f:
        plistlib.dump(state, f, fmt=fmt)
    return path


class StripSimWidgetsTests(unittest.TestCase):
    def test_removes_widgets_and_keeps_apps_and_folders(self):
        with tempfile.TemporaryDirectory() as d:
            path = write_state(d, STATE, plistlib.FMT_BINARY)
            result = run(d)
            self.assertEqual(result.returncode, 0, result.stderr)
            with open(path, "rb") as f:
                state = plistlib.load(f)
            self.assertEqual(state["iconLists"][0][0], "com.apple.mobilesafari")
            self.assertEqual(state["iconLists"][0][1]["listType"], "folder")
            self.assertEqual(state["iconLists"][0][1]["iconLists"], [["com.apple.compass"]])
            self.assertEqual(state["iconLists"][1], ["com.apple.Preferences"])
            self.assertEqual(state["buttonBar"], ["com.apple.mobilephone"])
            self.assertEqual(state["todayViewWidgets"], [])
            self.assertIn("Widgets stripped: 3", result.stdout)
            self.assertIn("CalendarWidgetExtension", result.stdout)

    def test_keeps_the_file_format(self):
        with tempfile.TemporaryDirectory() as d:
            path = write_state(d, STATE, plistlib.FMT_BINARY)
            run(d)
            with open(path, "rb") as f:
                self.assertTrue(f.read(8).startswith(b"bplist"))
        with tempfile.TemporaryDirectory() as d:
            path = write_state(d, STATE, plistlib.FMT_XML)
            run(d)
            with open(path, "rb") as f:
                self.assertTrue(f.read(5).startswith(b"<?xml"))

    def test_no_widgets_leaves_the_file_untouched(self):
        with tempfile.TemporaryDirectory() as d:
            path = write_state(d, {"iconLists": [["com.apple.mobilesafari"]]}, plistlib.FMT_BINARY)
            before = os.stat(path).st_mtime_ns
            result = run(d)
            self.assertEqual(os.stat(path).st_mtime_ns, before)
            self.assertIn("Widgets stripped: 0", result.stdout)

    def test_missing_springboard_folder_never_fails(self):
        with tempfile.TemporaryDirectory() as d:
            result = run(d)
            self.assertEqual(result.returncode, 0)
            self.assertIn("Widgets stripped: 0", result.stdout)

    def test_unreadable_plist_warns_and_never_fails(self):
        with tempfile.TemporaryDirectory() as d:
            sb = os.path.join(d, "data", "Library", "SpringBoard")
            os.makedirs(sb)
            with open(os.path.join(sb, "IconState.plist"), "wb") as f:
                f.write(b"not a plist")
            result = run(d)
            self.assertEqual(result.returncode, 0)
            self.assertIn("::warning", result.stdout)

    def test_a_failed_write_leaves_the_file_whole(self):
        sys.path.insert(0, os.path.dirname(SCRIPT))
        import strip_sim_widgets
        with tempfile.TemporaryDirectory() as d:
            path = write_state(d, STATE, plistlib.FMT_BINARY)
            with open(path, "rb") as f:
                before = f.read()
            with mock.patch.object(strip_sim_widgets.plistlib, "dumps", side_effect=ValueError("boom")), \
                    contextlib.redirect_stdout(io.StringIO()) as out:
                self.assertEqual(strip_sim_widgets.main(d), 0)
            with open(path, "rb") as f:
                self.assertEqual(f.read(), before)
            self.assertIn("::warning", out.getvalue())

    def test_lists_the_springboard_files_as_evidence(self):
        with tempfile.TemporaryDirectory() as d:
            write_state(d, STATE, plistlib.FMT_BINARY)
            result = run(d)
            self.assertIn("IconState.plist", result.stdout)
            self.assertIn("IconState keys: buttonBar, iconLists, todayViewWidgets", result.stdout)


if __name__ == "__main__":
    unittest.main()
