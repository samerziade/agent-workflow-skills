#!/usr/bin/env bash
# Tests the pure derivation helpers in worktree-lib.sh.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$TESTS_DIR/test-helpers.sh"
. "$TESTS_DIR/../scripts/worktree-lib.sh"

TMP="$(mktemp -d)"
TMP="$(cd "$TMP" && pwd -P)"  # Normalize path for macOS (/var -> /private/var)
trap 'rm -rf "$TMP"' EXIT

REPO="$(make_repo "$TMP")"

printf 'worktree-lib\n'

# Derivation is pure string work — assert it directly.
check "worktrees dir"   "$(wt_worktrees_dir "$REPO")"    "$TMP/org/myrepo-worktrees"
check "spaces in path"  "$(wt_worktrees_dir '/a b/my repo')" "/a b/my repo-worktrees"

# wt_main must resolve the MAIN worktree from anywhere inside the repo.
mkdir -p "$REPO/deep/nested"
check "wt_main from root"   "$(cd "$REPO" && wt_main)"             "$REPO"
check "wt_main from nested" "$(cd "$REPO/deep/nested" && wt_main)" "$REPO"

# ...and fail loudly outside a repo.
mkdir -p "$TMP/notarepo"
(cd "$TMP/notarepo" && wt_main >/dev/null 2>&1)
check "wt_main outside repo exits 1" "$?" "1"

# Base branch comes from the remote HEAD.
check "base branch" "$(cd "$REPO" && wt_base_branch)" "origin/main"

# A repo whose remote HEAD is unset still yields a usable fallback.
(cd "$REPO" && git symbolic-ref -d refs/remotes/origin/HEAD >/dev/null 2>&1)
check "base branch fallback" "$(cd "$REPO" && wt_base_branch)" "origin/main"

# A repo whose default branch is NOT "main" proves wt_base_branch actually reads
# refs/remotes/origin/HEAD instead of just hardcoding "origin/main". Built inline
# (not via make_repo, whose default branch stays "main" for later tasks).
git init -q --bare "$TMP/trunk-remote.git"
# The bare remote's own HEAD defaults to git's init.defaultBranch (typically
# "main"), which would leave `remote set-head -a` unable to resolve once we
# push "trunk" instead — point it at trunk explicitly before cloning.
git -C "$TMP/trunk-remote.git" symbolic-ref HEAD refs/heads/trunk
git clone -q "$TMP/trunk-remote.git" "$TMP/trunkrepo" 2>/dev/null
(
  cd "$TMP/trunkrepo"
  git config user.email test@example.com
  git config user.name Test
  git symbolic-ref HEAD refs/heads/trunk
  printf 'hello\n' > README.md
  git add README.md
  git commit -qm init
  git push -q -u origin trunk
  git remote set-head origin -a >/dev/null
)
check "base branch non-main default" "$(cd "$TMP/trunkrepo" && wt_base_branch)" "origin/trunk"

# Legacy worktrees-directory fallback. A repo whose worktrees dir predates the
# <REPO>-worktrees convention must keep using it, rather than having a second,
# conventionally named directory appear beside it and split the worktrees in two.
LEG="$TMP/legacy"
mkdir -p "$LEG/myrepo"

# Conventional directory present → always wins, even alongside another candidate.
mkdir -p "$LEG/myrepo-worktrees" "$LEG/oldname-worktrees"
check "conventional dir wins when it exists" \
  "$(wt_worktrees_dir "$LEG/myrepo")" "$LEG/myrepo-worktrees"

# Conventional absent + exactly one candidate → adopt the legacy directory.
rmdir "$LEG/myrepo-worktrees"
check "adopts the sole legacy worktrees dir" \
  "$(wt_worktrees_dir "$LEG/myrepo")" "$LEG/oldname-worktrees"

# Ambiguous (two candidates) → refuse to guess, use the conventional name.
mkdir -p "$LEG/another-worktrees"
check "ambiguous candidates fall back to convention" \
  "$(wt_worktrees_dir "$LEG/myrepo")" "$LEG/myrepo-worktrees"

finish
