---
name: design-review
description: Use when a design spec or an implementation plan you produced is ready for hand-over, or before an epic is created from one. Dispatches an unbiased reviewer panel (security, database, blast radius, testing) in one message on the document path alone, triages the findings against source, and returns the revised-document finding list.
---

# design-review: unbiased panel review of a spec or plan

`flow:design-review <doc-path> [spec|plan]`

Reviews a design document before any code exists. It applies when you produced the document in this session, or when an epic flow asks for a review before decomposing it; not when you merely open a document for reference. Revising the document during triage does not count as producing it again. Run once. Re-run after a revision only if the user asks.

## Step 0: Profile

**When you were given `profile:`** (`/flow:create-epic` invoked this skill and passed its `<profile>`): use it as `<profile>`, skip the `profile-path.sh` call and the smoke-test question, because the caller already ran both. Every other rule in this step still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

The panel's database and blast-radius reviewers (`flow:database-reviewer`, `flow:blast-radius-reviewer`) cannot run without a project profile. On exit 3 there is no profile: stop, say plainly that design review needs one, and offer `/flow:init`. Never guess a project fact and never run a reduced panel instead. Any other non-zero exit (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Exit 0 prints the absolute profile path; call it `<profile>`.

Then read `<profile>/README.md` (glossary, and "Conventions live in"). If its `## Last smoke test` is pending or FAIL, say so and ask whether to continue. Read `<profile>/testing.md` and `<profile>/database.md` only to decide which panel members apply; if a file you need contains `<UNSET:`, that is a stop-and-ask. A reviewer whose capability file is absent or `status: none` returns "not applicable"; record the skipped step in the hand-off, naming it.

## Step 1: Pick the kind

`<doc-path>` is the absolute path of the document (resolve a relative one first). `spec` or `plan` selects the table below; if omitted, infer it from the document (a design with decisions and invariants is a spec; a task list naming files is a plan) and, if still unclear, ask. Read the document yourself once, only to decide which conditional reviewers run.

## Step 2: Dispatch the panel in one message

Send all applicable reviewers in one message (parallel Agent calls). Give each the document's absolute path and its prompt below, never your own reasoning about the design. That is the unbiased rule: no rationale, summary, intent, decisions or "what I was worried about" goes into a prompt. Reviewer output costs the main session context, so every prompt caps and ranks findings.

Spec table:

| Reviewer | `subagent_type` | Model | Runs when |
|---|---|---|---|
| Security | `general-purpose` | opus when the document touches money, authentication, access control or a public interface; else sonnet | Always |
| Database | `flow:database-reviewer` | opus (declared) | The document adds or changes a table, column, index, migration or query |
| Blast radius | `flow:blast-radius-reviewer` | opus (declared) | The document renames, removes or reshapes something that already exists (a table, symbol, endpoint, event, config value or documented requirement). Greenfield documents skip it |
| Testing | `general-purpose` | sonnet | The document states a test strategy |

Plan table: the same reviewers, but Security, Blast radius and Testing always run (a plan names concrete files), and Database runs when the plan adds or changes a table, column, index, migration or query.

Prompts (substitute `<doc-path>`, `<main worktree root>` and `<profile>`):

- **Security** (general-purpose):
  > Review the design document `<doc-path>` from a security angle, before any code is written. Read it, then open the source it touches. Report design-level issues only: authorization and ownership (who may call each new or changed operation; owner scoping; insecure direct object references via client-supplied ids), trust boundaries (which inputs come from the client and how each is validated), secrets and personal-data exposure (logs, error messages, outputs), and abuse classes - rate limits, unbounded work, enumeration, denial of service. Read `<profile>/README.md` "Conventions live in" and any security guidance it names. Every finding needs `file:line` or document-section evidence and a concrete fix. Rank findings blocker / major / minor and report at most ten; drop anything below that bar. Do not edit files. If you find nothing, say so and list what you checked.

  For a plan, say "the implementation plan `<doc-path>`" and "the source files it names", and cite task numbers instead of sections.
- **Database** (`flow:database-reviewer`):
  > `mode: proposal`, `worktree: <main worktree root>`, `profile: <profile>`, `artifact: <doc-path>`. The proposal is the single document `<doc-path>`; inventory its database surface from that document (for a plan, from its tasks). Review each proposed alteration for whether it is needed, performant and conformant. Rank findings blocker / major / minor and report at most ten.
- **Blast radius** (`flow:blast-radius-reviewer`):
  > `mode: proposal`, `worktree: <main worktree root>`, `profile: <profile>`, `artifact: <doc-path>`. The proposal is the single document `<doc-path>`; inventory the changed surface from that document (for a plan, from the files and symbols its tasks name). Enumerate every existing consumer of what it renames, removes or reshapes - code, tests, stories, mocks, fixtures, infrastructure config, docs and documented requirements - and report each one the document does not account for (for a plan: each one that must change but has no task), plus every documented requirement it contradicts. Skip the twins step unless the document fixes a defect. Rank findings blocker / major / minor and report at most ten.
- **Testing** (general-purpose, sonnet):
  > Invoke the `flow:testing-review` skill with `doc: <doc-path>`, `worktree: <main worktree root>` and `profile: <profile>`, then review the invariants and the test strategy in `<doc-path>` before any code is written. Name every invariant that no planned test could falsify, every planned test that could pass with the design broken (the skill's section "Coverage that cannot see the bug"), and every time-dependent or deletion/lifecycle behaviour the strategy does not mention. For a plan, check per task that the planned tests cover happy path, failure path, edge and boundary cases and blind spots, use the right harness for the layer per `<profile>/testing.md`, call out fake time for time-dependent code, and cover deleted-state rows wherever deletion is touched. Report gaps with document-section (or task-number) evidence and the test to add, ranked blocker / major / minor, at most ten. Do not edit files. If you find nothing, say so.

The prompt text above is the whole prompt. Do not append context.

## Step 3: Triage

Verify each finding against source yourself. Apply the ones that hold by revising the document; reject the rest with a one-line reason. Merge duplicates across reviewers. Reviewer verdicts are advisory: they never replace the user's approval.

## Step 4: Return the revised-document finding list

Return at most ten findings in total, ranked blocker / major / minor, each marked **fixed** or **rejected** (with the one-line reason). If more than ten survived triage, list the ten highest and state how many were dropped and at which rank. Name separately any fix that changed a decision (spec) or a task's scope (plan) rather than its wording, so the user can ask for a re-run on that part. Name any panel member skipped as not applicable.
