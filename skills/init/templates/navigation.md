---
status: present
---

<!-- init: When the repo has no code graph, write only the frontmatter with `status: none` and the line "no graph; flows use grep". -->

# Navigation

## Graphs
<!-- init-owned -->

| Graph | Path | Covers |
|---|---|---|
| <name> | `<path to graphify-out/>` | <whole repo, or the part it covers> |

## When to use
<!-- init-owned -->

<!-- init: Copy any guidance the project already gives (for example in CLAUDE.md) on which graph answers which question and how to bridge graphs. -->

Query the graph before grep for structural questions: callers, dependents, sibling implementations, blast radius. Use grep to confirm exact text. <project guidance>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
