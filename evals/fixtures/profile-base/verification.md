---
status: present
---

# Local verification gate

The checks a change must pass before it is pushed. Run them from the worktree root, in the order listed, each in its own shell call, and record each exit code (append `; echo "exit=$?"`). The gate passes only when every command exits 0. Never infer success from output text, and never skip a command because an earlier one passed.

## Prerequisites
<!-- init-owned -->

- Node.js 20 on PATH (CI uses `actions/setup-node` with node-version 20).

## Commands
<!-- init-owned -->

1. test: `npm test` (source: `.github/workflows/ci.yml:16`; slow: no)

## CI-only checks
<!-- init-owned -->

- none

## Last smoke test
<!-- init-owned -->

2026-11-01: test: exit 0

## Gaps
<!-- init-owned -->

- none
