"""Tests for tools/website-whats-new.py. Run from the repo root: python3 -m unittest tools/test_website_whats_new.py"""
import datetime, importlib.util, os, unittest

_spec = importlib.util.spec_from_file_location(
    "wn", os.path.join(os.path.dirname(os.path.abspath(__file__)), "website-whats-new.py"))
wn = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(wn)


class RenderTests(unittest.TestCase):
    def test_escapes_and_curls_quotes_like_behind_the_build(self):
        out = wn.render([(datetime.date(2026, 11, 10), 'Tap "Made it" & it\'s <done>')])
        self.assertIn("Tap “Made it” &amp; it’s &lt;done&gt;", out)
        self.assertIn('<time datetime="2026-11-10">10 Nov</time>', out)


if __name__ == "__main__":
    unittest.main()
