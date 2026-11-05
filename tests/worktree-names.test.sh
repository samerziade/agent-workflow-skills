#!/usr/bin/env bash
# Tests worktree-names.sh: NAME / BRANCH derivation for numeric, keyed and absent ticket IDs.
set -uo pipefail

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$TESTS_DIR/test-helpers.sh"

NAMES="$TESTS_DIR/../scripts/worktree-names.sh"

printf 'worktree-names\n'

out="$("$NAMES" feat 1234 billing-fix 2>&1)"; rc=$?
check "numeric id: exit 0" "$rc" "0"
check "numeric id: NAME" "$(printf '%s\n' "$out" | sed -n 1p)" "NAME=issue-1234"
check "numeric id: BRANCH" "$(printf '%s\n' "$out" | sed -n 2p)" "BRANCH=feat/issue-1234-billing-fix"

out="$("$NAMES" fix Eng-123 "Fix: login!" 2>&1)"; rc=$?
check "keyed id: exit 0" "$rc" "0"
check "keyed id: NAME lowercased" "$(printf '%s\n' "$out" | sed -n 1p)" "NAME=eng-123"
check "keyed id: BRANCH, slug normalized" "$(printf '%s\n' "$out" | sed -n 2p)" "BRANCH=fix/eng-123-fix-login"

out="$("$NAMES" chore - spike-wasm 2>&1)"; rc=$?
check "no ticket: exit 0" "$rc" "0"
check "no ticket: NAME" "$(printf '%s\n' "$out" | sed -n 1p)" "NAME=spike-wasm"
check "no ticket: BRANCH" "$(printf '%s\n' "$out" | sed -n 2p)" "BRANCH=chore/spike-wasm"

out="$("$NAMES" docs - "  Spike__WASM  Thing " 2>&1)"
check "name normalized: runs collapsed and trimmed" "$(printf '%s\n' "$out" | sed -n 1p)" "NAME=spike-wasm-thing"

"$NAMES" feature 1 x >/dev/null 2>&1; check "unknown type exits 2" "$?" "2"
"$NAMES" feat ENG x >/dev/null 2>&1; check "id without number exits 2" "$?" "2"
"$NAMES" feat 12ab x >/dev/null 2>&1; check "malformed id exits 2" "$?" "2"
"$NAMES" feat ENG- x >/dev/null 2>&1; check "id with empty number exits 2" "$?" "2"
"$NAMES" feat - "ÄÖ" >/dev/null 2>&1; check "non-ASCII-only slug exits 2" "$?" "2"
"$NAMES" feat 1 >/dev/null 2>&1; check "too few args exits 2" "$?" "2"
"$NAMES" feat 1 x y >/dev/null 2>&1; check "too many args exits 2" "$?" "2"

# 50-character cut, then a trailing '-' the cut leaves is trimmed.
long="abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz"
out="$("$NAMES" feat 7 "$long" 2>&1)"
check "slug cut to 50 chars" "$(printf '%s\n' "$out" | sed -n 2p)" "BRANCH=feat/issue-7-abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwx"
cutdash="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa-bbbb"  # 49 a's, '-', bbbb
out="$("$NAMES" feat - "$cutdash" 2>&1)"
check "trailing '-' after the cut is trimmed" "$(printf '%s\n' "$out" | sed -n 1p)" "NAME=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

# Empty after normalisation.
err="$("$NAMES" feat 5 '!!!' 2>&1 >/dev/null)"; rc=$?
check "empty slug exits 2" "$rc" "2"
[ -n "$err" ] && ok "empty slug explains on stderr" || fail "empty slug explains on stderr"
"$NAMES" feat - '' >/dev/null 2>&1; check "empty name exits 2" "$?" "2"

finish
