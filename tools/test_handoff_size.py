"""Tests for tools/handoff-size.py. Run from the repo root: python3 -m unittest tools/test_handoff_size.py"""
import importlib.util, os, unittest

_spec = importlib.util.spec_from_file_location(
    "handoff_size", os.path.join(os.path.dirname(os.path.abspath(__file__)), "handoff-size.py"))
tool = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(tool)

HEAD = "# Backlog\n\n### Log rotation\nrule\n\n## Inbox\n- 2026-01-01 not a Log line\n\n## Log\n_Older: docs/LOG.md._\n"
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
        backlog = HEAD + entry(28, "a") + entry(26, "b") + entry(25, "c") + entry(20, "d")
        new, log, moved = tool.rotate(backlog, LOG)
        self.assertEqual(moved, 2)
        self.assertEqual(new, HEAD + entry(28, "a") + entry(26, "b"))
        self.assertEqual(log, LOG.replace(
            "## Week of 2026-12-14\n",
            "## Week of 2026-12-21\n" + entry(25, "c") + "\n## Week of 2026-12-14\n" + entry(20, "d")))

    def test_over_the_limit_the_oldest_lines_go_first(self):
        lines = [entry(28, f"n{i}") for i in range(6)] + [entry(27, "x"), entry(27, "y")]
        backlog = HEAD + "".join(lines)
        new, log, moved = tool.rotate(backlog, LOG, limit=tool.size(backlog) - 1)
        self.assertEqual((new, moved), (HEAD + "".join(lines[:-1]), 1))
        self.assertIn("## Week of 2026-12-21\n" + entry(27, "y"), log)

    def test_the_newest_lines_stay_however_long_the_rest_is(self):
        lines = [entry(28, f"n{i}") for i in range(8)]
        new, log, moved = tool.rotate(HEAD + "".join(lines), LOG, limit=0)
        self.assertEqual((new, moved), (HEAD + "".join(lines[:tool.KEEP_LINES]), 3))
        self.assertIn("## Week of 2026-12-28\n" + "".join(lines[5:]) + "\n## Week of 2026-12-14\n", log)

    def test_no_line_is_lost_or_changed(self):
        lines = [entry(28 - i % 14, f"n{i}") for i in range(40)]
        lines[7] = lines[7] + "  a second line\n"
        lines[-1] = lines[-1].rstrip("\n")
        new, log, moved = tool.rotate(HEAD + "".join(lines), LOG, limit=0)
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
        self.assertEqual(tool.rotate(backlog, LOG), (backlog, LOG, 0))
        self.assertEqual(tool.rotate(HEAD, LOG), (HEAD, LOG, 0))

    def test_a_backlog_whose_log_is_missing_or_not_last_is_refused(self):
        for text in ("# Backlog\n", HEAD + entry(28, "a") + "## Later\n"):
            with self.assertRaises(ValueError):
                tool.rotate(text, LOG)


if __name__ == "__main__":
    unittest.main()
