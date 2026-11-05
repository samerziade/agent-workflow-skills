# Docs pattern recipe: none

Copied into `docs-pattern.md` by `/flow:init`. No documentation system. Phase 4 still produces a proposal file so the reviewers and the implementer see one shape in every pattern.

## Proposal artifact

A Markdown file in the worktree, outside the committed tree (for example `<scratch-dir>/proposal-<ticket>.md`; `<scratch-dir>` is a profile value). It is not committed.

Template (the other patterns reuse this shape):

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

## Behaviour docs

The profile's `<behaviour-docs-path>` names where the project's behaviour-of-record docs live, if any (for example a `docs/` folder). Phase 3 reads them before design; a flow with none skips the step and says so. This pattern adds none.

## Follow-up marker location

In the proposal file, under `## Follow-ups`. Every unfiled follow-up carries the exact marker `**tracked**, *pending filing*`, for example:

```markdown
- Rate-limit the export endpoint. **tracked**, *pending filing*
```

Once filed, replace the marker with the ticket key. Before pushing, grep the proposal file for the marker: any hit means a follow-up is unfiled.

## After merge

Discard the proposal file. Nothing to archive.
