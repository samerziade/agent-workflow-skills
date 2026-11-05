---
status: present
---

# Local verification gate

The checks a change must pass before it is pushed. Run them from the worktree root, in the order listed, each in its own shell call, and record each exit code (append `; echo "exit=$?"`). The gate passes only when every command exits 0. Never infer success from output text, and never skip a command because an earlier one passed.

## Prerequisites
<!-- init-owned -->

<!-- init: What must be true before the gate runs: services up, env exported, tool versions. Write "none" when nothing is needed. -->

- <prerequisite, and the command that satisfies it>

## Commands
<!-- init-owned -->

<!-- init: Derived from the CI workflow files first, the package or task-runner scripts second. Every command is check-only: no --fix, no --write. Omit a step the project does not have. Mark a step slow when it takes more than about a minute. -->

1. install: `<command>` (source: `<ci-file>:<line>`; slow: <yes or no>)
2. lint: `<command>` (source: `<ci-file>:<line>`; slow: <yes or no>)
3. format check: `<command>` (source: `<ci-file>:<line>`; slow: <yes or no>)
4. typecheck: `<command>` (source: `<ci-file>:<line>`; slow: <yes or no>)
5. test: `<command>` (source: `<ci-file>:<line>`; slow: <yes or no>)
6. build: `<command>` (source: `<ci-file>:<line>`; slow: <yes or no>)

## CI-only checks
<!-- init-owned -->

<!-- init: CI steps with no local equivalent (deploy previews, secret-dependent jobs). Flows treat these as CI's job. Write "none" when there are none. -->

- <check>: <why it cannot run locally>

## Last smoke test
<!-- init-owned -->

<!-- init: Written by init's smoke test: the date and, per command, its exit code or "skipped by user". -->

<YYYY-MM-DD>: <step>: exit <code>, …

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
