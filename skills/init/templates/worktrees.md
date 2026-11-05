---
status: present
---

# Worktrees

Feature work runs in a git worktree created by flow:worktree-setup and removed by flow:worktree-teardown.

## Project values

layout: <sibling: <repo>-worktrees/<name> beside the main worktree>
id-form: <numeric, keyed or none>

<!-- init: id-form decides what flows pass to flow:worktree-setup as the ticket id. numeric: the bare number (1234), giving issue-1234. keyed: the key as the tracker shows it (ENG-123), giving eng-123; the key stays in the branch name so the tracker can link the PR. none: no ticket id; flows pass a name. -->

## Hooks
<!-- init-owned -->

<!-- init: Read each hook that exists and summarise what it does in one line. Write "none" for a hook that does not exist. Init never creates or edits hooks. -->

post-create: <`.claude/worktree-hooks/post-create.sh`: what it does, or none>
pre-remove: <`.claude/worktree-hooks/pre-remove.sh`: what it does, or none>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
