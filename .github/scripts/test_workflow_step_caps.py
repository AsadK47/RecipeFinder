"""Build & Test keeps its failure log: uploads and cache saves are capped, and the log upload runs first.

main 50164383480 (2026-12-17): Test failed at its 12-min cap, then the uncapped "Save build cache" ran until the
job's 40-min cap cancelled the job — the job log and the "Keep logs if it fails" artifact were both lost.
"""
import pathlib
import re
import unittest

WORKFLOW = pathlib.Path(__file__).resolve().parents[2] / ".github" / "workflows" / "build.yml"
SLOW_ACTIONS = ("actions/cache/save@", "actions/upload-artifact@")


def jobs_steps(text):
    """{job id: [step text, ...]} from the workflow's `jobs:` block, split on 6-space `- ` step starts."""
    body = text.split("\njobs:\n", 1)[1]
    jobs = {}
    for chunk in re.split(r"\n(?=  [A-Za-z0-9_-]+:\n)", "\n" + body):
        match = re.match(r"\n?  ([A-Za-z0-9_-]+):\n", chunk)
        if not match:
            continue
        steps = re.split(r"\n(?=      - )", chunk)[1:]
        jobs[match.group(1)] = steps
    return jobs


def job_caps(text):
    """{job id: [minutes, ...]}: every value the job's timeout-minutes can take (`a && 40 || 30` gives both)."""
    body = text.split("\njobs:\n", 1)[1]
    caps = {}
    for chunk in re.split(r"\n(?=  [A-Za-z0-9_-]+:\n)", "\n" + body):
        match = re.match(r"\n?  ([A-Za-z0-9_-]+):\n", chunk)
        cap = re.search(r"\n    timeout-minutes: (.+)", chunk)
        if match and cap:
            caps[match.group(1)] = [int(n) for n in re.findall(r"\b\d+\b", cap.group(1).split("#")[0])]
    return caps


def step_cap(step):
    match = re.search(r"\n\s+timeout-minutes: (\d+)", step)
    return int(match.group(1)) if match else None


SETUP_SLACK = 2  # job set-up + checkout: 1-11 s on 50192088242


def name_of(step):
    match = re.search(r"name: (.+)", step)
    return match.group(1).strip() if match else step.splitlines()[0].strip()


class WorkflowStepCapsTests(unittest.TestCase):
    def setUp(self):
        text = WORKFLOW.read_text()
        self.jobs = jobs_steps(text)
        self.caps = job_caps(text)

    def test_finds_the_jobs(self):
        self.assertIn("test", self.jobs)
        self.assertIn("ui", self.jobs)

    def test_every_upload_and_cache_save_has_a_step_cap(self):
        for job, steps in self.jobs.items():
            for step in steps:
                if any(action in step for action in SLOW_ACTIONS):
                    self.assertIn("timeout-minutes:", step, f"{job}: '{name_of(step)}' has no timeout-minutes")

    def test_failure_log_upload_runs_before_any_cache_save(self):
        for job, steps in self.jobs.items():
            names = [name_of(step) for step in steps]
            if "Keep logs if it fails" not in names:
                continue
            keep = names.index("Keep logs if it fails")
            for index, step in enumerate(steps):
                if "actions/cache/save@" in step:
                    self.assertLess(keep, index, f"{job}: '{name_of(step)}' runs before the failure log upload")

    def test_failure_log_upload_finishes_inside_the_job_cap(self):
        # UI shards 1/2 hit the 30-min job cap with no step cap on "UI tests" and lost their logs (50183730999).
        for job, steps in self.jobs.items():
            names = [name_of(step) for step in steps]
            if "Keep logs if it fails" not in names:
                continue
            total = SETUP_SLACK
            for step in steps[: names.index("Keep logs if it fails") + 1]:
                if "actions/checkout@" in step:
                    continue
                cap = step_cap(step)
                self.assertIsNotNone(cap, f"{job}: '{name_of(step)}' runs before the log upload with no timeout-minutes")
                total += cap
            self.assertIn(job, self.caps, f"{job}: no job timeout-minutes")
            for job_cap in self.caps[job]:
                self.assertLessEqual(total, job_cap, f"{job}: step caps up to the log upload sum to {total} > job cap {job_cap}")

    def test_simulator_stops_right_before_the_failure_log_upload(self):
        # Nightly 50213838324: UI shard 1 was cut mid-test, then its log upload and post-job steps crawled into the job
        # cap (shard 2, failed but not cut: 17 s). The simulator is stopped and the busiest processes annotated.
        for job, steps in self.jobs.items():
            names = [name_of(step) for step in steps]
            if "Keep logs if it fails" not in names:
                continue
            keep = names.index("Keep logs if it fails")
            stop = steps[keep - 1]
            self.assertEqual(name_of(stop), "Stop the simulator", f"{job}: no 'Stop the simulator' before the log upload")
            self.assertIn("if: failure() || cancelled()", stop, f"{job}: simulator stop must run on failure and cancel")
            self.assertIn(".github/scripts/stop-simulator.sh", stop)

    def test_a_stopped_simulator_is_never_cached(self):
        names = [name_of(step) for steps in self.jobs.values() for step in steps]
        self.assertIn("Empty the simulator", names)
        self.assertIn("Save booted simulator", names)
        for job, steps in self.jobs.items():
            for step in steps:
                if name_of(step) in ("Empty the simulator", "Save booted simulator"):
                    self.assertIn("env.SIM_STOPPED != 'true'", step, f"{job}: '{name_of(step)}' would save a killed simulator")


if __name__ == "__main__":
    unittest.main()
