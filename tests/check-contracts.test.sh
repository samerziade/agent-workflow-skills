#!/usr/bin/env bash
# Tests for scripts/check-contracts.sh.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/test-helpers.sh"
CHECK="$HERE/../scripts/check-contracts.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/skills/x" "$tmp/tests/contracts/skills/x"
printf 'hello ${CLAUDE_PLUGIN_ROOT}/x world\n' > "$tmp/skills/x/SKILL.md"

printf '${CLAUDE_PLUGIN_ROOT}/x\n\nhello\n' > "$tmp/tests/contracts/skills/x/SKILL.md.txt"
out="$(bash "$CHECK" "$tmp" 2>&1)"; check "present lines pass" "$?" 0

printf 'hello\nnot there at all\n' > "$tmp/tests/contracts/skills/x/SKILL.md.txt"
out="$(bash "$CHECK" "$tmp" 2>&1)"; rc=$?
check "absent line fails" "$rc" 1
case "$out" in *"SKILL.md.txt:2:"*"not there at all"*) ok "names the line";; *) fail "names the line (got: $out)";; esac

printf 'a\n' > "$tmp/tests/contracts/skills/nope.md.txt"
printf 'hello\n' > "$tmp/tests/contracts/skills/x/SKILL.md.txt"
out="$(bash "$CHECK" "$tmp" 2>&1)"; rc=$?
check "missing target fails" "$rc" 1
case "$out" in *"missing: skills/nope.md"*) ok "reports missing";; *) fail "reports missing (got: $out)";; esac

mkdir -p "$tmp/e"; bash "$CHECK" "$tmp/e" >/dev/null 2>&1; check "no contracts dir ok" "$?" 0
finish
