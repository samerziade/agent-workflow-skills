# Docs pattern recipe: openspec

Copied into `docs-pattern.md` by `/flow:init`. For projects using OpenSpec. Uses the project's own OpenSpec skills; the plugin does not reimplement them.

Detect: `openspec/` exists at the repo root and the project has an `openspec-propose` skill (or the `openspec` CLI is on PATH).

## Proposal artifact

Run the project's `/openspec-propose` for the change. It writes a change directory `openspec/changes/<change>/` with the proposal, design, tasks and spec deltas. That directory is the proposal artifact; it is committed with the PR. The `## Why`, `## What changes` and `## Design` content go in its proposal and design files; the acceptance mapping and test plan go in its tasks (shape reference: recipes/docs-patterns/none.md). Afterwards run `openspec validate <change>` if the CLI is available; non-zero exit means the change is malformed, fix it before review.

## Behaviour docs

`openspec/specs/` holds the behaviour of record, one folder per capability. Phase 3 reads the specs for the capability being changed before design. The change's deltas under `openspec/changes/<change>/specs/` say how they change.

## Follow-up marker location

In `openspec/changes/<change>/`, in the file the project uses for follow-ups (`proposal.md` under a `## Follow-ups` heading unless the profile says otherwise). Every unfiled follow-up carries `**tracked**, *pending filing*`. Before pushing, grep the whole `openspec/changes/<change>/` directory for it.

## After merge

Archive the change, on up-to-date main: update main first (`git switch <default-branch> && git pull --ff-only`), then run the project's archive skill (`/openspec-archive-change`) or `openspec archive <change>`. This merges the deltas into `openspec/specs/`. Remind the user; do not archive from the feature branch.
