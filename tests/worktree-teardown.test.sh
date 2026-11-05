#!/usr/bin/env bash
# Tests the worktree teardown sequence end to end against a throwaway repo.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$TESTS_DIR/test-helpers.sh"

SETUP="$TESTS_DIR/../scripts/worktree-setup.sh"
TEARDOWN="$TESTS_DIR/../scripts/worktree-teardown.sh"

TMP="$(mktemp -d)"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT

REPO="$(make_repo "$TMP")"

printf 'worktree-teardown\n'

# --- happy path -------------------------------------------------------------
(cd "$REPO" && "$SETUP" issue-7 feat/issue-7-billing >/dev/null)
WT="$TMP/org/myrepo-worktrees/issue-7"

# Advance the remote so the ff-only pull has something to do.
(
  cd "$REPO" && printf 'more\n' >> README.md && git add README.md \
    && git commit -qm second && git push -q
  git reset -q --hard HEAD~1
)

OUT="$(cd "$REPO" && "$TEARDOWN" "$WT" feat/issue-7-billing)"
check "exit 0" "$?" "0"
check "worktree directory gone" "$([ -d "$WT" ] && echo yes || echo no)" "no"
check "branch deleted" \
  "$(git -C "$REPO" rev-parse --verify feat/issue-7-billing 2>/dev/null || echo gone)" "gone"
check "main fast-forwarded" \
  "$(git -C "$REPO" rev-parse HEAD)" "$(git -C "$REPO" rev-parse origin/main)"

# --- pre-remove hook --------------------------------------------------------
mkdir -p "$REPO/.claude/worktree-hooks"
# The marker lands OUTSIDE the repo — writing it inside would leave the main worktree
# dirty and silently suppress the ff-only pull in later cases. It also records what
# the hook OBSERVED at the moment it ran (whether the worktree's .env still existed),
# which is the only way to prove the hook actually ran before removal rather than
# merely proving the worktree is gone afterward (true regardless of ordering).
cat > "$REPO/.claude/worktree-hooks/pre-remove.sh" <<'HOOK'
#!/usr/bin/env bash
echo "hook diagnostic: doing cleanup work"
ENV_SEEN="no"
[ -f "$1/.env" ] && ENV_SEEN="yes"
printf '%s|%s|%s|%s|%s\n' "$1" "$2" "$3" "$PWD" "$ENV_SEEN" > "$2/../hook-args"
HOOK
chmod +x "$REPO/.claude/worktree-hooks/pre-remove.sh"

(cd "$REPO" && "$SETUP" issue-8 feat/issue-8-x >/dev/null)
WT8="$TMP/org/myrepo-worktrees/issue-8"
OUT8="$(cd "$REPO" && "$TEARDOWN" "$WT8" feat/issue-8-x)"
HOOK_ARGS="$(cat "$TMP/org/hook-args")"
check "hook receives WT/MAIN_WT/NAME and runs in MAIN_WT" \
  "$(printf '%s' "$HOOK_ARGS" | cut -d'|' -f1-4)" "$WT8|$REPO|issue-8|$REPO"
check "hook observed worktree .env still present when it ran" \
  "$(printf '%s' "$HOOK_ARGS" | cut -d'|' -f5)" "yes"
check "report's first stdout line stays the Worktree line even when the hook prints to stdout" \
  "$(printf '%s\n' "$OUT8" | head -n 1)" "Worktree:  removed $WT8"
rm -f "$TMP/org/hook-args"

# A failing pre-remove hook must NOT stop teardown, and the failure must be surfaced
# in the report rather than silently swallowed.
cat > "$REPO/.claude/worktree-hooks/pre-remove.sh" <<'HOOK'
#!/usr/bin/env bash
echo "cleanup failed" >&2
exit 4
HOOK
chmod +x "$REPO/.claude/worktree-hooks/pre-remove.sh"

(cd "$REPO" && "$SETUP" issue-9 feat/issue-9-y >/dev/null)
WT9="$TMP/org/myrepo-worktrees/issue-9"
OUT9="$(cd "$REPO" && "$TEARDOWN" "$WT9" feat/issue-9-y 2>/dev/null)"
check "failing pre-remove hook is non-fatal" "$?" "0"
check "worktree still removed after hook failure" \
  "$([ -d "$WT9" ] && echo yes || echo no)" "no"
check_file_contains "hook failure surfaced in report" <(printf '%s\n' "$OUT9") \
  "pre-remove failed (non-fatal)"
rm -f "$REPO/.claude/worktree-hooks/pre-remove.sh"

# --- squash merge (the -D vs -d distinction) --------------------------------
# After `git merge --squash`, git does NOT consider the source branch "merged" —
# `git branch -d` refuses with "not fully merged". This is the exact workflow this
# tool serves (PRs land squashed), so teardown must use -D or it breaks on every
# real teardown even though every OTHER fixture branch (sitting untouched at its
# base commit) is trivially "already merged" and can't tell -D and -d apart.
(cd "$REPO" && "$SETUP" issue-12 feat/issue-12-squash >/dev/null)
WT12="$TMP/org/myrepo-worktrees/issue-12"
(cd "$WT12" && printf 'squash me\n' >> feature.txt && git add feature.txt \
  && git commit -qm "feature work")
(cd "$REPO" && git merge -q --squash feat/issue-12-squash \
  && git commit -qm "squash merge issue-12")
(cd "$REPO" && "$TEARDOWN" "$WT12" feat/issue-12-squash >/dev/null)
check "squash-merged branch deleted (requires -D)" \
  "$(git -C "$REPO" rev-parse --verify feat/issue-12-squash 2>/dev/null || echo gone)" "gone"

# --- refusals ---------------------------------------------------------------
# A worktree with uncommitted tracked changes must refuse removal, not be forced.
(cd "$REPO" && "$SETUP" issue-10 feat/issue-10-z >/dev/null)
WT10="$TMP/org/myrepo-worktrees/issue-10"
printf 'dirty\n' >> "$WT10/README.md"
(cd "$REPO" && "$TEARDOWN" "$WT10" feat/issue-10-z >/dev/null 2>&1)
STATUS=$?
check "dirty worktree removal refuses" "$([ "$STATUS" -eq 0 ] && echo no || echo yes)" "yes"
check "dirty worktree still present" "$([ -d "$WT10" ] && echo yes || echo no)" "yes"
git -C "$REPO" worktree remove --force "$WT10"
git -C "$REPO" branch -D feat/issue-10-z >/dev/null 2>&1

# A dirty main worktree must skip the pull.
(cd "$REPO" && "$SETUP" issue-11 feat/issue-11-w >/dev/null)
WT11="$TMP/org/myrepo-worktrees/issue-11"
printf 'dirty main\n' >> "$REPO/README.md"
OUT11="$(cd "$REPO" && "$TEARDOWN" "$WT11" feat/issue-11-w)"
check_file_contains "dirty main skips pull" <(printf '%s\n' "$OUT11") "skipped (uncommitted changes)"
git -C "$REPO" checkout -q -- README.md

# A diverged main worktree (local unpushed commit + origin advanced independently,
# tree otherwise clean) must not let an unguarded `git pull --ff-only` kill the
# script under `set -e`: the report must still print in full and exit 0, with the
# `Main:` line reporting the failure instead of falsely claiming a pull happened.
(cd "$REPO" && "$SETUP" issue-13 feat/issue-13-div >/dev/null)
WT13="$TMP/org/myrepo-worktrees/issue-13"
(cd "$REPO" && printf 'local only\n' >> local.txt && git add local.txt \
  && git commit -qm "local-only commit")
git clone -q -b main "$TMP/remote.git" "$TMP/other-clone" 2>/dev/null
(
  cd "$TMP/other-clone" && git config user.email test@example.com && git config user.name Test \
    && printf 'origin advances\n' >> origin-only.txt && git add origin-only.txt \
    && git commit -qm "origin-only commit" && git push -q
)
OUT13="$(cd "$REPO" && "$TEARDOWN" "$WT13" feat/issue-13-div)"
check "exit 0 despite diverged main" "$?" "0"
check_file_contains "Main line reports failed pull, not a fabricated success" \
  <(printf '%s\n' "$OUT13") "failed: not fast-forwardable"

# --- a worktree outside WORKTREES_DIR -------------------------------------------
# Teardown derives nothing from the conventional layout beyond the main worktree, so a
# worktree created by hand somewhere else must still tear down cleanly rather than be
# refused or half-removed.
mkdir -p "$TMP/elsewhere"
git -C "$REPO" worktree add -q -b feat/issue-15-external "$TMP/elsewhere/issue-15" origin/main
EXTERNAL_WT="$TMP/elsewhere/issue-15"
(cd "$REPO" && "$TEARDOWN" "$EXTERNAL_WT" feat/issue-15-external >/dev/null)
check "exit 0 for a worktree outside the worktrees dir" "$?" "0"
check "external worktree removed" "$([ -d "$EXTERNAL_WT" ] && echo yes || echo no)" "no"
check "external branch deleted" \
  "$(git -C "$REPO" rev-parse --verify feat/issue-15-external 2>/dev/null || echo gone)" "gone"

# --- usage ------------------------------------------------------------------
(cd "$REPO" && "$TEARDOWN" only-one-arg >/dev/null 2>&1)
check "bad usage exits 2" "$?" "2"

finish
