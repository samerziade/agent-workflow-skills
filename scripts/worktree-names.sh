#!/usr/bin/env bash
# Derive the worktree NAME and git BRANCH from a ticket ID and a slug.
#
#   usage: worktree-names.sh <type> <ticket-id|-> <slug-or-name>
#
#   type       feat | fix | refactor | chore | docs | test
#   ticket-id  numeric (1234), keyed (ENG-123), or "-" for no ticket
#
# Prints two lines:  NAME=<name>  and  BRANCH=<branch>.
#   1234    -> NAME=issue-1234  BRANCH=<type>/issue-1234-<slug>
#   ENG-123 -> NAME=eng-123     BRANCH=<type>/eng-123-<slug>
#   -       -> NAME=<name>      BRANCH=<type>/<name>
# The slug/name is normalized: lowercase, non-alphanumerics -> "-", runs collapsed,
# trimmed, cut to 50 characters (a trailing "-" left by the cut is trimmed).
# Exit 2 on usage errors, an unknown type, a malformed id, or an empty slug/name.
set -euo pipefail

usage() { echo "usage: worktree-names.sh <type> <ticket-id|-> <slug-or-name>" >&2; exit 2; }

[ $# -eq 3 ] || usage
TYPE="$1"
ID="$2"
RAW="$3"

case "$TYPE" in
  feat|fix|refactor|chore|docs|test) ;;
  *) echo "worktree-names.sh: unknown type '$TYPE' (want feat|fix|refactor|chore|docs|test)" >&2; exit 2 ;;
esac

SLUG="$(printf '%s' "$RAW" | tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -c 'a-z0-9' '-' | LC_ALL=C tr -s '-')"
SLUG="${SLUG#-}"
SLUG="${SLUG%-}"
SLUG="$(printf '%s' "$SLUG" | cut -c1-50)"
SLUG="${SLUG%-}"
if [ -z "$SLUG" ]; then
  echo "worktree-names.sh: slug/name '$RAW' is empty after normalisation" >&2
  exit 2
fi

if [ "$ID" = "-" ]; then
  printf 'NAME=%s\nBRANCH=%s/%s\n' "$SLUG" "$TYPE" "$SLUG"
elif printf '%s' "$ID" | grep -Eq '^[0-9]+$'; then
  printf 'NAME=issue-%s\nBRANCH=%s/issue-%s-%s\n' "$ID" "$TYPE" "$ID" "$SLUG"
elif printf '%s' "$ID" | grep -Eq '^[A-Za-z][A-Za-z0-9]*-[0-9]+$'; then
  LID="$(printf '%s' "$ID" | tr '[:upper:]' '[:lower:]')"
  printf 'NAME=%s\nBRANCH=%s/%s-%s\n' "$LID" "$TYPE" "$LID" "$SLUG"
else
  echo "worktree-names.sh: unrecognised ticket id '$ID' (want 1234, ENG-123, or -)" >&2
  exit 2
fi
