#!/usr/bin/env bash
# Tests for scripts/check-namespacing.sh.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/test-helpers.sh"
CHECK="$HERE/../scripts/check-namespacing.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

# ns_case <label> <text> <want-violation-count>
ns_case() {
  rm -rf "$tmp/r"; cp -R "$HERE/fixtures/namespacing" "$tmp/r"
  mkdir -p "$tmp/r/skills/use"
  printf -- '---\nname: use\n---\n%s\n' "$2" > "$tmp/r/skills/use/SKILL.md"
  local out n
  out="$(bash "$CHECK" "$tmp/r" 2>&1)"
  n="$(printf '%s' "$out" | grep -c 'bare component ref')"
  check "$1" "$n" "$3"
}

ns_case 'slash: run /review-fanout'                    'run /review-fanout'                          1
ns_case 'backtick agent'                               'dispatch `worktree-setup`'                   1
ns_case 'subagent_type quoted'                         'subagent_type: "worktree-setup"'             1
ns_case 'subagent_type bare'                           'subagent_type: worktree-setup'               1
ns_case 'backtick skill `qa`'                          'use `qa` here'                               1
ns_case 'skill: "qa"'                                  'skill: "qa"'                                 1
ns_case 'Skill(qa'                                     'Skill(qa)'                                   1
ns_case 'slash after paren'                            'then (/init)'                                1
ns_case 'slash at line start'                          '/qa now'                                     1
ns_case 'slash /qa-extra flags only qa-extra'       'run /qa-extra'                               1
ns_case 'backtick `qa` still flags with qa-extra'   'use `qa` and `flow:qa-extra`'                1
ns_case "subagent_type single quotes"               "subagent_type: 'qa'"                         1
ns_case 'Skill("qa")'                               'Skill("qa")'                                 1
ns_case 'mid-file --- block is not frontmatter'     $'text\n---\nrun /qa\n---\nmore'            1
ns_case 'ok: /flow:review-fanout'                      'run /flow:review-fanout'                     0
ns_case 'ok: `flow:worktree-setup`'                    'dispatch `flow:worktree-setup`'              0
ns_case 'ok: subagent_type flow:'                      'subagent_type: flow:worktree-setup'          0
ns_case 'ok: skill: "flow:qa"'                         'skill: "flow:qa"'                            0
ns_case 'ok: file name qa.md'                          'read qa.md'                                  0
ns_case 'ok: path with slash'                          'read ${CLAUDE_PLUGIN_ROOT}/skills/init/templates/' 0
ns_case 'ok: prose'                                    'the init flow'                               0
ns_case 'ok: general-purpose'                          'use `general-purpose`'                       0
ns_case 'ok: security-review'                          'run /security-review'                        0
ns_case 'ok: superpowers'                              'use `superpowers:brainstorming`'             0
ns_case 'ok: path skills/qa/'                          'see skills/qa/SKILL.md'                      0

# Frontmatter is skipped: `name: qa` only counts if it were a dispatch position, and the
# frontmatter body below holds a dispatch-shaped string that must be ignored.
rm -rf "$tmp/r"; cp -R "$HERE/fixtures/namespacing" "$tmp/r"
printf -- '---\nname: qa\ndescription: use `qa` and /qa\n---\nbody\n' > "$tmp/r/skills/qa/SKILL.md"
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "frontmatter skipped" "$?" 0
# The line number is reported and is file-relative (frontmatter lines counted).
printf -- '---\nname: qa\n---\nrun /qa\n' > "$tmp/r/skills/qa/SKILL.md"
out="$(bash "$CHECK" "$tmp/r" 2>&1)"
case "$out" in *"skills/qa/SKILL.md:4: bare component ref: qa"*) ok "path:line reported";; *) fail "path:line (got: $out)";; esac
# Unterminated frontmatter is not frontmatter: the whole file is scanned.
printf -- '---\nname: qa\nrun /qa\n' > "$tmp/r/skills/qa/SKILL.md"
out="$(bash "$CHECK" "$tmp/r" 2>&1)"
case "$out" in *"skills/qa/SKILL.md:3: bare component ref: qa"*) ok "unterminated frontmatter scanned";; *) fail "unterminated frontmatter (got: $out)";; esac
# Agents are scanned too.
printf -- '---\nname: worktree-setup\n---\nrun `qa`\n' > "$tmp/r/agents/worktree-setup.md"
printf -- '---\nname: qa\n---\nbody\n' > "$tmp/r/skills/qa/SKILL.md"
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "agents scanned" "$?" 1
mkdir -p "$tmp/e"; bash "$CHECK" "$tmp/e" >/dev/null 2>&1; check "missing dirs ok" "$?" 0
finish
