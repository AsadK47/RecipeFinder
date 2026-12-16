"""Tests for tools/workflow-key-cleanup-check.py. Run from the repo root: python3 -m unittest tools/test_workflow_key_cleanup_check.py"""
import importlib.util, io, os, unittest
from contextlib import redirect_stdout

_spec = importlib.util.spec_from_file_location(
    "workflow_key_cleanup_check",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "workflow-key-cleanup-check.py"))
check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check)

HEAD = "jobs:\n  a:\n    runs-on: ubuntu-latest\n    steps:\n"
WRITE = ('      - name: Write key\n        run: |\n          KEY_PATH="$RUNNER_TEMP/AuthKey_${ASC_KEY_ID}.p8"\n'
         '          printf \'%s\\n\' "$ASC_KEY_P8" > "$KEY_PATH"\n')


class WorkflowKeyCleanupCheckTests(unittest.TestCase):
    def test_committed_workflows_pass(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = check.main()
        self.assertEqual(code, 0, out.getvalue())

    def test_trap_in_same_step_passes(self):
        text = HEAD + WRITE + "          trap 'rm -f \"$KEY_PATH\"' EXIT\n          python3 x.py | tee out\n"
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_rm_after_command_fails(self):
        # The beta-status shape: a failing pipefail command exits the step before the rm runs.
        text = HEAD + WRITE + "          set -o pipefail\n          python3 x.py | tee out\n          rm -f \"$KEY_PATH\"\n"
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_no_cleanup_fails(self):
        text = HEAD + WRITE + "          python3 x.py\n"
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_always_step_later_in_job_passes(self):
        text = (HEAD + WRITE + '          echo "ASC_KEY_PATH=$KEY_PATH" >> "$GITHUB_ENV"\n'
                "      - name: Use\n        run: python3 x.py\n"
                "      - name: Remove API key\n        if: always()\n        run: rm -f \"$ASC_KEY_PATH\"\n")
        self.assertEqual(check.problems_in("w.yml", text), [])

    def test_always_step_in_another_job_fails(self):
        text = (HEAD + WRITE + '          echo "ASC_KEY_PATH=$KEY_PATH" >> "$GITHUB_ENV"\n'
                "  b:\n    runs-on: ubuntu-latest\n    steps:\n"
                "      - name: Remove API key\n        if: always()\n        run: rm -f \"$ASC_KEY_PATH\"\n")
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_rm_step_without_always_fails(self):
        text = (HEAD + WRITE + '          echo "ASC_KEY_PATH=$KEY_PATH" >> "$GITHUB_ENV"\n'
                "      - name: Remove API key\n        run: rm -f \"$ASC_KEY_PATH\"\n")
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_key_under_another_name_fails(self):
        text = HEAD + '      - name: Write key\n        run: |\n          P8=$RUNNER_TEMP/AuthKey_x.p8\n          python3 x.py\n'
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_commented_trap_fails(self):
        text = HEAD + WRITE + "          # trap 'rm -f \"$KEY_PATH\"' EXIT\n          python3 x.py\n"
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_steps_the_parser_misses_fail(self):
        # Steps at 4 spaces aren't parsed; the key line must still be reported, never passed silently.
        text = ("jobs: # all\n  a:\n    steps:\n    - name: Write key\n      run: |\n"
                '        KEY_PATH="$RUNNER_TEMP/AuthKey_x.p8"\n        trap \'rm -f "$KEY_PATH"\' EXIT\n')
        self.assertEqual(len(check.problems_in("w.yml", text)), 1)

    def test_committed_workflows_have_key_steps(self):
        found = 0
        for path in check.glob.glob(os.path.join(check.ROOT, ".github", "workflows", "*.yml")):
            with open(path, encoding="utf-8") as f:
                found += sum(1 for steps in check.jobs_and_steps(f.read()) for s in steps if check.key_lines(s))
        self.assertGreater(found, 0, "parser found no key-writing steps in .github/workflows")


if __name__ == "__main__":
    unittest.main()
