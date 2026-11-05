#!/usr/bin/env bash
# Tests the worktree create sequence end to end against a throwaway repo.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$TESTS_DIR/test-helpers.sh"

SETUP="$TESTS_DIR/../scripts/worktree-setup.sh"

TMP="$(mktemp -d)"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

REPO="$(make_repo "$TMP")"

printf 'worktree-setup\n'

# --- no hooks: the generic sequence alone -----------------------------------
OUT="$(cd "$REPO" && "$SETUP" issue-7 feat/issue-7-billing)"
check "exit 0 without hooks" "$?" "0"

WT="$TMP/org/myrepo-worktrees/issue-7"
check "worktree created at sibling path" "$([ -d "$WT" ] && echo yes)" "yes"
check "branch checked out" \
  "$(git -C "$WT" symbolic-ref --short HEAD)" "feat/issue-7-billing"
check "branch based on origin/main" \
  "$(git -C "$WT" rev-parse HEAD)" "$(git -C "$REPO" rev-parse origin/main)"
check ".env copied" "$(cat "$WT/.env")" "SECRET=1"
check_file_contains "report prints absolute worktree path" \
  <(printf '%s\n' "$OUT") "Worktree:  $WT"
check "report's first stdout line is exactly the Worktree line, no git chatter ahead of it" \
  "$(printf '%s\n' "$OUT" | head -n 1)" "Worktree:  $WT"

# Running from a nested dir must still anchor to the main worktree.
mkdir -p "$REPO/deep"
(cd "$REPO/deep" && "$SETUP" issue-8 feat/issue-8-x >/dev/null)
check "anchors from nested cwd" \
  "$([ -d "$TMP/org/myrepo-worktrees/issue-8" ] && echo yes)" "yes"

# --- base branch uses the detected default, not a hardcoded "origin/main" --------
# Built inline (not via make_repo, whose default branch stays "main" for later
# tasks). Mirrors worktree-lib.test.sh's trunk fixture: the bare remote's own HEAD
# must be pointed at refs/heads/trunk before cloning, or `remote set-head origin -a`
# can't resolve once "trunk" is pushed instead of "main".
git init -q --bare "$TMP/trunk-remote.git"
git -C "$TMP/trunk-remote.git" symbolic-ref HEAD refs/heads/trunk
mkdir -p "$TMP/trunkorg"
git clone -q "$TMP/trunk-remote.git" "$TMP/trunkorg/trunkrepo" 2>/dev/null
(
  cd "$TMP/trunkorg/trunkrepo"
  git config user.email test@example.com
  git config user.name Test
  git symbolic-ref HEAD refs/heads/trunk
  printf 'hello\n' > README.md
  git add README.md
  git commit -qm init
  git push -q -u origin trunk
  git remote set-head origin -a >/dev/null
)
TRUNK_REPO="$TMP/trunkorg/trunkrepo"
(cd "$TRUNK_REPO" && "$SETUP" issue-t feat/issue-t-x >/dev/null)
TRUNK_WT="$TMP/trunkorg/trunkrepo-worktrees/issue-t"
check "branch based on the detected default branch (trunk, not a hardcoded origin/main)" \
  "$(git -C "$TRUNK_WT" rev-parse HEAD)" "$(git -C "$TRUNK_REPO" rev-parse origin/trunk)"

# --- post-create hook -------------------------------------------------------
mkdir -p "$REPO/.claude/worktree-hooks"
cat > "$REPO/.claude/worktree-hooks/post-create.sh" <<'HOOK'
#!/usr/bin/env bash
echo "hook diagnostic: doing setup work"
printf '%s|%s|%s|%s|%s\n' "$1" "$2" "$3" "$4" "$PWD" > "$1/hook-args"
HOOK
chmod +x "$REPO/.claude/worktree-hooks/post-create.sh"

OUT9="$(cd "$REPO" && "$SETUP" issue-9 feat/issue-9-y)"
WT9="$TMP/org/myrepo-worktrees/issue-9"
check "hook receives WT/MAIN_WT/NAME/WORKTREES_DIR and runs in MAIN_WT" \
  "$(cat "$WT9/hook-args")" \
  "$WT9|$REPO|issue-9|$TMP/org/myrepo-worktrees|$REPO"
check "report's first stdout line stays the Worktree line even when the hook prints to stdout" \
  "$(printf '%s\n' "$OUT9" | head -n 1)" "Worktree:  $WT9"

# A hook that fails must abort setup with a non-zero exit.
cat > "$REPO/.claude/worktree-hooks/post-create.sh" <<'HOOK'
#!/usr/bin/env bash
echo "hook blew up" >&2
exit 3
HOOK
chmod +x "$REPO/.claude/worktree-hooks/post-create.sh"

HOOK_ERR="$(cd "$REPO" && "$SETUP" issue-10 feat/issue-10-z 2>&1 >/dev/null)"
check "failing hook aborts setup" "$?" "3"
WT10="$TMP/org/myrepo-worktrees/issue-10"
check_file_contains "hook-failure diagnostic names the orphaned worktree path" \
  <(printf '%s\n' "$HOOK_ERR") "$WT10"
check_file_contains "hook-failure diagnostic names the orphaned branch" \
  <(printf '%s\n' "$HOOK_ERR") "feat/issue-10-z"

# A non-executable hook is ignored rather than run.
chmod -x "$REPO/.claude/worktree-hooks/post-create.sh"
(cd "$REPO" && "$SETUP" issue-11 feat/issue-11-w >/dev/null 2>&1)
check "non-executable hook is skipped" "$?" "0"

# --- no .env in the main worktree --------------------------------------------
# make_repo always seeds a .env; build a sibling fixture without one to exercise the
# "none in main worktree" branch, which is what feeds a project hook's hard-abort path
# when the hook needs .env to provision project-specific resources.
NOENV_REPO="$(make_repo "$TMP/noenv")"
rm -f "$NOENV_REPO/.env"
OUT_NOENV="$(cd "$NOENV_REPO" && "$SETUP" issue-e feat/issue-e-x)"
check "no .env in main worktree is reported correctly" \
  "$(printf '%s\n' "$OUT_NOENV" | grep '^\.env:')" ".env:      none in main worktree"
check "worktree still created despite no .env" \
  "$([ -d "$TMP/noenv/org/myrepo-worktrees/issue-e" ] && echo yes)" "yes"
check "no .env file copied into the new worktree" \
  "$([ -f "$TMP/noenv/org/myrepo-worktrees/issue-e/.env" ] && echo yes || echo no)" "no"

# --- usage ------------------------------------------------------------------
(cd "$REPO" && "$SETUP" only-one-arg >/dev/null 2>&1)
check "bad usage exits 2" "$?" "2"

# --- concurrency ------------------------------------------------------------
# Several agents starting at once is the normal case, not an edge case. Without a
# repo-scoped lock, `git worktree add` collides on .git/config.lock (which git does
# NOT retry): one process dies with "could not lock config file .git/config", exits
# non-zero, and its worktree is left half-configured or absent. Every concurrent run
# must succeed AND land its worktree.
CC_REPO="$(make_repo "$TMP/conc")"
CC_N=6
: > "$TMP/conc-exits"
for i in $(seq 1 "$CC_N"); do
  (
    cd "$CC_REPO" && "$SETUP" "issue-c$i" "feat/issue-c$i" >/dev/null 2>&1
    printf '%s\n' "$?" >> "$TMP/conc-exits"
  ) &
done
wait

check "all concurrent setups exit 0" \
  "$(sort -u "$TMP/conc-exits" | tr -d '\n')" "0"
check "every concurrent worktree was created" \
  "$(ls "$TMP/conc/org/myrepo-worktrees" | wc -l | tr -d ' ')" "$CC_N"

finish
