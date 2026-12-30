"""Tests for set_whats_new.upsert_notes and asc.call's error reporting. Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_set_whats_new.py'"""
import contextlib
import http.client
import io
import os
import pathlib
import re
import sys
import tempfile
import unittest
import urllib.error
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc  # noqa: E402
import set_whats_new  # noqa: E402
from set_whats_new import WAIT_SECONDS, ascii_notes, clean_notes, find_build, upsert_notes  # noqa: E402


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


def invalid_text(url="https://x/v1/betaBuildLocalizations/l0"):
    """Apple's real reply when whatsNew has a character it refuses (runs 46307844416…47138970154)."""
    body = (b'{"errors":[{"status":"409","code":"ENTITY_ERROR.ATTRIBUTE.INVALID.INVALID_TEXT",'
            b'"detail":"Text for whatsNew contains invalid characters:\'[\xe2\x9c\x95]\'."}]}')
    return urllib.error.HTTPError(url, 409, "Conflict", {}, io.BytesIO(body))


class InvalidTextTests(unittest.TestCase):
    def test_clean_notes_replaces_the_close_mark(self):
        cleaned = clean_notes("• New: Close viewers with one shared ✕ and cancel editors")
        self.assertNotIn("✕", cleaned)
        self.assertEqual(cleaned, "• New: Close viewers with one shared X and cancel editors")

    def test_clean_notes_keeps_proven_characters_and_drops_symbols(self):
        self.assertEqual(clean_notes("• Fixed: Today → Kitchen — 🍳 fast ✓"), "• Fixed: Today -> Kitchen — fast")

    def test_ascii_notes_is_plain_ascii(self):
        folded = ascii_notes("• New: “Crème” brûlée — café… ‘ok’ ✕")
        self.assertTrue(folded.isascii(), folded)
        self.assertEqual(folded, '- New: "Creme" brulee - cafe... \'ok\' X')

    def test_notes_are_cleaned_before_sending(self):
        fake = FakeASC(existing=["en-GB"])
        with contextlib.redirect_stdout(io.StringIO()):
            upsert_notes(fake.call, "b1", "en-GB", "• New: shared ✕", "t")
        self.assertEqual(fake.calls[1][2]["data"]["attributes"]["whatsNew"], "• New: shared X")

    def test_notes_are_capped_after_cleaning(self):
        fake = FakeASC(existing=["en-GB"])
        with contextlib.redirect_stdout(io.StringIO()):
            upsert_notes(fake.call, "b1", "en-GB", "→" * 5000, "t")
        self.assertLessEqual(len(fake.calls[1][2]["data"]["attributes"]["whatsNew"]), 3900)

    def test_patch_invalid_text_retries_with_ascii(self):
        fake = FakeASC(existing=["en-GB"])
        sent = []
        def picky(method, url, token, body=None):
            if method == "PATCH":
                text = body["data"]["attributes"]["whatsNew"]
                sent.append(text)
                if not text.isascii():
                    raise invalid_text()
            return fake.call(method, url, token, body)
        with contextlib.redirect_stdout(io.StringIO()):
            upsert_notes(picky, "b1", "en-GB", "• New: brûlée — done", "t")
        self.assertEqual(sent, ["• New: brûlée — done", "- New: brulee - done"])

    def test_ascii_retry_is_capped_and_returns_what_was_sent(self):
        def picky(method, url, token, body=None):
            if method == "PATCH" and not body["data"]["attributes"]["whatsNew"].isascii():
                raise invalid_text()
            return {"data": [{"id": "l0", "attributes": {"locale": "en-GB"}}]}
        with contextlib.redirect_stdout(io.StringIO()):
            sent = upsert_notes(picky, "b1", "en-GB", "…" * 3000, "t")
        self.assertEqual(sent, "." * 3900)

    def test_decomposed_accents_are_kept(self):
        self.assertEqual(clean_notes("cafe\u0301"), "café")

    def test_post_invalid_text_retries_with_ascii(self):
        sent = []
        def picky(method, url, token, body=None):
            if method == "POST":
                text = body["data"]["attributes"]["whatsNew"]
                sent.append(text)
                if not text.isascii():
                    raise invalid_text("https://x/v1/betaBuildLocalizations")
                return {}
            return {"data": []}
        with contextlib.redirect_stdout(io.StringIO()):
            upsert_notes(picky, "b1", "en-GB", "• New: done", "t")
        self.assertEqual(sent, ["• New: done", "- New: done"])

    def test_invalid_text_twice_still_raises(self):
        def always_invalid(method, url, token, body=None):
            if method == "PATCH":
                raise invalid_text()
            return {"data": [{"id": "l0", "attributes": {"locale": "en-GB"}}]}
        with contextlib.redirect_stdout(io.StringIO()), self.assertRaises(urllib.error.HTTPError):
            upsert_notes(always_invalid, "b1", "en-GB", "notes", "t")

    def test_other_patch_conflicts_are_not_retried(self):
        patches = []
        def conflicted(method, url, token, body=None):
            if method == "PATCH":
                patches.append(body)
                raise conflict(url)
            return {"data": [{"id": "l0", "attributes": {"locale": "en-GB"}}]}
        with self.assertRaises(urllib.error.HTTPError):
            upsert_notes(conflicted, "b1", "en-GB", "notes", "t")
        self.assertEqual(len(patches), 1)


class FakeClock:
    """Time that moves only when the wait sleeps, so an hour's wait runs at once."""
    def __init__(self):
        self.now = 0

    def time(self):
        return self.now

    def sleep(self, seconds):
        self.now += seconds


def http_error(code):
    return urllib.error.HTTPError("https://x/v1/builds", code, "refused", {}, io.BytesIO(b"{}"))


class FindBuildTests(unittest.TestCase):
    BUILD = {"id": "b714", "attributes": {"version": "714"}}

    def find(self, reply):
        """Run the wait against reply(seconds since the start) -> the builds Apple lists, or an exception to raise."""
        self.clock, self.tokens, self.polls = FakeClock(), [], []

        def new_token():
            self.tokens.append(f"t{len(self.tokens)}")
            return self.tokens[-1]

        def call(method, url, token, body=None):
            self.polls.append((method, url, token))
            answer = reply(self.clock.now)
            if isinstance(answer, Exception):
                raise answer
            return {"data": answer}

        self.out = io.StringIO()
        with contextlib.redirect_stdout(self.out), contextlib.redirect_stderr(self.out):
            return find_build(call, new_token, "app1", "714", sleep=self.clock.sleep, now=self.clock.time)

    def test_a_listed_build_is_found_at_once(self):
        self.assertEqual(self.find(lambda now: [self.BUILD]), self.BUILD)
        self.assertEqual(self.clock.now, 0)
        self.assertIn("filter%5Bapp%5D=app1&filter%5Bversion%5D=714", self.polls[0][1])

    def test_a_build_listed_39_minutes_after_its_upload_is_found(self):
        """Build 714, run 52813417871: the old 20-minute wait gave up on it."""
        build = self.find(lambda now: [self.BUILD] if now >= 39 * 60 else [])
        self.assertEqual(build, self.BUILD)

    def test_every_poll_signs_a_new_token(self):
        self.find(lambda now: [self.BUILD] if now >= 60 else [])
        self.assertEqual([t for _, _, t in self.polls], ["t0", "t1", "t2"])

    def test_a_passing_failure_does_not_end_the_wait(self):
        """One 401 about 18 minutes in ended run 52594422297."""
        failures = [http_error(401), http_error(429), http_error(500), http_error(503),
                    urllib.error.URLError("no route"), TimeoutError("read timed out"),
                    http.client.RemoteDisconnected("closed"), http.client.IncompleteRead(b"")]
        for failure in failures:
            with self.subTest(failure=repr(failure)):
                build = self.find(lambda now: failure if now < 60 else [self.BUILD])
                self.assertEqual(build, self.BUILD)

    def test_a_request_apple_will_never_accept_ends_the_wait(self):
        for code in (400, 403, 404):
            with self.subTest(code=code), self.assertRaises(urllib.error.HTTPError) as ctx:
                self.find(lambda now: http_error(code))
            self.assertEqual(ctx.exception.code, code)
            self.assertEqual(len(self.polls), 1)

    def test_a_build_never_listed_ends_the_wait_at_its_limit(self):
        self.assertEqual(self.find(lambda now: []), None)
        self.assertEqual(self.clock.now, WAIT_SECONDS)

    def test_failing_to_the_end_ends_at_the_limit_and_names_the_failure(self):
        self.assertEqual(self.find(lambda now: http_error(401)), None)
        self.assertEqual(self.clock.now, WAIT_SECONDS)
        self.assertIn("401", self.out.getvalue())


class MainTests(unittest.TestCase):
    """The whole script against a fake App Store Connect that can refuse calls and list the build late."""
    def run_main(self, listed_at=0, refuse=None):
        """refuse(method, path, how many times this call was made) -> an HTTP code to fail with, or None."""
        clock, signed, self.calls, self.written = FakeClock(), [], [], []

        def make_token(*key):
            signed.append(key)
            return f"t{len(signed)}"

        def call(method, url, token, body=None):
            path = url.split("/v1/", 1)[1]
            self.assertEqual(token, f"t{len(signed)}", f"{method} {path} used an old token")
            self.calls.append((method, path))
            code = refuse and refuse(method, path, self.calls.count((method, path)))
            if code:
                raise http_error(code)
            if path.startswith("apps?"):
                return {"data": [{"id": "app1", "attributes": {"primaryLocale": "en-GB"}}]}
            if path.startswith("builds?"):
                self.assertIn("filter%5Bapp%5D=app1&filter%5Bversion%5D=714", path)
                return {"data": [{"id": "b714"}] if clock.now >= listed_at else []}
            if method == "POST":
                self.written.append((body["data"]["relationships"]["build"]["data"]["id"],
                                     body["data"]["attributes"]["whatsNew"]))
            return {"data": []}

        self.clock = clock
        with tempfile.NamedTemporaryFile("w", suffix=".txt") as notes:
            notes.write("New: soup")
            notes.flush()
            env = {"ASC_KEY_ID": "k", "ASC_ISSUER_ID": "i", "ASC_KEY_PATH": "p", "BUILD_NUMBER": "714",
                   "NOTES_FILE": notes.name}
            with mock.patch.dict(os.environ, env), mock.patch.multiple(set_whats_new, call=call, make_token=make_token), \
                    mock.patch("time.sleep", clock.sleep), mock.patch("time.time", clock.time), \
                    contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                return set_whats_new.main()

    def test_notes_are_written_to_a_build_listed_late(self):
        self.assertEqual(self.run_main(listed_at=39 * 60), 0)
        self.assertEqual(self.written, [("b714", "New: soup")])

    def test_a_build_never_listed_fails_the_run(self):
        self.assertEqual(self.run_main(listed_at=float("inf")), 1)
        self.assertEqual(self.written, [])

    def test_one_failure_before_or_after_the_wait_does_not_lose_the_notes(self):
        for method, start in (("GET", "apps?"), ("GET", "builds/b714"), ("POST", "betaBuildLocalizations")):
            for code in (401, 503):
                with self.subTest(call=start, code=code):
                    self.assertEqual(self.run_main(
                        refuse=lambda m, p, n: code if m == method and p.startswith(start) and n == 1 else None), 0)
                    self.assertEqual(self.written, [("b714", "New: soup")])

    def test_a_key_apple_refuses_fails_within_two_minutes(self):
        with self.assertRaises(urllib.error.HTTPError):
            self.run_main(refuse=lambda m, p, n: 401)
        self.assertLessEqual(self.clock.now, 120)

    def test_a_write_apple_forbids_is_not_repeated(self):
        with self.assertRaises(urllib.error.HTTPError):
            self.run_main(refuse=lambda m, p, n: 403 if m == "POST" else None)
        self.assertEqual(self.calls.count(("POST", "betaBuildLocalizations")), 1)


class WorkflowTests(unittest.TestCase):
    """testflight.yml has to leave the wait room to finish, and not hold the next upload behind it."""
    def setUp(self):
        text = (pathlib.Path(__file__).resolve().parents[1] / "workflows" / "testflight.yml").read_text()
        self.top, jobs = text.split("\njobs:\n", 1)
        self.upload, self.notes = jobs.split("\n  notes:\n", 1)

    def test_the_notes_job_outlasts_the_wait(self):
        cap = int(re.search(r"\n    timeout-minutes: (\d+)", self.notes).group(1))
        self.assertGreaterEqual(cap * 60, WAIT_SECONDS + 5 * 60)

    def test_the_notes_wait_for_this_runs_upload_and_build_number(self):
        self.assertIn("\n    needs: upload\n", self.notes)
        number = "BUILD_NUMBER: ${{ github.run_number }}"
        self.assertIn(number, self.upload)
        self.assertIn(number, self.notes)

    def test_only_the_upload_waits_its_turn(self):
        self.assertNotIn("\nconcurrency:", self.top)
        self.assertIn("\n    concurrency:\n      group: testflight\n      cancel-in-progress: false\n", self.upload)
        self.assertNotIn("concurrency:", self.notes)

    def test_poll_lines_are_printed_as_they_happen(self):
        self.assertIn("run: python3 -u .github/scripts/set_whats_new.py", self.notes)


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
