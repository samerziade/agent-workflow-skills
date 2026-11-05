#!/usr/bin/env bash
# Each recipe under recipes/<kind>/*.md must carry its required "## " headings.
# Usage: check-recipes.sh [root]
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT" || exit 1

fail=0
check_kind() { # kind, '|'-separated headings
  local kind="$1" f h
  [ -d "recipes/$kind" ] || return 0
  for f in recipes/"$kind"/*.md; do
    [ -f "$f" ] || continue
    local IFS='|'
    for h in $2; do
      if ! grep -qE -- "^## $h[[:space:]]*\$" "$f"; then
        printf '%s: missing heading: ## %s\n' "$f" "$h"
        fail=1
      fi
    done
  done
}

check_kind trackers 'Detect|Fetch|Create|Comment|Transition|Link parent|Link blocked-by|Update body|Close keyword|Search|Smoke test'
check_kind forges 'Detect|Find PR|Open PR|Request bot review|List review threads|Resolve review thread|CI status|CI rerun|Merge|Smoke test'
check_kind bot-reviewers 'Identity|Request|Settled when'
check_kind docs-patterns 'Proposal artifact|Behaviour docs|Follow-up marker location|After merge'

exit "$fail"
