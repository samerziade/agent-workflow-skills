#!/usr/bin/env bash
# Tear down a feature worktree: run the project's pre-remove hook, remove the
# worktree, delete its branch, prune, and fast-forward the main worktree when it is
# safe to do so.
#
#   usage: worktree-teardown.sh <absolute-worktree-path> <branch>
#
# The exact inverse of worktree-setup.sh. It never forces, never stashes, never merges.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/worktree-lib.sh"

if [ $# -ne 2 ]; then
  echo "usage: worktree-teardown.sh <absolute-worktree-path> <branch>" >&2
  exit 2
fi
WT="$1"
BRANCH="$2"

# Anchor to the main worktree and stand there — we must not be inside the directory
# we are about to delete.
MAIN_WT="$(wt_main)"
cd "$MAIN_WT"

NAME="$(basename "$WT")"

# Runs while the worktree (and its .env) still exists. Failure here must not strand
# the worktree, so it is reported and swallowed.
HOOK="$MAIN_WT/.claude/worktree-hooks/pre-remove.sh"
if [ -x "$HOOK" ]; then
  # 1>&2: same "first line is the report" contract as worktree-setup.sh — the hook's
  # own stdout must not land ahead of the report below.
  if ( cd "$MAIN_WT" && "$HOOK" "$WT" "$MAIN_WT" "$NAME" 1>&2 ); then
    HOOK_STATUS="ran"
  else
    HOOK_STATUS="failed (non-fatal)"
  fi
else
  HOOK_STATUS="none"
fi

# Serialize against concurrent setups/teardowns in the same repo — these mutate the
# same .git/config and worktree admin files that make a parallel `git worktree add`
# fail outright. Same lock worktree-setup.sh takes.
LOCK="$(wt_repo_lock_dir "$MAIN_WT")"
if ! wt_lock_acquire "$LOCK"; then
  echo "worktree-teardown: timed out waiting for $LOCK (owner pid $(cat "$LOCK/pid" 2>/dev/null || echo unknown))" >&2
  exit 1
fi
trap 'wt_lock_release "$LOCK"' EXIT

# Plain remove — it REFUSES when the worktree has modified tracked files or untracked
# non-ignored files. Never add --force: a refusal means real uncommitted work is there.
git worktree remove "$WT"

# -D (capital) because a squash-merged branch is not recognised as merged.
if git branch -D "$BRANCH" >/dev/null 2>&1; then
  BRANCH_STATUS="deleted"
else
  BRANCH_STATUS="already absent"
fi

git worktree prune

wt_lock_release "$LOCK"
trap - EXIT

# Refresh the main worktree ONLY when it is on the default branch with a clean tree.
# Never stash — the stash is shared across worktrees.
DEFAULT_LOCAL="$(wt_base_branch)"
DEFAULT_LOCAL="${DEFAULT_LOCAL#origin/}"
CURRENT="$(git symbolic-ref --short HEAD 2>/dev/null || echo '(detached)')"
if [ "$CURRENT" != "$DEFAULT_LOCAL" ]; then
  PULL_STATUS="skipped (on '$CURRENT', not $DEFAULT_LOCAL)"
elif [ -n "$(git status --porcelain)" ]; then
  PULL_STATUS="skipped (uncommitted changes)"
elif git pull --ff-only; then
  PULL_STATUS="pulled (--ff-only)"
else
  PULL_STATUS="failed: not fast-forwardable"
fi

cat <<EOF
Worktree:  removed $WT
Branch:    $BRANCH $BRANCH_STATUS
Hook:      pre-remove $HOOK_STATUS
Main:      $PULL_STATUS
EOF
