#!/usr/bin/env bash
# For each tests/contracts/<p>.txt, every non-blank line must occur (fixed string) in <root>/<p>.
# Usage: check-contracts.sh [root]
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT" || exit 1
[ -d tests/contracts ] || exit 0

fail=0
while IFS= read -r c; do
  p="${c#tests/contracts/}"
  p="${p%.txt}"
  if [ ! -f "$p" ]; then
    printf '%s: missing: %s\n' "$c" "$p"
    fail=1
    continue
  fi
  n=0
  while IFS= read -r l || [ -n "$l" ]; do
    n=$((n + 1))
    [ -n "$(printf '%s' "$l" | tr -d '[:space:]')" ] || continue
    if ! grep -qF -- "$l" "$p"; then
      printf '%s:%d: missing literal in %s: %s\n' "$c" "$n" "$p" "$l"
      fail=1
    fi
  done < "$c"
done < <(find tests/contracts -type f -name '*.txt' | sort)

exit "$fail"
