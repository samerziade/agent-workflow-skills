#!/usr/bin/env bash
# Tests profile-path.sh: the profile is always resolved against the MAIN worktree.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$TESTS_DIR/test-helpers.sh"

PROFILE="$TESTS_DIR/../scripts/profile-path.sh"

TMP="$(mktemp -d)"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

printf 'profile-path\n'

REPO="$(make_repo "$TMP")"

# No profile yet.
err="$(cd "$REPO" && "$PROFILE" 2>&1 >/dev/null)"; rc=$?
check "no profile: exit 3" "$rc" "3"
case "$err" in *"/flow:init"*) ok "no profile: stderr names /flow:init";; *) fail "no profile: stderr names /flow:init ('$err')";; esac

# Directory without README.md is still "no profile".
mkdir -p "$REPO/.claude/workflow"
(cd "$REPO" && "$PROFILE" >/dev/null 2>&1); check "dir without README.md: exit 3" "$?" "3"

# Profile in main (untracked there).
printf '# profile\n' > "$REPO/.claude/workflow/README.md"
out="$(cd "$REPO" && "$PROFILE" 2>&1)"; rc=$?
check "main has profile: exit 0" "$rc" "0"
check "main has profile: prints absolute path" "$out" "$REPO/.claude/workflow"

# From a feature worktree the profile is not there, yet main's path is printed.
WT="$TMP/org/myrepo-worktrees/feat-x"
(cd "$REPO" && git worktree add -q -b feat/x "$WT" >/dev/null 2>&1)
[ -e "$WT/.claude/workflow/README.md" ] && fail "fixture: feature worktree must lack the profile" || ok "fixture: feature worktree lacks the profile"
out="$(cd "$WT" && "$PROFILE" 2>&1)"; rc=$?
check "feature worktree: exit 0" "$rc" "0"
check "feature worktree: prints main's path" "$out" "$REPO/.claude/workflow"

finish
