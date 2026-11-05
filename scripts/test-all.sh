#!/usr/bin/env bash
# Runs every test and check, then validates the plugin. Exits non-zero if anything failed.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1

fail=0

run() {
  echo "== $*"
  "$@" || { echo "FAILED: $*"; fail=1; }
}

# Test isolation only: fixture repos made by the tests must not inherit the
# user's commit signing (1Password). This never touches the user's git config
# or any real commit. Appends to any GIT_CONFIG_* entries already set.
gc_n="${GIT_CONFIG_COUNT:-0}"
export "GIT_CONFIG_KEY_$gc_n=commit.gpgsign" "GIT_CONFIG_VALUE_$gc_n=false"
gc_n=$((gc_n + 1))
export "GIT_CONFIG_KEY_$gc_n=tag.gpgsign" "GIT_CONFIG_VALUE_$gc_n=false"
gc_n=$((gc_n + 1))
export GIT_CONFIG_COUNT="$gc_n"

for f in tests/*.test.sh; do
  [ -e "$f" ] || continue
  run bash "$f"
done

for f in scripts/check-*.sh; do
  [ -e "$f" ] || continue
  run bash "$f"
done

if command -v claude >/dev/null 2>&1; then
  run claude plugin validate --strict .
  run claude plugin validate --strict .claude-plugin/marketplace.json
else
  echo "skip validate: claude not installed"
fi

if [ "$fail" -ne 0 ]; then
  echo "test-all: FAILURES"
  exit 1
fi
echo "test-all: ok"
