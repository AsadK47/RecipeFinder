"""Tests for tools/workflow-pipefail-check.py. Run from the repo root: python3 -m unittest tools/test_workflow_pipefail_check.py"""
import importlib.util, io, os, unittest
from contextlib import redirect_stdout

_spec = importlib.util.spec_from_file_location(
    "workflow_pipefail_check",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "workflow-pipefail-check.py"))
check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check)

HEAD = "jobs:\n  a:\n    runs-on: ubuntu-latest\n    steps:\n"


class WorkflowPipefailCheckTests(unittest.TestCase):
    def test_committed_workflows_pass(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = check.main()
        self.assertEqual(code, 0, out.getvalue())

    def test_tee_without_pipefail_fails(self):
        # The testflight-capabilities-check.yml shape before the fix: a failed read ends green.
        text = HEAD + "      - name: Read\n        run: |\n          python3 x.py | tee -a \"$GITHUB_STEP_SUMMARY\"\n"
        problems = check.problems_in("w.yml", text)
        self.assertEqual(len(problems), 1)
        self.assertIn("'Read'", problems[0])

    def test_set_pipefail_passes(self):
        text = HEAD + "      - name: Read\n        run: |\n          set -o pipefail\n          python3 x.py | tee out\n"
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_shell_with_pipefail_passes(self):
        text = HEAD + "      - name: Read\n        shell: bash -eo pipefail {0}\n        run: python3 x.py | tee out\n"
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_plain_shell_bash_passes(self):
        # An explicit `shell: bash` runs as `bash --noprofile --norc -eo pipefail {0}`.
        text = HEAD + "      - name: Read\n        shell: bash\n        run: python3 x.py | tee out\n"
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_stderr_pipe_into_tee_fails(self):
        text = HEAD + "      - name: Read\n        run: python3 x.py |& tee out\n"
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_pipe_inside_comment_ignored(self):
        text = HEAD + "      - name: Read\n        run: |\n          # python3 x.py | tee out\n          python3 x.py\n"
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_logical_or_is_not_a_pipe(self):
        text = HEAD + "      - name: Read\n        run: test -n \"$x\" || exit 1\n"
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_each_failing_step_reported(self):
        step = "      - name: S{}\n        run: python3 x.py | tee out\n"
        text = HEAD + step.format(1) + step.format(2)
        self.assertEqual(len(check.problems_in("w.yml", text)), 2)


if __name__ == "__main__":
    unittest.main()
