"""Tests for cleanup-agent-branches.sh against a local bare origin. Run from the repo root:
python3 -m unittest discover -s .github/scripts -p 'test_cleanup_agent_branches.py'"""
import os
import subprocess
import tempfile
import unittest

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cleanup-agent-branches.sh")
ENV = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
       "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@t"}
ENV.pop("GITHUB_STEP_SUMMARY", None)


class CleanupAgentBranchesTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.origin = os.path.join(self.tmp.name, "origin.git")
        self.work = os.path.join(self.tmp.name, "work")
        self.git("init", "-q", "--bare", "-b", "main", self.origin, cwd=self.tmp.name)
        self.git("clone", "-q", self.origin, self.work, cwd=self.tmp.name)
        self.commit("base", "base.txt")
        self.git("push", "-q", "origin", "main")

    def tearDown(self):
        self.tmp.cleanup()

    def git(self, *args, cwd=None):
        return subprocess.run(["git", *args], cwd=cwd or self.work, env=ENV, check=True,
                              capture_output=True, text=True).stdout.strip()

    def commit(self, message, path):
        with open(os.path.join(self.work, path), "w") as f:
            f.write(message + "\n")
        self.git("add", path)
        self.git("commit", "-q", "-m", message)

    def push_branch(self, name):
        self.git("push", "-q", "origin", f"HEAD:refs/heads/{name}")

    def run_cleanup(self):
        clone = os.path.join(self.tmp.name, "runner")
        self.git("clone", "-q", self.origin, clone, cwd=self.tmp.name)
        result = subprocess.run(["bash", SCRIPT], cwd=clone, env=ENV, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout

    def remote_agent_branches(self):
        out = self.git("ls-remote", "--heads", self.origin, "agent/*")
        return sorted(line.split("refs/heads/", 1)[1] for line in out.splitlines())

    def test_keeps_unmerged_and_deletes_rebased_branch(self):
        self.git("checkout", "-q", "-b", "agent/landed")
        self.commit("landed", "landed.txt")
        self.push_branch("agent/landed")
        self.git("checkout", "-q", "main")
        self.commit("other", "other.txt")
        self.git("cherry-pick", "agent/landed")  # landed on main after a rebase: new hash, same patch
        self.git("push", "-q", "origin", "main")
        self.git("checkout", "-q", "-b", "agent/open")
        self.commit("open", "open.txt")
        self.push_branch("agent/open")

        self.run_cleanup()

        self.assertEqual(self.remote_agent_branches(), ["agent/open"])

    def test_keeps_batch_whose_merge_commit_holds_unlanded_change(self):
        # agent/side's own commit reaches main by cherry-pick, but agent/batch's merge commit also carries a
        # conflict fix that main never got — git cherry alone reads the batch as merged.
        self.git("checkout", "-q", "-b", "agent/side")
        self.commit("side", "side.txt")
        self.push_branch("agent/side")
        self.git("checkout", "-q", "main")
        self.commit("main moves", "main.txt")
        self.git("push", "-q", "origin", "main")
        self.git("checkout", "-q", "-b", "agent/batch")
        self.git("merge", "-q", "--no-ff", "--no-commit", "agent/side")
        with open(os.path.join(self.work, "fix.txt"), "w") as f:
            f.write("conflict resolution\n")
        self.git("add", "fix.txt")
        self.git("commit", "-q", "-m", "merge side")
        self.push_branch("agent/batch")
        self.git("checkout", "-q", "main")
        self.git("cherry-pick", "agent/side")
        self.git("push", "-q", "origin", "main")

        out = self.run_cleanup()

        self.assertEqual(self.remote_agent_branches(), ["agent/batch"], out)
        self.assertIn("has a merge commit with its own changes", out)

    def test_deletes_branch_with_catch_up_merge_after_it_lands_by_rebase(self):
        # A lane merged origin/main in to catch up, then landed by rebase: main never holds that merge commit,
        # but it changed nothing a clean merge wouldn't, so the branch is done.
        self.git("checkout", "-q", "-b", "agent/catchup")
        self.commit("lane", "lane.txt")
        self.git("checkout", "-q", "main")
        self.commit("main moves", "main.txt")
        self.git("push", "-q", "origin", "main")
        self.git("checkout", "-q", "agent/catchup")
        self.git("merge", "-q", "--no-ff", "-m", "catch up", "main")
        self.push_branch("agent/catchup")
        self.git("checkout", "-q", "main")
        self.git("cherry-pick", "agent/catchup~1")
        self.git("push", "-q", "origin", "main")

        out = self.run_cleanup()

        self.assertEqual(self.remote_agent_branches(), [], out)

    def test_deletes_batch_once_main_fast_forwards_to_it(self):
        self.git("checkout", "-q", "-b", "agent/side")
        self.commit("side", "side.txt")
        self.git("checkout", "-q", "-b", "agent/batch", "main")
        self.git("merge", "-q", "--no-ff", "-m", "merge side", "agent/side")
        self.push_branch("agent/batch")
        self.git("checkout", "-q", "main")
        self.git("merge", "-q", "--ff-only", "agent/batch")
        self.git("push", "-q", "origin", "main")

        self.run_cleanup()

        self.assertEqual(self.remote_agent_branches(), [])


if __name__ == "__main__":
    unittest.main()
