#!/usr/bin/env python3
"""Fill TestFlight's "What to Test" for the build just uploaded, so the owner sees what changed without asking.

Waits for App Store Connect to register the build (minutes after upload, sometimes over 20), then creates or updates
the build's beta localization with the notes file. Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, BUNDLE_ID,
BUILD_NUMBER, NOTES_FILE. Standard library + openssl only.
"""
import http.client
import os
import sys
import re
import time
import unicodedata
import urllib.error
import urllib.parse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc import API, call, make_token  # noqa: E402

# Apple listed build 714 between 20 and 39 minutes after its upload (runs 52813417871, 52822247594). The `notes` job's
# timeout-minutes in testflight.yml has to stay longer than this.
WAIT_SECONDS = 60 * 60
POLL_SECONDS = 30
TRIES = 4  # for a call outside the wait
NETWORK_ERRORS = (OSError, http.client.HTTPException)  # HTTPError, URLError and timeouts are all OSErrors
MAX_NOTES = 3900  # Apple's limit is 4000

# App Store Connect refuses some symbols in whatsNew with 409 INVALID_TEXT ('✕' turned 5 builds red, run 46307844416
# onwards). Accepted so far: ASCII, '•', '—'. Swap common marks for words, keep Latin letters and general punctuation,
# drop the rest; if Apple still refuses, the write is retried once as plain ASCII.
REPLACEMENTS = {"✕": "X", "✖": "X", "✗": "X", "×": "x", "→": "->", "←": "<-", "↔": "<->"}
ASCII_PUNCTUATION = {"•": "-", "—": "-", "–": "-", "‘": "'", "’": "'", "“": '"', "”": '"', "…": "..."}


def _tidy(text: str) -> str:
    return "\n".join(re.sub(r" {2,}", " ", line).rstrip() for line in text.splitlines())


def clean_notes(text: str) -> str:
    out = []
    for ch in unicodedata.normalize("NFC", text):
        ch = REPLACEMENTS.get(ch, ch)
        if len(ch) > 1 or ch == "\n" or ch == "\t" or 0x20 <= ord(ch) < 0x7F or 0xA0 <= ord(ch) < 0x250 \
                or 0x2010 <= ord(ch) <= 0x2026:
            out.append(ch)
    return _tidy("".join(out))


def ascii_notes(text: str) -> str:
    text = "".join(ASCII_PUNCTUATION.get(c, c) for c in clean_notes(text))
    return _tidy(unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode())


def _is_invalid_text(error: urllib.error.HTTPError) -> bool:
    try:
        return error.code == 409 and b"INVALID_TEXT" in error.read()
    except Exception:  # an unreadable body is not evidence of invalid text
        return False


def upsert_notes(call_fn, build_id: str, locale: str, notes: str, token: str) -> str:
    """Write cleaned notes; if Apple still refuses a character (409 INVALID_TEXT), write them once more as ASCII.
    Returns the text Apple accepted."""
    sent = clean_notes(notes)[:MAX_NOTES]
    try:
        _upsert(call_fn, build_id, locale, sent, token)
        return sent
    except urllib.error.HTTPError as e:
        if not _is_invalid_text(e):
            raise
        print("App Store Connect refused a character in the notes (409 INVALID_TEXT); retrying as plain ASCII.")
        sent = ascii_notes(notes)[:MAX_NOTES]
        _upsert(call_fn, build_id, locale, sent, token)
        return sent


def _upsert(call_fn, build_id: str, locale: str, notes: str, token: str) -> None:
    """Create or update the build's beta localization. App Store Connect can create one itself between our GET and
    POST; that POST then returns 409, so re-read and PATCH the one that now exists."""
    def existing():
        return call_fn("GET", f"{API}/builds/{build_id}/betaBuildLocalizations", token).get("data", [])

    def patch(locs) -> None:
        loc = next((l for l in locs if l.get("attributes", {}).get("locale") == locale), locs[0])
        call_fn("PATCH", f"{API}/betaBuildLocalizations/{loc['id']}", token, {"data": {
            "type": "betaBuildLocalizations", "id": loc["id"], "attributes": {"whatsNew": notes}}})

    locs = existing()
    if locs:
        patch(locs)
        return
    try:
        call_fn("POST", f"{API}/betaBuildLocalizations", token, {"data": {
            "type": "betaBuildLocalizations", "attributes": {"locale": locale, "whatsNew": notes},
            "relationships": {"build": {"data": {"type": "builds", "id": build_id}}}}})
    except urllib.error.HTTPError as e:
        locs = existing() if e.code == 409 else []  # INVALID_TEXT: nothing to re-read, or the PATCH fails the same
        if not locs:
            raise
        print("Localization appeared after our first look (409); updating it instead.")
        patch(locs)


def _can_pass(error: Exception) -> bool:
    """A failure worth another try: 401 (one in 18 minutes of good polls ended run 52594422297), 429, 5xx, no reply."""
    return not isinstance(error, urllib.error.HTTPError) or error.code in (401, 429) or error.code >= 500


def _retrying(work):
    for tries_left in range(TRIES - 1, -1, -1):
        try:
            return work()
        except NETWORK_ERRORS as e:
            if not tries_left or not _can_pass(e):
                raise
            print(f"App Store Connect call failed ({e!r}); trying again…")
        time.sleep(POLL_SECONDS)


def find_build(call_fn, new_token, app_id: str, build_number: str, sleep=None, now=None):
    """Poll until Apple lists the build; returns None at the limit."""
    build_query = urllib.parse.urlencode({"filter[app]": app_id, "filter[version]": build_number, "limit": 1})
    sleep, now = sleep or time.sleep, now or time.time  # read here, so a test's fake clock is used
    deadline = now() + WAIT_SECONDS
    while now() < deadline:
        token = new_token()  # tokens last 10 minutes; re-sign each poll
        try:
            found = call_fn("GET", f"{API}/builds?{build_query}", token).get("data", [])
            if found:
                return found[0]
            print(f"Build {build_number} not in App Store Connect yet; waiting…")
        except NETWORK_ERRORS as e:
            if not _can_pass(e):
                raise
            print(f"Looking for build {build_number} failed ({e!r}); trying again…")
        sleep(POLL_SECONDS)
    return None


def main() -> int:
    key = (os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"], os.environ["ASC_KEY_PATH"])
    notes = open(os.environ["NOTES_FILE"], encoding="utf-8").read().strip()
    build_number = os.environ["BUILD_NUMBER"]

    query = urllib.parse.urlencode({"filter[bundleId]": os.environ.get("BUNDLE_ID", "com.asadkhan.recipefinder")})
    apps = _retrying(lambda: call("GET", f"{API}/apps?{query}", make_token(*key))).get("data", [])
    if not apps:
        print("App not found in App Store Connect", file=sys.stderr)
        return 1
    app = apps[0]
    locale = app.get("attributes", {}).get("primaryLocale") or "en-GB"

    build = find_build(call, lambda: make_token(*key), app["id"], build_number)
    if build is None:
        print(f"Build {build_number} never appeared; leaving What to Test empty", file=sys.stderr)
        return 1

    # Safe to repeat whole: it looks for the localization before writing.
    sent = _retrying(lambda: upsert_notes(call, build["id"], locale, notes, make_token(*key)))
    print(f"What to Test set for build {build_number} ({locale}):\n{sent}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
