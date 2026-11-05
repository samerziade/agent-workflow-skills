# Docs pattern recipe: design-doc

Copied into `docs-pattern.md` by `/flow:init`. A design document per change, kept at a path the project chooses. Proposal shape: see recipes/docs-patterns/none.md (`## Proposal artifact`).

## Proposal artifact

A proposal file at `<design-doc-dir>/<date>-<slug>.md` (profile value for `<design-doc-dir>`, for example `docs/design`), using the template in recipes/docs-patterns/none.md. Whether it is committed is a profile value: `commit-design-doc: yes|no`.

## Behaviour docs

Behaviour-of-record docs live at `<behaviour-docs-path>` (profile value, may be empty). Phase 3 reads them, and the existing design docs under `<design-doc-dir>` that touch the area being changed.

## Follow-up marker location

In the design doc, under `## Follow-ups`. Every unfiled follow-up carries `**tracked**, *pending filing*`. Before pushing, grep the design doc for it.

## After merge

Per the profile's `after-merge:` value: `keep` (the doc stays where it is), `archive` (move it to `<design-doc-archive-dir>` on up-to-date main, in a follow-up commit), or `discard`. If the profile has no value, keep it and say so in the hand-off.
