#!/usr/bin/env bash
# Print the absolute path of the project's flow profile: <main worktree>/.claude/workflow.
# Always resolved against the MAIN worktree, whichever worktree we are standing in.
#
#   usage: profile-path.sh
#
# Exit 0 and print the path when the directory contains README.md; otherwise print a
# pointer to /flow:init on stderr and exit 3.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SCRIPT_DIR/worktree-lib.sh"

MAIN_WT="$(wt_main)"
MAIN_WT="${MAIN_WT%/}"
P="$MAIN_WT/.claude/workflow"

if [ -f "$P/README.md" ]; then
  printf '%s\n' "$P"
  exit 0
fi

echo "no flow profile at $P — run /flow:init" >&2
exit 3
