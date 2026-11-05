---
status: present
pattern: <openspec, adr, design-doc or none>
---

# Documentation pattern: <pattern>

Tailored by `/flow:init` from the plugin recipe `docs-patterns/<pattern>.md`. Phase 3 reads the behaviour docs named here; Phase 4 writes the proposal artifact described here.

## Project values

<!--
init: One `key: value` per line. Keep only the keys the chosen pattern uses:

| Key | Patterns | Allowed values | Default |
|---|---|---|---|
| behaviour-docs-path | all | a repo path, or empty | empty |
| scratch-dir | none, adr | a directory outside the committed tree | ask |
| adr-dir | adr | a repo path | docs/adr if it exists |
| adr-template | adr | a repo path, or empty | empty |
| commit-proposal | adr | yes, no | no |
| design-doc-dir | design-doc | a repo path | ask |
| commit-design-doc | design-doc | yes, no | ask |
| after-merge | design-doc | keep, archive, discard | keep |
| design-doc-archive-dir | design-doc, only with after-merge: archive | a repo path | ask |
| follow-ups-file | openspec | a file name inside the change directory | proposal.md |
-->

behaviour-docs-path: <path, or empty>
scratch-dir: <dir>
adr-dir: <path>
adr-template: <path, or empty>
commit-proposal: <yes or no>
design-doc-dir: <path>
commit-design-doc: <yes or no>
after-merge: <keep, archive or discard>
design-doc-archive-dir: <path>
follow-ups-file: <file name>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none

<!-- init: Below the marker comes the recipe body: its `## Proposal artifact`, `## Behaviour docs`, `## Follow-up marker location` and `## After merge` sections, placeholders filled from the values above. Where the recipe points at the proposal template in recipes/docs-patterns/none.md, copy that fenced template into a `## Proposal template` section at the end and point at it instead. Keep the marker line. -->

<!-- recipe body: docs-patterns/<pattern>.md -->
