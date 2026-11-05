# Docs pattern recipe: adr

Copied into `docs-pattern.md` by `/flow:init`. Architecture decision records. Proposal shape: see recipes/docs-patterns/none.md (`## Proposal artifact`).

## Proposal artifact

1. A proposal file in the worktree, using the template in recipes/docs-patterns/none.md. It is not committed unless the profile says `commit-proposal: yes`.
2. When the change makes a decision worth recording (a choice between real alternatives that will be costly to reverse), also draft an ADR at `<adr-dir>/<NNNN>-<slug>.md`, numbered after the highest existing file in `<adr-dir>`. Use the project's ADR template at `<adr-template>` if the profile names one; otherwise: Title, Status (`proposed`), Context, Decision, Consequences, Alternatives considered.

The ADR is committed with the PR. A change with no such decision gets no ADR; say so in the proposal's Design section.

## Behaviour docs

`<adr-dir>` holds the decisions of record; Phase 3 reads the ADRs that touch the area being changed. Behaviour-of-record docs, if separate, are at `<behaviour-docs-path>` (profile value, may be empty).

## Follow-up marker location

In the proposal file, under `## Follow-ups`. Every unfiled follow-up carries `**tracked**, *pending filing*`. Before pushing, grep the proposal file for it.

## After merge

The ADR merged with the PR; set its status to `accepted` in that same PR when the project's ADR process says so. The proposal file is discarded unless `commit-proposal: yes`.
