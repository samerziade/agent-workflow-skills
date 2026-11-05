---
name: pattern-consolidation-audit
description: Use during planning or proposal work to detect when a change is about to create the Nth uncentralized copy of a pattern that should be extracted and documented as the canonical way. Run by flow:proposal-audits and by the implement flow; can run standalone. Files follow-up consolidation tickets and never expands the current change's scope.
---

# pattern-consolidation-audit

Detect emerging architectural repetition before it ossifies into divergent copies. When the change in front of you would add the Nth instance of a pattern that has no canonical home, surface it and, with approval, file a follow-up ticket to extract and document it as the preferred way. The current change stays focused; the debt gets tracked instead of lost.

## Step 0: Resolve the profile

**When you were given `profile:`** (`flow:proposal-audits` invoked this skill and passed its `<profile>`): use it as `<profile>`, skip the `profile-path.sh` call and the smoke-test question, because the caller already ran both. Every other rule in this step still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

On exit 3, stop and offer `/flow:init`; never guess a project fact. Any other non-zero exit (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Exit 0 prints the absolute profile path; call it `<profile>`. Read `<profile>/README.md` (glossary, and "Conventions live in", which says where documented patterns and shared utilities live). If its `## Last smoke test` is pending or FAIL, say so and ask whether to continue. Any profile line you need that contains `<UNSET:` is a stop-and-ask; never fill it.

Search tooling: read `<profile>/navigation.md`. Use the graph only when that file exists, has `status: present` and names a graph; query it first for sibling implementations, then confirm with grep. When `<profile>/navigation.md` is absent or `status: none`, use grep and glob alone.

## Reuse versus consolidation: do not conflate them

| Check | Question | Outcome |
|---|---|---|
| **Reuse** (the implement flow's planning phase) | "A helper already exists for this - am I about to reimplement it?" | Use the existing thing. |
| **Consolidation** (this skill) | "No canonical home exists, but this change makes it the third live copy of a pattern - should we extract and document it?" | File a follow-up ticket. Write the copy now, track the extraction. |

If a canonical home already exists, that is a reuse problem and no consolidation ticket is filed.

## When this runs

Every time a proposal is drafted (through `flow:proposal-audits`), and so transitively in the implement flow; optionally standalone against a proposed change or a diff. An empty result, "no consolidation opportunities found", is valid and expected, but the audit must be performed.

## Procedure

### 1. Derive candidate patterns from the change (anchored)

Anchored, not a repo-wide sweep: only patterns the current change introduces or touches. Read the proposal artifact (location per `<profile>/docs-pattern.md`) or the diff and list the structural patterns it adds, for example a manual block a helper could own (pagination, error mapping, retry, date coercion), a repeated shape (a schema idiom, a query construction, a dependency wiring, a hook structure), or a cross-cutting convention applied inline (an ownership guard, a deletion filter, a batch fetch). If the change introduces no reusable-shaped pattern, record "no consolidation opportunities" and stop.

### 2. Find siblings

For each candidate, locate other live instances: the graph first when Step 0 allows it, then structural grep for the pattern's signature (function shape, distinctive call sequence, repeated literals) to catch what the graph misses or is stale on. Verify each sibling by reading the source; a textual match is not an instance.

### 3. Apply the threshold

File a finding only when both hold:

1. at least two existing uncentralized instances (this change would be the third live copy), and
2. no canonical home: no entry in the documented-patterns location named by `<profile>/README.md`, no shared module, no documented convention covering it.

Two copies is a coincidence; the third without a home is a pattern that should be named.

### 4. Dedup against existing tickets

Before proposing a new ticket, run the `## Search` section of `<profile>/tracker.md` with the pattern's keywords (add the `consolidation` label if the section supports one). If `<profile>/tracker.md` has no `## Search` section or its search line contains `<UNSET:`, stop and ask; never fill it or skip the check. If an open ticket covers the pattern, reference it in the finding instead of proposing a new one.

## Finding format

```text
Pattern:        <name> - <one-line description>
Existing sites: <file:line>, <file:line>   (the two or more uncentralized copies)
New site:       <file:line, or "introduced by this change">
No home today:  <why - no documented pattern, no shared module>
Proposed home:  <documented-pattern path> and/or <shared module path>
Dedup:          existing ticket <key> | none found
Recommendation: file follow-up ticket (current change stays focused)
```

## Action: propose, confirm, then file

When called by `flow:proposal-audits --collect` or by the implement flow, do not ask and do not file: return the findings to the caller, which marks each `**tracked**, *pending filing*` and files after its approval gate. Standalone:

1. Present all findings with their recommendations. If none, say so explicitly.
2. Wait for the user to choose which to file. Never auto-create tickets.
3. File each approved one via `flow:create-ticket`, passing `profile: <profile>`: a task-type ticket (a consolidation changes no observable behaviour), labelled `consolidation`, or the nearest available label in `<profile>/tracker.md` `## Labels`, plus the area labels the call sites live in. If no label fits, ask the user which existing label to use; never create one. The body names the pattern, lists the existing sites and the new one, proposes the canonical home, and states the migration surface (which call sites move). Write it for a fresh session. When the change belongs to an epic, add a related-to reference; these are standalone backlog items, not sub-tickets of the epic.
4. Record the filed ticket links in the proposal's gaps section, so the decision to defer is traceable.

## Hard rules

- The audit never expands the current change's scope: it recommends a follow-up every time. Only the implement flow's fold-in triage can pull a consolidation into the change, and only when every site it moves is already in the diff. Write the Nth copy if the feature needs it; do not refactor the other N-1 sites here.
- Anchored only. Do not surface latent debt unrelated to the current change.
- Run every time; empty is fine.
- Verify before claiming: graph and grep results are pointers; read the source before counting a site or proposing a home.
