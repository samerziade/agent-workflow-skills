#!/usr/bin/env bash
# Sourced by each case's scaffold.sh. Builds the fixture as a REAL git repository in
# the current directory (the run's empty workspace), because scripts/profile-path.sh
# resolves the profile from `git worktree list`. Nothing here talks to a network,
# tracker or forge: the only remote is a fake URL that is never fetched.
set -euo pipefail

FIXTURES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# fixture_copy <dir under fixtures/> — copy a fixture tree (dotfiles included) into the workspace.
fixture_copy() {
  cp -R "$FIXTURES/$1/." .
}

# fixture_repo [remote-url] — git init on main, local identity, no signing, optional fake remote.
fixture_repo() {
  git init -q -b main .
  git config user.name "Flow Eval"
  git config user.email "flow-eval@example.com"
  git config commit.gpgsign false
  git config tag.gpgsign false
  if [ -n "${1:-}" ]; then git remote add origin "$1"; fi
}

# fixture_commit <message> — commit everything in the workspace.
fixture_commit() {
  git add -A
  git commit -q -m "$1"
}
