"""Tests for tools/handoff-size.py. Run from the repo root: python3 -m unittest tools/test_handoff_size.py"""
import contextlib, importlib.util, io, os, tempfile, unittest
from unittest import mock

_spec = importlib.util.spec_from_file_location(
    "handoff_size", os.path.join(os.path.dirname(os.path.abspath(__file__)), "handoff-size.py"))
tool = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tool)

HEAD = "# Backlog\n\n### Log rotation\nrule\n\n## Inbox\n- 2026-01-01 not a Log line\n\n## Log\n_Older: docs/LOG.md._\n"
TODAY = tool.datetime.date(2026, 12, 28)
LOG = "# Log history\n\nintro\n\n## Week of 2026-12-14\n- 2026-12-20 · old\n\n## Week of 2026-11-30\n- 2026-12-01 · older\n"


def entry(day, name):
    return f"- 2026-12-{day:02d} · {name}\n"


class CapTests(unittest.TestCase):
    def test_a_file_at_its_cap_passes_and_one_byte_more_fails(self):
        at = {name: "x" * cap for name, cap in tool.CAPS.items()}
        self.assertEqual(tool.problems(at), [])
        for name in tool.CAPS:
            found = tool.problems({**at, name: at[name] + "x"})
            self.assertEqual(len(found), 1)
            self.assertTrue(found[0].startswith(name + " is "), found[0])

    def test_size_counts_bytes_not_characters(self):
        self.assertEqual(len(tool.problems({"WORK.md": "·" * (tool.CAPS["WORK.md"] // 2 + 1), "BACKLOG.md": ""})), 1)


class RotateTests(unittest.TestCase):
    def test_lines_older_than_three_days_move_to_their_week(self):
        kept = "".join(entry(28, f"a{i}") for i in range(4)) + entry(26, "b")
        backlog = HEAD + kept + entry(25, "c") + entry(20, "d")
        new, log, moved = tool.rotate(backlog, LOG, TODAY)
        self.assertEqual(moved, 2)
        self.assertEqual(new, HEAD + kept)
        self.assertEqual(log, LOG.replace(
            "## Week of 2026-12-14\n",
            "## Week of 2026-12-21\n" + entry(25, "c") + "\n## Week of 2026-12-14\n" + entry(20, "d")))

    def test_over_the_limit_the_oldest_lines_go_first(self):
        lines = [entry(28, f"n{i}") for i in range(6)] + [entry(27, "x"), entry(27, "y")]
        backlog = HEAD + "".join(lines)
        new, log, moved = tool.rotate(backlog, LOG, TODAY, limit=tool.size(backlog) - 1)
        self.assertEqual((new, moved), (HEAD + "".join(lines[:-1]), 1))
        self.assertIn("## Week of 2026-12-21\n" + entry(27, "y"), log)

    def test_the_newest_lines_stay_however_long_the_rest_is(self):
        lines = [entry(28, f"n{i}") for i in range(8)]
        new, log, moved = tool.rotate(HEAD + "".join(lines), LOG, TODAY, limit=0)
        self.assertEqual((new, moved), (HEAD + "".join(lines[:tool.KEEP_LINES]), 3))
        self.assertIn("## Week of 2026-12-28\n" + "".join(lines[5:]) + "\n## Week of 2026-12-14\n", log)

    def test_a_mistyped_future_date_and_a_quiet_week_leave_the_newest_lines(self):
        lines = [entry(28, f"n{i}") for i in range(7)]
        typo = HEAD + "- 2027-12-29 · typo\n" + "".join(lines)
        self.assertEqual(tool.rotate(typo, LOG, TODAY), (typo, LOG, 0))
        new, _, moved = tool.rotate(HEAD + "".join(lines), LOG, tool.datetime.date(2027, 1, 20))
        self.assertEqual((new, moved), (HEAD + "".join(lines[:tool.KEEP_LINES]), 2))

    def test_the_oldest_day_goes_first_wherever_it_sits(self):
        lines = [entry(27, "early")] + [entry(28, f"n{i}") for i in range(6)]
        backlog = HEAD + "".join(lines)
        new, _, _ = tool.rotate(backlog, LOG, TODAY, limit=tool.size(backlog) - 1)
        self.assertEqual(new, HEAD + "".join(lines[1:]))

    def test_no_line_is_lost_or_changed(self):
        lines = [entry(28 - i % 14, f"n{i}") for i in range(40)]
        lines[7] = lines[7] + "  a second line\n"
        lines[-1] = lines[-1].rstrip("\n")
        new, log, moved = tool.rotate(HEAD + "".join(lines), LOG, TODAY, limit=0)
        before = sorted((HEAD + "".join(lines) + "\n" + LOG).splitlines())
        after = sorted(line for line in (new + log).splitlines())
        self.assertEqual([x for x in after if x and not x.startswith("## Week")],
                         [x for x in before if x and not x.startswith("## Week")])
        self.assertIn(lines[7], new + log)

    def test_a_week_older_than_every_heading_goes_last(self):
        self.assertTrue(tool.insert(LOG.rstrip("\n"), [(tool.datetime.date(2026, 11, 3), "- 2026-11-03 · z\n")])
                        .endswith("- 2026-12-01 · older\n## Week of 2026-11-02\n- 2026-11-03 · z\n\n"))

    def test_nothing_to_move_changes_nothing(self):
        backlog = HEAD + entry(28, "a")
        self.assertEqual(tool.rotate(backlog, LOG, TODAY), (backlog, LOG, 0))
        self.assertEqual(tool.rotate(HEAD, LOG, TODAY), (HEAD, LOG, 0))

    def test_a_backlog_whose_log_is_missing_or_not_last_is_refused(self):
        for text in ("# Backlog\n", HEAD + entry(28, "a") + "## Later\n", HEAD + "## Log\n",
                     HEAD + "- 2026-02-30 · no such day\n"):
            with self.assertRaises(ValueError):
                tool.rotate(text, LOG, TODAY)


class CommandTests(unittest.TestCase):
    def run_main(self, args, work="short\n", backlog=HEAD, log=LOG):
        """(exit code, output, {file: text after the run}, files in the order they were written)."""
        with tempfile.TemporaryDirectory() as root:
            os.mkdir(os.path.join(root, "docs"))
            for name, text in (("WORK.md", work), ("BACKLOG.md", backlog), ("docs/LOG.md", log)):
                with open(os.path.join(root, name), "w", encoding="utf-8") as file:
                    file.write(text)
            written, real_open = [], open

            def recording_open(path, mode="r", **options):
                if "w" in mode:
                    written.append(os.path.relpath(path, root))
                return real_open(path, mode, **options)
            out = io.StringIO()
            with mock.patch.object(tool, "ROOT", root), mock.patch.object(tool, "open", recording_open, create=True), \
                    contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
                code = tool.main(args)
                files = {name: tool.read(name) for name in ("WORK.md", "BACKLOG.md", "docs/LOG.md")}
        return code, out.getvalue(), files, written

    def test_the_caps_are_the_ones_the_docs_name(self):
        self.assertEqual((tool.CAPS, tool.ROTATE_TO), ({"WORK.md": 20480, "BACKLOG.md": 163840}, 143360))

    def test_a_file_over_its_cap_fails_the_run(self):
        self.assertEqual(self.run_main([])[0], 0)
        code, out, _, _ = self.run_main([], work="x" * 20481)
        self.assertEqual(code, 1)
        self.assertIn("WORK.md is ", out)

    def test_rotate_writes_the_history_before_it_shortens_the_backlog(self):
        lines = [f"- 2020-01-0{i} · n{i}\n" for i in range(9, 0, -1)]
        code, _, files, written = self.run_main(["--rotate"], backlog=HEAD + "".join(lines))
        self.assertEqual(code, 0)
        self.assertEqual(files["BACKLOG.md"], HEAD + "".join(lines[:tool.KEEP_LINES]))
        for line in lines[tool.KEEP_LINES:]:
            self.assertIn(line, files["docs/LOG.md"])
        self.assertEqual(written, ["docs/LOG.md", "BACKLOG.md"])

    def test_an_unknown_option_changes_nothing(self):
        code, _, _, written = self.run_main(["--rotat"])
        self.assertEqual((code, written), (2, []))


if __name__ == "__main__":
    unittest.main()
