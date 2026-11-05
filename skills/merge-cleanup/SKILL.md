---
name: merge-cleanup
description: Use when a pull request's work is done and it should be taken to green, merged and cleaned up - confirms CI is green, merges only when the project's gates authorize it, tears down the PR's worktree through flow:worktree-teardown, and reminds the user to archive the change when the project uses OpenSpec. Invoke with /flow:merge-cleanup [<pr-number>].
---

# Merge and clean up a PR

The end-of-ticket ritual: get the PR green, merge it, and tear down the worktree it was built in. Every project fact (forge commands, merge style, default branch, merge authorization, documentation pattern, gate commands) comes from the project profile. A fact the profile does not state is never guessed. This flow does not write features.

## Invocation

```text
/flow:merge-cleanup
/flow:merge-cleanup <pr-number>
```

- `<pr-number>`: **optional.** A PR number or URL. If omitted, the PR is found from the current branch (Phase 1).

## Prerequisites

- A flow profile in the main worktree, written by `/flow:init`.
- The forge CLI that `<profile>/forge.md` calls, already proven by init's smoke test.
- The PR's implementation is finished and pushed.

## Delegation

Dispatch with the `Agent` tool, using the named `subagent_type`.

| Phase | Work | Runs in | Why |
|---|---|---|---|
| 0 to 3 | Resolve the profile, find the PR, get to green, merge | **main (Opus)** | Interpreting CI failures and merge state needs reasoning. |
| 4 | Remove the worktree and local branch, prune, fast-forward main | `flow:worktree-teardown` (Haiku) | Pure procedure. |
| 5 | Hand-off and the archive reminder | **main (Opus)** | Needs the whole run in context. |

Dispatch plugin agents by their namespaced name (`flow:worktree-teardown`): a bare name can resolve to a different agent. A dispatched agent reports a refusal or a failure; it never retries or improvises, and neither do you.

---

## Workflow

Follow the phases in order. Keep a running list of every step you skip and why; the hand-off reports it.

### Phase 0: Resolve the profile - main agent

Do this before anything else.

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`. Run no forge operation, dispatch no agent.
- **Any other non-zero exit** (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Run no forge operation, dispatch no agent.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in.

Then read `<profile>/README.md`: the reading rules, the glossary, `## Files`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows any integration as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the hand-off.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/forge.md` | every forge operation (`## Find PR`, `## CI status`, `## CI rerun`, `## List review threads`, `## Merge`), `merge-style`, `default-branch` | stop and offer `/flow:init` |
| `<profile>/gates.md` | merge authorization (`merge-without-human-review`), `## Always ask first`, `## Never` | stop and offer `/flow:init` |
| `<profile>/docs-pattern.md` | the pattern name and `## After merge` (Phase 5) | skip the archive reminder; record "archive reminder skipped: no docs-pattern.md" |
| `<profile>/worktrees.md` | the `pre-remove` hook, so the hand-off can report it | none; nothing to record |
| `<profile>/verification.md` | the local gate, only if the CI fix-loop changes code | stop at the fix-loop and ask |

**UNSET means stop and ask.** Any profile line this flow needs that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` in an operation is a call-time value you fill from the PR at hand.

Throughout the flow, every action listed in `<profile>/gates.md` (`## Always ask first`, `## Never`) goes to the user: stop, say what you are about to do, and wait for an explicit yes, even when an earlier step was approved. Force-pushes and history rewrites stay gated.

### Phase 1: Resolve the PR and its worktree

1. Resolve the PR through the `## Find PR` section of `<profile>/forge.md`, run exactly as written, including its second run for an already merged PR. With no argument, the `<head-branch>` is the current branch. With a PR number or URL (take the number from the URL's last path segment), find its branch with the same section: run it with each branch that `git worktree list --porcelain` shows checked out, and keep the one whose `number` matches. If none matches, ask the user for the PR's head branch; never take it from another forge call. Capture the PR number, its URL, its `state`, its head branch (`<head-branch>`, the `headRefName`) and its head commit (`<head-oid>`, the `headRefOid`). More than one match is ambiguous: ask the user, never pick. No open or merged PR means there is nothing to merge: say so and stop.
   - **Already `MERGED`** (merged in the code host's web UI, say): skip Phases 2 and 3, record "merge skipped: PR was already merged", and continue with step 2 here, then Phase 4.
2. Resolve the **worktree path**, the worktree checked out on `<head-branch>`:

   ```bash
   git worktree list --porcelain
   ```

   Take the `worktree <path>` whose `branch refs/heads/<head-branch>` matches. If none matches, the worktree is already gone: record "teardown skipped: no worktree for `<head-branch>`" and skip Phase 4 entirely: there is nothing to check or remove. Also capture `MAIN_WT`, the path on the first `worktree` line of the same output.

### Phase 2: Get to green - main agent

The goal is a mergeable PR whose checks are all green. This is the reasoning-heavy phase; do it yourself.

1. **Merge state.** Read the PR state and run the `## Merge` section of `<profile>/forge.md` only as far as its pre-merge steps (draft, behind, blocked, dirty). Do not run the merge command yet.
   - **Draft:** mark it ready as that section says, then re-read the state.
   - **Behind:** the branch is behind the base. Record the old base **before** updating, then update locally as that section says: merge `origin/<default-branch>` into the branch in the feature worktree, then a plain push. A merge rewrites no history, so it is not a gate. If the merge stops on a conflict, stop and report the conflicting paths to the user; never resolve them blindly. After the update and push, check for resurrected files. The update and push from the `## Merge` section must have happened before the check runs.

     ```bash
     git fetch origin
     OLD_BASE=$(git merge-base HEAD origin/<default-branch>)
     # ... run the merge and plain push from the forge's ## Merge section ...
     # git keeps your modification when you resolve a modify/delete conflict by
     # staging the file (or under a -X ours/theirs strategy), so a file you edited
     # only incidentally can outlive the change that deleted it. Surface any such file:
     git diff --name-only --diff-filter=D "$OLD_BASE" origin/<default-branch> \
       | while IFS= read -r f; do [ -e "$f" ] && echo "RESURRECTED: $f"; done
     ```

     Confirm with the user that each `RESURRECTED:` file is intended before proceeding. Then re-read the state.
   - **Conflicts (dirty):** stop and ask the user. Do not resolve conflicts blind; offer to resolve them only if they are trivial and the user agrees.
   - **Blocked:** required checks still pending (wait, step 2) or a required human review is missing. A bot's comment-only review never satisfies a required approval. If the review is the blocker, report it: you cannot approve the PR for the user.
2. **Wait for CI.** Run the `## CI status` section of `<profile>/forge.md`, including its blocking-wait form, then re-read the rows.
   - "No checks" right after a push is transient: retry as the section says. If there are genuinely no checks, report that and treat CI as having no signal; say so in the hand-off.
   - **Never infer green from an exit code.** Read the rendered rows. Green means at least one pass row and every other row passing or skipped. Zero passing rows is not green, whatever the exit code says, and a cancelled run renders as a failure.
3. **A cancelled or flaky run** needs no new commit: run the `## CI rerun` section of `<profile>/forge.md` against the same run, then read the CI status again.
4. **Fix-loop on red CI.** Fix, push, re-wait, repeat:
   1. Identify the failing check and read its log with the failure steps in the `## CI status` section.
   2. Invoke `superpowers:systematic-debugging` and diagnose the real cause from the log. Do not guess-patch.
   3. Fix it **in the feature worktree**, then run the gate in `<profile>/verification.md` and require it to pass locally. Stage explicit paths (never `git add -A`), commit in the project's commit style from `<profile>/forge.md`, and push. A force-push or history rewrite is gated: stop and ask.
   4. Wait for CI again (step 2) and loop.
   - **Stop and ask the user** after **3** failed fix attempts, immediately when the same failure recurs unchanged, or on any conflict or required-review block. Report what you tried and the remaining failure. Do not loop indefinitely.

Go to Phase 3 only when CI is green (or genuinely has no checks and the user accepts that) and the PR is mergeable.

### Phase 3: Merge - main agent

1. **Check authorization.** Read `merge-without-human-review` in `<profile>/gates.md` `## Project values`.
   - `yes`: the user has authorised merging a PR whose CI is green without asking again. Run the `## List review threads` section of `<profile>/forge.md` by that exact heading, as written, and require zero unresolved threads. If the section is missing, stop and offer `/flow:init`. If a line it needs contains `<UNSET:`, stop and ask. If any thread is unresolved, stop and ask the user, listing the unresolved threads; never ask whether threads "look" open. Echo what you are about to merge (PR number, head branch, merge style), then continue.
   - `no`: stop. Say what you are about to merge (PR number, URL, head branch, `merge-style` from `<profile>/forge.md`, CI result) and wait for an explicit yes. Invoking this flow is not that yes, and an approval given earlier in the session is not that yes either.
   - Anything else, or `<UNSET:`: stop and ask.
   - Also check `## Always ask first` and `## Never` in `<profile>/gates.md` for anything else that applies to this merge. If merging is under `## Never`, do not merge: tell the user and stop.
2. **Merge.** Run the `## Merge` section of `<profile>/forge.md` as written, with `<merge-style>` from `<profile>/forge.md` `## Project values`. Do not add a flag that deletes the branch: teardown deletes the local branch in Phase 4, and a branch still checked out in the worktree cannot be deleted from under it.
3. **Verify.** The PR state must be `MERGED`. If the merge was rejected, or a harness permission layer blocked it, report the reason and hand off to the user: do not retry, do not work around it (no admin override, no config edits). The user can run the merge themselves; resume at Phase 4 once they confirm it merged and a re-read shows `MERGED`. If the merge was rejected for a reason you can fix, return to Phase 2. Replace `<head-oid>` with the `headRefOid` captured by the `## Merge` section's final read (the one that showed `MERGED`), or, after a merge the user ran, by the `## Find PR` section's merged rerun: Phase 2 may have pushed since Phase 1.

### Phase 4: Tear down the worktree - `flow:worktree-teardown`

Run this only after Phase 3 confirmed the PR as `MERGED`, or Phase 1 found it already `MERGED`. Never before.

1. **Check that the merge holds everything the local branch holds.** Teardown force-deletes the local branch, so any commit on it that the merged PR does not contain would be lost. That happens when the branch has commits made after its last push, or when a branch name was reused and Phase 1 found an older merged PR for it.

   ```bash
   git -C "<absolute worktree path from Phase 1>" merge-base --is-ancestor HEAD "<head-oid>"; echo "rc=$?"
   ```

   - `rc=0`: the worktree's `HEAD` is the merged head commit or behind it. Continue.
   - `rc=1`: the worktree has commits the merged PR does not contain. Stop: do not tear down. Tell the user PR `<number>` merged at `<head-oid>`, show `git -C "<absolute worktree path from Phase 1>" log --oneline "<head-oid>..HEAD"`, and let them decide.
   - Any other code (for example the commit is not in the local repository), or no `<head-oid>` captured: stop, report the output, and ask the user. Never tear down on an unverified branch.
2. **Move this session's shell out of the doomed worktree first**, so the shell does not end up on a deleted path:

   ```bash
   cd "<MAIN_WT>"
   ```

3. **Dispatch `flow:worktree-teardown`** with:

   ```text
   worktree: <absolute worktree path from Phase 1>
   branch:   <head-branch>
   ```

   It runs the project's `pre-remove` hook, removes the worktree without force, deletes the local branch (a squash or rebase merge leaves it unrecognised as merged, so it uses a forced delete, which is safe because the work is on the default branch), prunes, and fast-forwards the main worktree only when it is on the default branch with a clean tree. It never forces, stashes or merges.
4. If the agent reports the worktree removal **refused** (uncommitted or untracked work in the worktree), do not force it away. Surface its message and let the user decide. If it skipped the fast-forward of main, record why it said.

### Phase 5: Hand-off

Summarize the outcome in this order, leading with anything that stopped or needed the user (conflicts, required review, the CI cap, a refused teardown):

- PR `<number>` merged, with its merge style.
- Worktree removed or not, local branch deleted or not, and whether main was fast-forwarded or skipped (with the reason).
- **Skipped steps:** name each step that was skipped and why, from your running list (no checks to wait on, no worktree to remove, no `docs-pattern.md`, a refused teardown, a merge the user ran themselves).
- **Archive reminder.** Read the pattern name in `<profile>/docs-pattern.md`, then follow its `## After merge` section.
  - `openspec`: remind the user to archive the change on an up-to-date default branch, as that section says. Do not archive from the feature branch and do not archive unattended: surface it as an explicit next step.
  - Any other pattern (an ADR merged with the PR, a design doc kept, archived or discarded, or none): report what that section says happens, and remind the user of nothing else. Do not suggest an archive step for a project that does not use OpenSpec.

## Key rules

- **Merge authorization comes from `<profile>/gates.md`.** `merge-without-human-review: no` means the flow stops and asks before every merge. A merge is never implied by invoking the flow or by an earlier approval.
- **Green before merge, every time.** CI is read from the rows, never from an exit code. Fix red CI in a loop capped at 3 attempts, then ask.
- **Forge operations are the profile's sections, run as written.** This flow hard-codes no forge command. A failed operation stops the flow with its error; no retry, no improvising.
- **Teardown only after MERGED**, only when the worktree's `HEAD` is contained in the merged head commit, and always through `flow:worktree-teardown`.
- **Never force-remove a dirty worktree or fast-forward onto a dirty or non-default main.** Never `git stash`: the stash is shared across worktrees.
- **Force-pushes and history rewrites stay gated** by `<profile>/gates.md`.

## Gotchas

- **A merge rejected by a harness permission layer is not a CI problem.** Report it and hand off; do not try to route around it.
- **A squash or rebase merge leaves the local branch looking unmerged.** A plain branch delete refuses; teardown's forced delete is expected.
- **Do not remove the worktree from inside it.** Phase 4 step 2 moves the shell to `MAIN_WT` before the dispatch.
- **A bot's review never gates the merge.** A `BLOCKED` state from a required human review is a real stop.
- **An exit code is not a verdict.** CI status commands have returned exit 0 on an all-skipped run and on a run showing explicit failures. Count the row states.
