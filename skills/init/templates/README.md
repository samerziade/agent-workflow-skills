---
status: present
plugin-version: <version from the plugin's plugin.json>
updated: <YYYY-MM-DD>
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

<!-- init: One row per template in the plugin, plus reviewers/. Status is present, none (init asked and the answer was no), or absent (never asked). Summary is one short phrase. -->

| File | Status | Summary |
|---|---|---|
| `tracker.md` | present | <tracker kind>; delegation <agents or inline> |
| `forge.md` | present | <forge kind>; bot reviewer <kind or none> |
| `docs-pattern.md` | present | <openspec, adr, design-doc or none> |
| `verification.md` | present | <the gate steps, e.g. lint, typecheck, test, build> |
| `testing.md` | present | <runner> |
| `worktrees.md` | present | <id form>; hooks <post-create, pre-remove, or none> |
| `gates.md` | present | merge without human review: <yes or no> |
| `database.md` | <present or none> | <engine, or the reason there is none> |
| `public-surface.md` | <present or none> | <framework and auth model, or the reason there is none> |
| `qa.md` | <present or none> | <browser QA stack, or the reason there is none> |
| `navigation.md` | <present or none> | <graph path, or "no graph; flows use grep"> |
| `reviewers/` | <n files or none> | extra project reviewers, written by hand |

## Last smoke test
<!-- init-owned -->

<!-- init: Written as "pending: init has not finished its smoke tests" before Step 4 runs, then replaced with the result. One line per integration. -->

<YYYY-MM-DD>: tracker <PASS, FAIL or SKIPPED>; ticket fetch <PASS via agents, PASS inline, FAIL or SKIPPED>; forge <PASS, FAIL or SKIPPED>; verification <PASS, FAIL or SKIPPED, details in verification.md>

## Glossary

<!-- init: Project terms a newcomer would misread: domain nouns, internal names, abbreviations. Propose terms from CLAUDE.md and the README; the user confirms. One bullet per term. Re-runs keep every entry. -->

- **<term>**: <meaning in this project>

## Conventions live in

<!-- init: Where the project's own rules already live. Point at them; never copy them here. -->

- `<path>`: <what it holds, e.g. "agent instructions", "coding patterns", "path-scoped rules">

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
