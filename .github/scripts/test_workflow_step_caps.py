"""Build & Test and Screenshots keep their failure log: uploads and cache saves are capped, and the log upload runs first.

main 50164383480 (2026-12-17): Test failed at its 12-min cap, then the uncapped "Save build cache" ran until the
job's 40-min cap cancelled the job — the job log and the "Keep logs if it fails" artifact were both lost.
Screenshots 49950860364 (2026-12-17): Capture hit its 45-min cap, the uncapped artifact upload took 2m59s and the
preview publish ran 9 min into the 65-min job cap — cancelled, "Keep logs if it fails" skipped, no xcodebuild.log.
"""
import pathlib
import re
import unittest

WORKFLOWS = pathlib.Path(__file__).resolve().parents[2] / ".github" / "workflows"
WORKFLOW = WORKFLOWS / "build.yml"
SCREENSHOTS = WORKFLOWS / "screenshots.yml"
SLOW_ACTIONS = ("actions/cache/save@", "actions/upload-artifact@", "gh release upload")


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


class LogKeepingRules:
    """Rules every log-keeping workflow follows; mixed into one TestCase per workflow."""

    WORKFLOW = WORKFLOW
    JOBS = ("test", "ui")

    def setUp(self):
        text = self.WORKFLOW.read_text()
        self.jobs = jobs_steps(text)
        self.caps = job_caps(text)

    def test_finds_the_jobs(self):
        for job in self.JOBS:
            self.assertIn(job, self.jobs)
            self.assertIn("Keep logs if it fails", [name_of(step) for step in self.jobs[job]], f"{job}: no failure log upload")

    def test_every_upload_and_cache_save_has_a_step_cap(self):
        for job, steps in self.jobs.items():
            for step in steps:
                if any(action in step for action in SLOW_ACTIONS):
                    self.assertIn("timeout-minutes:", step, f"{job}: '{name_of(step)}' has no timeout-minutes")

    def test_failure_log_upload_runs_before_any_cache_save_or_publish(self):
        for job, steps in self.jobs.items():
            names = [name_of(step) for step in steps]
            if "Keep logs if it fails" not in names:
                continue
            keep = names.index("Keep logs if it fails")
            for index, step in enumerate(steps):
                if index != keep and any(action in step for action in SLOW_ACTIONS):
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


class BuildWorkflowTests(LogKeepingRules, unittest.TestCase):
    def test_a_stopped_simulator_is_never_cached(self):
        names = [name_of(step) for steps in self.jobs.values() for step in steps]
        self.assertIn("Empty the simulator", names)
        self.assertIn("Save booted simulator", names)
        for job, steps in self.jobs.items():
            for step in steps:
                if name_of(step) in ("Empty the simulator", "Save booted simulator"):
                    self.assertIn("env.SIM_STOPPED != 'true'", step, f"{job}: '{name_of(step)}' would save a killed simulator")


class ScreenshotsWorkflowTests(LogKeepingRules, unittest.TestCase):
    WORKFLOW = SCREENSHOTS
    JOBS = ("capture",)

    def step(self, name):
        for step in self.jobs["capture"]:
            if name_of(step) == name:
                return step
        self.fail(f"no '{name}' step")

    def test_boot_stages_are_capped_inside_the_step_cap(self):
        # Boot took 7m06s and 7m39s of its 10-min cap (49950860364, 49868659054) with no stage named.
        boot = self.step("Boot simulator with a clean status bar")
        commands = [line.strip() for line in boot.splitlines() if "xcrun simctl" in line and "simctl list" not in line
                    and not line.strip().startswith(("SIM=", "[", "(", "xcrun simctl spawn"))]
        for command in commands:
            self.assertTrue(command.startswith("$W "), f"boot stage not under within.sh: {command}")
        limits = [int(n) for n in re.findall(r"\$W (\d+) ", boot)]
        self.assertGreaterEqual(len(limits), 5)
        self.assertLessEqual(sum(limits) + 60, step_cap(boot) * 60, f"stage limits {limits} + 60 s slack exceed the step cap")

    def test_capture_stops_itself_before_its_step_cap(self):
        # Capture was cut by its 45-min step cap twice (49950860364, 49868659054) with no busiest-process lines.
        capture = self.step("Capture")
        match = re.search(r"within\.sh (\d+) ", capture)
        self.assertIsNotNone(match, "Capture must run through within.sh")
        self.assertLess(int(match.group(1)), step_cap(capture) * 60)
        # The whole class passed in 2683 s (49899966538): a green run must fit, with a minute to spare.
        self.assertGreaterEqual(int(match.group(1)), 2683 + 60)

    def test_boot_and_capture_pass_their_variables_on(self):
        # boot-simulator.sh and within.sh's `bash -c` read these from the environment.
        self.assertIn("export SIM", self.step("Boot simulator with a clean status bar"))
        self.assertIn("export TESTS TEST_RUNNER_SCREENSHOT_DIR", self.step("Capture"))

    def test_capped_cache_restore_gives_up_on_its_own_first(self):
        # actions/cache waits 10 min on a slow segment by default; a step cut at its cap skips Boot and Capture.
        restore = self.step("Restore build cache")
        match = re.search(r"SEGMENT_DOWNLOAD_TIMEOUT_MINS: '(\d+)'", restore)
        self.assertIsNotNone(match, "Restore build cache needs SEGMENT_DOWNLOAD_TIMEOUT_MINS")
        self.assertLess(int(match.group(1)), step_cap(restore))
        self.assertIn("continue-on-error: true", restore)

    def test_every_step_cap_fits_the_job_cap(self):
        # The publish steps run after a cut Capture too (49950860364 lost its preview to the job cap).
        total = SETUP_SLACK
        for step in self.jobs["capture"]:
            if "actions/checkout@" in step:
                continue
            cap = step_cap(step)
            self.assertIsNotNone(cap, f"'{name_of(step)}' has no timeout-minutes")
            total += cap
        for job_cap in self.caps["capture"]:
            self.assertLessEqual(total, job_cap, f"step caps sum to {total} > job cap {job_cap}")


if __name__ == "__main__":
    unittest.main()
