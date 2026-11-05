---
status: present
kind: <tracker recipe name, e.g. github or linear>
delegation: agents
---

<!-- init: delegation is `agents` when flow:ticket-fetcher reached the tracker in the smoke test. It is `inline` when only the main session could; flows then run these sections in the main agent instead of dispatching the ticket agents. -->

# Tracker: <kind>

Tailored by `/flow:init` from the plugin recipe `trackers/<kind>.md`. Flows run "the `## <Op>` section of this file" exactly as written. If a step fails, stop and report its error; never retry or improvise.

## Project values

<!-- init: The project-level facts behind the filled placeholders below. One `key: value` per line. Keep only the keys the recipe uses. -->

id-format: <e.g. issue-<number> or <team-key>-<number>>
owner: <forge owner, for trackers on the code host>
repo: <repository name, for trackers on the code host>
server: <MCP server name, for MCP trackers>
team: <team name, for trackers with teams>
team-key: <team key, for trackers with keyed IDs>

## Ticket types
<!-- init-owned -->

<!-- init: The types the tracker offers and when to use each. Ticket creation reads the Feature vs Task line. If the tracker has no native types, say which labels stand in for them. -->

| Type | Use when |
|---|---|
| Feature | <a user-visible capability or behaviour change> |
| Task | <internal work with no user-visible change> |
| Bug | <behaviour that contradicts the spec or the docs> |
| Epic | <a parent that groups a batch of tickets> |

<!-- init: Propose the Feature-vs-Task line and the tie-breakers below as defaults, reworded to the project's own boundary (its UI, public API or CLI); the user confirms or edits them. -->

**Feature vs Task:** after this ticket merges, can a user or API caller observe something new or different? Yes → Feature. No → Task. Fixing something already observable that is wrong → Bug.

Tie-breakers:

- Bug is orthogonal to Feature and Task: use it whenever the ticket fixes incorrect existing behaviour, wherever the change sits.
- A layer (storage, domain logic, data access) with no exposed endpoint or UI yet → Task. The later ticket that wires it into a public interface → Feature.
- A single ticket delivering a vertical slice that ends in an exposed endpoint or UI → Feature (it ends observable).
- Test, docs, infra and refactor work with no behaviour change → always Task.

## Labels
<!-- init-owned -->

<!-- init: From the tracker's label list. Say which labels every ticket must carry. -->

- required: <rule, e.g. "one area label">
- available: <label names>

## Epic structure
<!-- init-owned -->

<!-- init: How an epic and its children are linked: native sub-issues, a parent field, or a checklist in the epic body. -->

<structure>

## Workflow states
<!-- init-owned -->

<!-- init: The states flows move a ticket through, mapped to the tracker's names (and board column IDs if the tracker has a board). -->

| Flow state | Tracker state | Board column |
|---|---|---|
| todo | <name> | <id or n/a> |
| in progress | <name> | <id or n/a> |
| done | <name> | <id or n/a> |
| cancelled | <name> | <id or n/a> |

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none

<!-- init: Below the marker comes the recipe body: every section from the recipe's first `## ` heading to its end, headings unchanged, project-level placeholders filled, call-time placeholders left as written. Keep the marker line. -->

<!-- recipe body: trackers/<kind>.md -->
