#!/usr/bin/env bash
# Tests for scripts/check-profile-refs.sh.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/test-helpers.sh"
CHECK="$HERE/../scripts/check-profile-refs.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
unset FLOW_ALLOW_ORPHANS

fresh() { rm -rf "$tmp/r"; mkdir -p "$tmp/r/skills/init/templates" "$tmp/r/skills/a" "$tmp/r/agents"; }
SK() { printf '%s\n' "$1" > "$tmp/r/skills/a/SKILL.md"; }

fresh; : > "$tmp/r/skills/init/templates/tracker.md"; SK 'Read .claude/workflow/tracker.md first.'
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check ".claude/workflow ref matches template" "$?" 0

SK 'Read <profile>/tracker.md first.'
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "<profile>/ ref matches template" "$?" 0

SK 'Read <profile>/bogus.md first.'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check "<profile>/bogus fails" "$rc" 1
case "$out" in *"skills/a/SKILL.md:1:"*"unknown profile file: bogus"*) ok "reports unknown <profile> ref";; *) fail "reports unknown (got: $out)";; esac
# the template is now an orphan too? no: tracker.md unreferenced -> orphan; only check unknown line above.

SK 'Read .claude/workflow/bogus.md first.'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check ".claude/workflow/bogus fails" "$rc" 1
case "$out" in *"unknown profile file: bogus"*) ok "reports unknown";; *) fail "reports unknown (got: $out)";; esac

SK 'Read .claude/workflow/tracker.md and .claude/workflow/reviewers/security.md and <profile>/reviewers/db.md.'
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "reviewers/ exempt" "$?" 0

SK 'See tracker.md and qa.md for details.'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check "bare names do not count (orphan + no unknown)" "$rc" 1
case "$out" in *"orphan template: tracker"*) ok "bare mention leaves orphan";; *) fail "bare mention leaves orphan (got: $out)";; esac
case "$out" in *unknown*) fail "bare name flagged unknown";; *) ok "bare name not unknown";; esac

fresh; : > "$tmp/r/skills/init/templates/tracker.md"; : > "$tmp/r/skills/init/templates/forge.md"; SK 'Read <profile>/tracker.md.'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check "orphan fails" "$rc" 1
case "$out" in *"orphan template: forge"*) ok "names orphan";; *) fail "names orphan (got: $out)";; esac
FLOW_ALLOW_ORPHANS=1 bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "orphan ok with FLOW_ALLOW_ORPHANS=1" "$?" 0
out="$(FLOW_ALLOW_ORPHANS=1 bash "$CHECK" "$tmp/r" 2>&1)"
case "$out" in *"orphan template: forge"*) ok "orphan still printed as warning";; *) fail "orphan warning (got: $out)";; esac

SK 'Read <profile>/bogus.md.'
FLOW_ALLOW_ORPHANS=1 bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "unknown still fails with FLOW_ALLOW_ORPHANS" "$?" 1

fresh; : > "$tmp/r/skills/init/templates/tracker.md"; : > "$tmp/r/skills/init/templates/README.md"
printf '## Files\n.claude/workflow/tracker.md\n' > "$tmp/r/skills/init/templates/README.md"; SK 'nothing here'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check "template referenced only from a template is orphan" "$rc" 1
case "$out" in *"orphan template: tracker"*) ok "names orphan";; *) fail "names orphan (got: $out)";; esac

# init writes every profile file, so skills/init/ is not a consumer (orphan scan),
# but its SKILL.md is still checked for unknown refs.
INIT() { printf '%s\n' "$1" > "$tmp/r/skills/init/SKILL.md"; }
fresh; : > "$tmp/r/skills/init/templates/tracker.md"; INIT 'Write .claude/workflow/tracker.md.'; SK 'nothing here'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check "template referenced only from init SKILL.md is orphan" "$rc" 1
case "$out" in *"orphan template: tracker"*) ok "names orphan referenced only by init";; *) fail "names orphan referenced only by init (got: $out)";; esac

INIT 'Write <profile>/tracker.md.'; SK 'Read <profile>/tracker.md.'
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "consumer outside init still counts" "$?" 0

mkdir -p "$tmp/r/skills/initial"; printf 'Read <profile>/tracker.md.\n' > "$tmp/r/skills/initial/SKILL.md"; SK 'nothing here'
bash "$CHECK" "$tmp/r" >/dev/null 2>&1; check "skills/initial/ is a consumer (not excluded as init)" "$?" 0
rm -rf "$tmp/r/skills/initial"

INIT 'Write .claude/workflow/bogus.md.'; SK 'Read <profile>/tracker.md.'
out="$(bash "$CHECK" "$tmp/r" 2>&1)"; rc=$?
check "init SKILL.md unknown ref fails" "$rc" 1
case "$out" in *"skills/init/SKILL.md:1:"*"unknown profile file: bogus"*) ok "reports unknown ref in init SKILL.md";; *) fail "reports unknown ref in init SKILL.md (got: $out)";; esac

mkdir -p "$tmp/e"; bash "$CHECK" "$tmp/e" >/dev/null 2>&1; check "missing dirs ok" "$?" 0
finish
