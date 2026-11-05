#!/usr/bin/env bash
# Shared assertions + a throwaway-repo fixture for the flow script tests.
# Sourced, never executed directly.

FAILS=0

ok()   { printf '  ok   %s\n' "$1"; }
fail() { printf '  FAIL %s\n' "$1"; FAILS=$((FAILS + 1)); }

check() {
  if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (want '$3', got '$2')"; fi
}

check_file_contains() {
  if grep -qF -- "$3" "$2" 2>/dev/null; then
    ok "$1"
  else
    fail "$1 ('$3' not found in $2)"
  fi
}

check_file_missing_text() {
  if grep -qF -- "$3" "$2" 2>/dev/null; then
    fail "$1 ('$3' unexpectedly present in $2)"
  else
    ok "$1"
  fi
}

finish() {
  if [ "$FAILS" -eq 0 ]; then
    printf 'PASS\n'; exit 0
  fi
  printf 'FAIL (%d)\n' "$FAILS"; exit 1
}

# Build <tmp>/org/myrepo — a clone of a bare remote, laid out to match the
# <ORG>/<REPO> convention. Prints the repo path.
make_repo() {
  local tmp="$1"
  git init -q --bare --initial-branch=main "$tmp/remote.git"
  mkdir -p "$tmp/org"
  git clone -q "$tmp/remote.git" "$tmp/org/myrepo" 2>/dev/null
  (
    cd "$tmp/org/myrepo"
    git config user.email test@example.com
    git config user.name Test
    git symbolic-ref HEAD refs/heads/main
    printf '.env\n' > .gitignore
    printf 'hello\n' > README.md
    printf 'SECRET=1\n' > .env
    git add .gitignore README.md
    git commit -qm init
    git push -q -u origin main
    git remote set-head origin -a >/dev/null
  )
  printf '%s\n' "$tmp/org/myrepo"
}
