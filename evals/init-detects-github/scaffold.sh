#!/usr/bin/env bash
# Scaffold: runs in the empty workspace before Claude starts (only with --scaffold).
set -euo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../fixtures" 2>/dev/null && pwd)/lib.sh"
[ -f "$LIB" ] || { echo "scaffold: fixtures/lib.sh not found beside the case (looked at $LIB)" >&2; exit 1; }
. "$LIB"

# The greet repo: a GitHub remote, .github/workflows/ci.yml running `npm test`, no
# database, and no profile yet. The remote is fake; gh calls against it fail harmlessly.
fixture_copy repo-greet
fixture_repo https://github.com/example/flow-fixture.git
fixture_commit "chore: initial commit"
