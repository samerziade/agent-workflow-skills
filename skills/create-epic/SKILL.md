---
name: create-epic
description: Use when the user wants to turn a completed superpowers spec (from brainstorming) and implementation plan (from writing-plans) into an epic with child tickets in the project's tracker. Triggers include "create an epic", "turn this plan into tickets", "break this into issues", "create tickets from the spec". Requires BOTH a spec and a plan. Reviews them with flow:design-review first, unless the user says they were already reviewed. Not for a single ticket (use /flow:create-ticket) and not for planning (run brainstorming and writing-plans first).
argument-hint: "[path-to-spec] [path-to-plan]"
---

# Create an epic

Convert a completed superpowers spec and implementation plan into an epic ticket with child tickets, each written with enough context for a fresh Claude session to implement via `/flow:implement-issue` without re-deriving context. Every tracker operation, type, label and the epic structure come from the project profile; a fact the profile does not state is never guessed.

## Invocation

```text
/flow:create-epic [<path-to-spec>] [<path-to-plan>]
```

Say "already reviewed" (in the invocation or the conversation) to skip the design review in Phase 0.

## When to use

- Brainstorming (`superpowers:brainstorming`) produced a spec, by default under `docs/superpowers/specs/`.
- Writing-plans (`superpowers:writing-plans`) produced an implementation plan, by default under `docs/superpowers/plans/`.
- The user wants to turn that work into trackable tickets.

## When NOT to use

- **No spec or plan exists yet.** Run `superpowers:brainstorming` then `superpowers:writing-plans` first.
- **Single ticket, not an epic.** Use `/flow:create-ticket` instead.
- **Planning is still in progress.** Finish the spec and plan before filing tickets.

## Delegation map

| Phase | Work | Runs in | Why |
|---|---|---|---|
| 0 | Resolve the profile, check superpowers, locate the spec and plan | **main (Opus)** | Nothing else may run without them. |
| 0 | Review the spec, then the plan | `flow:design-review` (main runs the skill; it dispatches its own panel) | Unbiased eyes on the design before it is cut into tickets. |
| 1–6 | Read inputs, analyze, design the breakdown, draft all content, preview | **main (Opus)** | Cross-ticket consistency requires single-context drafting. |
| 7 | Create the tickets in the tracker, wire relationships | `flow:ticket-batch-creator` (Sonnet); **main** when `<profile>/tracker.md` says `delegation: inline` | Mechanical tracker work. |

When delegating, pass `model` in the `Agent` call only to override the agent's declared model (rarely needed). Always dispatch by the namespaced name `flow:<name>`.

---

## Workflow

Keep a running list of every step you skip and why; the hand-off reports it.

### Phase 0: Prerequisites and design review — main agent

#### 0.1 Resolve the profile

Do this before anything else: before any tracker call, before any agent runs.

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`. Make no tracker call, dispatch no agent.
- **Any other non-zero exit** (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Make no tracker call, dispatch no agent.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in. Pass it as `profile: <profile>` to every agent whose Input takes `profile:`.

Then read `<profile>/README.md`: the reading rules, the glossary, `## Files`, `## Conventions live in`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows the tracker or the ticket fetch as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the hand-off.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/tracker.md` | Phase 7 operations, `delegation`, `id-format`; `## Ticket types`, `## Labels`, `## Epic structure` | stop and offer `/flow:init` |
| `<profile>/testing.md` | Phases 2 and 5: the testing acceptance criterion, `## End-to-end harness` | stop and offer `/flow:init` |
| `<profile>/forge.md` | absolute URLs (`host`, `owner`, `repo`, `default-branch`); Phase 7 push check | stop and offer `/flow:init` |
| `<profile>/gates.md` | actions that always go to the user | stop and offer `/flow:init` |

**UNSET means stop and ask.** Any profile line this flow needs that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` in an operation is a call-time value.

Every action listed in `<profile>/gates.md` (`## Always ask first`, `## Never`) goes to the user: stop, say what you are about to do, and wait for an explicit yes.

#### 0.2 Check that superpowers is available

This flow consumes a superpowers spec and plan, and its `When NOT to use` routes to superpowers skills. Confirm the superpowers plugin is installed and enabled: its skills (`superpowers:brainstorming`, `superpowers:writing-plans`) appear in your available skills list, or `claude plugin list` shows it enabled. If it is missing, stop and say so: this flow needs the superpowers plugin (install it with `claude plugin install superpowers@claude-plugins-official`, then re-run). Do not continue without it.

#### 0.3 Locate the spec and plan

Three strategies, in priority order:

1. **Arguments provided**: if the user passed paths, use them directly.
2. **Scan for recent files**: find the most recent files in `docs/superpowers/specs/` and `docs/superpowers/plans/` (superpowers' default folders).
3. **Ask the user**: if nothing is found or several candidates exist.

Both files are required. If either is missing, stop:

> "I need both a spec and an implementation plan to create an epic. Run `superpowers:brainstorming` to create the spec and `superpowers:writing-plans` for the plan, then invoke `/flow:create-epic` again."

Resolve both to absolute paths.

#### 0.4 Review the spec, then the plan

Unless the user says the spec and plan were already reviewed, run `flow:design-review` on each, in this order:

1. `/flow:design-review <spec-path> spec`, passing `profile: <profile>`
2. `/flow:design-review <plan-path> plan`, passing `profile: <profile>`

Invoke the skill through the Skill tool; it dispatches its own unbiased panel, triages the findings and revises the document. Pass it only the path and the kind, never your own reading of the design. Run each once; re-run after a revision only if the user asks.

Show the user both finding lists. If either names a fix that changed a decision (spec) or a task's scope (plan), stop and ask whether to continue with the revised documents before drafting anything: the breakdown is built on them. Otherwise continue.

If the user says they were reviewed, skip both and record "design review skipped: user said the spec and plan were already reviewed". If `flow:design-review` stops (for example on an `<UNSET:` it needs), stop too and report why.

The review may revise the spec or plan; Phase 7's push check covers getting those revisions onto the code host.

### Phase 1: Read and analyze — main agent

Read, in order:

1. The spec: the full design, architecture, constraints and requirements.
2. The plan: the task breakdown, file structure and implementation sequence.
3. Every file `<profile>/README.md` lists under `## Conventions live in`: identify which sections are relevant to this work.
4. Any pattern docs the spec or plan references.

Build a mental model of:

- the overarching goal (it becomes the epic title and goal);
- the natural work units from the plan's tasks;
- the dependencies between work units;
- which units can run in parallel and which must be serial.

### Phase 2: Design the breakdown — main agent

Group the plan's bite-sized tasks into **PR-sized work units**. Each work unit becomes a child ticket.

**Grouping criteria:**

- Each child is implementable in a single PR (~400 lines of diff or less).
- Each child is independently testable and verifiable.
- Each child has clear inputs (what it depends on) and outputs (what it unblocks).
- Related tasks that touch the same files belong in the same child.
- Storage, domain and data-access work for the same entity often belong together.
- Independent handlers (one per event, one per route) can usually run in parallel.
- UI work depends on the backend it calls being complete.

**Dependency analysis:**

- Identify which children block others.
- Identify which children can run in parallel (no shared dependencies).
- Group them into phases: sets of children that can run concurrently.
- Assign a colour per phase for the mermaid diagram.

**Assign a ticket type to each child.** Types come from `<profile>/tracker.md` `## Ticket types`, and that table is the definition: apply its `Use when` column, including its Feature-versus-Task line, and nothing else. If a child fits two rows, pick by that line and say why in the Phase 6 preview; if the table does not settle it, ask. The epic itself takes the epic type the table names (normally `Epic`). If the tracker has no native types, `## Ticket types` says which labels stand in for them. Never invent a type and never create one.

**Assign labels to each child — never an empty list.** Labels come from `<profile>/tracker.md` `## Labels`: satisfy its `required:` rule on every ticket, and add every other label from its `available:` list that applies (including any that mirror the type, such as a bug label on a bug). The epic gets the epic label when the list has one, plus the area labels its children span. Never invent a label and never create one; if no available label fits a ticket, ask the user. An implicit labelling step is how children ship unlabelled, so make it explicit here.

**How the epic and children link** is in `<profile>/tracker.md` `## Epic structure` (native sub-tickets, a parent field, or a checklist in the epic body). Draft for that structure: when it is a checklist, the epic body's Child tickets table is the link.

**Consolidation check (epic-level flavour):** If the plan introduces the *same* new pattern (a helper, a schema idiom, a query shape, a component structure) across several children, do not let each child hand-roll its own copy. Consider carving out a **foundation child** that builds the shared abstraction and documents it where the project keeps its patterns (the conventions locations `<profile>/README.md` names), and make the consumers depend on it. This is the build-time complement to `flow:pattern-consolidation-audit` (which fires at proposal time on already-shipped repetition): here the whole plan is in view and you can prevent the divergence before any of it is written. Use judgement: a foundation child is worth it only when two or more children genuinely share the abstraction; otherwise leave it and let the per-ticket audit catch it later.

**End-to-end coverage child (judgement-based, default-on):** If the epic has user-facing surface (a UI phase, new routes, new user-visible flows) **and** `<profile>/testing.md` `## End-to-end harness` names a harness (not "none"), append **one final child**, *"End-to-end coverage for <epic>"*, that **depends on the feature phase**. It creates or updates the epic's end-to-end tests in a single reviewable PR: coverage of the epic's core journey plus its notable flows, following that harness section (where specs live, how the harness boots, any tags or tiers it names). **Omit it for purely backend epics** (a new queue, a schema migration, an internal refactor), and when the harness section says "none". Surface the decision at the Phase 6 approval gate so the user can drop it; do not prompt interactively.

That child's body tells the implementer to read `<profile>/testing.md` `## End-to-end harness` and its fixtures section, add tests where the harness keeps them, mark the critical path the way the harness distinguishes core from extended coverage (if it does), build preconditions through the shared fixtures and factories, and keep the end-to-end command green. Acceptance criteria: "the core journey is covered; <notable flows> are covered; the end-to-end command named in the profile passes."

### Phase 3: Generate the mermaid diagram — main agent

Create a `graph TD` mermaid diagram with:

- **a subgraph per phase**, named descriptively (for example "Phase 1 — Foundation");
- **a node per child**, labelled with its placeholder reference and short title;
- **edges for dependencies**, arrows from dependency to dependent;
- **a colour per phase**, as distinct fill colours:
  - Phase 1 (Foundation): `#4CAF50` (green)
  - Phase 2 (Core logic): `#1E88E5` (blue)
  - Phase 3 (Integration): `#FF9800` (orange)
  - Phase 4 (UI / final): `#9C27B0` (purple)
  - Additional phases: `#00BCD4` (cyan), `#F44336` (red)

Use positional placeholders (`SUB-1`, `SUB-2`, …) while drafting. `flow:ticket-batch-creator` patches them with real ticket references after creation. Placeholders go **only inside node labels**, never in node ids: write `S1["SUB-1 — Storage layer"]`, not `SUB-1[...]`. The patch replaces every `SUB-N`, and a real reference (which may start with `#`) is not a valid mermaid node id.

### Phase 4: Draft the epic — main agent

Use this structure:

````markdown
## Goal
<1–2 sentences — what ships when all children are done.>

## Scope
<3–5 sentences — architecture overview, key design decisions, constraints.>

## Dependency graph

```mermaid
<the generated diagram from Phase 3>
```

**Parallelization guide:**
- **Phase 1** — <which children can run in parallel>
- **Phase 2** — <dependencies and serial constraints>
- ...

## Child tickets

| # | Title | Depends on | Status |
|---|-------|-----------|--------|
| SUB-1 | <title> | — | 🔲 |
| SUB-2 | <title> | SUB-1 | 🔲 |
| ... | ... | ... | ... |

## References
- [Design spec](<absolute URL to the spec on the code host>)
- [Implementation plan](<absolute URL to the plan on the code host>)
- [<conventions file>](<absolute URL>)
````

Absolute URLs: build each from the `file-url` value in `<profile>/forge.md` `## Project values`, with `<branch>` set to the branch the file is on (normally the `default-branch` value) and `<path>` to its repo-relative path. If `file-url` is missing or `<UNSET:`, stop and ask the user; never guess the code host's URL form. Never a relative path.

### Phase 5: Draft each child — main agent

For each work unit, draft a child body with this template. Write `#EPIC` for the epic's reference and `#SUB-N` for a sibling's; `flow:ticket-batch-creator` replaces them. Write the literal token `<ticket-id>` in the closing banner: it is the child's own id, which does not exist until creation, and the batch creator patches it afterwards (its self-reference convention). The same template and banners as `/flow:create-ticket`, plus the spec and plan lines and the implementation notes.

```markdown
> Part of #EPIC — <epic title>
> Spec: [<spec title>](<absolute URL to the spec on the code host>)
> Plan: [<plan title>](<absolute URL to the plan on the code host>)
>
> **When you pick up this ticket**, read the referenced docs first.

## Goal
<One sentence — what this child delivers.>

## Context
<2–4 sentences on WHY this work matters and how it fits the broader epic.>

<Targeted excerpt from the spec — ONLY the sections relevant to THIS ticket.
Include the specific design decisions, constraints and requirements the
implementer needs. Not the whole spec, but enough that they understand the
reasoning behind their work without following links.>

## Acceptance criteria
- [ ] <Verifiable bullet, traceable to a spec requirement or convention>
- [ ] <Each bullet cites its source: "per `<conventions file>` § <section>">
- [ ] Comprehensive tests (happy path, failure path, edge and boundary cases, negative input, blind spots) per the project's testing conventions and the `flow:testing-review` categories

## Implementation notes
<Concrete guidance pulled from the plan's task steps for this work unit.
Include: exact file paths to create or modify, code patterns to follow,
key types and interfaces to use, which existing code to use as a template,
and the expected test approach (which test category and harness, and what is
real versus mocked, per the project's testing conventions).>

## Files (expected surface area)
- `path/to/module` — <purpose>
- `path/to/module test` — <coverage>

## Dependencies
- Blocked by: #SUB-N (<title>) or "(none)"
- Unblocks: #SUB-N (<title>) or "(none)"

## References
- [<conventions file> § <exact section>](<absolute URL>)
- [<pattern doc>](<absolute URL>)
- [<spec> § <section>](<absolute URL>)

## Out of scope
- <Explicitly deferred concerns — prevents scope creep in the PR.>

---

> **To implement this ticket**, run `/flow:implement-issue <ticket-id>`.
```

In the testing bullet and the implementation notes, name the categories, locations and mock rules from `<profile>/testing.md`.

**Critical rule — zero-context readability:** Every child must be understandable by a fresh Claude session that has never seen the spec, the plan or any prior conversation. That session has the codebase and the project's conventions files, but NOT the design discussion. Write accordingly:

- Don't say "as discussed" or "per the design" without including what was discussed or designed.
- Don't reference decisions made during brainstorming without stating the decision.
- Don't assume the implementer knows WHY a particular approach was chosen; explain it.
- Implementation notes include enough detail that the implementer does not re-derive the approach from scratch.

### Phase 6: Preview and approval (HARD GATE) — main agent

> **STOP.** Nothing is created in the tracker until the user has explicitly approved the ticket breakdown.

Show the user the complete set in this order:

1. **The epic's title and body** (rendered markdown), with its type and labels.
2. **Each child**: title and body, numbered to match the diagram, each with its ticket type (and the `## Ticket types` row that decided it) and labels.
3. **The mermaid diagram**, separately, so the dependency structure is easy to review.
4. **A summary table**: every child with its dependencies, ticket type and labels.
5. **The end-to-end child call-out**: if one was included (or deliberately omitted, for a backend-only epic or because the profile names no harness), say so explicitly so the user can confirm or drop it.
6. **The design review result**: the two finding lists from Phase 0.4, or the line recording that it was skipped.

Then **end your turn** and wait for explicit approval. Do NOT proceed to Phase 7 until the user approves. Only an explicit approval in a new user message counts; silence, auto mode and an "ok" to an earlier message do not.

If the user requests changes, revise and re-preview. Re-approval is required after every revision.

### Phase 7: Dispatch creation — via `flow:ticket-batch-creator`, or inline

1. **Check the spec and plan are on the code host.** The absolute URLs in the bodies must resolve. Confirm both files (including any Phase 0.4 revisions) are committed and pushed to the branch the URLs name (the `default-branch` value, or the current branch). If they are not, warn the user:

   > "The spec and plan files need to be on the code host for the ticket links to work. Should I commit and push them first?"

   Committing and pushing are the user's call; anything `<profile>/gates.md` lists waits for an explicit yes.

   Do not build the payload or dispatch anything until both files resolve on the code host, or until the user says to proceed anyway (record "spec and plan links unresolved: user chose to proceed" for the hand-off).

2. **Build the payload.** It matches `flow:ticket-batch-creator`'s Input exactly:

   ```text
   profile: <profile>
   epic: { title, body, labels: [<epic label>, <area labels>], type: "<epic type from ## Ticket types>" }
   issues: [
     { title, body, labels: [<area label>, <concern label>], dependencies: [], type: "<type>" },
     { title, body, labels: [<area label>], dependencies: [0], type: "<type>" },  // blocked by the first child
     ...
   ]
   ```

   `issues` is ordered as `SUB-1`, `SUB-2`, …, so `SUB-N` is index `N-1`. `dependencies` holds zero-based indices into `issues`. `type` and a non-empty `labels` are **required on every entry**, the epic included: the batch creator refuses a payload missing either and sets both at creation. Bodies are the rendered markdown, never a file path.

3. **Create.** Read the `delegation` value in the frontmatter of `<profile>/tracker.md`.

   - **`delegation: agents`**: dispatch `flow:ticket-batch-creator` with the payload above.
   - **`delegation: inline`**: plugin agents cannot reach this tracker. Do **not** dispatch the agent. Run its procedure yourself, exactly as `${CLAUDE_PLUGIN_ROOT}/agents/ticket-batch-creator.md` § Procedure writes it: validate the payload, create the epic with `## Create`, create the children in dependency order (replacing `#EPIC` and already-created `#SUB-N` first) with `## Create`, wire each to the epic with `## Link parent` and to its blockers with `## Link blocked-by`, patch the remaining placeholders with `## Fetch` and `## Update body`, then verify every body with `## Fetch`. Use the same sections of `<profile>/tracker.md`, the same error handling (stop if the epic fails; report and continue on a child or link failure; never retry) and the same report shape. Record "ticket creation ran inline: `delegation: inline`" for the hand-off.

4. **Spot-check the result yourself** before reporting. Run `## Fetch` on the epic and at least one child.
   - A body that starts with `@`, or contains a temp path, means a path reached the tracker instead of the file's contents (the temp file is later cleaned up and the ticket is a dead link). Recover the drafted set from this session's transcript (`~/.claude/projects/<proj>/<sessionId>.jsonl`) rather than re-drafting, patch the placeholders, and run `## Update body` with the recovered body.
   - Check every body (the batch creator's report lists the errors it found) for leftover `SUB-\d`, `#EPIC` or `<ticket-id>`, and confirm every created ticket has a type and at least one label. Fix any gap before reporting.
   - Confirm the report carries the epic's id and URL.

This flow never adds tickets to a board, sets a workflow state or moves a card; the tracker's own automation and the user do that.

### Hand-off

Report to the user:

- the epic's id and URL, and every child's id, URL, type and labels (the batch creator's table);
- the relationships wired, and any link failure noted as tolerable;
- the design review result (findings fixed and rejected), or that it was skipped;
- **every step that was skipped, and why**, one line each (for example "design review skipped: user said the spec and plan were already reviewed", "end-to-end child omitted: testing.md names no harness", "ticket creation ran inline: `delegation: inline`", "smoke test pending: user chose to continue"). Write "nothing skipped" when that is true.

---

## Key principles

- **Cross-ticket consistency.** All children are drafted in the same context, so terminology is consistent, the dependency graph coherent and nothing contradicts.
- **Zero-context readability.** Every child stands alone. A fresh Claude session can implement it from the ticket body, the codebase and the project's conventions files.
- **One PR per child.** If a work unit would produce more than ~400 lines of diff, split it further.
- **Dependencies are explicit.** Every child states what blocks it and what it unblocks. The mermaid diagram visualizes this.
- **Implementation notes bridge spec and code.** The plan's task steps are distilled into actionable guidance (file paths, patterns, types, templates), not just "implement the domain layer".
- **Out of scope is mandatory.** Every child states what it does NOT cover, even if the answer is "nothing". This prevents scope creep during implementation.
- **Absolute URLs only.** Relative links do not render in ticket bodies.
- **Placeholders get patched.** Use `SUB-1`, `SUB-2`, `#EPIC` and `<ticket-id>` while drafting; the batch creator replaces them with real references.
- **Profile first, no guessing.** Types, labels, operations and the epic structure come from `<profile>/tracker.md`. Never invent a type or label, and never create one.

## Gotchas

- **The spec and plan must be pushed.** Absolute URLs in ticket bodies point at files on the code host; unpushed files 404.
- **Link operations may need an internal id.** Some trackers' parent and dependency calls take an internal id rather than the display id; the tracker sections say which, and the batch creator captures it.
- **Mermaid in ticket bodies.** Many trackers render a fenced `mermaid` block as a diagram; others show it as code. Keep it either way: the source still reads as a dependency list.
- **Placeholders in node ids break the diagram.** Keep `SUB-N` inside node labels only (see Phase 3).
- **Large epics.** If the plan produces more than ~12 children, consider whether the spec should have been decomposed into sub-projects during brainstorming. Raise this with the user before proceeding.
- **Backticks in titles.** The batch creator writes bodies to files and follows `## Create` for title quoting, but avoid backticks in ticket titles when possible: they cause shell-quoting headaches.

## What this skill does NOT do

- **Plan the work.** The spec and plan must already exist. If they don't, run `superpowers:brainstorming` and `superpowers:writing-plans` first.
- **Create a single ticket.** Use `/flow:create-ticket` for standalone tickets.
- **Implement the code.** That is `/flow:implement-issue`, run per child after the epic is created.
- **Choose the approach.** Design decisions are made during brainstorming, not here. This skill translates decisions into tickets.
