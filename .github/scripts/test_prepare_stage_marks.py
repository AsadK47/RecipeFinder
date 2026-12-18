"""Each prepare stage leaves a ::notice:: annotation as it starts, so a wedged job still names the stage it hung in.

main 50192088242 and 50204036148 (2026-12-18): prepare ran 45 min past its 22-min step cap, the job hit its 40-min
cap and the log was lost (404); the only things kept were the step timeline and the job's annotations.
"""
import pathlib
import re
import unittest

ACTION = pathlib.Path(__file__).resolve().parents[2] / ".github" / "actions" / "prepare" / "action.yml"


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

    def test_annotations_stay_under_the_per_step_limit(self):
        # GitHub keeps at most 10 notices per step; the whole composite counts as one step of the job.
        self.assertLessEqual(ACTION.read_text().count("::notice title=prepare::"), 10)


if __name__ == "__main__":
    unittest.main()
