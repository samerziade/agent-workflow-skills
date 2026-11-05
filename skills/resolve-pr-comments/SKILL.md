---
name: resolve-pr-comments
description: Use when the user wants to address unresolved review comments on a pull request, including comments from a bot reviewer, or when the review fan-out routes PR review threads here. Fetches the unresolved threads through the project's forge, decides whether each is worth acting on, makes the code, test and doc changes, runs the project's local gate, commits, pushes, verifies the push landed, and resolves the addressed threads. Invoke with /flow:resolve-pr-comments [<pr-number>].
---

# Resolve PR comments

Resolve unresolved review comments on a pull request, including comments from the bot reviewer named in the profile's `forge.md`, other bots, and humans. Every project fact (thread operations, gate commands, commit style, where proposal artifacts live) comes from the project profile. A fact the profile does not state is never guessed.

## Invocation

```text
/flow:resolve-pr-comments
/flow:resolve-pr-comments <pr-number>
```

- `<pr-number>`: optional. If omitted, the PR is detected from the current branch (Step 1).
- Run standalone, or by `/flow:review-fanout`, which routes the PR's review threads here.

---

## Execution model - read this first

This workflow can run **either inline in the orchestrator or in a dispatched subagent**. The orchestrator decides per invocation. The point of the subagent option is context isolation: file reads, gate output and forge API responses stay out of the parent thread.

### If you are the orchestrator - choose inline vs dispatch

Run Step 0 first, in the orchestrator, either way: a missing profile stops the flow before anything is dispatched, and the dispatched subagent needs `<profile>`.

Default to **dispatch** (single subagent, Sonnet). Pick **inline** when any of these hold:

- **Architectural pushback from a human reviewer** - judgment-heavy decisions ("is this comment actually right?") benefit from Opus and from staying in the thread that has the design context.
- **In-thread decisions matter** - the parent conversation contains reasoning that would change a comment's disposition (e.g., "we deliberately chose X over Y") and would be expensive to fully serialize into a dispatch prompt.
- **Fresh thread, low context pressure** - the context-isolation argument is weak when the orchestrator's window is mostly empty; just run it inline.
- **Tiny PR (1-3 comments)** - dispatch overhead isn't worth it.

Dispatch is the right default for the common case: a long-running thread that just opened a PR and got a bot review with mechanical nits.

#### To dispatch

- **Tool**: `Agent`
- **`subagent_type`**: `general-purpose`
- **`model`**: `sonnet`
- **`description`**: `Resolve PR review comments`
- **`prompt`**: build it from the template below

```text
Resolve unresolved review comments on PR <number> in this repo (or detect from the current branch if no number is given).

Follow the workflow in ${CLAUDE_PLUGIN_ROOT}/skills/resolve-pr-comments/SKILL.md exactly - read that file first, then execute Steps 0 through 11 in order, including Step 9b. In Step 0, skip only the profile-path.sh call and the smoke-test question: use the profile below, and still read the Step 0 files and apply its UNSET and gates rules. Wherever this skill says ask the user, do not act: stop and return the question as your final message; the orchestrator relays it to the user. The execution-model section at the top does not apply to you; you ARE the dispatched subagent. Step 9b gates Step 10: do not resolve or reply to any thread until you have confirmed the push landed.

profile: <absolute profile path from Step 0>
Working directory: <orchestrator's CWD>
PR number: <number, or "detect from branch">

Relevant context from the parent thread (apply where it touches a comment's disposition):
<paste any in-thread decisions, prior reasoning, or constraints the subagent would otherwise miss - e.g., "we deliberately chose pattern X over Y in this PR; if a comment suggests Y, decline with that reasoning". If no such context, write "none".>

Return a structured summary matching the Step 11 format. Do not return raw command output, file contents, or API responses - only the summary.
```

After dispatch, relay the subagent's summary to the user. If the summary contains "Declined" or "Unclear" entries, briefly sanity-check those by viewing the relevant thread or diff before relaying: the judgment-heavy dispositions are where silent quality drops hide.

#### To run inline

Skip the dispatch and execute Step 1 onward yourself.

### If you are the dispatched subagent

Skip this entire section and start at Step 0. Use the `profile:` your prompt gives as `<profile>`, and skip only the `profile-path.sh` call and the smoke-test question; read the Step 0 file table and apply its UNSET and gates rules as written.

Wherever this skill says ask the user, do not act: stop and return the question as your final message; the orchestrator relays it to the user.

---

## Steps

### 0. Resolve the profile

**When you were given `profile:`** (you are the dispatched subagent, or `/flow:review-fanout` invoked this skill and passed its `<profile>`): use it as `<profile>`, and skip the `profile-path.sh` call below and the smoke-test question, because the caller already ran both. Everything else in this step still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`.
- **Any other non-zero exit**: stop and report the script's stderr verbatim.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in.

Then read `<profile>/README.md`: the reading rules, the glossary, `## Files`, `## Conventions live in`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows any integration as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the summary.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/forge.md` | `## Find PR`, `## List review threads`, `## Resolve review thread`, bot identity, commit style, default branch | stop and offer `/flow:init` |
| `<profile>/verification.md` | Step 8 gate | stop and offer `/flow:init` |
| `<profile>/docs-pattern.md` | Steps 4 and 7: the active proposal artifact and what may be updated | stop and offer `/flow:init` |
| `<profile>/testing.md` | Step 6 test changes | stop and offer `/flow:init` |
| `<profile>/gates.md` | every step: actions that always go to the user | stop and offer `/flow:init` |

**UNSET means stop and ask.** Any profile line this flow needs that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` in an operation (`<pr-number>`, `<thread-id>`, `<comment-database-id>`) is a call-time value you fill from the PR at hand.

Every action listed in `<profile>/gates.md` goes to the user: stop, say what you are about to do, and wait for an explicit yes.

### 1. Identify the pull request

Run the `## Find PR` section of `<profile>/forge.md` - the section whose heading line is exactly `## Find PR` - as written, with `<head-branch>` set to the current branch (`git rev-parse --abbrev-ref HEAD`). If the section is missing, stop and offer `/flow:init`; if it contains `<UNSET:`, stop and ask. Never improvise another lookup.

- Keep the PR's `number`, `url` and `title` as captured by `## Find PR`; the final summary (Step 11) uses them. Never read them through another forge call.
- If it reports no open PR, stop and tell the user. If it reports a failure or an ambiguous result, stop and report it.
- If a PR number was provided and it is not the PR the section found, the current branch is not that PR's head branch: stop and ask which worktree to work in.

Announce: "Resolving comments on PR <number>: <url>"

### 2. Fetch unresolved review comments

Run the `## List review threads` section of `<profile>/forge.md` - the section whose heading line is exactly `## List review threads` - as written, with `<pr-number>` filled in. The owner and repository come from `<profile>/forge.md` `## Project values`. Capture what the section says to capture: for each thread, its id, resolved state, path, line, and its comments with their ids and authors. If the section reports a failure, stop and report it; never retry or improvise another command.

Filter to unresolved threads.

If there are no unresolved threads, announce "No unresolved comments - nothing to do." and stop.

### 3. Show a summary of unresolved comments

Display a table or list, marking which are bot comments. The bot reviewer's logins are in `<profile>/forge.md` `## Identity` (it may appear under different logins on different API surfaces); other bots usually carry a `[bot]` suffix.

```text
## Unresolved Comments (N threads)

1. **path/to/file.ext:42** - @<bot login> (bot): "Consider using X instead of Y"
2. **path/to/other.ext:17** - @<reviewer>: "This doesn't handle the null case"
...
```

### 4. Identify the active proposal artifact (optional context)

Determine which proposal artifact is relevant, if any, by the `pattern` in `<profile>/docs-pattern.md`:

- `openspec`: check the current branch name (it often matches a change name) and run `openspec list --json` to see active changes.
- `adr`, `design-doc`, `none`: look for this PR's proposal file or design doc at the location `<profile>/docs-pattern.md` `## Proposal artifact` names.

If a match is found, read its artifacts (proposal, design, tasks, behaviour-doc deltas) for context. If there is no match, or it is ambiguous, proceed without one.

Announce which artifact (if any) is being used for context.

### 5. Evaluate each comment - decide action before changing code

For each unresolved thread, classify it:

| Classification | What to do |
|----------------|------------|
| **Valid - actionable** | Make the change (Step 6) |
| **Valid but already addressed** elsewhere in the diff | Reply on the thread pointing to where it was handled; mark resolved |
| **Wrong / contradicts spec** | **Reply on the thread explaining the reasoning** (cite the convention, behaviour doc, proposal section, or pattern that conflicts); do NOT mark resolved - let the human decide |
| **Stylistic nit you disagree with** | **Reply on the thread explaining why the current form is preferred**; do NOT mark resolved |
| **Question / acknowledgment** | **Reply with the answer** if you can give one; do NOT mark resolved |
| **Unclear** | **Reply asking for clarification** with what specifically is ambiguous; do NOT mark resolved |

**Every declined or skipped thread MUST receive a reply.** Silent decline ("did nothing, didn't resolve") is the worst outcome: the reviewer has no signal. A reply makes the disposition explicit and gives the human something to push back on.

**Bot comments need extra scrutiny.** The bot reviewer named in `<profile>/forge.md`, and similar bots, often suggest changes that are technically valid but contradict project conventions (adding unnecessary error handling, loosening a type to its escape hatch, recommending patterns the codebase has explicitly moved away from). Cross-reference against:

- the files `<profile>/README.md` lists under `## Conventions live in` (project conventions);
- the active proposal artifact (if any);
- existing patterns in neighbouring files.

If a bot comment violates a written project convention, it is wrong by definition: reply explaining and do not apply.

### 6. Address each actionable comment

For each thread classified as "actionable":

a. **Read the file** at the path referenced by the comment - the whole file, not the hunk.
b. **Make the code change** - implement the spirit of the request, not the literal letter.
c. **Update or add tests** - if behaviour changed, the test suite must reflect it. Read `<profile>/testing.md` and the required-coverage categories in `${CLAUDE_PLUGIN_ROOT}/skills/testing-review/SKILL.md` (the standard `flow:testing-review` applies) before writing or modifying tests, so you follow the project's runner, harness, categories and mock-versus-real rules.
d. **Update markdown docs** - if a comment touches behaviour documented in the conventions files `<profile>/README.md` names or in the behaviour docs `<profile>/docs-pattern.md` `## Behaviour docs` names, update those files in the same commit.
e. **Track proposal-worthy changes** - if the code change alters behaviour the active proposal artifact describes, note it for Step 7.

### 7. Update proposal artifacts if warranted

Only when addressed comments resulted in **substantive behavioural or requirement changes**, and only where `<profile>/docs-pattern.md` says the artifact travels with the PR:

- **`openspec`** (the only pattern with OpenSpec artifact updates): update the relevant spec deltas under `openspec/changes/<change>/specs/` or the capability specs at the `behaviour-docs-path`; update `design.md` if an architectural decision changed; update `tasks.md` if new work was identified.
- **`adr`**: update the ADR draft the PR carries when a comment changes the decision it records. Update the proposal file only when `commit-proposal: yes`.
- **`design-doc`**: update the design doc only when `commit-design-doc: yes`.
- **`none`**: the proposal file is never committed; do not update it for the PR.

Skip artifact updates for typo fixes, style changes, or minor refactors.

### 8. Run the full verification gate - non-negotiable

Before committing, run the local gate exactly as `<profile>/verification.md` says, from the worktree root:

1. Satisfy `## Prerequisites` first.
2. Run every command in `## Commands`, in the order listed, **each in its own shell call**, capturing each exit code (append `; echo "exit=$?"`). The gate passes only when every command exits 0. Never infer success from output text, and never skip a command because an earlier one passed.
3. Steps under `## CI-only checks` are CI's job; name them in the summary as left to CI.

If the tests fail, fix them before proceeding: do not commit a broken test suite. If lint flags issues in code you did not touch, leave them alone; only fix what your changes introduced. Never suppress a check to pass it.

### 9. Commit and push

Stage all modified files and create one atomic commit.

Stage explicit paths - never `git add -A`/`.`. **A stale pathspec aborts the whole command:** `git add a b deleted-path` stages **nothing** and exits non-zero, so confirm the staging actually happened before committing:

```bash
git add <changed-files>
git status --short          # must list every file you intended, staged
```

Write the message in the `commit-style` of `<profile>/forge.md` `## Project values`, ending with its `commit-trailers`. When `signing` is `required`, never bypass it; if signing fails, stop and ask the user to fix it, then retry the same commit.

```bash
git commit -m "$(cat <<'EOF'
<subject in the project's commit-style, e.g. "address PR review comments">

Resolved N review threads from PR <number>.
<brief summary of changes>

<commit-trailers>
EOF
)"
git push
```

If the push is rejected, fetch and find out why before doing anything else. A rejection means the remote branch moved (someone, or the QA run, pushed to it): `git fetch origin <branch>`, `git rebase origin/<branch>`, re-run the gate if the rebase brought in code, and push again. No history is rewritten.

A separate case, not a push rejection: **when the forge requires the branch to be up to date with `<default-branch>`** (it blocks the merge until the branch catches up), record the old base, then rebase and check for resurrected files before pushing:

  ```bash
  git fetch origin
  OLD_BASE=$(git merge-base HEAD origin/<default-branch>)
  git rebase origin/<default-branch>
  # git keeps your modification when you resolve a modify/delete conflict by
  # staging the file (or under a -X ours/theirs strategy), so a file you edited
  # only incidentally can outlive the change that deleted it. Surface any such file:
  git diff --name-only --diff-filter=D "$OLD_BASE" origin/<default-branch> \
    | while IFS= read -r f; do [ -e "$f" ] && echo "RESURRECTED: $f"; done
  ```

  If it prints `RESURRECTED: <path>`, confirm each file is intended. A test or module whose subject was deleted upstream should be removed, not re-added. Also re-check any conflict you resolved "take mine": a mechanical union can revert a sibling's edit to a symbol your change relocated (that needs judgement, not mechanics). Re-run the gate. Pushing a rebased branch rewrites published history, which is a force-push: it is a gate in `<profile>/gates.md`, so ask the user before pushing.

### 9b. Verify the push actually landed - gate for Step 10

**Do not proceed to Step 10 until this passes.** Resolving a thread and replying "done" are outward-facing claims to a human reviewer; once a thread is resolved nobody re-checks it. Every command in Step 9 can "succeed" while your work never reaches the remote: a stale pathspec stages nothing, the commit is then empty or partial, and `git push` prints `Everything up-to-date` and **exits 0**. This has shipped a PR that merged without its review fixes.

```bash
BR=$(git rev-parse --abbrev-ref HEAD)
git fetch origin "$BR"
git log --oneline origin/"$BR"..HEAD    # MUST be empty
```

If that prints any commit, the push did not land: your local branch is ahead of the remote. Push again and re-check. Do not resolve a single thread until it comes back empty.

Also confirm the commit contains what you think it does:

```bash
git show --stat HEAD
```

If the diffstat is missing a file you edited, Step 9's staging silently dropped it: fix it before continuing. Amending a commit that is already pushed rewrites published history (a gate in `<profile>/gates.md`); prefer a follow-up commit.

> **This `origin/<branch>..HEAD` check is valid; the squash-merge caveat does NOT apply here.** That caveat is about comparing a PR head to the default branch after a squash merge (which discards branch SHAs). Here you compare your branch to *its own remote*, where SHAs match exactly. Don't disable this check by misapplying that rule.

**If you leave for any detour** - a rebase, a follow-up fix, answering the user - re-run `git log --oneline origin/"$BR"..HEAD` before replying "done". The original failure was committing, getting distracted, and reporting success from memory.

### 10. Mark resolved comments as resolved on the forge

**Resolve only threads where the change was made (or that were already addressed elsewhere, with a reply pointing to the fix).** Declined and skipped threads stay unresolved after you've posted your reply: the human author decides whether to override.

For each thread to mark resolved, run the `## Resolve review thread` section of `<profile>/forge.md` - the section whose heading line is exactly `## Resolve review thread` - as written, with the thread id captured in Step 2. Check its success condition; on failure, stop and report it.

To post a reply on a thread (mandatory for every declined or skipped comment, optional for resolved-with-context), use the reply operation in that same `## Resolve review thread` section, with the comment id it names, captured in Step 2.

### 11. Show final summary

```text
## PR Review Comments Resolved

**PR:** <number> - <title>
**Proposal artifact:** <artifact path or change name> (or "none")

### Verification
- <each command from verification.md ## Commands>: ✓ (exit 0)
- left to CI: <the ## CI-only checks, or "none">
- push landed: ✓ (`origin/<branch>..HEAD` empty at <short-sha>)

### Addressed (N threads)
- ✓ path/to/file.ext:42 - <brief description of change>
- ✓ path/to/other.ext:17 - <brief description of change>

### Proposal / Doc Updates
- Updated <artifact or doc path> - <what changed>
  (or "No proposal or doc updates needed")

### Declined (M threads)
- ✗ path/to/file.ext:99 - <reason; replied on thread, left unresolved>

### Skipped - Non-Actionable (K threads)
- ↩ path/to/file.ext:55 - question from reviewer, left for author

Changes committed and pushed. Resolved threads marked on the forge.
```

---

## Guardrails

- **Never mark a comment resolved unless you actually addressed it** - declined and skipped threads stay unresolved.
- **Never resolve a thread or reply "done" before verifying the push landed** (Step 9b). `git push` exits 0 with nothing pushed, and a stale pathspec makes `git add` stage nothing, so "every command succeeded" is not evidence. The proof is an empty `git log origin/<branch>..HEAD`.
- **Stage explicit paths, never `git add -A`/`.`** - and confirm with `git status --short`, because one stale pathspec aborts the entire `git add`.
- **Always reply to declined or skipped threads** - silent decline gives reviewers no signal. The reply is the contract.
- **Bot comments are not authoritative** - the bot reviewer's suggestions must be evaluated against the project's written conventions and patterns. Don't apply a bot suggestion that violates project conventions.
- **The verification gate is non-negotiable** - every command in `<profile>/verification.md` `## Commands` must exit 0 before commit.
- **Use the profile's thread operations** - `## List review threads` and `## Resolve review thread` from `<profile>/forge.md`, as written. Never substitute another API call you happen to know.
- **Don't over-update proposal artifacts** - only for behavioural or requirement changes, not style or formatting, and only where `<profile>/docs-pattern.md` says the artifact travels with the PR.
- **Commit atomically** - one commit for all review-comment fixes, not one per comment.
- **Read before editing** - always read the full file context around the comment before making changes.
- **Preserve reviewer intent** - address the spirit of the comment, not just the letter.
- **Gates go to the user** - force-pushing, rewriting published history, and everything else `<profile>/gates.md` lists waits for an explicit yes.
