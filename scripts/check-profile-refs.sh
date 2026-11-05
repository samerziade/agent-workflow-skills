#!/usr/bin/env bash
# Profile files referenced in skills/ + agents/ (as .claude/workflow/<x>.md or <profile>/<x>.md)
# must equal the files in skills/init/templates/. References inside templates/ do not count. reviewers/ references are exempt.
# Unknown refs: every file except templates/ is checked, including skills/init/SKILL.md.
# Orphans: only consumers count, so all of skills/init/ is excluded (init writes every profile
# file, which would make the orphan gate vacuous).
# FLOW_ALLOW_ORPHANS=1 downgrades orphan templates to warnings.
# Usage: check-profile-refs.sh [root]
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT" || exit 1

REF='(\.claude/workflow|<profile>)/[A-Za-z0-9_-]+\.md'
TPL=skills/init/templates

dirs=""
for d in skills agents; do [ -d "$d" ] && dirs="$dirs $d"; done

fail=0
if [ -n "$dirs" ]; then
  # shellcheck disable=SC2086
  while IFS= read -r hit; do
    path="${hit%%:*}"; rest="${hit#*:}"; line="${rest%%:*}"; ref="${rest#*:}"
    x="${ref##*/}"; x="${x%.md}"
    if [ ! -f "$TPL/$x.md" ]; then
      printf '%s:%s: unknown profile file: %s\n' "$path" "$line" "$x"
      fail=1
    fi
  done < <(grep -rnoE --exclude-dir=templates -- "$REF" $dirs 2>/dev/null)
fi

if [ -d "$TPL" ]; then
  for t in "$TPL"/*.md; do
    [ -f "$t" ] || continue
    x="$(basename "$t" .md)"
    found=0
    if [ -n "$dirs" ]; then
      # shellcheck disable=SC2086
      grep -rlE --exclude-dir=templates -- "(\.claude/workflow|<profile>)/$x\.md" $dirs 2>/dev/null \
        | grep -v '^skills/init/' | grep -q . && found=1
    fi
    if [ "$found" -eq 0 ]; then
      if [ "${FLOW_ALLOW_ORPHANS:-}" = 1 ]; then
        printf 'warning: orphan template: %s\n' "$x"
      else
        printf 'orphan template: %s\n' "$x"
        fail=1
      fi
    fi
  done
fi

exit "$fail"
