#!/usr/bin/env bash
# Tests for scripts/check-recipes.sh.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/test-helpers.sh"
CHECK="$HERE/../scripts/check-recipes.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

mk() { # path, '|'-separated headings, prefix
  mkdir -p "$(dirname "$1")"; : > "$1"
  local IFS='|' h; for h in $2; do printf '%s %s\n\ntext\n\n' "${3:-##}" "$h" >> "$1"; done
}
T="Detect|Fetch|Create|Comment|Transition|Link parent|Link blocked-by|Update body|Close keyword|Search|Smoke test"

mk "$tmp/a/recipes/trackers/gh.md" "$T"
bash "$CHECK" "$tmp/a" >/dev/null 2>&1; check "full tracker passes" "$?" 0

mk "$tmp/b/recipes/trackers/gh.md" "Detect|Fetch|Create|Comment|Transition|Link blocked-by|Update body|Close keyword|Search|Smoke test"
out="$(bash "$CHECK" "$tmp/b" 2>&1)"; rc=$?
check "missing Link parent fails" "$rc" 1
case "$out" in *"recipes/trackers/gh.md"*"Link parent"*) ok "names heading";; *) fail "names heading (got: $out)";; esac

mk "$tmp/c/recipes/trackers/gh.md" "$T"
sed 's/^## Fetch/### Fetch/' "$tmp/c/recipes/trackers/gh.md" > "$tmp/c/x" && mv "$tmp/c/x" "$tmp/c/recipes/trackers/gh.md"
bash "$CHECK" "$tmp/c" >/dev/null 2>&1; check "### Fetch (wrong level) fails" "$?" 1

mk "$tmp/d/recipes/forges/gh.md" "Detect|Find PR|Open PR|Request bot review|List review threads|Resolve review thread|CI status|CI rerun|Merge|Smoke test"
mk "$tmp/d/recipes/bot-reviewers/c.md" "Identity|Request|Settled when"
mk "$tmp/d/recipes/docs-patterns/o.md" "Proposal artifact|Behaviour docs|Follow-up marker location|After merge"
bash "$CHECK" "$tmp/d" >/dev/null 2>&1; check "other kinds pass" "$?" 0

mk "$tmp/e/recipes/bot-reviewers/c.md" "Identity|Request"
bash "$CHECK" "$tmp/e" >/dev/null 2>&1; check "bot-reviewer missing heading fails" "$?" 1
mk "$tmp/f/recipes/docs-patterns/o.md" "Proposal artifact|Behaviour docs|Follow-up marker location"
bash "$CHECK" "$tmp/f" >/dev/null 2>&1; check "docs-pattern missing heading fails" "$?" 1
mk "$tmp/g/recipes/forges/gh.md" "Detect|Find PR|Open PR|Request bot review|List review threads|Resolve review thread|CI status|CI rerun|Smoke test"
bash "$CHECK" "$tmp/g" >/dev/null 2>&1; check "forge missing Merge fails" "$?" 1
mk "$tmp/i/recipes/forges/gh.md" "Detect|Open PR|Request bot review|List review threads|Resolve review thread|CI status|CI rerun|Merge|Smoke test"
out="$(bash "$CHECK" "$tmp/i" 2>&1)"; rc=$?
check "forge missing Find PR fails" "$rc" 1
case "$out" in *"recipes/forges/gh.md"*"Find PR"*) ok "names Find PR";; *) fail "names Find PR (got: $out)";; esac

mkdir -p "$tmp/h"; bash "$CHECK" "$tmp/h" >/dev/null 2>&1; check "missing dirs ok" "$?" 0
finish
