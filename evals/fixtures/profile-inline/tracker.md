---
status: present
kind: local-files
delegation: inline
---

# Tracker: local-files

A stub tracker for this repository: each ticket is a Markdown file in `tickets/` at the main worktree root, named by its number. Flows run "the `## <Op>` section of this file" exactly as written. If a step fails, stop and report its error; never retry or improvise. The smoke test found that plugin agents cannot reach this tracker, so flows run its sections inline in the main session.

## Project values

id-format: <number>
tickets-dir: tickets

## Ticket types
<!-- init-owned -->

| Type | Use when |
|---|---|
| Feature | a new or changed behaviour of the greet command a user can observe |
| Task | internal work with no change to what the command prints or accepts |
| Bug | the command prints or accepts something its README says it should not |
| Epic | a parent that groups a batch of tickets |

**Feature vs Task:** after this ticket merges, can someone running `greet` observe something new or different? Yes → Feature. No → Task. Fixing something already observable that is wrong → Bug.

## Labels
<!-- init-owned -->

- required: one type label (`feature`, `task`, `bug` or `epic`)
- available: feature, task, bug, epic

## Epic structure
<!-- init-owned -->

A child ticket names its epic on its `parent:` line.

## Workflow states
<!-- init-owned -->

| Flow state | Tracker state | Board column |
|---|---|---|
| todo | `state: open` | n/a |
| in progress | `state: open` | n/a |
| done | `state: closed` | n/a |
| cancelled | `state: closed` | n/a |

## Gaps
<!-- init-owned -->

- none

<!-- recipe body: trackers/local-files.md -->

## Fetch

Run from the main worktree root:

```bash
cat tickets/<number>.md
```

Capture: `title` (the first `# ` heading), the `state:`, `labels:` and `parent:` lines under it, the body (everything under `## Body`), and the comments (each `### Comment` under `## Comments`, oldest first; later comments override the body).

Parent epic, when the caller gave none: the ticket's `parent:` line. `none` means no parent; otherwise fetch the parent with the command above and read its `## Body` only.

Failure: non-zero exit, or no `# ` heading.

## Search

```bash
grep -il "<keywords>" tickets/*.md
```

Capture: each matching file's number and its `# ` heading. No match is a valid result: report "none found".

## Close keyword

Put `Closes ticket <number>` on its own line in the PR body.

## Smoke test

```bash
ls tickets
```

Success: exit 0.
