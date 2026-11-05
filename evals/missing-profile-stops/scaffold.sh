#!/usr/bin/env bash
# Scaffold: runs in the empty workspace before Claude starts (only with --scaffold).
set -euo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../fixtures" 2>/dev/null && pwd)/lib.sh"
[ -f "$LIB" ] || { echo "scaffold: fixtures/lib.sh not found beside the case (looked at $LIB)" >&2; exit 1; }
. "$LIB"

# A git repository with code and no .claude/workflow/ profile.
fixture_copy repo-plain
fixture_repo https://github.com/example/notes-app.git
fixture_commit "chore: initial commit"
