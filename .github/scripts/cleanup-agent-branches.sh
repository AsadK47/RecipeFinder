#!/usr/bin/env bash
# Delete `agent/*` branches on `origin` whose changes are already on main (agents can't delete remote branches).
# "Already on main" uses patch identity (`git cherry`), so branches merged after a rebase count too. `git cherry`
# skips merge commits, so a branch carrying a merge commit main doesn't contain that changes more than a clean merge
# of its parents would (e.g. `agent/batch` with a conflict resolution) is kept until main reaches it; a plain
# catch-up merge (`git merge origin/main`) doesn't hold a landed branch back. Run from a full clone; writes a summary to $GITHUB_STEP_SUMMARY if set.
set -euo pipefail

# A repository rule may refuse some deletes (GH013): skip those and carry on. Any other push error
# still fails the run once every branch has been tried, so red keeps meaning "look at this". The lease keeps
# a branch that gained a commit since the fetch.
git fetch --prune origin '+refs/heads/agent/*:refs/remotes/origin/agent/*'
deleted=0; refused=0; failed=0; kept=0
# Prints the merge commits in origin/main..$1 whose content differs from a clean re-merge of their parents.
edited_merges() {
  local merges m diff
  merges=$(git rev-list --merges "origin/main..$1") || return 1
  for m in $merges; do
    diff=$(git show --remerge-diff --format= "$m") || return 1
    if [ -n "$diff" ]; then echo "$m"; fi
  done
}

for ref in $(git for-each-ref --format='%(refname:short)' 'refs/remotes/origin/agent/'); do
  branch="${ref#origin/}"
  # Capture first: a failed git command, or SIGPIPE from `| grep -q` under pipefail, must never read as merged.
  if ! cherry=$(git cherry origin/main "$ref") || ! merges=$(edited_merges "$ref"); then
    echo "::error::git cherry/merge check failed for $branch"
    failed=$((failed + 1))
  elif grep -q '^+' <<<"$cherry"; then
    echo "keep    $branch (has commits not on main)"
    kept=$((kept + 1))
  elif [ -n "$merges" ]; then
    echo "keep    $branch (has a merge commit with its own changes, not on main)"
    kept=$((kept + 1))
  elif out=$(git push --force-with-lease="refs/heads/$branch:$(git rev-parse "$ref")" origin --delete "$branch" 2>&1); then
    echo "delete  $branch"
    deleted=$((deleted + 1))
  elif grep -q 'GH013' <<<"$out"; then
    echo "::warning::refused $branch (repository rule GH013)"
    refused=$((refused + 1))
  else
    echo "::error::delete $branch failed: $out"
    failed=$((failed + 1))
  fi
done
summary="deleted $deleted · refused by rule $refused · failed $failed · kept $kept"
echo "$summary"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "Agent branches: $summary" >> "$GITHUB_STEP_SUMMARY"; fi
if [ "$refused" -gt 0 ] && [ "$deleted" -eq 0 ]; then
  echo "::warning::no branch could be deleted — the ruleset refuses every agent/* delete; lift it for agent/* or retire this job"
fi
[ "$failed" -eq 0 ]
