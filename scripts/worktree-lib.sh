#!/usr/bin/env bash
# Generic git-worktree path derivation. No project-specific knowledge, no side effects.
# Sourced by worktree-setup.sh / worktree-teardown.sh and by the tests.
#
# Layout convention:
#   <ORG>/<REPO>/                 the main worktree      (REPO = its basename)
#   <ORG>/<REPO>-worktrees/<NAME> feature worktrees

# Absolute path of the repo's MAIN worktree. `git worktree list --porcelain` always
# prints it first, as an absolute path, no matter which worktree we are standing in —
# that is what anchors new worktrees beside the main one rather than beside the cwd.
wt_main() {
  local line
  line="$(git worktree list --porcelain 2>/dev/null | head -n 1)"
  if [ -z "$line" ]; then
    echo "not inside a git repository — cannot locate the main worktree" >&2
    return 1
  fi
  printf '%s\n' "${line#worktree }"
}

# Where feature worktrees live. Normally <ORG>/<REPO>-worktrees.
#
# Legacy fallback: a repo whose worktrees directory predates this convention is named
# after something else (an old project name, say). Creating a second, conventionally
# named directory beside it would silently split the worktrees in two — half in each,
# with teardown pointing at the wrong one. So when the conventional directory does
# not exist and exactly ONE *-worktrees directory sits
# beside the main worktree, that one is used. Ambiguity (zero candidates, or two or
# more) falls back to the conventional name rather than guessing.
wt_worktrees_dir() {
  local org repo conventional candidate found count
  org="$(dirname "$1")"
  repo="$(basename "$1")"
  conventional="$org/$repo-worktrees"

  if [ -d "$conventional" ]; then
    printf '%s\n' "$conventional"
    return
  fi

  count=0
  found=""
  for candidate in "$org"/*-worktrees; do
    [ -d "$candidate" ] || continue
    count=$((count + 1))
    found="$candidate"
  done

  if [ "$count" -eq 1 ]; then
    printf '%s\n' "$found"
  else
    printf '%s\n' "$conventional"
  fi
}

# The remote's default branch (e.g. origin/main, origin/master). Falls back to
# origin/main when refs/remotes/origin/HEAD is not set locally.
wt_base_branch() {
  git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || printf 'origin/main\n'
}

# --- repo-scoped mutex for git commands that mutate shared repo state ----------
#
# `git worktree add` writes .git/config (upstream tracking) behind a
# .git/config.lock that git does NOT retry: two concurrent adds in the same repo
# make one fail outright with
#   error: could not lock config file .git/config: File exists
# and exit non-zero, so that agent never reaches the rest of its setup and its
# worktree is left half-configured. git does not queue these, so we do.
#
# The lock sits beside the worktrees directory (not inside .git) and is named so
# it cannot be mistaken for a worktrees directory by wt_worktrees_dir's glob.
# mkdir is atomic, and the owning pid is recorded so a lock left by a
# hard-killed process can be taken over instead of blocking every later run.

wt_repo_lock_dir() {
  printf '%s.lock\n' "$(wt_worktrees_dir "$1")"
}

# wt_lock_acquire <lockdir> [tries]  — 0.1s between tries, default ~60s total.
wt_lock_acquire() {
  local lock="$1" tries="${2:-600}" i owner
  for ((i = 0; i < tries; i++)); do
    if mkdir "$lock" 2>/dev/null; then
      printf '%s\n' "$$" > "$lock/pid" 2>/dev/null || true
      return 0
    fi
    owner="$(cat "$lock/pid" 2>/dev/null || true)"
    if [ -n "$owner" ] && ! kill -0 "$owner" 2>/dev/null; then
      # Provably dead owner: clear it and retry through the same atomic mkdir.
      rm -f "$lock/pid" 2>/dev/null || true
      rmdir "$lock" 2>/dev/null || true
      continue
    fi
    sleep 0.1
  done
  return 1
}

wt_lock_release() {
  rm -f "$1/pid" 2>/dev/null || true
  rmdir "$1" 2>/dev/null || true
}
