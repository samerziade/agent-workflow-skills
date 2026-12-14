---
name: review-fanout
description: Use when a pull request is open (and its bot review, if the project has one, has settled) to run the post-PR review pass - dispatches the unbiased reviewer panel (testing, security, abuse, database, blast radius and any project reviewers) over the branch diff, resolves the PR review threads, applies the fixes, files leftover follow-ups, runs the local gate, pushes once, then runs QA when the project has a QA stack. Invoke with /flow:review-fanout [<pr-number>].
---

# Review fan-out

The post-PR review pass. Runs from the worktree root of the PR's branch. `/flow:implement-issue` hands off here once the bot review has settled (or directly when the project has no bot reviewer); it can also be run by hand. Every project fact (diff base, gate commands, where follow-ups live, which capabilities exist) comes from the project profile. A fact the profile does not state is never guessed.

## Invocation

```text
/flow:review-fanout
/flow:review-fanout <pr-number>
```

- `<pr-number>`: optional. If omitted, detect it in step 1.

## Principle: keep the reviews UNBIASED

The panel passes (testing, security, abuse, database, blast radius and the project's own reviewers) are dispatched to **subagents that receive only the diff and their standard**: never the ticket rationale, the proposal's reasoning, or the author's intent. Anchoring a reviewer to "why" the code was written suppresses the findings that matter. Do not paste design context into these subagents.

---

## Workflow

Follow the steps in order. Keep a running list of every step you skip and why; the hand-off reports it.

### 0. Resolve the profile

Do this before anything else.

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`. Dispatch no agent.
- **Any other non-zero exit** (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Dispatch no agent.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in. Pass it as `profile: <profile>` to every agent whose Input takes `profile:`.

Then read `<profile>/README.md`: the reading rules, the glossary, `## Files`, `## Conventions live in`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows any integration as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the hand-off.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/forge.md` | `## Find PR`, diff base (`default-branch`), commit style, bot reviewer, review-thread operations | stop and offer `/flow:init` |
| `<profile>/verification.md` | step 5 gate | stop and offer `/flow:init` |
| `<profile>/docs-pattern.md` | step 4 follow-up marker location; what the fan-out leaves for after merge | stop and offer `/flow:init` |
| `<profile>/gates.md` | every step: actions that always go to the user | stop and offer `/flow:init` |
| `<profile>/public-surface.md` | the abuse reviewer; the security prompt; where an accepted risk is recorded | skip the abuse reviewer; record it; accepted risks go in the PR description |
| `<profile>/database.md` | the database reviewer and its `## Detection rule` | skip the database reviewer; record it |
| `<profile>/testing.md` | which changed files are tests (database detection); `flow:testing-review` reads the rest | stop and offer `/flow:init` |
| `<profile>/qa.md` | step 6 QA | skip QA; record "QA skipped: no qa.md" |
| `<profile>/reviewers/*.md` | project reviewers dispatched with the panel | none to dispatch; nothing to record |

**UNSET means stop and ask.** Any profile line this flow needs that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` in an operation is a call-time value you fill from the PR at hand.

Throughout the flow, every action listed in `<profile>/gates.md` (`## Always ask first`, `## Never`) goes to the user: stop, say what you are about to do, and wait for an explicit yes.

### 1. Detect the PR and the diff

- **PR.** Run the `## Find PR` section of `<profile>/forge.md` - the section whose heading line is exactly `## Find PR` - as written, with `<head-branch>` set to the current branch (`git rev-parse --abbrev-ref HEAD`). If the section is missing, stop and offer `/flow:init`; if it contains `<UNSET:`, stop and ask. Never improvise another lookup. If it reports no open PR, stop and say so; if it reports a failure or an ambiguous result, stop and report it.
- **Worktree.** `<worktree>` is `git rev-parse --show-toplevel`. If a `<pr-number>` argument was given and it is not the PR the section found, the current branch is not that PR's head branch: stop and ask which worktree to run in.
- **Diff base.** `<base>` is the `default-branch` value in `<profile>/forge.md` `## Project values`.

```bash
git diff <base>...HEAD --stat
```

### 2. Launch the unbiased panel in parallel (Agent tool)

Dispatch every reviewer that applies **in a single message** so they run concurrently. Give each ONLY the framing below: the PR's diff and worktree, its standard, and `profile:` when its Input takes it. Never the author's rationale.

**Models are not the same for every pass.** Security, abuse, database and blast radius run on **opus**; the testing pass runs on **sonnet**. Security, abuse, database and blast-radius findings are asymmetric-cost (a missed authorization gap or an unneeded migration ships) and need cross-file reasoning; the testing checklist is pattern-shaped and sonnet handles it. Do not "harmonize" these to one tier.

| Reviewer | `subagent_type` | Model | Runs when |
|---|---|---|---|
| Testing | `general-purpose`, invoking `flow:testing-review` | `sonnet` | Always |
| Security | `general-purpose`, invoking the built-in `security-review` skill | `opus` | Always |
| Abuse | `flow:abuse-reviewer` | opus (declared) | `<profile>/public-surface.md` has `status: present` |
| Database | `flow:database-reviewer` | opus (declared) | `<profile>/database.md` has `status: present` AND its `## Detection rule` matches the diff |
| Blast radius | `flow:blast-radius-reviewer` | opus (declared) | Always |
| Project reviewers | per file (see below) | the file's model, else `sonnet` | per the file's own `runs when` line |

- **Testing subagent** (`model: sonnet`). Prompt:
  > Invoke the `flow:testing-review` skill with `worktree: <worktree>`, `profile: <profile>` and diff base `<base>`, then review the current branch diff (`git diff <base>...HEAD`). Report concrete test-quality issues only: missing categories, testing implementation details, over-mocking, assertion-free tests, deletion and lifecycle gaps. **Also apply the skill's Step 3, *Coverage that cannot see the bug*, explicitly**: for each new or changed test, ask whether it could pass with the implementation broken - a boundary mocked on both sides, a hand-written mock literal asserted back at itself, a shared factory leaving the field under test undefined, a check that can only ever report "healthy", a guard whose failure branch has no fixture test, or a branch gated on deployed config that a hand-built config object cannot exercise. You are deliberately given no context about why the change was made - judge the diff on its own. **Before reporting any finding, open the full file and read the enclosing function/module - never conclude from the diff hunk alone.** Return a bullet list of findings with file:line; if none, say "no issues".

- **Security subagent** (`model: opus`). `security-review` is Claude Code's built-in skill, not a plugin component. Prompt:
  > Invoke the `security-review` skill, then review the current branch diff in `<worktree>`: run `git diff <base>...HEAD`. When the project profile has `<profile>/public-surface.md` with `status: present`, read it for where routes are declared and the auth model. Report concrete security issues only (the skill is diff-only and skips abuse, denial-of-service and rate-limit classes; the abuse reviewer covers those when the project has a public surface). You are deliberately given no context about intent - judge the diff on its own. **Before reporting any finding, open the full file and read the enclosing function/module - never conclude from the diff hunk alone.** For anything involving branching, ordering, or error classification, trace the whole path: an earlier branch may shadow the one in the hunk. Return a bullet list of findings with file:line; if none, say "no issues".

- **Abuse** - `flow:abuse-reviewer`, only when `<profile>/public-surface.md` has `status: present`. It reviews what `security-review` excludes by design: reachability without a session, what one signed-in account can drive, throttling, enumeration and existence oracles, per-request cost amplification, account and email abuse. Its standard is `<profile>/public-surface.md`. Prompt:
  > `mode: diff`, `worktree: <worktree>`, `profile: <profile>`. Review the current branch diff for abuse of public and authenticated surface. You are deliberately given no context about why the change was made - judge the diff on its own. Before reporting any finding, open the full file and read the enclosing function, module and handler.

  When `<profile>/public-surface.md` is absent or `status: none`, record "abuse review skipped: no public-surface.md".

- **Database** - `flow:database-reviewer`, only when `<profile>/database.md` has `status: present` **and** its `## Detection rule` matches the diff. Queries do not live only in a schema folder, so detect by path **and** content, exactly as the rule states:

  ```bash
  # one line per `paths:` glob in ## Detection rule
  git diff <base>...HEAD --name-only -- '<glob>'
  # one line per `content:` regex, over the changed non-test files
  git diff <base>...HEAD --name-only --diff-filter=d | grep -vE '<test-file regex>' \
    | xargs -r grep -lE '<regex>' 2>/dev/null
  ```

  `<test-file regex>` comes from the "File naming" column of `<profile>/testing.md` `## Categories`. Those entries are globs, so convert them to one extended regex for `grep -vE` (e.g. `*.test.ts` becomes `\.test\.ts$`, and alternatives join with `|`).

  Test files do not count unless the rule says they do. If every command prints nothing, skip the reviewer and record "database review skipped: diff does not match database.md detection rule". When `<profile>/database.md` is absent or `status: none`, record "database review skipped: no database.md". Prompt:
  > `mode: diff`, `worktree: <worktree>`, `profile: <profile>`. Review the database work in the current branch diff - queries, migrations, schema, indexes - for whether each alteration is needed, performant, and conformant. You are deliberately given no context about why the change was made - judge the diff on its own. Before reporting any finding, open the full file and read the enclosing function or module.

- **Blast radius** - `flow:blast-radius-reviewer`, always. Prompt:
  > `mode: diff`, `worktree: <worktree>`, `profile: <profile>`. Review what the current branch diff affects outside itself - every consumer of each changed symbol, endpoint, query or cache key, schema, index, default, or documented requirement (including tests, stories, mocks, fixtures, docs, and behaviour docs), and twins of any defect it fixes. You are deliberately given no context about why the change was made - judge the diff on its own. Before reporting any finding, open the full file of every consumer and read the enclosing function or module - never conclude from a hunk or a grep line alone.

  The other passes read the diff; this one reads the code that *uses* the diff. Shared cache keys, mocks that make a test green because a call fails, and documented requirements the change contradicts all live outside the hunks.

- **Project reviewers** - every file in `<profile>/reviewers/*.md` is dispatched alongside the panel, in the same message, according to its own `runs when` line. Read each file whole:
  - **Runs when.** Its `runs when` line decides. Dispatch it when the line says it runs always or at PR time, or states a condition the diff meets (check the condition against the diff yourself, the way the database detection rule is checked). Skip it when the line names only proposal time, or a condition the diff does not meet, and record "project reviewer `<file>` skipped: <its runs when line>". A file with no `runs when` line is not guessed at: skip it and record "project reviewer `<file>` skipped: no runs when line".
  - **Dispatch.** `subagent_type` is the agent the file names, else `general-purpose`. `model` is the model the file names, else `sonnet`. The prompt is the file's own prompt, plus `worktree: <worktree>`, the diff base `<base>`, and `profile: <profile>` when the file's Input takes it. Append: "You are deliberately given no context about why the change was made - judge the diff on its own. Before reporting any finding, open the full file and read the enclosing function/module - never conclude from the diff hunk alone." Nothing else: the unbiased rule binds project reviewers too.

**Why the read-the-whole-file rule is load-bearing:** on an error-normalization change, two reviewers reasoned from hunks and reached wrong conclusions *in opposite directions*: a message-only branch shadowed a type check further down, so unwrapped errors shipped with the wrong status code. Neither model size nor the standard catches that without the surrounding function in context.

### 3. Resolve PR comments - via `flow:resolve-pr-comments`

Invoke `/flow:resolve-pr-comments <pr-number>` for this PR, passing `profile: <profile>`: it reuses this profile and does not ask the smoke-test question again (step 0 already did). It fetches the unresolved review threads (the bot reviewer named in `<profile>/forge.md`, other bots, humans), fixes or answers each one, runs the gate, pushes, verifies the push landed, and resolves the threads. Dispatch it concurrently: invoke it immediately after the Agent calls in step 2, without waiting for the panel to return, so the thread work overlaps the unbiased reviews. Unless one of its inline triggers holds, use its dispatch mode, so it runs in a subagent while the panel does.

- **The bot wait.** When `/flow:implement-issue` handed off after `flow:bot-review-waiter` returned `VERDICT=READY`, or `<profile>/forge.md` names `bot-reviewer: none`, the threads are ready now. When this flow was run by hand and `<profile>/forge.md` names a bot reviewer, do not judge "settled" yourself: dispatch `flow:bot-review-waiter` (background) with `profile: <profile>` and `pr: <pr-number>` in the same message as the panel (a review that already settled returns `VERDICT=READY` on its first snapshot), and invoke `/flow:resolve-pr-comments` when it returns `VERDICT=READY`. On `VERDICT=TIMEOUT` or `VERDICT=NONE`, report it and ask the user whether to resolve the threads that exist now or wait. Never request the bot review from here; `/flow:implement-issue` or the user does that.
- `flow:resolve-pr-comments` pushes its own commit, because it must verify that push before it resolves a single thread. That push is the one exception to step 5's single push (QA's fixes are the other, step 6).

### 4. Apply fixes from every source

Wait until the panel **and** `flow:resolve-pr-comments` have both returned: they share this worktree, and editing while the thread work is still committing collides with it.

Collect the findings from every reviewer (the abuse review's `## Abuse review` section and every project reviewer included) and the `flow:resolve-pr-comments` summary. Verify each against source, apply the worthwhile fixes, and skip false positives with a one-line reason each. Keep changes scoped to the PR.

- **An accepted risk needs a ticket.** An abuse or security finding declined because the risk is accepted, rather than because it is a false positive, MUST cite a filed ticket. File one through `/flow:create-ticket`, passing `profile: <profile>`, if none exists (after the user confirms), and record it where the route's posture lives: the registry or declaration file `<profile>/public-surface.md` `## Route declarations` names. Without `<profile>/public-surface.md` (absent or `status: none`), record it in the PR description instead: the accepted risk, one line on why, and the ticket link. The forge profile has no operation for editing a PR body, so give the user that line in the hand-off to add, and do not improvise one.
- **No unfiled follow-up survives.** Read `<profile>/docs-pattern.md` `## Follow-up marker location`: it names where this PR's proposal artifact keeps its follow-ups (for `openspec`, the change's folder under `openspec/changes/<change>/`, never `archive/`, which is history, not this PR's work; otherwise the proposal file or design doc at the location the profile gives). Grep exactly that location, and nothing else:

  ```bash
  grep -rniE '\*\*tracked\*\*.*pending filing' <follow-up marker location>
  ```

  The pattern catches the exact marker `**tracked**, *pending filing*` and any loose spelling of it. Each hit is a disposition still waiting for its ticket. List the hits for the user and ask, for each, whether to file it or fold it into this PR. Folding in is the user's call; never fold one in unasked. File each one to be filed through `/flow:create-ticket`, passing `profile: <profile>`, and write its link in place of the marker. For each one the user folds in:

  1. **Revise the whole artifact**, as `/flow:implement-issue` Phase 4 step 3.4 describes: scope, disposition **fixed here (folded: F<n>)** in place of the marker, tasks and their tests, and the behaviour-doc delta. In `openspec` that is `proposal.md`, `design.md`, `tasks.md` and the spec delta (a new spec gets an ADDED delta); then run the validation `<profile>/docs-pattern.md` `## Proposal artifact` names and fix what it reports.
  2. **Implement it with its tests**, per `<profile>/testing.md`.
  3. **Re-review it.** In one message, re-dispatch the step 2 panel over the updated diff (each `Runs when` condition re-checked against it), plus `flow:proposal-reviewer` with `mode: diff`, `worktree: <worktree>`, `profile: <profile>` and `artifact: <artifact>`, so the code is checked against the revised promise. The same unbiased framing applies. Triage their findings as above.

  All of this happens **before** step 5's push. If the PR has no proposal artifact at that location (no active change), skip the check and record "follow-up check skipped: no proposal artifact for this PR". If you cannot tell which artifact is this PR's, ask; never grep a neighbour's.

This flow never archives the proposal. Archiving or moving it from a branch that is behind the default branch replaces a behaviour doc wholesale with a delta drafted against an older base, silently resurrecting whatever an intervening change removed. What happens after merge is `<profile>/docs-pattern.md` `## After merge`, run on up-to-date main by `/flow:merge-cleanup`.

### 5. Verification gate, then ONE push

Run the local gate exactly as `<profile>/verification.md` says:

1. Satisfy `## Prerequisites` first.
2. Run every command in `## Commands`, from the worktree root, in the order listed, **each in its own shell call**, capturing each exit code the way the file says (append `; echo "exit=$?"`). The gate passes only when every command exits 0. Never infer success from output text, and never skip a command because an earlier one passed.
3. Steps under `## CI-only checks` are CI's job; name them in the hand-off as left to CI.

If a check fails, fix the cause and re-run the whole gate. Never suppress a lint or type check, and never skip a failing test.

Then commit and push **once**, not per step:

- Stage explicit paths (never `git add -A`), and confirm with `git status --short` that every file you meant is staged: one stale pathspec makes `git add` stage nothing.
- Commit in the `commit-style` of `<profile>/forge.md` `## Project values`, with its `commit-trailers`. When `signing` is `required`, never bypass it; if signing fails, stop and ask the user to fix it, then retry the same commit.
- Push. Force-pushing is a gate in `<profile>/gates.md`; never do it on your own.
- Confirm the push landed: `git fetch origin <branch>` then `git log --oneline origin/<branch>..HEAD` must print nothing.

If steps 3-4 produced no change to commit, there is nothing to push; say so in the hand-off.

### 6. QA the pushed PR in one subagent

Only when `<profile>/qa.md` exists with `status: present`. Otherwise skip this step and record "QA skipped: no qa.md".

Only after step 5's push lands, dispatch **one** QA subagent: `subagent_type: general-purpose`, `model: opus`. QA runs after the push, not alongside steps 2-5: it must exercise the reviewed code, and its fixes would collide with your step-4 edits in the same worktree.

Prompt:

> Invoke the `flow:qa` skill for PR `<pr-number>` from the worktree root `<worktree>`, with `profile: <profile>`. You are the host for that skill: you scope, judge, and fix, and you dispatch its Sonnet drivers and Haiku runners yourself. Return the skill's Phase E report (scenarios run, bugs fixed with commit SHAs, anything escalated) as your final message. Wherever this skill says ask the user, do not act: stop and return the question as your final message; the orchestrator relays it to the user.

While it runs, this session drives no browser of its own. That subagent and its Sonnet drivers are the only browser users here, because every agent in a session shares one browser automation instance. Other sessions get their own browser only if the browser MCP runs isolated. `flow:qa` covers that check and the fallback.

### 7. Hand off

Report to the user:

- what each reviewer found (abuse and project reviewers included), what was fixed, and what was rejected, with the reason;
- the `flow:resolve-pr-comments` summary: threads addressed, declined, skipped;
- accepted risks and the tickets that track them (without `<profile>/public-surface.md`, the line for the user to add to the PR description); follow-ups filed in step 4, with their links; follow-ups folded in at step 4, with the artifact files revised and the re-review's findings;
- the local gate result, command by command, and the checks left to CI;
- the QA subagent's report, or "QA skipped: no qa.md";
- **every step that was skipped, and why**, one line each, for example: "abuse review skipped: no public-surface.md", "database review skipped: diff does not match database.md detection rule", "project reviewer `<file>` skipped: <reason>", "follow-up check skipped: no proposal artifact for this PR", "QA skipped: no qa.md", "smoke test pending: user chose to continue". Write "nothing skipped" when that is true;
- what happens to the proposal artifact after merge, per `<profile>/docs-pattern.md` `## After merge`.

End with "Fan-out and QA complete and pushed.", or "Fan-out complete and pushed; QA skipped: no qa.md." when QA did not run.

---

## What you must not do

- Do not paste ticket, proposal or design rationale into the review subagents.
- Do not push per step: one consolidated push at the end of step 5. `flow:resolve-pr-comments` pushes its own fixes, and the QA subagent pushes its own.
- Do not start the QA subagent before step 5's push lands, and do not start more than one.
- Do not `git add -A`.
- Do not archive, move or delete the proposal artifact; that is after-merge work on up-to-date main.
- Do not dispatch a plugin component by its bare name: always `flow:<name>`. A bare name can resolve to a same-named project or user component instead of this plugin's.
