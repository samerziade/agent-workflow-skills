#!/usr/bin/env bash
# Scaffold: runs in the empty workspace before Claude starts (only with --scaffold).
set -euo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../fixtures" 2>/dev/null && pwd)/lib.sh"
[ -f "$LIB" ] || { echo "scaffold: fixtures/lib.sh not found beside the case (looked at $LIB)" >&2; exit 1; }
. "$LIB"

# The greet repo with a valid GitHub profile from an earlier init run, whose README
# glossary carries an entry the maintainer added by hand (quiet-hours). Its
# verification.md predates the template's `## CI-only checks` section, so the re-run
# has one topic with a real diff to show.
fixture_copy repo-greet
mkdir -p .claude/workflow
cp "$FIXTURES"/profile-base/*.md .claude/workflow/
cp "$FIXTURES"/profile-github/*.md .claude/workflow/
fixture_repo https://github.com/example/flow-fixture.git
fixture_commit "chore: initial commit"
