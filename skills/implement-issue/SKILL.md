---
name: implement-issue
description: Use when the user wants to implement a ticket end-to-end — fetches it from the project's tracker, creates a worktree, writes a proposal behind a hard approval gate, implements the work with tests, runs the local gate, pushes, opens a pull request and hands off to bot and panel review. Invoke with /flow:implement-issue <ticket-id> [epic:<ticket-id>].
---

# Implement a ticket

Fetch a ticket from the project's tracker, create an isolated git worktree, write a proposal for review, implement everything the ticket describes with full test coverage, run the local gate, push, and open a pull request on the project's code host. Every project fact (tracker commands, ticket id format, documentation pattern, gate commands, commit style, bot reviewer) comes from the project profile. A fact the profile does not state is never guessed.

> **Non-negotiable:** the proposal (Phase 4) is a **HARD GATE**. No implementation code is written until the proposal artifact exists in the form `<profile>/docs-pattern.md` prescribes and the user has explicitly approved it. This is the most commonly skipped step. Treat every phase ordering below as load-bearing.

The main loop of this skill typically runs on Opus. Mechanical steps (ticket operations, worktree setup, opening the PR) and pure retrieval (ticket body and comments) are delegated to cheaper sub-agents; see **Delegation map** below.

## Invocation

```text
/flow:implement-issue <ticket-id>
/flow:implement-issue <ticket-id> epic:<ticket-id>
```

- `<ticket-id>`: **required.** The ticket identifier in the tracker's form (the `id-format` value in `<profile>/tracker.md` `## Project values`). Strip a leading `#`; a bare number or key fragment is then normalized to that form.
- `epic:<ticket-id>`: **optional.** A parent ticket for broader project context. Normalize it the same way as `<ticket-id>`: strip a leading `#` (as in `#42`, which a shell would also read as a comment), then apply `id-format`. Without `epic:`, the fetch finds the parent itself.

## Prerequisites

- A flow profile in the main worktree, written by `/flow:init`.
- The CLIs and MCP servers that `<profile>/tracker.md` and `<profile>/forge.md` call, already proven by init's smoke test.
- Any current branch. The worktree branches off the remote default branch regardless.

## Delegation map

Before running a phase, check whether it is delegated. Dispatch with the `Agent` tool, using the named `subagent_type` and the inputs specified. Every agent whose Input takes `profile:` gets `profile: <absolute profile path>` from Phase 0 (`flow:worktree-setup` takes none).

| Phase | Work | Runs in | Why |
|---|---|---|---|
| 0 | Resolve the profile; read its README and the files this flow needs | **main (Opus)** | Nothing else may run without it. |
| 1 | Fetch ticket body + comments → structured brief | `flow:ticket-fetcher` (Sonnet); **main** when `<profile>/tracker.md` says `delegation: inline` | Retrieval + faithful summarization. |
| 2 | Create worktree, copy `.env`, run the project's post-create hook | `flow:worktree-setup` (Haiku) | Pure procedure. |
| 3 | Read the conventions, the behaviour docs and the code | **main (Opus)** | Feeds later design decisions. |
| 4 | Write the proposal artifact per `<profile>/docs-pattern.md` | **main (Opus)** | Core reasoning. |
| 4 | Run the audits: `flow:proposal-audits <artifact> --collect` | **main (Opus)** | The audits need the proposal and the code in context. |
| 4 | Fold-in triage: decide which follow-up candidates join this change, revise the proposal | **main (Opus)** | Needs the full proposal and code context; it is a scope judgement. |
| 4 | Review the proposal: fidelity, security, database, blast radius, abuse, project reviewers | `flow:proposal-reviewer`, `general-purpose`, `flow:database-reviewer`, `flow:blast-radius-reviewer`, `flow:abuse-reviewer` (all Opus); each applicable `<profile>/reviewers/*.md` file (its own agent and model) | Fresh, adversarial eyes before the approval gate; main triages the findings. |
| 5 | Implement code + tests | **main (Opus)** | Core work. |
| 6 | Run the gate in `<profile>/verification.md`; triage failures | **main (Opus)** | Interpreting failures needs reasoning. |
| 7 | Draft commit message, stage, commit, push | **main (Opus)** | Message drafting needs diff context. |
| 8 | Draft PR title + body; open the PR (ready for review, not a draft). Main also requests the bot review when the forge names one (non-fatal). | **main drafts, `flow:pr-creator` (Haiku) executes** | Opus writes the PR, Haiku runs the forge command. |
| 8a | Close the ticket on merge, through the tracker's close keyword in the PR body | **no-op at PR-open time** | The forge and tracker link and close it. |
| 8b | Only when `<profile>/forge.md` names a bot reviewer: wait for it to *finish*, then run `/flow:review-fanout` | `flow:bot-review-waiter` (Haiku) | Stability judgement (activity quiet ≥ 90 s) beats a bare existence check; a cheap background poll keeps the Opus context out of the loop. |

### What you must NOT delegate

- **The proposal** — design quality matters; stay in the main agent.
- **Writing implementation code** — the whole point.
- **Test, lint and gate failure triage** — delegating loses context and does not save cost on the hard part.
- **Commit message and PR body drafting** — the main agent already has the diff loaded.

When delegating, pass `model` in the `Agent` call only to override the agent's declared model (rarely needed).

---

## Workflow

Follow the phases in order. Keep a running list of every step you skip and why; the hand-off reports it.

### Phase 0: Resolve the profile — main agent

Do this before anything else: before parsing the ticket further, before any tracker call, before any worktree exists.

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`. Create no worktree, make no tracker call, dispatch no agent.
- **Any other non-zero exit** (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Create no worktree, make no tracker call, dispatch no agent.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in. Pass it as `profile: <profile>` to every agent whose Input takes `profile:`.

Then read `<profile>/README.md`: the reading rules, the glossary (every later phase uses its terms), `## Files`, `## Conventions live in`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows any integration as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the hand-off.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/tracker.md` | Phase 1 fetch, `id-format`, `delegation`, `## Search`, `## Close keyword` | stop and offer `/flow:init` |
| `<profile>/worktrees.md` | Phase 2 `id-form` | stop and offer `/flow:init` |
| `<profile>/docs-pattern.md` | Phases 3–4: behaviour docs, proposal artifact, follow-up marker location | stop and offer `/flow:init` |
| `<profile>/testing.md` | Phases 3–6: runner, categories, mock rules | stop and offer `/flow:init` |
| `<profile>/verification.md` | Phase 6 gate | stop and offer `/flow:init` |
| `<profile>/forge.md` | Phases 7–8: commit style, PR, bot reviewer | stop and offer `/flow:init` |
| `<profile>/gates.md` | every phase: actions that always go to the user | stop and offer `/flow:init` |
| `<profile>/database.md` | Phase 4 database reviewer | skip that reviewer; record it |
| `<profile>/public-surface.md` | Phase 4 abuse reviewer, security standard | skip the abuse reviewer; record it |
| `<profile>/navigation.md` | Phase 3 graph navigation | use grep; record it |
| `<profile>/reviewers/*.md` | Phase 4 project reviewers dispatched with the panel | none to dispatch; nothing to record |

**UNSET means stop and ask.** Any profile line this flow needs that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` in an operation is a call-time value you fill from the ticket, PR or change at hand.

Throughout the flow, every action listed in `<profile>/gates.md` (`## Always ask first`, `## Never`) goes to the user: stop, say what you are about to do, and wait for an explicit yes, even mid-phase and even when an earlier step was approved.

### Phase 1: Fetch ticket context — via `flow:ticket-fetcher`, or inline

Read the `delegation` value in the frontmatter of `<profile>/tracker.md`.

- **`delegation: agents`** — dispatch `flow:ticket-fetcher` with:

  ```text
  profile: <profile>
  ticket: <ticket-id>
  epic: <ticket-id>   # only if supplied
  ```

- **`delegation: inline`** — plugin agents cannot reach this tracker (init's smoke test found that out). Do **not** dispatch `flow:ticket-fetcher`. Run the `## Fetch` section of `<profile>/tracker.md` yourself: the section whose heading line is exactly `## Fetch`, as written, with call-time placeholders filled from the ticket id normalized to `id-format`. Run its parent lookup when no `epic:` was given, and fetch the epic's body (not its comments) when there is one. Then write the same brief the agent would, with the same rules (comments override the body, later over earlier, and each override is called out; never invent content; unanswered questions go to Open questions) and these sections in this order, omitting only empty ones:

  ```markdown
  # Brief: <ticket-id> — <title>

  **State:** <open | closed>
  **Labels:** <comma-separated list, or "none">
  **Parent epic:** <ticket-id or "none">

  ## Goal
  ## Acceptance criteria
  ## Files and paths mentioned
  ## Dependencies
  ## Decisions from comments
  ## Open questions
  ## Epic context (if provided)
  ```

  If a command fails, stop and report its error; never retry or improvise. Record "ticket fetch ran inline: `delegation: inline`" for the hand-off.

Either way, **read the whole brief** before proceeding. If the fetch failed, stop: no worktree is created. If the brief flags open questions, raise them with the user before Phase 2. Do not silently proceed.

### Phase 2: Create the worktree — via `flow:worktree-setup`

1. Read `id-form` from `<profile>/worktrees.md` `## Project values`. It decides what you pass as the ticket id:
   - `numeric`: the bare number (`1234`), which gives `issue-1234`;
   - `keyed`: the key as the tracker shows it (`ENG-123`), which gives `eng-123` and keeps the key in the branch name so the tracker can link the PR;
   - `none`: no ticket id; pass a `name` instead of `ticket-id` and `slug`.
2. Pick `<type>` (`feat`, `fix`, `refactor`, `chore`, `docs`, `test`) from the nature of the ticket.
3. Pick a `<slug>`: kebab-case, under 5 words. Example: "Scaffold the billing service" → `billing-service`.
4. Dispatch `flow:worktree-setup` with `type`, `ticket-id` and `slug` (or `type` and `name` when `id-form` is `none`).
5. After it returns, `cd` into the **absolute path on its first line** (`Worktree: <abs path>`) for the rest of the workflow. Never reconstruct the path from a relative `../<repo>-worktrees/...` guess: a relative path depends on the current directory and can land outside the intended location. Note the `Branch:` line; Phase 7 pushes it.
6. **Save the Phase 1 brief to a file** so reviewers can read it: write it verbatim to `<git-dir>/flow/brief-<ticket-id>.md`, where `<git-dir>` is the output of `git rev-parse --absolute-git-dir` run inside the new worktree. That is the worktree's private git directory: outside the working tree, so the brief is never staged or committed, and it is removed with the worktree on teardown. Call this absolute path `<brief>`.

The profile stays in the main worktree. Never copy it into the feature worktree (copies go stale), and do not look for one there; keep using the absolute `<profile>` path from Phase 0. If the agent reports a hook failure, `<profile>/worktrees.md` `## Hooks` says what the hook does; report the failure and ask before continuing.

### Phase 3: Explore and understand — main agent

Do this yourself. You need the conventions in context to design and implement well.

Search tooling: use the graph only when `<profile>/navigation.md` exists, has `status: present`, and names a graph. Query it first for structural questions (callers, dependents, sibling implementations), then confirm with grep, because the graph misses literal strings. When `<profile>/navigation.md` is absent or `status: none`, use grep and glob alone, and record "graph navigation skipped: no navigation.md" for the hand-off.

1. **Load the testing standard FIRST.** Read `<profile>/testing.md` (runner, categories, mock-versus-real rules, fixtures and factories) and the required-coverage categories in `${CLAUDE_PLUGIN_ROOT}/skills/testing-review/SKILL.md` (the standard `flow:testing-review` applies at fan-out; read it, do not run the review now). Load them before reading anything else, so every later decision (module boundaries, injection seams, pure-versus-I/O splits, schema placement, clock control, deletion and lifecycle coverage) is made with the test conventions in context. Testability is a design input, not a post-hoc chore.
2. **Read the conventions.** Every file `<profile>/README.md` lists under `## Conventions live in`, every file those link to that applies, and any nested instruction file in the area you are touching.
3. **Read the codebase areas** relevant to the ticket: existing patterns, imports, conventions. Reuse the nearest existing module of the same kind as a template. Also read at least one nearby test file to anchor on the project's actual test style, not your general priors.
4. **Read the behaviour docs.** `<profile>/docs-pattern.md` `## Behaviour docs` and its `behaviour-docs-path` value say where the project's behaviour of record lives (for `openspec`, the capability specs). **Nothing else in this flow loads them, so you must do it here.** Enumerate the candidates, then **read every document plausibly in scope; do not pre-filter by name.**
   - **A name is not enough information to exclude a document.** Deciding "that one is about the UI, not my hooks" or "that is the read path, I am on the write path" *from the title alone* is exactly how you miss a constraint. If a name leaves any doubt, open it and skim its requirement headers before ruling it out. Excluding a document is a decision you make *after* looking, never instead of looking.
   - **Read the whole family, not just the obvious match.** If the ticket belongs to an epic or a multi-ticket capability area (check the epic brief and sibling tickets), read **all** sibling documents in that family. Adjacent phases routinely encode the contract your change must satisfy (selection modes, status transitions, ownership rules) even when their names sound unrelated. When in doubt, read more, not fewer.
   - This is what stops you proposing work that ignores, duplicates or contradicts an existing feature. If a document and the code disagree, the code wins (the document is stale): flag the drift rather than coding to it. If no document covers the area, say so in the proposal and name *which* documents you read to reach that conclusion, so "nothing covers this" is an audited finding, not an assumption.
   - If `<profile>/docs-pattern.md` names no behaviour docs (an empty `behaviour-docs-path` in a pattern that adds none), record "behaviour docs skipped: docs-pattern.md names none".
5. **Identify reuse**: existing functions, utilities, types, schemas, layers, and shared test utilities (fixtures, factories, seed helpers and shared mocks, per `<profile>/testing.md`). Do not reimplement.
   - **Trace every domain type the change touches back to its canonical export before writing any new derivation.** A shared enum or entity type has one home. If you are about to derive a type from a schema, index into an entity type, or hand-write a union restating an enum, **stop and grep for an existing exported alias first**, and import it. If none exists yet, the fix is to **add it to the canonical home and wire it through** to where consumers import from, not to derive a private copy. A sibling that already re-derived the same type is a smell to centralize, not a precedent to copy. The conventions files may name the canonical homes; use them.
6. **Note consolidation candidates**, the flip side of reuse. Watch for patterns this ticket will *introduce or copy* that have no canonical home yet (no documented pattern, no shared utility) but already appear elsewhere. You do not act on them here; `flow:pattern-consolidation-audit` runs inside Phase 4's audits. Gather the sibling sites now, while the area is fresh, so the audit has the data it needs.
7. **Sweep for twins when the ticket fixes a defect.** For a bug, security, abuse or performance fix, write the defect's **shape** in one line: what makes it a defect, not where it is (e.g. "a public read whose row count is bounded only by an optional client `limit`", "a query ordered by an expression no index serves"). Then find every other site with that shape: sibling handlers on the same router, the same query pattern in other modules, the same hook in other features. The ticket names one site; the shape usually has several. Record them in the proposal under **Twins**, each with a disposition from the deferral audit. Whether a twin is fixed in this PR is decided by Phase 4's fold-in triage; the point here is that none stays unknown.

### Phase 4: Propose — main agent (HARD GATE)

> **STOP.** This phase is mandatory. You MUST NOT write, edit or scaffold any implementation code until the proposal artifact exists AND the user has explicitly approved it. This is the single most commonly skipped step in this flow. Do not skip it, even if the ticket looks small, obvious or mechanical. If you catch yourself thinking "this one is simple, I'll just make the change", stop and write the proposal.

The hard gate, the audits, the fold-in triage and the reviewer panel run in **every** documentation pattern. Only the artifact differs.

1. **Write the proposal artifact** exactly as `<profile>/docs-pattern.md` `## Proposal artifact` describes, by its `pattern` value:
   - `openspec`: invoke the project's own `/openspec-propose` skill through the Skill tool to produce the proposal, design, tasks and spec-delta artifacts, then run the validation that section names. It is a project skill, not part of this plugin. If the project has no such skill, stop and ask; never hand-write a look-alike. Do not paraphrase the proposal in chat in lieu of running the skill.
   - `adr`, `design-doc`, `none`: write the proposal file at the location that section names, using the `## Proposal template` section of `<profile>/docs-pattern.md`, or, when the profile has none, the template in `${CLAUDE_PLUGIN_ROOT}/recipes/docs-patterns/none.md`. For `adr`, also draft the ADR the section describes when the change makes a decision worth recording, and say in the Design section when it makes none.

   Call the result `<artifact>` (the absolute path of the change directory or proposal file). Author it yourself: delegating the draft to a cheaper or external model was tried and reverted, because drafts are strong on read-verifiable claims and confidently wrong on execute-verifiable ones ("no behaviour change", pinned-dependency surfaces, repo-state counts asserted without running the query), and reviewing-then-revising a draft costs more than writing it.

2. **The proposal must reflect:**
   - the ticket's acceptance criteria as the definition of done;
   - small, focused modules with single responsibilities;
   - the architectural conventions in the files `<profile>/README.md` names under `## Conventions live in` (layering, dependency injection, schema placement, error handling), applied where the change touches them;
   - **a concrete test plan that conforms to `<profile>/testing.md`**: for each new module, name the test file, list the scenarios (happy path, failure path, edge, boundary, negative input, deletion and lifecycle states where applicable), and say which seams are mocked and which are real per the file's mock-versus-real rules. If the code touches the database, the plan follows the database test rule in `<profile>/testing.md`. If time or dates are involved, call out clock control. The test plan is a first-class part of the proposal, not an afterthought;
   - **the four audits.** Run `/flow:proposal-audits <artifact> --collect`, passing `profile: <profile>`. It runs the capability gap audit, the lifecycle & wiring audit, the deferral audit (including inherited deferrals and the Twins from Phase 3 step 7) and the consolidation audit (through `flow:pattern-consolidation-audit`, fed by the sibling sites from Phase 3 step 6), and records the results in the artifact. Under `--collect` it marks every follow-up candidate and files nothing. The audits are non-optional; an empty result is fine, silence is not. In the `openspec` pattern it runs after the project's `/openspec-propose`, even if that skill audits too.

3. **Fold-in triage — automatic, before the reviewers.** The audits produce *follow-up candidates*: every gap, deferral, inherited deferral, twin and consolidation finding whose disposition would be "tracked". `flow:proposal-audits --collect` **collects** them and does **not** ask to file them; this step decides, for each one, whether it joins this change or stays a follow-up. Do it yourself; you have the context.

   1. **List every candidate** in one table: id (F1, F2, …), source audit, one-line description, the files it would touch, and an existing open ticket if one already covers it (run the `## Search` section of `<profile>/tracker.md` with the candidate's keywords).
   2. **Investigate each candidate against source.** Open the files it would touch; do not judge from the one-line description. Estimate its size bottom-up the way you sized the change (tasks + tests), and check for an open ticket (`## Search`, including epic siblings) or an in-flight branch (`git branch -r` after a fetch) that already owns it. Branch-based detection is a heuristic: it misses a PR opened from a fork, and a stale remote branch whose PR was closed or merged can look like an owner. When the evidence is unclear, ask the user rather than deciding.
   3. **Fold it in only when every test below holds:**

      | Test | Holds when |
      |---|---|
      | Locality | It touches files, modules, or a behaviour doc this change already edits. It adds no new service, worker, table, migration, public endpoint, or event type that the change does not already add. |
      | Size | It adds roughly ≤ 25% to the change's bottom-up estimate. Folds together add ≤ 50% in total; past that, fold the highest-value candidates first and leave the rest. |
      | No new decision | It needs no product, copy, or design decision the ticket and epic spec leave open, no new visual design work, no production operation (secrets, data fixes, provider dashboards), and no human merge gate. |
      | No owner | No open ticket or PR outside this one owns it: no epic sibling, no in-flight branch. An open *standalone* ticket that this change fully resolves is fine — fold it and add its close-keyword line (`<profile>/tracker.md` `## Close keyword`) to the PR body. |
      | Same risk class | It does not raise the PR's risk class: no auth, payments, or data-deletion path in a change that has none, and no migration in a change that has none. |
      | Testable here | It fits the existing test plan's seams; it needs no new harness or e2e tier. |

      Strong signals to fold, though they do not override the tests above: without it, the change ships visibly broken or wrong, or it is a twin in code this change already rewrites. A consolidation candidate passes Locality only when every site it would move is already in the diff, which is rare.
   4. **Revise the proposal for each fold**: its scope; its disposition changed to **fixed here (folded: F<n>)**; its tasks *and* their tests; and the behaviour-doc delta when it changes behaviour. In `openspec` that is `proposal.md`, `design.md`, `tasks.md` and the spec delta; in the other patterns it is the What changes, Design, Acceptance mapping and Test plan sections and the Follow-ups entry. Revise before the reviewers run, so they review the expanded scope.
   5. **Leave the rest as follow-ups.** For each candidate you leave out, record the test it failed (e.g. "Locality — needs a new stats table") under the deferral audit's **tracked** disposition, on the same line as `**tracked**, *pending filing*`, in the location `<profile>/docs-pattern.md` `## Follow-up marker location` names. That exact spelling is what `/flow:review-fanout`'s pre-push gate greps for. File nothing yet; filing happens after the gate (step 5).

4. **Review the proposal with subagents — automatic, before the gate.** Once the artifact is complete and revised, dispatch the reviewers below **in a single message** so they run concurrently. They are unbiased: each gets the artifact path and its standard, and reads the artifact and the source itself. Never paste your own reasoning, rationale or self-assessment of the proposal into their prompts.

   | Reviewer | `subagent_type` | Model | Runs when |
   |---|---|---|---|
   | Proposal fidelity | `flow:proposal-reviewer` | opus (declared) | Always |
   | Security | `general-purpose` | `opus` | Always |
   | Database | `flow:database-reviewer` | opus (declared) | `<profile>/database.md` has `status: present` AND the proposal adds or changes a table, column, index, migration or query |
   | Blast radius | `flow:blast-radius-reviewer` | opus (declared) | Always |
   | Abuse | `flow:abuse-reviewer` | opus (declared) | `<profile>/public-surface.md` has `status: present` |
| Project reviewers | the agent each file names, else `general-purpose` | the model each file names, else `sonnet` | each file's `runs when` line names proposal time, always, or a condition the proposal meets |

   - **Every reviewer agent** gets `mode: proposal`, `worktree: <abs worktree path>`, `profile: <profile>` and `artifact: <artifact>`.
   - **Proposal fidelity** also gets `brief: <brief>` (the file saved in Phase 2 step 6) and `epic-context:`. Both are part of the reviewer's standard, not author rationale. When the ticket belongs to an epic (passed as `epic:`, or found by the fetch as the brief's **Parent epic** line), `epic-context` MUST be the absolute paths of the epic's design spec and plan. Find them through the brief first (its `## Epic context` and the paths it mentions); failing that, grep superpowers' default folders (`docs/superpowers/specs/` and `docs/superpowers/plans/`) for the epic id or title. Open each candidate and confirm it is the epic's before naming it; never name a spec you did not open. If neither source yields them, ask the user for the paths (or for confirmation that the epic has none) before dispatching the panel. The reviewer checks the proposal against the brief's acceptance criteria and the epic's locked decisions and sibling scope, with the spec as the authority. Without an epic, `epic-context` is `none`; the reviewer reviews against the brief either way.
   - **Security** — prompt:
     > Review the proposal at `<artifact>` in the worktree `<worktree>` from a security angle, before any code is written. The project profile is at `<profile>`: read `<profile>/README.md` for the glossary and conventions, and `<profile>/public-surface.md` when it exists for where routes are declared and the auth model. Read every file of the artifact, then open the source it touches; read whole files, not fragments. Report design-level issues only: authorization and ownership (who may call each new or changed operation; ownership scoping; insecure direct object references through client-supplied ids), trust boundaries (which inputs come from the client and how they are validated), secrets and PII exposure (logs, error messages, responses), and the abuse classes a diff-only security review skips: rate limits, unbounded work, enumeration, denial of service. Every finding needs `file:line` or artifact-section evidence and a concrete fix. Do not edit files. If you find nothing, say so and list what you checked.
   - **Database**: skip it when `<profile>/database.md` is absent or `status: none` (record "database review skipped: no database.md"), or when the proposal touches no schema, migration or query (record "database review skipped: proposal touches no database").
   - **Blast radius**: this one reads the code *around* the proposal: every consumer of what the change touches (tests, stories, mocks, shared cache keys, behaviour docs, docs), twins of the defect, and inherited "intentionally unbounded"-style decisions in the touched code.
   - **Abuse**: skip it when `<profile>/public-surface.md` is absent or `status: none` (record "abuse review skipped: no public-surface.md").
   - **Project reviewers**: every file in `<profile>/reviewers/*.md`, dispatched in the same message as the panel. Read each file whole.
     - **Runs when.** Its `runs when` line decides. Dispatch it when the line says it runs always or at proposal time, or states a condition the proposal meets (check the condition against the artifact yourself). Skip it when the line names only PR time, or a condition the proposal does not meet, and record "project reviewer `<file>` skipped: <its runs when line>". A file with no `runs when` line is not guessed at: skip it and record "project reviewer `<file>` skipped: no runs when line".
     - **Dispatch.** `subagent_type` is the agent the file names, else `general-purpose`. `model` is the model the file names, else `sonnet`. The prompt is the file's own prompt, plus `mode: proposal`, `worktree: <abs worktree path>`, `profile: <profile>` and `artifact: <artifact>`. Append: "You are deliberately given no context about why the change was made - judge the proposal on its own. Before reporting any finding, open the full file and read the enclosing function/module - never conclude from a fragment alone." Nothing else: the unbiased rule binds project reviewers too.

   When they return, triage every finding yourself: verify it against source, apply the ones that hold by revising the artifact, and reject the rest with a one-line reason. A finding that amounts to a new follow-up candidate (rather than a defect in the proposal) goes through the step 3 tests; give it the next F-number. Reviewers do not re-run after the revision unless the user asks, or folds a follow-up in at the gate (step 5). Their verdicts are advisory; none of them substitutes for the user's approval in the next step.

5. **STOP and wait for explicit user approval.** This is a **hard gate**:
   - After the reviews are triaged, post a brief summary of the proposal (what will be built, key design decisions, files that will change, the artifact path) plus:
     - **Folded into scope**: each folded candidate, with its F-number, one line on what it adds, the tests and tasks it brought, and any close-keyword line it adds;
     - **Remaining follow-ups**: each candidate left out, with the test it failed, plus an existing ticket when one already covers it (nothing to file) or a proposed ticket title;
     - **Reviewer findings**: each finding as fixed or rejected, with the reason;
     - **Skipped so far**: every step skipped, with the reason.

     Then **end your turn**.
   - The user may move items in either direction ("unfold F2", "fold F4 in"). The user's choice wins over the step 3 tests: when a candidate they fold in fails one, name the test once, then proceed. For each move:
     1. **Revise the whole artifact, not only the follow-up line**, as step 3.4 describes: scope, disposition (**fixed here (folded: F<n>)**; for an unfold, back to `**tracked**, *pending filing*` with "unfolded by the user"), tasks and their tests, and the behaviour-doc delta. In `openspec` that is `proposal.md`, `design.md`, `tasks.md` and the spec delta (a new spec gets an ADDED delta); then re-run the validation `<profile>/docs-pattern.md` `## Proposal artifact` names and fix what it reports. In the other patterns it is the What changes, Design, Acceptance mapping and Test plan sections and the Follow-ups entry.
     2. **Re-review a fold.** Re-dispatch the step 4 panel on the revised artifact, under the same rules: one message, unbiased prompts, and each `Runs when` condition re-checked against the revised artifact, because a fold can bring in a query, a table or a public route that the first pass skipped. An unfold only removes scope and needs no re-review.
     3. Triage the new findings as in step 4, post the step 5 summary again with the re-review's findings under **Reviewer findings**, and STOP. Re-approval is required, as for any revision.
   - **After approval, file the remaining follow-ups** that have no existing ticket, through `/flow:create-ticket`, passing `profile: <profile>` (one per item; consolidation items follow `flow:pattern-consolidation-audit` § Action step 3). Approval of the proposal approves filing the listed follow-ups unless the user excluded some. Write the filed links into the artifact in place of *pending filing* before Phase 5.
   - Do **not** proceed to Phase 5 on the same turn. Do **not** assume approval from silence, from the user saying "ok" to an earlier message, from auto mode, or from the absence of objections.
   - Only an explicit approval in a new user message (e.g. "approved", "looks good, go ahead", "proceed", "lgtm") counts. If the user requests revisions, revise the artifact and STOP again; re-approval is required after every revision.
   - Auto mode does **not** bypass this gate. The user wants a chance to review and request revisions on every proposal, every time.

### Phase 5: Implement — main agent

**Pre-flight check before writing any code:** confirm Phase 4 completed: the artifact exists where `<profile>/docs-pattern.md` says (for `openspec`, the change directory with its proposal, design if applicable, and tasks; otherwise the proposal file) and the user has approved it. If anything is missing, go back to Phase 4. Do not proceed.

The testing standard (`<profile>/testing.md` and the `flow:testing-review` categories) must still be in context from Phase 3. If long reading has displaced it, **re-read it** before writing any test code.

**Implementation mode — your judgement call.** Phase 4 is non-negotiable and already ran, so the artifact, any behaviour-doc deltas and the user's approval exist regardless. *How* you execute the approved tasks is the optional part:

- **Work the task list as a structured, checked-off sequence** when the change is **substantial**: many tasks, several modules, schema or migration or event-surface changes, or anything where tracking completion meaningfully reduces the chance of dropping a step. In `openspec`, that is the project's apply skill when it has one; otherwise track the artifact's tasks (or its Acceptance mapping and Test plan) with your task-tracking tool.
- **Implement inline** in small increments (the steps below) when the change is **small and self-evident**: a few files, no new service, schema or event surface, a task list you can hold in your head.

This is a genuine call, not a formality: make it explicitly and state which mode you chose and why. Because the decision lives here, with full context, tickets do **not** carry a pre-assigned rigor tier; the implementer decides. Either mode produces the same outcome (implemented code + tests + the captured behaviour-doc delta); the choice only affects execution bookkeeping, never whether the proposal was approved.

Write code in small, testable increments. After each logical unit:

1. **Write the implementation**: clean, minimal, following every convention in the files `<profile>/README.md` names under `## Conventions live in` (types, schemas, layering, error handling, data access, deletion semantics). Where a convention and your habit disagree, the convention wins.
2. **Write tests immediately, per `<profile>/testing.md`**, in the location and naming it prescribes. Every test file covers the categories: happy path, failure path, edge and boundary cases, negative input, plus time dependence and deletion or lifecycle states where they apply. Mock exactly what `<profile>/testing.md` says to mock and exercise for real what it says to exercise for real; use its fixtures and factories. If you catch yourself mocking something the standard says to exercise for real, stop and fix the approach; do not ship it and hope review catches it.
3. **Run tests frequently**, with the test command from `<profile>/verification.md` `## Commands` (or the `run-one` command in `<profile>/testing.md` for a single file).

Adding, removing or upgrading a dependency, running a migration against a shared database, and anything else `<profile>/gates.md` lists goes to the user first.

### Phase 6: Verify — main agent

Run the local gate exactly as `<profile>/verification.md` says:

1. Satisfy `## Prerequisites` first.
2. Run every command in `## Commands`, from the worktree root, in the order listed, **each in its own shell call**, capturing each exit code the way the file says (append `; echo "exit=$?"`). The gate passes only when every command exits 0. Never infer success from output text, and never skip a command because an earlier one passed.
3. Steps under `## CI-only checks` are CI's job; name them in the hand-off as left to CI.

If a check fails, fix the cause and re-run the whole gate. A format check that fails is fixed by formatting the files with the formatter the conventions or `<profile>/verification.md` name, and staging the result. If neither names one, ask the user for the command; never guess a formatter or its write flag. A lint or type failure is fixed in the code: never by suppressing the check, loosening a type to its escape hatch, or adding an ignore pragma. If tests fail, fix the code or the tests; do not skip them.

Before moving to commit, **self-audit the tests against the testing standard**. For the diff you are about to push, ask:

- Does every new or changed function have tests covering happy path, failure path, edge and boundary cases, and negative input?
- Is anything mocked that `<profile>/testing.md` says must be exercised for real (the database above all)?
- Do operations on rows or records with deletion or lifecycle states have coverage of those states (not listable, readable, updatable or deletable once deleted, as applicable)?
- Do time-dependent tests control the clock?
- Do shared mocks, seeds and factories come from where `<profile>/testing.md` says they live, rather than being reinvented inline?
- Are there any of the "coverage that cannot see the bug" patterns `flow:testing-review` names: a mock on both sides of a boundary, a mock asserted back at itself, a factory leaving the field under test undefined, a check that can only report healthy, a guard whose failure branch has no fixture?
- Are there any of the anti-patterns `flow:testing-review` Step 4 names: testing implementation details instead of observable behaviour, over-mocking (mocking what `<profile>/testing.md` says must be real), assertion-free tests or mocks checked only for "was called", "nothing happened" assertions made with real sleeps?

Fix any gaps **now**, before pushing. A second test-fix iteration during PR review means this self-audit was skipped.

### Phase 7: Commit and push — main agent

Commit style, trailers and signing come from `<profile>/forge.md` `## Project values` (`commit-style`, `commit-trailers`, `signing`).

1. **Stage explicitly** — never `git add -A`:

   ```bash
   git add <specific-files>
   ```

   Do not stage the proposal artifact unless `<profile>/docs-pattern.md` says it is committed (`openspec` change directories are; for `adr` and `design-doc` it is the profile's `commit-proposal` or `commit-design-doc` value; for `none` it never is). In the `adr` pattern, stage the ADR draft whenever Phase 4 wrote one: the ADR is committed with the PR even when the proposal file is not.

2. **Draft and commit** — you have the diff in context, so draft the message here rather than delegating. Follow `commit-style` exactly; end with the close-keyword line from `<profile>/tracker.md` `## Close keyword`, then the `commit-trailers` lines:

   ```bash
   git commit -m "$(cat <<'EOF'
   <subject in the project's commit-style>

   <body explaining what and why>

   <close-keyword line for <ticket-id>>

   <commit-trailers>
   EOF
   )"
   ```

   When `signing` is `required`, never bypass it (no `--no-gpg-sign`, no `-c commit.gpgsign=false`). If signing fails, stop and ask the user to fix it (e.g. unlock the signing key), then retry the same commit.

3. **Push** the branch `flow:worktree-setup` reported:

   ```bash
   git push -u origin <branch>
   ```

   Force-pushing is a gate in `<profile>/gates.md`; never do it on your own.

### Phase 8: Open pull request — draft the content yourself, execute via `flow:pr-creator`

1. **Draft the title and body in the main agent.** You have the diff, the brief and the proposal in context; drafting here beats delegating.

   - Title: in the project's `commit-style` (do **not** append a ticket suffix; the close-keyword line in the body handles linkage).
   - Body (Markdown):

     ```markdown
     ## Summary

     <2-4 bullet points describing what was built>

     ## Changes

     <list of files/modules created or modified>

     ## Testing

     <summary of test coverage and the local gate result>

     ## Work Item

     <close-keyword line for <ticket-id>, per tracker.md ## Close keyword>
     <close-keyword line for each standalone ticket folded in>
     <If parent exists: Part of <epic-id>>

     ---
     🤖 Generated with Claude Code
     ```

   The close-keyword line is load-bearing: it links the PR to the ticket and closes the ticket on merge.

2. **Dispatch `flow:pr-creator`** with `profile: <profile>`, `head: <branch>`, `base:` the `default-branch` value from `<profile>/forge.md` `## Project values`, `title` and `body`. It opens the PR **ready for review**, never as a draft, and returns `PR opened: <url>`.

3. **Bot review — only when `<profile>/forge.md` names one.** Read the `bot-reviewer` value in its frontmatter.

   - **`none`**: skip the request and the waiter. Record "bot review skipped: forge.md names no bot reviewer", then invoke `/flow:review-fanout` for this PR yourself.
   - **Any other value**: request the review now by running the `## Request bot review` section of `<profile>/forge.md` (the section whose heading line is exactly that; it points at `## Request`). This is a **separate** call from PR creation on purpose: a reviewer-request error must never block the PR. Treat **any** failure as non-fatal: report "bot review request failed — request it manually on the code host" and continue. Do **not** retry in a loop. **Record whether the request succeeded**; it gates step 4. When you verify that the request landed, use the method `## Request` and `## Identity` give; the bot may show up under different logins on different API surfaces.

   > **Caveats (do not try to solve here):** a bot reviewer may review the PR only **once** and not reliably re-review the fixes that `/flow:review-fanout` and its follow-ups push later. Making it re-review every push is a code-host setting and out of scope. A bot review that is comment-only never gates merge.

4. **Auto-wait for the bot's review, then hand off to `/flow:review-fanout`.** Instead of making the user watch the PR and run the fan-out by hand once the bot posts, dispatch **`flow:bot-review-waiter`** (Haiku, background) to wait for the bot to *finish*, then invoke `/flow:review-fanout` yourself.

   - **Skip this step entirely if the step-3 request failed**: there will be no review to wait for. Record "bot review wait skipped: request failed", report the PR URL, and tell the user to request the review manually (or run `/flow:review-fanout` when ready). Do not dispatch the waiter.
   - **Why a judging agent, not a raw poll.** A bot reviewer posts its summary review and its inline comments as separate objects that arrive seconds apart, so a naive "a review exists" check fires *before the inline comments settle*: you get handed a half-finished review. `flow:bot-review-waiter` applies a **stability judgement** (summary present AND bot activity quiet for ≥ 90 s) that a snapshot check cannot. It runs on Haiku with a tiny context and polls about once a minute, so the cost is negligible: far cheaper than polling from this Opus loop, which would re-read the full flow context on every tick.

   1. Dispatch `flow:bot-review-waiter` with `profile: <profile>` and `pr: <pr-number>` (no `request:`; you requested it in step 3). `<pr-number>` is the number parsed from the `PR opened: <url>` line: the URL's last path segment. It runs in the background; the harness notifies you when it returns.
   2. **End your turn.** Do not block or busy-wait in the main loop while it waits.
   3. On its return, read its `VERDICT=` line:
      - `VERDICT=READY`: tell the user the bot's review has settled (quote its one-line summary) and that you are proceeding, then invoke `/flow:review-fanout` for this PR automatically.
      - `VERDICT=TIMEOUT`: the bot did not post within the ~20-minute guard. Report it and ask the user whether to relaunch the waiter or run `/flow:review-fanout` now anyway. **Do NOT auto-run `/flow:review-fanout` on timeout**: a missing review means there are no comments for it to resolve.
      - `VERDICT=NONE`: the review was requested, but `<profile>/forge.md` has no `## Settled when` rule for the bot it names, so nothing judged when it finished. Report the inconsistency, offer `/flow:init` to fix the bot-reviewer section, and ask the user whether to wait and run `/flow:review-fanout` later or run it now anyway. **Do NOT auto-run `/flow:review-fanout` on NONE**: the requested review may still be in progress.

   > The auto-wait assumes the user wants `/flow:review-fanout` to run unattended once the bot finishes. If they would rather inspect the review first, they can say so up front (skip the dispatch); mention this when you report the PR URL.

This flow never merges. Merging, and every other action listed in `<profile>/gates.md`, always goes to the user.

### Hand-off

Report to the user:

- the PR URL, and whether `flow:bot-review-waiter` is now watching (so `/flow:review-fanout` fires automatically), the fan-out already ran, or the user should run it once ready;
- the local gate result, command by command, and the checks left to CI;
- the follow-ups filed after approval, with their links;
- **every step that was skipped, and why**, one line each, for example: "abuse review skipped: no public-surface.md", "database review skipped: proposal touches no database", "bot review skipped: forge.md names no bot reviewer", "graph navigation skipped: no navigation.md", "ticket fetch ran inline: `delegation: inline`", "smoke test pending: user chose to continue". Write "nothing skipped" when that is true;
- what happens to the proposal artifact after merge, per `<profile>/docs-pattern.md` `## After merge` (for `openspec`, archival is a separate step on up-to-date main after the PR merges; the fan-out does not archive).

---

## Key rules

- **Profile first, no guessing.** No profile → stop and offer `/flow:init`. A needed line with `<UNSET:` → stop and ask. A project fact the profile does not state is never guessed.
- **Tests are not optional.** Every new function gets tests, per `<profile>/testing.md` and the `flow:testing-review` categories.
- **Proposal before code — no exceptions.** Always write the proposal artifact and get explicit user approval before writing implementation code. Skipping this (even for "small" or "obvious" tickets) is the most common failure mode of this flow. If you find yourself at Phase 5 without an approved artifact on disk, you are doing it wrong: go back to Phase 4.
- **Small modules.** Keep files focused, ideally under ~200 lines.
- **Don't gold-plate.** Implement exactly what the ticket describes. No extra features, no speculative abstractions, no unrelated refactoring.
- **One ticket, one branch, one PR.** Don't scope-creep. A follow-up that passed Phase 4's fold-in triage and appears in the approved proposal is in scope, and so is one the user folds in at `/flow:review-fanout` step 4 once the artifact is revised; anything else is not.
- **Verify before pushing.** Every command in `<profile>/verification.md` `## Commands` must exit 0.
- **Gates go to the user.** Everything `<profile>/gates.md` lists waits for an explicit yes.
- **Delegate the delegable, by namespaced name.** Use the sub-agents in the delegation map; they cost less and free context for the work that matters. Always dispatch them as `flow:<name>`: a bare name can resolve to a same-named project or user component instead of this plugin's.

## Gotchas

- **Worktree branch base.** `flow:worktree-setup` fetches first and branches off the remote default branch, so the worktree starts current, not from a stale local ref. Do not run `git worktree add` yourself.
- **Worktree location.** Worktrees live in `<repo>-worktrees/` beside the main worktree (per `<profile>/worktrees.md`), never inside it. The setup script computes this as an absolute path anchored to the main worktree, so it is correct from any directory. Do not pass or assume a relative `../<repo>-worktrees/...` path.
- **The profile is not in the worktree.** A feature worktree branches from the remote, so `.claude/workflow/` may be missing or stale there. Always use the absolute `<profile>` path from Phase 0.
- **Identifier rename sweeps** (e.g. renaming a public-id prefix `old_` to `new_`): a word-boundary pattern behaves differently across grep flavours, and on macOS `git grep -E '\bold_'` silently matches nothing, so use `-P` with a lookbehind. A lookbehind that excludes `_` misses **derived** fixture ids built by concatenation that the type checker cannot see, so also grep `_old_`. Write the retirement tests (rejecting the old prefix) **after** the scripted replace, or the replace rewrites them into tautologies. The residue check therefore cannot be literally zero hits; the deliberate retirement pins remain.
- **Use the profile's CLIs.** Ticket operations come from `<profile>/tracker.md` and code-host operations from `<profile>/forge.md`; never substitute another CLI you happen to know.
- **Ticket state is handled by the user and by merge.** This flow does not transition the ticket to "in progress"; the user manages that. Closing happens on merge through the close-keyword line in the PR body.
- **Sub-agent failures surface to you.** If `flow:worktree-setup`, `flow:ticket-fetcher` or `flow:pr-creator` returns an error, report it and recover deliberately; don't silently retry.
- **Tools not found in a sub-agent's shell.** If a background shell cannot find a tool the profile names (a lazily loaded version manager, for instance), it should source the shell profile and retry once.
- **Bot auto-wait (Phase 8 step 4).** The wait is `flow:bot-review-waiter` in the background, never a main-loop poll. It judges *done* by **stability** (summary review present AND activity quiet for ≥ 90 s). Dispatch it only when the bot review request succeeded; auto-run `/flow:review-fanout` only on `VERDICT=READY`, or directly when `bot-reviewer: none`; never on `VERDICT=TIMEOUT` or `VERDICT=NONE`. The bot's identity, and the API quirks of reading its activity and its review request, live in `<profile>/forge.md` `## Identity` and `## Request`.
