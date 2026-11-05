#!/usr/bin/env bash
# Create a git worktree as a sibling of the main worktree, copy the root .env into
# it, and run the project's post-create hook if it has one.
#
#   usage: worktree-setup.sh <name> <branch>
#     name    directory under <REPO>-worktrees (e.g. issue-123, spike-wasm)
#     branch  branch to create (e.g. feat/issue-123-billing)
#
# Project-specific work (installing dependencies, provisioning databases, allocating
# ports) belongs in <repo>/.claude/worktree-hooks/post-create.sh, not here.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/worktree-lib.sh"

if [ $# -ne 2 ]; then
  echo "usage: worktree-setup.sh <name> <branch>" >&2
  exit 2
fi
NAME="$1"
BRANCH="$2"

MAIN_WT="$(wt_main)"
WORKTREES_DIR="$(wt_worktrees_dir "$MAIN_WT")"
WT="$WORKTREES_DIR/$NAME"
BASE="$(cd "$MAIN_WT" && wt_base_branch)"

# Serialize the repo-mutating git steps. `git worktree add` writes .git/config
# behind a lock git does not retry, so two agents starting together make one fail
# with "could not lock config file .git/config" — it then never reaches the rest of
# its setup and leaves a half-configured worktree behind. Held only across
# fetch+add (a second or two), never across the hook, so parallel setups still
# overlap on the slow part.
LOCK="$(wt_repo_lock_dir "$MAIN_WT")"
if ! wt_lock_acquire "$LOCK"; then
  echo "worktree-setup: timed out waiting for $LOCK (owner pid $(cat "$LOCK/pid" 2>/dev/null || echo unknown))" >&2
  exit 1
fi
# Release on ANY exit from here on, including the -e abort paths below.
trap 'wt_lock_release "$LOCK"' EXIT

# Fetch first so the base is the REMOTE tip. A local default-branch ref is only as
# fresh as the last pull into the main worktree, so branching from it can start the
# worktree one or two commits stale.
git -C "$MAIN_WT" fetch origin
# -q: `git worktree add` writes its own progress text ("branch '...' set up to
# track...", "HEAD is now at...") to stdout, which would land ahead of the report
# below and break the documented "first line is the Worktree: line" contract.
git -C "$MAIN_WT" worktree add -q "$WT" -b "$BRANCH" "$BASE"

wt_lock_release "$LOCK"
trap - EXIT

if [ -f "$MAIN_WT/.env" ]; then
  cp "$MAIN_WT/.env" "$WT/.env"
  ENV_STATUS="copied"
else
  ENV_STATUS="none in main worktree"
fi

HOOK="$MAIN_WT/.claude/worktree-hooks/post-create.sh"
if [ -x "$HOOK" ]; then
  HOOK_EXIT=0
  # 1>&2: the hook's own stdout (e.g. dependency-install output) must not land ahead
  # of the report below and break the documented "first line is the Worktree: line"
  # contract. Its diagnostics stay visible to the user — just on stderr instead.
  ( cd "$MAIN_WT" && "$HOOK" "$WT" "$MAIN_WT" "$NAME" "$WORKTREES_DIR" 1>&2 ) || HOOK_EXIT=$?
  if [ "$HOOK_EXIT" -ne 0 ]; then
    # The worktree, branch, and .env copy already happened and are deliberately left
    # in place (not rolled back) so nothing is silently discarded — but a bare retry
    # would then hit "a branch named '...' already exists" with no explanation.
    cat >&2 <<DIAG
post-create hook failed (exit $HOOK_EXIT).
Left in place for inspection:
  worktree $WT
  branch   $BRANCH
To retry, first run:
  git worktree remove $WT && git branch -D $BRANCH
DIAG
    exit "$HOOK_EXIT"
  fi
  HOOK_STATUS="ran"
else
  HOOK_STATUS="none"
fi

cat <<EOF
Worktree:  $WT
Branch:    $BRANCH (based on $BASE)
.env:      $ENV_STATUS
Hook:      post-create $HOOK_STATUS
EOF
