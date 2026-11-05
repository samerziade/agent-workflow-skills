#!/usr/bin/env bash
# Components are skills/*/ and agents/*.md. Cross-references in dispatch positions must be
# namespaced (flow:<name>), never bare. Prose mentions and file names are allowed.
# Usage: check-namespacing.sh [root]
ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT" || exit 1

names=""
if [ -d skills ]; then
  for d in skills/*/; do [ -d "$d" ] && names="$names $(basename "$d")"; done
fi
if [ -d agents ]; then
  for f in agents/*.md; do [ -f "$f" ] && names="$names $(basename "$f" .md)"; done
fi
[ -n "$names" ] || exit 0

files=""
[ -d skills ] && files="$(find skills -type f -name '*.md')"
[ -d agents ] && files="$files
$(find agents -maxdepth 1 -type f -name '*.md')"
[ -n "$(printf '%s' "$files" | tr -d '[:space:]')" ] || exit 0

fail=0
# shellcheck disable=SC2086
out="$(printf '%s\n' "$files" | sort | while IFS= read -r f; do
  [ -n "$f" ] || continue
  awk -v names="$names" -v file="$f" '
    BEGIN {
      n = split(names, N, " ")
      bt = "\140"; sq = "\047"; dq = "\042"
      lead = "(^|[[:space:]" bt dq sq "(])"
    }
    # Pass 1: find the closing --- of a frontmatter block that opens on line 1.
    FNR == NR {
      if (FNR == 1) { if ($0 ~ /^---[[:space:]]*$/) open = 1 }
      else if (open && !cl && $0 ~ /^---[[:space:]]*$/) cl = FNR
      next
    }
    # Pass 2: skip lines up to the close; an unterminated block is not frontmatter.
    cl && FNR <= cl { next }
    {
      for (i = 1; i <= n; i++) {
        nm = N[i]; hit = 0
        # slash command: / starts a token
        if ($0 ~ (lead "/" nm "([^A-Za-z0-9_/:.-]|\\.([^A-Za-z]|$)|$)")) hit = 1
        # backticked exact name
        if ($0 ~ (bt nm bt)) hit = 1
        # subagent_type: name
        if ($0 ~ ("subagent_type:[[:space:]]*[" dq sq "]?" nm "([^A-Za-z0-9_:-]|$)")) hit = 1
        # skill: "name" / Skill(name
        if ($0 ~ ("[Ss]kill:[[:space:]]*[" dq sq "]" nm "([^A-Za-z0-9_:-]|$)")) hit = 1
        if ($0 ~ ("Skill\\([" dq sq "]?" nm "([^A-Za-z0-9_:-]|$)")) hit = 1
        if (hit) printf "%s:%d: bare component ref: %s\n", file, FNR, nm
      }
    }' "$f" "$f"
done)"
if [ -n "$out" ]; then printf '%s\n' "$out"; fail=1; fi
exit "$fail"
