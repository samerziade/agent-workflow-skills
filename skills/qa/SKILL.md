---
name: qa
description: Use when a pull request's changed feature should be QA'd in a browser against the project's live local stack, and the project profile has a qa.md. Exploratory and fix-as-you-go: a Sonnet agent drives the app through the Playwright MCP, Opus judges the result and fixes the bugs it confirms. Not the project's deterministic test suite. Invoke with /flow:qa [<pr-number>], or by /flow:review-fanout after the push.
---

# QA: exploratory browser QA with an autonomous fix loop

Exploratory, agent-driven QA of the feature THIS PR changed. It drives the project's **live local stack** in a browser through the Playwright MCP and fixes what it finds. It is browser-only in v1. Every project fact (how to boot, the URLs, the logins, the seed data, the teardown, the expected console noise) comes from `<profile>/qa.md`. A fact that file does not state is never guessed.

## Invocation

```text
/flow:qa
/flow:qa <pr-number>
```

- `<pr-number>`: optional. If omitted, QA the current branch's PR (Phase A finds it).
- `/flow:review-fanout` invokes this skill after its push, passing `profile: <profile>` and the worktree root. In that case it is usually a dispatched subagent (see "If you are the dispatched subagent").

## Two rules you must never break

> **1. Never kill processes by name or in bulk** (no `killall`, no `pkill <runtime>`). The Playwright MCP server is itself a process of the same runtime as the app; a blanket kill orphans this session's browser. Stop the stack only through the tracked background task or the `teardown:` command in `<profile>/qa.md` (Phase E).
>
> **2. Never take down or reset a shared service.** `<profile>/qa.md` `## Shared services` lists the services other worktrees or sessions use and the commands that must never run because they would stop or reset them. Any command that touches a listed shared service is a gate: stop, say what it would do, and wait for an explicit yes. **If `<profile>/qa.md` does not settle whether a boot, restart or teardown command stops or resets something other worktrees use, treat it as a gate and ask.**

## Step 0: Resolve the profile

**When you were given `profile:`** (`/flow:review-fanout` invoked this skill, or you are a dispatched subagent): use it as `<profile>`, skip the `profile-path.sh` call and the smoke-test question, because the caller already ran both. Every other rule in this step still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`.
- **Any other non-zero exit**: stop and report the script's stderr verbatim.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in.

Then read `<profile>/README.md`: the reading rules, the glossary, `## Files`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows any integration as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the report.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/qa.md` | the whole flow: boot, URLs, logins, seed data, teardown, known noise | stop with exactly: `QA skipped: no qa.md` |
| `<profile>/gates.md` | every step: actions that always go to the user | stop and offer `/flow:init` |
| `<profile>/forge.md` | finding the PR (`## Find PR`), the diff base (`default-branch`), commit style | stop and offer `/flow:init` |
| `<profile>/verification.md` | Phase D gate | stop and offer `/flow:init` |

Then check `<profile>/qa.md` frontmatter: it must say `driver: browser`. If `driver:` is anything else, stop with exactly `QA skipped: driver <x> not supported in v1`, with `<x>` replaced by the value found.

**UNSET means stop and ask.** Any `<profile>/qa.md` line this flow needs (`boot:`, `ready-check:`, a URL, a login, `teardown:`) that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` is a call-time value you fill from the PR at hand.

**Teardown precondition.** Before booting anything, check that `<profile>/qa.md` `teardown:` is present and does not contain `<UNSET:`. If it does, stop and ask before starting anything, because teardown must always be able to run.

**Gates.** Every action listed in `<profile>/gates.md` (`## Always ask first`, `## Never`) goes to the user: stop, say what you are about to do, and wait for an explicit yes. **Show every command before it runs**, including each boot, ready-check, seed and teardown command read from `<profile>/qa.md`.

### If you are the dispatched subagent

Wherever this skill says ask the user, do not act: stop and return the question as your final message; the orchestrator relays it to the user. This applies to you as the host of this skill and to every Sonnet driver you dispatch: a driver that hits a question it cannot settle from its brief stops and returns that question as its final message to you, and you either answer it from `<profile>/qa.md` or return it upward.

## Model routing: who does what (cost and accuracy)

The token firehose in this skill is the browser accessibility snapshot (the full tree, thousands of tokens each, dozens per scenario). Keep it out of the Opus host context. **Opus (this host session) is the scoper, judge and surgeon; a Sonnet subagent is the sensor and driver; a Haiku subagent, when used, is the command runner.**

| Work | Who | How |
|---|---|---|
| Scope: diff to scenarios plus **expected outcomes** | **Opus (host)** | inline, Phase A |
| Boot, restart, verify-gate and teardown commands | **Haiku subagent**, or inline | `Agent` with `subagent_type: general-purpose` and `model: haiku`; cheap |
| Drive a scenario in the browser (clicks, snapshots, evidence) | **Sonnet subagent** | one driver per scenario, Phase C |
| Judge: observed vs expected, pass / fail / is-this-a-bug | **Opus (host)** | inline, Phase C |
| Root cause and fix (`superpowers:systematic-debugging`, TDD) | **Opus (host)** | inline, Phase D |

**The Haiku rows are fixed command strings whose output is filtered, not interpreted.** Run the given commands verbatim and return the distilled lines. Anything that needs a decision about *what* to run belongs on Sonnet or Opus.

**Never delegate to a subagent:** deciding whether a scenario truly passed, or authoring a fix. Subagents report; Opus rules. If a Sonnet driver reports it **cannot reach the `browser_*` MCP tools**, drive that scenario inline on the host instead: you lose the cost saving, not the QA.

## One browser per session (`--isolated`)

Several Claude sessions can run QA at once. Without `--isolated`, every session's Playwright MCP opens the **same** on-disk browser profile. While one session holds it, the others fail with `Browser is already in use` and stall until a human closes the browser. `--isolated` keeps each MCP's profile in memory, so each session launches its own browser. It is a user-level setting:

```bash
claude mcp get playwright | grep -q -- '--isolated' && echo ISOLATED || echo "NOT ISOLATED"
```

If it prints `NOT ISOLATED`, tell the user the fix and let them apply it (it changes their user-level MCP registration, so it is theirs to run): remove the `playwright` server and add it again with `--isolated` as an argument to the Playwright MCP command; it takes effect in sessions started afterwards.

If a `browser_*` call returns `Browser is already in use`, do not wait for it and do not kill the other session's browser. Tell the human to apply the fix above, then drive the scenarios in an isolated headless Chromium script instead: a throwaway script outside tracked files that launches its own browser, visits the app URL from `<profile>/qa.md` `## URLs`, and prints one JSON object per scenario with the observed state, console errors, and every response of status 400 or above. Delete it afterwards.

**Inside one session there is still only one browser.** Every subagent shares the session's MCP and therefore its browser, cookies and local storage. A separate tab is not isolation, because auth is per origin. Drivers run one at a time (Phase C).

## Phase A: Setup and scope (Opus, inline)

Detect the PR and the diff:

- **PR.** Run the `## Find PR` section of `<profile>/forge.md` - the section whose heading line is exactly `## Find PR` - as written, with `<head-branch>` set to the current branch (`git rev-parse --abbrev-ref HEAD`). If the section is missing, stop and offer `/flow:init`; if it contains `<UNSET:`, stop and ask. If a `<pr-number>` argument was given and it is not the PR found, the current branch is not that PR's head branch: stop and ask which worktree to run in.
- **Diff.** `<base>` is the `default-branch` value in `<profile>/forge.md` `## Project values`.

```bash
cd "$(git rev-parse --show-toplevel)"      # the PR's worktree root
git diff <base>...HEAD --name-only         # what changed
```

Read the PR's `title` and `body` as captured by `## Find PR` above (never through another forge call), and the proposal artifact for this branch if `<profile>/docs-pattern.md` names one. Translate the changed code into **user-facing scenarios**, and for each write the **expected outcome**: the concrete state you would assert on success. Cover the happy path plus the obvious edges (empty state, invalid input, the error path). Scope is reconstructed from the diff; do not rely on prior chat context. This scenario-and-expectation list is what the Sonnet drivers report against and what you judge.

**Decide whether booting can exercise the changed path at all.** On a diff with no UI surface, ask what a boot would execute. If the changed branch cannot run locally (a missing per-environment secret, no seeded state, a feature flagged off), a boot yields a green-looking result that proves nothing: skip it, QA the layer where the unvalidated risk lives, and say so in the report. When code reads an **external system's metadata or shape** (a payment provider's object metadata, a third-party payload), query the real object; a mocked test only proves you read the field you chose, never that it is the right field. A missing per-environment secret that makes the real path unreachable is a gate blocker, not a nit. Do not spend a boot on what is statically guaranteed (a type annotation plus the type checker proves dependency wiring).

If the diff has no path a browser can reach, stop here: skip the remaining phases and report "QA skipped: diff has no browser-reachable path", with the reason.

## Phase B: Boot the stack (mechanical; Haiku subagent or inline)

Everything in this phase comes from `<profile>/qa.md`. Use the session scratchpad directory as `$SCRATCH` for logs.

1. **Choose the boot mode.** `<profile>/qa.md` `## Boot` `modes:` lists the boot variants and when each applies. Pick the one the diff calls for. A mode that substitutes a fake for a real external service is a coupled trade-off, not a default: if this PR exercises the real service, boot the mode that keeps it real. If the real-service mode will not boot, that is a **blocker to report** (go to Phase E, then stop), never a reason to silently fall back to the fake mode, because that tests the fake and reports a false green. If `modes:` does not say which applies, stop and ask.
2. **Boot.** Run the `boot:` command from `<profile>/qa.md` `## Boot`, in the worktree root. A long-running stack goes in the Bash tool's `run_in_background: true`, so the harness tracks it as a task; redirect its output to `$SCRATCH/qa-server.log`. Record the **task id** from the tool result: Phase E needs it. Do not use process-group tricks that are absent on some platforms; a tracked background task is the portable form.
3. **Wait until ready.** Poll the `ready-check:` command or URL from `<profile>/qa.md`, in a normal foreground call, and fail loudly after about 120 seconds. If it never becomes ready, read `$SCRATCH/qa-server.log` (or the background task's output). A backgrounded shell is non-interactive, so a runtime or tool version manager that loads lazily in interactive shells may not be on `PATH`; check that before blaming the app. Report the cause, then go to Phase E before stopping.
4. **Live-integration assertion** (only when the chosen mode is meant to keep a real external service). Before ANY scenario, prove the integration is genuinely live, so a false green cannot be reached silently. `<profile>/qa.md` `## Boot` states how (the variables that must be unset, the generated files that must be absent). Run those checks verbatim. If any fails, **abort and report the blocker**; do not downgrade to the fake mode. If `<profile>/qa.md` gives no such check for a real-service mode, say so in the report instead of assuming the integration is live.
5. **URLs.** The base URL and any API URL come from `<profile>/qa.md` `## URLs`. A worktree may be offset from the main checkout's ports; if `## URLs` says how the offset is derived, derive it the way it says. Never assume the main checkout's ports.

## Phase C: Exercise (Sonnet drives, Opus judges)

For each scenario from Phase A, dispatch **one Sonnet driver subagent** (`Agent` with `subagent_type: general-purpose` and `model: sonnet`), **strictly one at a time**: wait for its report before dispatching the next. Concurrent drivers drive the same browser and report each other's actions as product bugs. Before each driver, call `browser_close` so the next starts with a fresh context and no leftover login. A driver has full autonomy to drive and explore *within that scenario*; it does NOT judge correctness. It returns evidence and a tentative verdict.

**Driver brief (give it all of this):**

1. **Context:** the base URL, the scenario steps, and the **expected outcome**.
2. **Auth:** the login to use, resolved by you from `<profile>/qa.md` `## Logins and seed data`, and the sign-in steps that file gives. `## Logins and seed data` names secrets by environment variable only. **Resolve any secret yourself before dispatching** by the way the file states (the host reads the variable); put the literal value the driver needs in the brief only when the profile says it may, and never write a secret into the PR comment, the report or a commit. **State in the brief: "do not read any `.env` file or other secret store."** Some permission classifiers block that extraction, and a driver will route around the block by reading the whole file another way. If a driver reports a classifier block, surface it to the user; do not accept the workaround.
   - **Stale browser state.** The MCP browser keeps local storage across runs and worktrees. A leftover session issued against another database can make a public route look auth-gated. Before any anonymous scenario, open the app origin and clear local and session storage via `browser_evaluate`.
   - A script cannot clear an httpOnly cookie, so a driver that signed in and then "cleared storage" may still be authenticated. Adjudicate any "anonymous visitor sees X" claim in a truly fresh browser context (a throwaway script that launches its own browser, as in the `--isolated` section) and with an unauthenticated request.
   - A seeded login the scenario needs but that the stack lacks is not a bug in the PR. Say which login is missing, and either use a throwaway account the sign-in flow lets you create (and list in the report the scenarios it could not cover, since it has no seed data), or stop and ask. Fixing the seed is the user's call.
3. **Drive** the scenario with the Playwright MCP: `browser_snapshot` to read state, `browser_take_screenshot` for any failure or oddity, with `filename: ".playwright-mcp/<branch-name>-<scenario>-<n>.png"` spelled out in full. The MCP refuses scratchpad paths, and a bare filename lands untracked in the main checkout root, where it collides with sibling sessions. Explore one level deeper on anything that looks off, then return.
4. **ALWAYS-REPORT signals** (report every one, regardless of the scenario; this is what makes the evidence trustworthy):
   - every console error (`browser_console_messages`), verbatim;
   - every network response with status 400 or above (`browser_network_requests`): method, path, status;
   - any unexpected redirect or final URL;
   - any visibly broken or empty render, uncaught dialog, or infinite spinner.
5. **Return a structured report, not a human message:**
   - `scenario`, `stepsTaken` (brief), `verdict` (PASS | FAIL | UNSURE);
   - `expected` vs `observed` final state;
   - `signals`: the always-report list above (empty arrays if clean);
   - `evidence`: screenshot file paths, key snapshot excerpts;
   - `dataCreated`: any accounts or content it created.
6. **Questions:** if the driver cannot proceed without a decision (a missing login, an ambiguous step), it stops and returns the question as its final message. It never asks the user directly.

**Opus adjudicates each returned report; do not rubber-stamp:**

- A signal matching an entry in `<profile>/qa.md` `## Known noise` is expected locally and is not a finding. Every other console error or response of status 400 or above counts.
- `verdict: PASS` **but** `signals` show any counted error or response of status 400 or above: treat as **UNSURE**; re-drive or inspect inline before accepting.
- `FAIL` or `UNSURE`: confirm the repro inline (browser or direct request), then enter Phase D.
- Only a `PASS` with clean signals and `observed == expected` is accepted without re-driving.

**Direct requests** (fast data setup and assertions, no UI round-trip): when `<profile>/qa.md` gives an API URL and its auth, use plain HTTP requests from the host for setup and assertions. Spot-check authorization where the change touches it: create or fetch with a forged owner or another account's id and assert the response carries the viewer's own. Create accounts and content freely (messy local data is fine), but create-only: never reset a shared database. When `## Logins and seed data` gives a `seed:` command, that is how to get realistic data; run it as written, show it first, and do not improvise a seeding path the profile does not state.

## Phase D: Autonomous fix loop (Opus owns root cause and fix)

For each confirmed bug, loop (maximum **3** iterations per scenario):

1. Reproduce (browser or direct request) and capture the exact failure.
2. Invoke `superpowers:systematic-debugging` to find the root cause.
3. Fix it. For logic bugs, write the failing test first (TDD), then implement.
4. **Verification gate, run in a Haiku subagent** (`model: haiku`) to keep large test output out of the host context. Have it run every command in `<profile>/verification.md` `## Commands`, in order, each in its own shell call with its exit code captured the way that file says, and return only pass/fail plus the failing lines. Opus reads the distilled result and iterates.
5. Commit explicit paths (never `git add -A`) in the commit style of `<profile>/forge.md`, with its trailers, and push. Force-pushing is a gate in `<profile>/gates.md`; never do it on your own.
6. If the fix changed code the running stack does not hot-reload, **restart the stack**: the Phase E stop recipe, then Phase B again (a Haiku subagent can run both). Fixes the stack picks up live do not need a restart; `<profile>/qa.md` `modes:` or `## Boot` says which is which, and when it does not, restart.
7. Re-run the failing scenario (a new Sonnet driver).

If a scenario still fails after 3 iterations, STOP that scenario, record the repro and what was tried, and escalate to the human. Do not loop forever.

## Phase E: Teardown and report

**Teardown always runs, including when a scenario failed, a blocker stopped the run, or a question is being returned.** Stop the stack by its tracked task, never by process name:

- Call `browser_close` to release this session's browser.
- Stop the background task from Phase B by its task id (use the harness's task-stop tool).
- Run the `teardown:` command from `<profile>/qa.md` `## Teardown`, shown first. If it is missing or `<UNSET:`, stop and ask; do not improvise one. A command that would stop a shared service is a gate: ask.
- Move any of your own screenshots that landed outside `.playwright-mcp/` out of the main checkout; stray untracked files there can make worktree teardown skip its main pull. Never delete a sibling session's files.
- Leave every service listed in `<profile>/qa.md` `## Shared services` running.

**Report** (in-session, and also as your final message when a caller such as `flow:review-fanout` dispatched you as a subagent):

- scenarios run, bugs found and fixed (with commit SHAs), anything escalated, and any scenario skipped or uncovered, with the reason;
- name a login by its variable or role, never by its resolved address or secret, here and in the PR comment;
- the boot mode used and, for a real-service mode, the result of the live-integration assertion.

Post a concise PR comment with the same summary only through a forge operation `<profile>/forge.md` states for it. The forge profile may not define one; if it does not, give the summary to the user in the hand-off to post, and do not improvise a command.

## What you must not do

- Never kill processes by name or in bulk (the Playwright MCP shares the runtime).
- Never stop, reset or drop a service listed under `## Shared services`, and never run a boot, restart or teardown command whose effect on shared services `<profile>/qa.md` leaves unsettled without asking.
- Never run a boot, ready-check, seed or teardown command that `<profile>/qa.md` does not state, and never run any command without showing it first.
- Never silently downgrade a real-service boot to the fake mode.
- Never `git add -A`, and never force-push without the user's yes.
- Never let a Sonnet driver's `verdict: PASS` stand when its own signals show counted errors: Opus re-drives.
- Never loop a failing scenario past 3 fix iterations: escalate.
- Never skip teardown.
