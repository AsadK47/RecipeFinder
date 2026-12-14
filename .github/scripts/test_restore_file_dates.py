"""Tests for restore_file_dates.py. Run: python3 -m unittest discover -s .github/scripts -p 'test_restore_file_dates.py'"""
import os, subprocess, tempfile, unittest

from restore_file_dates import restore


def git(cwd, *args, when=None):
    env = dict(os.environ)
    if when is not None:
        env["GIT_COMMITTER_DATE"] = env["GIT_AUTHOR_DATE"] = f"@{when} +0000"
    subprocess.run(["git", "-c", "commit.gpgsign=false", "-c", "user.name=t", "-c", "user.email=t@t", *args],
                   cwd=cwd, check=True, capture_output=True, env=env)


def write(cwd, name, text):
    with open(os.path.join(cwd, name), "w") as f:
        f.write(text)


class RestoreFileDatesTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = self.tmp.name
        git(self.repo, "init", "-q", "-b", "main")
        write(self.repo, "a.swift", "a1")
        write(self.repo, "b.swift", "b1")
        git(self.repo, "add", ".")
        git(self.repo, "commit", "-q", "-m", "base", when=1000)

    def tearDown(self):
        self.tmp.cleanup()

    def mtime(self, name):
        return int(os.path.getmtime(os.path.join(self.repo, name)))

    def test_plain_commit_stamps_its_files_with_their_commit_time(self):
        write(self.repo, "a.swift", "a2")
        git(self.repo, "commit", "-q", "-am", "a", when=2000)
        restore(self.repo)
        self.assertEqual(self.mtime("a.swift"), 2000)
        self.assertEqual(self.mtime("b.swift"), 1000)

    def test_file_changed_by_a_merge_gets_the_merge_time(self):
        # Branch commit (1500) is older than a main commit (3000) the cached build saw; the merge (4000)
        # brings the branch's change in, so the file must look newer than that build.
        git(self.repo, "checkout", "-q", "-b", "side")
        write(self.repo, "a.swift", "a-side")
        git(self.repo, "commit", "-q", "-am", "side", when=1500)
        git(self.repo, "checkout", "-q", "main")
        write(self.repo, "b.swift", "b2")
        git(self.repo, "commit", "-q", "-am", "main", when=3000)
        git(self.repo, "merge", "-q", "--no-ff", "-m", "merge", "side", when=4000)
        restore(self.repo)
        self.assertEqual(self.mtime("a.swift"), 4000)
        self.assertEqual(self.mtime("b.swift"), 3000)


if __name__ == "__main__":
    unittest.main()
