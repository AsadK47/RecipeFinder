"""Each prepare stage leaves a ::notice:: annotation as it starts, so a wedged job still names the stage it hung in.

main 50192088242 and 50204036148 (2026-12-18): prepare ran 45 min past its 22-min step cap, the job hit its 40-min
cap and the log was lost (404); the only things kept were the step timeline and the job's annotations.
"""
import pathlib
import re
import unittest

ACTIONS = pathlib.Path(__file__).resolve().parents[2] / ".github" / "actions"
ACTION = ACTIONS / "prepare" / "action.yml"
SCRIPTS = pathlib.Path(__file__).resolve().parent
SELECT_XCODE = ACTIONS / "select-xcode" / "action.yml"


def steps(text):
    body = text.split("\n  steps:\n", 1)[1]
    return re.split(r"\n(?=    - )", body)


class PrepareStageMarkTests(unittest.TestCase):
    def test_every_run_stage_marks_its_start(self):
        run_steps = [step for step in steps(ACTION.read_text()) if "\n      run:" in step]
        self.assertGreaterEqual(len(run_steps), 5)
        for step in run_steps:
            name = re.search(r"name: (.+)", step).group(1).strip()
            self.assertRegex(step, r'echo "::notice title=prepare::' + re.escape(name.split(" (")[0]) + " started",
                             f"'{name}' leaves no start annotation")

    def test_select_xcode_marks_its_start_and_end(self):
        # UI 4/4 of 50249498351 (job 154981224784) sat in prepare 07:36:53 -> 49-min job cap with no annotation at
        # all: the hang came before "Quiet the runner", i.e. in select-xcode, which runs first and left no mark.
        run = SELECT_XCODE.read_text().split("\n      run: |\n", 1)[1]
        first = run.strip().splitlines()[0]
        self.assertIn('echo "::notice title=prepare::Select Xcode started', first)
        self.assertIn("vm.loadavg", first)
        self.assertIn('::notice title=prepare::Select Xcode done', run)

    def test_annotations_stay_under_the_per_step_limit(self):
        # GitHub keeps at most 10 notices per step; the whole composite (select-xcode included) is one job step.
        count = ACTION.read_text().count("::notice title=prepare::")
        count += SELECT_XCODE.read_text().count("::notice title=prepare::")
        # boot-simulator.sh runs in it too, and strips widgets twice when RESTART_FRESH boots a new device twice.
        count += (SCRIPTS / "boot-simulator.sh").read_text().count("::notice title=")
        count += 2 * (SCRIPTS / "strip_sim_widgets.py").read_text().count("::notice title=")
        self.assertLessEqual(count, 10)


if __name__ == "__main__":
    unittest.main()
