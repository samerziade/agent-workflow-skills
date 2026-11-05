---
name: create-ticket
description: Use when the user wants a single unit of work filed as a well-structured ticket in the project's tracker, ready for /flow:implement-issue to pick up, or when another flow files a follow-up through it. Triggers include "create a ticket for X", "file an issue about Y", "write a ticket to Z". Not for planning an epic or filing many tickets at once; for that use /flow:create-epic. Invoke with /flow:create-ticket.
---

# Create a ticket

Turn a single unit of work into a ticket that a future Claude Code session (via `/flow:implement-issue`) can pick up without re-deriving context. The output is a ticket whose body has Goal → Context → Acceptance criteria → Files → Dependencies → References → Out of scope, with a ticket type and labels (both always required), plus a milestone and a parent epic where they apply. Every tracker operation, type, label and the Feature-versus-Task line come from the project profile; a fact the profile does not state is never guessed.

## Invocation

```text
/flow:create-ticket [<one-line description of the work>]
```

Other flows file their follow-ups through this skill rather than a bare tracker command, so every follow-up gets a type and labels: `flow:proposal-audits` (gaps, deferrals, twins, consolidations), `flow:pattern-consolidation-audit` (consolidation findings), `/flow:implement-issue` (follow-ups left after its fold-in triage) and `/flow:review-fanout` (accepted risks and unfiled follow-ups). See **Called by another flow** below.

## When to use

- The user describes a piece of work and wants it filed as a ticket.
- The work is a single PR-sized unit (bounded scope, single clear outcome).
- The user references an existing epic, spec, design doc or bug report that should anchor the ticket.
- Another flow hands over a follow-up to file.

## When NOT to use

- **Planning a whole epic.** Run a brainstorming pass first (produce a design doc and plan), then `/flow:create-epic`; or invoke this skill once per unit of work in the final breakdown.
- **Trivial one-line changes.** A ticket for "fix a typo in the README" is overhead.
- **Cross-cutting refactors with no bounded scope.** Shape the scope first, then file.

## Who runs the tracker operations

The main agent runs every tracker section itself: one ticket does not need an agent, so this is the default whatever `delegation` says in `<profile>/tracker.md`, and under `delegation: inline` (plugin agents cannot reach the tracker) it is the only option. "Run the `## <Op>` section" means the section of `<profile>/tracker.md` whose heading line is exactly `## <Op>`, run as written, with call-time placeholders (`<title>`, `<body-file>`, `<parent-number>` and the like) filled from this ticket and from the values earlier sections told you to capture. If a command fails, stop and report its error; never retry or improvise.

## Called by another flow

A calling flow passes what it already knows. Accept these inputs and do not re-ask for them:

- **The finding or unit of work**: what it is, where it lives (file paths, call sites, the existing sites and the new one for a consolidation), and why it was deferred.
- **A type** (for example a task-type ticket for a consolidation, which changes no observable behaviour). Check it against `## Ticket types`; if it is not a type the table lists, use the row that matches its meaning and say so.
- **Labels** (for example `consolidation`, or the nearest available label, plus the area labels the call sites live in). Check each against `## Labels` (see Phase 1 for what happens when none fits).
- **A related-to reference** to the change or epic it came from. Follow-ups are standalone backlog items, not children of that epic: write the reference in the body and do **not** run `## Link parent` unless the caller says it is a child.
- **The approval.** When the caller states that the user already approved filing this item (for example `/flow:implement-issue` filing the follow-ups listed at its approved hard gate, or a standalone audit after the user chose which findings to file), that approval covers Phase 5: show the title, type and labels as you file, and do not ask again. Without that statement, Phase 5 waits for the user as usual.
- **The dedup result.** When the caller already ran `## Search` for this item and found nothing, skip the duplicate check in Phase 3 and say so.

Report each filed ticket's id and URL back to the caller so it can write the link in place of its `**tracked**, *pending filing*` marker.

---

## The process

Keep a running list of every step you skip and why; the hand-off reports it.

### Phase 0: Resolve the profile — main agent

Do this before anything else: before any tracker call.

**When you were given `profile:`** (another flow invoked this skill and passed its `<profile>`): use it as `<profile>`, skip the `profile-path.sh` call and the smoke-test question, because the caller already ran both. Every other rule in this phase still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

- **Exit 3** means the main worktree has no profile. Stop. Tell the user the project has no flow profile and offer `/flow:init`. Make no tracker call.
- **Any other non-zero exit** (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Make no tracker call.
- **Exit 0** prints the absolute profile path. Call it `<profile>` from here on. It always points into the **main** worktree, whichever worktree you are standing in.

Then read `<profile>/README.md`: the reading rules, the glossary, `## Files`, `## Conventions live in`, and `## Last smoke test`. If `## Last smoke test` says pending, or shows the tracker as FAIL, say so, name the failing integration, and ask whether to continue (or to re-run `/flow:init` first). Do not continue on silence. If the user continues, record it for the hand-off.

Read the files this flow needs:

| File | Needed for | If absent or `status: none` |
|---|---|---|
| `<profile>/tracker.md` | every tracker operation; `id-format`; `## Ticket types`, `## Labels`, `## Epic structure` | stop and offer `/flow:init` |
| `<profile>/docs-pattern.md` | Phase 2: where the behaviour docs (specs of record) live | stop and offer `/flow:init` |
| `<profile>/testing.md` | Phase 4: the testing acceptance criterion | stop and offer `/flow:init` |
| `<profile>/forge.md` | absolute URLs in the body: `host`, `owner`, `repo`, `default-branch` | stop and offer `/flow:init` |
| `<profile>/gates.md` | actions that always go to the user | stop and offer `/flow:init` |
| `<profile>/navigation.md` | Phase 3 graph navigation | use grep; record it |

**UNSET means stop and ask.** Any profile line this flow needs that contains `<UNSET:` stops the flow at that point: quote the line, ask the user for the value, and never fill or guess it. Any other `<placeholder>` in an operation is a call-time value you fill from the ticket at hand.

Every action listed in `<profile>/gates.md` (`## Always ask first`, `## Never`) goes to the user: stop, say what you are about to do, and wait for an explicit yes.

### Phase 1: Gather the request — main agent

Before writing anything, confirm:

1. **What is the unit of work?** Ask if unclear; one sentence from the user is enough to start.
2. **What anchors it?** One or more of:
   - a parent epic ticket (fetch it by running `## Fetch` with the epic's id, normalized to `id-format`; read its body);
   - a spec or design doc (the behaviour docs `<profile>/docs-pattern.md` names, a superpowers spec, an ADR);
   - an existing bug report, support thread or chat message.

   If the user has not pointed at an anchor and this is not obviously greenfield, ask.
3. **Parent.** If the work belongs to an existing epic, default the parent to it. How a parent and its children are linked is in `<profile>/tracker.md` `## Epic structure`.
4. **Ticket type (required).** Pick it from `<profile>/tracker.md` `## Ticket types`. That table is the definition: apply its `Use when` column, including its Feature-versus-Task line, and nothing else. If a ticket fits two rows, pick by that line and say why in the Phase 5 preview; if the table does not settle it, ask. Never use the epic type here: an epic is created by `/flow:create-epic`. Never invent a type, and never create one in the tracker. If the tracker has no native types, `## Ticket types` says which labels stand in for them.
5. **Labels (required).** Pick them from `<profile>/tracker.md` `## Labels`: satisfy its `required:` rule, and add every other label from its `available:` list that applies (including any that mirror the type). Use only labels the list names. Never invent a label and never create one. Every ticket carries at least one existing label. If no available label fits, ask the user which existing label to use; a caller that suggests filing with none still gets this question.

**Type and labels are both mandatory on every ticket** — here, in `/flow:create-epic`, in `flow:ticket-batch-creator`, and in every follow-up another flow files through this one.

### Phase 2: Ground the ticket in authoritative sources — main agent

Skipping this is the fastest way to write a ticket the implementer re-designs from scratch. Read, in priority order:

- Every file `<profile>/README.md` lists under `## Conventions live in`; identify the specific sections the work touches.
- Any referenced spec or behaviour doc (per `<profile>/docs-pattern.md` `## Behaviour docs` and its `behaviour-docs-path` value): pull the exact requirement names and normative statements this ticket delivers on.
- The pattern docs those conventions point at: identify the patterns that apply.
- Nested instruction files in the area the work lands in (service-local or package-local conventions).

### Phase 3: Verify against the current codebase — main agent

Before writing acceptance criteria, confirm assumptions. Search tooling: use the graph only when `<profile>/navigation.md` exists, has `status: present`, and names a graph; query it first for structural questions, then confirm with grep. Otherwise use grep and glob, and record "graph navigation skipped: no navigation.md".

- Does the function, file or component you are about to reference already exist? Check.
- If you are adding a new field or column, does it overlap with an existing one? Deciding "new versus derived from existing" at ticket-write time (and flagging it in the body) is cheaper than the implementer discovering it mid-PR.
- If you are referencing an integration point ("wire it into the global player"), confirm it exists and identify its file path.

**Do not write acceptance criteria you cannot defend.** Every bullet traces back to (a) a requirement in a spec, (b) a pattern in the codebase, or (c) a direct instruction from the user.

**Duplicate check.** Run the `## Search` section of `<profile>/tracker.md` with the work's keywords (and a label when one narrows it). This is a duplicate check the flow adds; skip it only when the caller already ran it for this item (record that). If an open ticket already covers the work, show it and ask whether to file anyway, extend that ticket instead, or stop. A `## Search` failure is not "none found": report it and ask.

### Phase 4: Draft the body — main agent

Use this structure exactly. `flow:ticket-fetcher` parses the body by these headings when `/flow:implement-issue` picks the ticket up. Write the literal token `<ticket-id>` in the closing banner: the ticket's own id does not exist until Phase 6 creates it, and Phase 6 patches it in (the same self-reference convention `flow:ticket-batch-creator` uses).

```markdown
> Part of <epic-id> — see the [<design doc title>](<absolute URL>) for broader context.
>
> **When you pick up this ticket**, read the referenced docs first.

## Goal
<One sentence describing the outcome.>

## Context
<2–4 sentences. Why now, how it fits, what changes when this ships.>

## Acceptance criteria
- [ ] <Each bullet is verifiable: "X happens when Y" or "File Z exports W".>
- [ ] <Each bullet maps to a spec requirement or a stated convention — if you cannot cite one, the bullet is suspect.>
- [ ] Comprehensive tests (happy path, failure path, edge and boundary cases, negative input, blind spots) per the project's testing conventions and the `flow:testing-review` categories.

## Files (expected surface area)
- `path/to/module` — <purpose>
- `path/to/module test` — <coverage>

## Dependencies
- Blocked by: <blocker-id> (<title>) <or "(none)">
- Unblocks: <unblocked-id>, <unblocked-id> <or "(none)">

## References
- [<conventions file> § <exact section name>](<absolute URL>)
- [<spec file> § <exact requirement name>](<absolute URL>)
- [<pattern doc>](<absolute URL>)

## Out of scope
- <Explicitly deferred concerns — prevents scope creep in the PR.>

---

> **To implement this ticket**, run `/flow:implement-issue <ticket-id>`.
```

Drop the "Part of" line when there is no parent; a follow-up filed by another flow says "Related to <id or change>" there instead. In the testing bullet, name the test categories and locations from `<profile>/testing.md`.

Absolute URLs: build each file link from the `file-url` value in `<profile>/forge.md` `## Project values`, with `<branch>` set to the branch the file is on (normally the `default-branch` value) and `<path>` to its repo-relative path. If `file-url` is missing or `<UNSET:`, stop and ask the user; never guess the code host's URL form. Never a relative path.

### Phase 5: Show the draft, then create — main agent

Before any tracker write, show the user:

- the final title;
- the body (rendered markdown);
- the metadata: ticket type (and the `## Ticket types` row that decided it), labels, milestone, parent epic, blockers;
- the duplicate check result.

Wait for approval. Only after approval, proceed to Phase 6. When a calling flow states that the user already approved filing this item (see **Called by another flow**), that approval stands; show the same summary as you file and continue.

### Phase 6: Create the ticket and wire metadata — main agent

1. **Write the body to a file first**, never inline: heredocs and `--body`-style strings get mangled by shell quoting of backticks, dollar signs and backslashes. Put the file in a temp directory, never in the repo. The file holds the rendered body, never a path.
2. **Create.** Run the `## Create` section with the title, the body file, the type and the labels (and the milestone, when one applies and the section takes one). Type and labels are set **at creation**, as that section says. Capture every value it tells you to capture (the id, the URL, and any internal id the link operations need). Run the verification the section includes; a ticket without a type or a label is not done, so repair it the way the section says before going on.
3. **Parent.** When the ticket has a parent, run the `## Link parent` section with the parent and the new ticket. If the section says a failure is tolerable (the parent is also named in the body), note it for the hand-off and continue.
4. **Blockers.** For each blocker, run the `## Link blocked-by` section. If the section says a failure is tolerable (the dependency is already written in the body), note it and continue.
5. **Patch the self-reference.** Run the `## Fetch` section on the new ticket, replace `<ticket-id>` in the body with the ticket's own id (in `id-format`), write the result to a temp file, and run the `## Update body` section with it.
6. **Verify.** Run `## Fetch` once more and check: the body does not start with `@` and contains no temp path (a path reached the tracker instead of the contents), no `<ticket-id>` remains, and the ticket has a type and at least one label. Fix any gap before reporting.

This skill never adds the ticket to a board, never sets a workflow state, and never moves a card; the tracker's own automation and the user do that.

### Hand-off

Report to the user (or the calling flow):

- the ticket id and URL;
- its type and labels;
- the parent and blockers linked, and any link failure noted as tolerable;
- the duplicate check result;
- **every step that was skipped, and why**, one line each (for example "graph navigation skipped: no navigation.md", "duplicate check skipped: the caller ran it", "smoke test pending: user chose to continue"). Write "nothing skipped" when that is true.

---

## Key principles

- **One PR per ticket.** If implementing the acceptance criteria would force a reviewer to hold more than ~400 lines of diff in their head, split the ticket. Exception: a feature and its tests can share a ticket when the blast radius is contained.
- **Every acceptance criterion verifiable.** "Follows the pattern" is not verifiable. "Uses the form helper per `<conventions file>` § Forms" is.
- **Flag decisions, don't bury them.** If the ticket requires choosing between two approaches ("derive the value from existing state versus add a column"), make the decision acceptance criterion #1 with a recommended default, and ask the implementer to record their choice in the PR description.
- **Out of scope is mandatory.** Even if it is "none": it forces the author to consider scope explicitly.
- **Acceptance criteria always include testing.** The final bullet references the project's testing conventions by name (`<profile>/testing.md` and the `flow:testing-review` categories).
- **References cite specific sections, not whole files.** "The conventions file" is lazy; "`<conventions file>` § Domain layer" is useful.
- **Absolute URLs in references.** Relative markdown links do not render in tracker bodies.
- **The banners are load-bearing.** The top one tells the next session where to find context; the closing one tells it which workflow to run on this ticket.
- **Profile first, no guessing.** Types, labels, operations and the Feature-versus-Task line come from `<profile>/tracker.md`. Never invent a type or label, and never create one.

## Gotchas

- **Shell quoting in titles.** Backticks in a title are command substitution in most shells. `## Create` says how this tracker handles them (for example single quotes, or create with a placeholder title and patch it). Follow it.
- **Relative links do not render in ticket bodies.** Convert every relative path to an absolute URL before creation.
- **Unpushed branches break references.** If the ticket links to a doc on the default branch, that doc must actually be there. Commit and push first (asking the user first when `<profile>/gates.md` lists it), or link a different branch.
- **Link operations may need an internal id, not the display id.** Some trackers' parent and dependency calls take an internal id that `## Create` tells you to capture. Pass exactly what `## Link parent` and `## Link blocked-by` ask for.
- **Linking a parent is its own operation.** Do not try to set the parent by editing the ticket; run `## Link parent`.
- **Ticket type is not a label; set both at creation.** Splitting the type into a post-create step is how tickets ship untyped.
- **Never pass a file path as the body.** The body file holds the rendered text; a body that starts with `@` or names a temp path is a dead link once the temp file is cleaned up.

## What a well-formed ticket looks like

- It cites specific sections (`<conventions file>` § <section>, the spec § <requirement>) rather than "see the docs".
- Every acceptance criterion is individually verifiable.
- The Files section predicts the surface area without being prescriptive.
- Dependencies are explicit (blocks / blocked by).
- The Out of scope section prevents scope creep into adjacent work.
- The top banner links to the epic and the design doc; the closing banner names `/flow:implement-issue` with the ticket's own id.

## What this skill does NOT do

- **Plan an epic.** For multi-ticket work, brainstorm first, produce a design doc and plan, then run `/flow:create-epic` (or this skill per ticket).
- **Choose the approach.** The work has to be decided before writing the ticket. If the approach is open, the user should be in a brainstorming flow, not here.
- **Write code.** That is `/flow:implement-issue`.
- **Manage the board.** Workflow states and board placement belong to the tracker's automation and the user.
