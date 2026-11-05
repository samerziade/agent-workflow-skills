#!/usr/bin/env bash
# Run the flow eval suite on this machine. Wraps `claude plugin eval` with the three
# workarounds the eval harness needs here, then copies the results back.
#
#   usage: evals/run-local.sh [claude plugin eval options...]
#   e.g.   evals/run-local.sh --runs 1 --ablation none --no-publish --max-cost-usd 15 \
#            --trust-plugin --scaffold --allow-tools Bash Read Glob Grep Write Edit
#
# Why each workaround exists:
# 1. Bash in an eval run cannot read anything under $HOME, so a plugin that lives
#    there cannot run its own ${CLAUDE_PLUGIN_ROOT}/scripts. The plugin is staged
#    into a temp directory outside $HOME and evaluated from there.
# 2. plugin.json depends on superpowers@claude-plugins-official, and an eval run loads
#    no installed plugins, so flow fails to load. Each case lists
#    ../../eval-deps/superpowers in `plugins:`; this script copies the installed
#    superpowers there (read-only copy; ~/.claude is never written).
# 3. On macOS, /usr/bin/git is an xcrun shim that fails inside the eval sandbox
#    ("couldn't create cache file", "Failed to locate 'git'"). A shell prefix puts a
#    git shim that execs the real binary first on PATH for every Bash call.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAGE_PARENT="$(mktemp -d)"
STAGE="$STAGE_PARENT/flow"

rsync -a --exclude .git --exclude evals/results "$ROOT/" "$STAGE/"

SP_DIR="$HOME/.claude/plugins/cache/claude-plugins-official/superpowers"
SP_VER="$(ls "$SP_DIR" 2>/dev/null | sort -V | tail -n 1)"
if [ -z "$SP_VER" ]; then
  echo "run-local: superpowers is not installed under $SP_DIR" >&2
  exit 1
fi
mkdir -p "$STAGE/eval-deps"
cp -R "$SP_DIR/$SP_VER" "$STAGE/eval-deps/superpowers"

if [ "$(uname)" = Darwin ]; then
  REAL_GIT=/Library/Developer/CommandLineTools/usr/bin/git
  [ -x "$REAL_GIT" ] || REAL_GIT="$(xcrun --find git)"
  mkdir -p "$STAGE/eval-env/bin"
  printf '#!/bin/sh\nexec %s "$@"\n' "$REAL_GIT" > "$STAGE/eval-env/bin/git"
  cat > "$STAGE/eval-env/shell-prefix.sh" <<EOF
#!/bin/bash
export PATH="$STAGE/eval-env/bin:\$PATH"
if [ "\$#" -eq 1 ]; then exec "\${SHELL:-/bin/bash}" -c "\$1"; else exec "\$@"; fi
EOF
  chmod +x "$STAGE/eval-env/bin/git" "$STAGE/eval-env/shell-prefix.sh"
  export CLAUDE_CODE_SHELL_PREFIX="$STAGE/eval-env/shell-prefix.sh"
fi

echo "run-local: staged at $STAGE (superpowers $SP_VER)"
rc=0
(cd "$STAGE" && claude plugin eval . "$@") || rc=$?

if [ -d "$STAGE/evals/results" ]; then
  mkdir -p "$ROOT/evals/results"
  for d in "$STAGE"/evals/results/*; do
    [ -d "$d" ] || continue
    cp -R "$d" "$ROOT/evals/results/"
    echo "run-local: results copied to $ROOT/evals/results/$(basename "$d")"
  done
fi
exit "$rc"
