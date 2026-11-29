"""Tests for set_whats_new.upsert_notes and asc.call's error reporting. Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_set_whats_new.py'"""
import contextlib
import io
import os
import sys
import unittest
import urllib.error
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc  # noqa: E402
from set_whats_new import upsert_notes  # noqa: E402


def conflict(url="https://x/v1/betaBuildLocalizations"):
    return urllib.error.HTTPError(url, 409, "Conflict", {}, io.BytesIO(b'{"errors":[{"code":"ENTITY_ERROR"}]}'))


class FakeASC:
    """Holds the build's localizations; can make Apple create one between our GET and POST (the race in run 46228042005)."""
    def __init__(self, existing=(), race_locale=None):
        self.locs = [{"id": f"l{i}", "attributes": {"locale": loc}} for i, loc in enumerate(existing)]
        self.race_locale, self.calls = race_locale, []

    def call(self, method, url, token, body=None):
        self.calls.append((method, url.split("/v1/", 1)[1], body))
        if method == "GET":
            return {"data": list(self.locs)}
        if method == "PATCH":
            return {}
        if method == "POST":
            if self.race_locale:
                self.locs.append({"id": "apple", "attributes": {"locale": self.race_locale}})
                raise conflict()
            return {}
        raise AssertionError(method)

    def methods(self):
        return [c[0] for c in self.calls]


class UpsertTests(unittest.TestCase):
    def run_upsert(self, fake):
        with contextlib.redirect_stdout(io.StringIO()):
            upsert_notes(fake.call, "b1", "en-GB", "notes", "t")

    def test_no_localization_posts(self):
        fake = FakeASC()
        self.run_upsert(fake)
        self.assertEqual(fake.methods(), ["GET", "POST"])
        self.assertEqual(fake.calls[1][2]["data"]["attributes"], {"locale": "en-GB", "whatsNew": "notes"})

    def test_existing_locale_patches(self):
        fake = FakeASC(existing=["en-US", "en-GB"])
        self.run_upsert(fake)
        self.assertEqual(fake.methods(), ["GET", "PATCH"])
        self.assertEqual(fake.calls[1][1], "betaBuildLocalizations/l1")

    def test_conflict_on_post_regets_and_patches(self):
        fake = FakeASC(race_locale="en-GB")
        self.run_upsert(fake)
        self.assertEqual(fake.methods(), ["GET", "POST", "GET", "PATCH"])
        self.assertEqual(fake.calls[3][1], "betaBuildLocalizations/apple")
        self.assertEqual(fake.calls[3][2]["data"]["attributes"], {"whatsNew": "notes"})

    def test_conflict_with_nothing_to_patch_raises(self):
        fake = FakeASC()
        def post_conflicts(method, url, token, body=None):
            fake.calls.append((method, url, body))
            if method == "POST":
                raise conflict()
            return {"data": []}
        with self.assertRaises(urllib.error.HTTPError):
            upsert_notes(post_conflicts, "b1", "en-GB", "notes", "t")

    def test_other_errors_are_not_swallowed(self):
        def forbidden(method, url, token, body=None):
            if method == "POST":
                raise urllib.error.HTTPError(url, 403, "Forbidden", {}, io.BytesIO(b"no"))
            return {"data": []}
        with self.assertRaises(urllib.error.HTTPError) as ctx:
            upsert_notes(forbidden, "b1", "en-GB", "notes", "t")
        self.assertEqual(ctx.exception.code, 403)


class CallErrorTests(unittest.TestCase):
    def test_http_error_body_is_printed_and_still_readable(self):
        err = conflict()
        stderr = io.StringIO()
        with mock.patch("urllib.request.urlopen", side_effect=err), contextlib.redirect_stderr(stderr):
            with self.assertRaises(urllib.error.HTTPError) as ctx:
                asc.call("POST", "https://x/v1/betaBuildLocalizations", "t", {"a": 1})
        self.assertIn("409", stderr.getvalue())
        self.assertIn("ENTITY_ERROR", stderr.getvalue())
        self.assertEqual(ctx.exception.code, 409)
        self.assertIn(b"ENTITY_ERROR", ctx.exception.read())


if __name__ == "__main__":
    unittest.main()
