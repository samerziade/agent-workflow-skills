#!/usr/bin/env bash
# Scaffold: runs in the empty workspace before Claude starts (only with --scaffold).
set -euo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../fixtures" 2>/dev/null && pwd)/lib.sh"
[ -f "$LIB" ] || { echo "scaffold: fixtures/lib.sh not found beside the case (looked at $LIB)" >&2; exit 1; }
. "$LIB"

# The greet repo with a complete, smoke-tested profile whose tracker is a local stub
# (tickets/<number>.md) and whose tracker.md says `delegation: inline`.
fixture_copy repo-greet
mkdir -p .claude/workflow tickets
cp "$FIXTURES"/profile-base/*.md .claude/workflow/
cp "$FIXTURES"/profile-inline/*.md .claude/workflow/
cp "$FIXTURES"/tickets/*.md tickets/
fixture_repo https://github.com/example/flow-fixture.git
fixture_commit "chore: initial commit"
