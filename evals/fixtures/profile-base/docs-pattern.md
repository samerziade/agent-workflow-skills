---
status: present
pattern: none
---

# Documentation pattern: none

Tailored by `/flow:init` from the plugin recipe `docs-patterns/none.md`. Phase 3 reads the behaviour docs named here; Phase 4 writes the proposal artifact described here.

## Project values

behaviour-docs-path: README.md
scratch-dir: .flow-scratch

## Gaps
<!-- init-owned -->

- none

<!-- recipe body: docs-patterns/none.md -->

## Proposal artifact

A Markdown file in the worktree, outside the committed tree: `.flow-scratch/proposal-<ticket>.md` (`.flow-scratch/` is gitignored). It is not committed. Use the template in `## Proposal template` below.

## Behaviour docs

`README.md` is the behaviour of record for the greet command. Phase 3 reads it before design.

## Follow-up marker location

In the proposal file, under `## Follow-ups`. Every unfiled follow-up carries the exact marker `**tracked**, *pending filing*`, for example:

```markdown
- Rate-limit the export endpoint. **tracked**, *pending filing*
```

Once filed, replace the marker with the ticket key. Before pushing, grep the proposal file for the marker: any hit means a follow-up is unfiled.

## After merge

Discard the proposal file. Nothing to archive.

## Proposal template

```markdown
# Proposal: <ticket> <title>

## Why
<The problem and who has it, in 2-4 sentences.>

## What changes
<The user-visible and API-visible changes, as a list. Name what is out of scope.>

## Design
<The approach, the alternatives rejected and why, the files and layers touched.>

## Acceptance mapping
| Acceptance criterion (from the ticket) | Where it is met | How it is tested |
|---|---|---|

## Test plan
<Tests to add or change, by category; what is mocked and what is real.>

## Gaps
<Facts not known yet, assumptions made, and questions for the user.>

## Follow-ups
<One bullet per item that is real work but not part of this change. Each carries the marker below until filed.>
```
