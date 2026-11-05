---
status: present
plugin-version: 0.1.0
updated: 2026-11-01
---

# Workflow profile

Project facts for the `flow` plugin, one file per topic. Every flow reads this file first (the glossary, the last smoke test, then the index) and then only the files it needs. A flow never guesses a fact this profile does not state. Written by `/flow:init`; re-run it to update. init owns the frontmatter, `## Project values`, recipe bodies, and every section whose heading is followed by `<!-- init-owned -->`; everything else is yours and survives a re-run verbatim.

Reading rules for every flow:

- `<UNSET: <key> — ask the user>` marks a fact nobody has settled. A flow that reaches one stops and asks the user; it never fills or guesses it.
- Any other `<placeholder>` in an operation is a call-time value: the flow fills it from the ticket, PR or change at hand.
- If `## Last smoke test` below shows an integration as FAIL, or the smoke test as pending, stop before using that integration and offer `/flow:init`.

Flows read this folder from the main worktree, never from a copy in a feature worktree.

## Files
<!-- init-owned -->

| File | Status | Summary |
|---|---|---|
| `tracker.md` | present | github; delegation agents |
| `forge.md` | present | github; bot reviewer none |
| `docs-pattern.md` | present | none |
| `verification.md` | present | test |
| `testing.md` | present | node:test |
| `worktrees.md` | present | numeric; hooks none |
| `gates.md` | present | merge without human review: no |
| `database.md` | none | stateless command-line tool |
| `public-surface.md` | none | no network endpoints |
| `qa.md` | none | no web UI |
| `navigation.md` | none | no graph; flows use grep |
| `reviewers/` | none | extra project reviewers, written by hand |

## Last smoke test
<!-- init-owned -->

2026-11-01: tracker PASS; ticket fetch PASS via agents; forge PASS; verification PASS, details in verification.md

## Glossary

- **greeting**: the single line the `greet` command prints, `Hello, <name>!`.
- **quiet-hours**: the overnight window (22:00 to 07:00 local) during which scheduled greetings are held back and sent in the morning. Hand-added by the maintainer; keep this entry.

## Conventions live in

- `README.md`: usage and how to run the tests

## Gaps
<!-- init-owned -->

- none
