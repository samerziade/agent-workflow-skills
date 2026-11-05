---
name: proposal-audits
description: Use when a proposal artifact is drafted and before it is declared ready for implementation, or when the implement flow collects follow-ups at its proposal phase. Runs the gap, lifecycle and wiring, deferral and consolidation audits against the artifact, in any docs pattern, and either files the follow-ups or, with --collect, marks them pending filing.
---

# proposal-audits: hunt what the proposal forgot

`flow:proposal-audits <artifact-path> [--collect]`

A proposal is not ready for implementation until four audits have run against it. They run every time, in every docs pattern; an empty result ("no gaps found") is valid, silence is not. Record each audit's result in the artifact, never in chat only. Results go in the artifact's `## Gaps` section; create that section if the artifact has none (only the none docs pattern defines one).

## Step 0: Resolve the profile and the artifact

**When you were given `profile:`** (`/flow:implement-issue` invoked this skill and passed its `<profile>`): use it as `<profile>`, skip the `profile-path.sh` call and the smoke-test question, because the caller already ran both. Every other rule in this step still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

On exit 3, stop and offer `/flow:init`; never guess a project fact. Any other non-zero exit (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Exit 0 prints the absolute profile path; call it `<profile>`. Read `<profile>/README.md` (glossary, "Conventions live in"). If its `## Last smoke test` is pending or FAIL, say so and ask whether to continue.

Read `<profile>/docs-pattern.md`. Its `## Follow-up marker location` section says which file under the artifact holds the follow-ups, and its `## Behaviour docs` section and `behaviour-docs-path` value say where the documented behaviour lives. `<artifact-path>` is the proposal artifact that file describes (a change directory, a proposal file, or a design doc). Any value you need that contains `<UNSET:` is a stop-and-ask; never fill it. The audits below are identical in every docs pattern; only the artifact and marker locations differ.

Read the whole artifact and every file it names. Before auditing, read the documented behaviour that is plausibly in scope per `<profile>/docs-pattern.md`: do not pre-filter by name, and when the change belongs to an epic or a capability family, read all the sibling documents. If a documented requirement and the code disagree, the code wins (the document is stale): flag it. If no document covers the area, say which ones you read to reach that conclusion.

## Disposition rule (all four audits)

A finding defaults to a follow-up ticket plus a link in the artifact, not expanded scope. Expanding scope is acceptable only when the gap makes the change ship visibly broken behaviour the user would reasonably consider unfinished.

- **Without `--collect`:** file each follow-up (gap, deferral, twin, consolidation) through `flow:create-ticket`, passing `profile: <profile>`, never a bare tracker command, so it gets a type and labels per `<profile>/tracker.md`. Present the list and get the user's confirmation first. Replace the placeholder with the ticket key in the artifact.
- **With `--collect`** (the implement flow's proposal phase): collect, do not file. Mark every finding that would become a follow-up with the marker, spelled on one line exactly as `**tracked**, *pending filing*`, because the pre-push gate greps for exactly that and a marker in loose prose is never caught. Put the markers in the location `<profile>/docs-pattern.md` `## Follow-up marker location` names. Do not ask the user to file anything and file nothing; the caller's fold-in triage decides which join the change and files the rest after its approval gate. This applies to all four audits.

## Gap audit

Hunts for capability gaps: places where what the proposal says will happen ("default it to zero", "project undefined", "fall back to ...") implies that real backing data, an endpoint or a code path is missing. Defaults are how silent bugs ship; the proposal is the last line of defence. Walk this checklist and record each finding as an explicit risk or decision in the artifact, a new task, or a follow-up. Do not bury one as a parenthetical.

1. **Read every user-visible field back to a real source.** For each field a user will see (counts, prices, statuses, dates), identify the exact query, endpoint or computed expression that populates it. If the answer is "we hardcode zero, undefined or a placeholder", that is a gap, not a default. Decide: fix it here, track a follow-up, or pull the field until it is real.
2. **Re-read every "fall back to", "for now", "stub", "placeholder", "TBD", "if present" phrase** in the draft. Each is a confession of a gap. Convert each into a named decision: who owns it, what visible state ships meanwhile, what the follow-up looks like.
3. **For each claim of reuse** ("the existing component already handles X"), verify the existing component's required inputs match what the proposal can actually supply from real data. A required input the caller cannot populate is a gap.
4. **Schema diff check.** When the proposal asserts data comes from an endpoint, open that endpoint's schema and confirm the fields the consumer reads are present.
5. **N+1 sniff test.** If filling a gap needs per-row calls (a fan-out over a list), call it out as an N+1 risk and decide: absorb it, batch via a new endpoint, or extend an existing one. Silently fanning out is the wrong fix.

Record results in the artifact's `## Gaps` section (create it if the artifact has none).

## Lifecycle & wiring audit

The gap audit hunts for a field with nothing behind it. This audit hunts for a different failure: the proposal reasons carefully about the transition it adds and never about who writes what it reads, how state gets out, which other deployment units run the path, or how long a value stays true. Behaviour nobody specified is behaviour nobody tests, so the proposal is the only place these are reachable. Walk all six; record each answer in the artifact. "N/A - this change stores no state" is valid, silence is not.

1. **Name the writer of everything you read, and the reader of everything you write.** For each variable, column, header or field the change consumes, grep it and show a hit on the other side. A read with no writer is permanently undefined (a version variable read by every logger and injected nowhere reports an undefined version for its entire lifetime); a write with no reader is dead weight someone will trust later.
2. **For every state you can enter, name every exit, especially the one you do not control.** If the change stores a state (a pending flag, a schedule id, a lock, a cursor, a status), answer three questions: what clears it on the happy path; what clears it when the external system releases it out-of-band (a provider dashboard, support, a manual edit, a rotated key); what clears it when the user undoes the action. A state with a specified entry and an unspecified exit gets stuck, and if anything renders it, it ships a lie.
3. **Enumerate every deployment unit that runs the changed path.** An entrypoint and its consumer can be separate units with separate configuration, variables and secret stores. Confirm each declaration reaches every unit and every named environment block: variables are often not inherited, so a top-level-only declaration resolves to nothing under a named environment. When the answer is "this config lives in N places", the task list needs a guard test, not N careful edits.
4. **State the lifetime and the staleness cost of anything cached, memoized or captured at creation.** "Cached for the process lifetime" is not a lifetime, it is unbounded. If a bound is deliberately deferred, the design must state what goes wrong in the meantime and how bad it is, so it reads as a known live defect and not a tidy boundary.
5. **Name the branch a config-reading gate takes when the config is absent, and how you would know.** A gate reading a variable takes some branch when it is undefined, and "missing" is normally indistinguishable from "correctly set to false". Say which branch, say whether absence is detectable at runtime, and put the detection in a guard test asserting the committed config. A unit test that builds its own environment object can only exercise the branch you wrote.
6. **Every risk is tracked by a filed ticket.** Any security, abuse, cost or privacy risk, meaning anything a party other than the intended actor can trigger, that the proposal leaves standing takes the **tracked** disposition of the deferral audit: a ticket, linked, with the consequence still stated. That holds whatever the risk is called: accepted, out of scope, a separate cross-cutting concern, "by design". Under `--collect`, mark it with the one-line marker above. Pure product or cosmetic deferrals that no other party can trigger are not risks and keep the plain **accepted** disposition. Re-check any "public by design" rationale against the project's current privacy decisions.

Findings go in the same `## Gaps` section with the same disposition rule. Where an item's answer is "enforced by a guard", the guard must appear as a task, with a fixture that makes its failure branch run, since a guard's own failure branch never runs on a clean tree.

## Deferral audit

The gap audit hunts for what the proposal forgot. This one hunts for what it chose not to do, and for what earlier changes chose not to do in the same place. A deferral nobody tracks is a decision never revisited: it gets copied forward as settled fact, and each change reviewed only against itself never re-judges it.

1. **Give every deferral in this proposal a disposition.** Re-read the draft for non-goals, "out of scope", "unchanged", "left as-is", "separate", "intentionally", "deliberately", "backward-compatible" and any "defined ... mode". Record exactly one of:
   - **fixed here** - it is in the task list;
   - **tracked** - a follow-up ticket, linked (or marked with the marker under `--collect`);
   - **accepted** - what goes wrong in the meantime, who can trigger it, and how bad it is. "Backward-compatible" or "out of scope" is a scope statement, not a reason; write the consequence ("an anonymous caller can make the server read an entire catalogue on every request"). A risk never takes this disposition alone; see Lifecycle & wiring item 6.
2. **Re-judge the deferrals you inherit.** For each area the change touches, find earlier proposals, decision records or design docs that touched it (their location per `<profile>/docs-pattern.md`; for a pattern that keeps no history, search the repo's history and docs) and read their non-goals, gaps, risks and open questions. Also read "intentionally", "deliberately" and "for now" comments in the functions this change edits. For each one on code you are changing, decide whether today's standards (the conventions `<profile>/README.md` names) still accept it, and whether this change resolves it, relies on it or widens it. Record the ones that matter under **Inherited deferrals**, with a disposition from item 1.
3. **Twins.** On a standalone run the twins input may be absent; "none supplied" is then a valid result. Otherwise the sites with the same defect shape that the implement flow's planning phase found go under **Twins**, each with a disposition from item 1.

Record all three. "No deferrals; read <list> for <area>" is valid, silence is not.

## Consolidation audit

The gap audit hunts for missing backing data. The consolidation audit hunts for the opposite: a pattern that already exists in two or more uncentralized copies that this change is about to copy a third time without ever extracting and documenting it as the canonical way.

Invoke the `flow:pattern-consolidation-audit` skill before declaring the artifact complete, giving it the artifact path, passing `profile: <profile>`, and, under `--collect`, saying so. It is anchored on the patterns this change introduces, finds siblings via the graph (when `<profile>/navigation.md` allows) and grep, fires only on the third uncentralized copy, dedups against open tickets, and never expands the current change's scope. Mark or file its findings by the disposition rule above, and record any ticket links in the gaps section. "No consolidation opportunities found" is a valid result.

## Output

Return: for each of the four audits, its result and where it is recorded in the artifact; the list of follow-ups, each with its marker (`--collect`) or ticket key (filed); and any finding whose resolution expanded scope, named separately. Before returning under `--collect`, grep the artifact location from `<profile>/docs-pattern.md` for the marker and report the count, so the caller knows how many are pending.
