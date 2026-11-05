---
status: present
---

# Worktrees

Feature work runs in a git worktree created by flow:worktree-setup and removed by flow:worktree-teardown.

## Project values

layout: sibling: <repo>-worktrees/<name> beside the main worktree
id-form: numeric

## Hooks
<!-- init-owned -->

post-create: none
pre-remove: none

## Gaps
<!-- init-owned -->

- none
