---
name: init
description: Use when setting up the flow plugin in a repository, or when re-running it to refresh the project profile at .claude/workflow/ after the project or the plugin changed. Detects tracker, code host, docs pattern, verification commands and optional capabilities, asks only what it cannot detect, writes the profile, and smoke-tests each integration.
---

# init: write the project profile

Writes the project profile at `<main worktree>/.claude/workflow/`, one file per topic. Every flow reads its project facts from there and never guesses one. This skill detects what it can, asks the user only for the rest (one topic at a time), copies and tailors the plugin's recipes, and smoke-tests each integration before it declares the profile done.

## Rules

- init never edits files outside `.claude/workflow/` in the main worktree. Not `CLAUDE.md`, CI files, hooks, `.gitignore`, package manifests. When it finds something worth changing there, it says so in the hand-off and leaves it.
- Every smoke test is read-only. Never create, comment on, or transition a ticket, never open a PR, and never request a review to test an integration.
- Never guess a project fact. Detection settles it, or the user does. A fact neither settled is written `<UNSET: <key> — ask the user>` wherever it belongs, listed in that file's `## Gaps` section, and listed under Gaps in the hand-off. A flow that reaches an `<UNSET:` stops and asks; it never fills or guesses one.
- Never write a secret (password, token, API key) into the profile. Name the env var or `.env` key that holds it.
- One topic at a time: show what was detected, ask only what is open, wait for the answer, then move on.

## Step 0: Locate

```bash
git rev-parse --show-toplevel >/dev/null && git worktree list --porcelain | sed -n '1s/^worktree //p'
```

The first line printed is the main worktree. The profile is `<main>/.claude/workflow/`; call it `<profile>`. If you are standing in a feature worktree, say that the profile goes to the main worktree, then continue there. Never write a profile into a feature worktree, and never copy one into it. If the command fails, this is not a git repository: stop and say so.

Sources inside the plugin:

- Templates: `${CLAUDE_PLUGIN_ROOT}/skills/init/templates/` (one per profile file).
- Recipes: `${CLAUDE_PLUGIN_ROOT}/recipes/` (`trackers/`, `forges/`, `bot-reviewers/`, `docs-patterns/`).
- Plugin version: the `version` field of `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`.

If `<profile>/README.md` exists, this is a re-run: do Steps 1 to 4 under the rules of Step 5.

### Template conventions

Ownership rule. init owns exactly these parts of a profile file:

- the frontmatter;
- the `## Project values` section;
- each recipe body: from a `<!-- recipe body: <kind>/<name>.md -->` marker to the next such marker or the end of the file;
- any section whose `## ` heading line is immediately followed by the line `<!-- init-owned -->` (up to the next `## ` heading or recipe-body marker).

Everything else belongs to the user and is kept verbatim on re-run: the README glossary and conventions list, notes, added sections. Keep both marker kinds in the profile when writing it.

Placeholders. HTML comments whose text starts with `init:` are instructions to you; never copy them into the profile. A project-level `<placeholder>` is filled with its value, or, when nothing settled it, written `<UNSET: <key> — ask the user>` and listed in the file's `## Gaps` section (init-owned; "none" when nothing is open). Call-time placeholders stay `<x>`; flows fill them from the ticket or PR at hand.

## Step 1: Detect

Collect everything below before asking anything. Read-only commands only.

| Topic | Detect from |
|---|---|
| Tracker | Run the `## Detect` section of each recipe in `${CLAUDE_PLUGIN_ROOT}/recipes/trackers/`. For MCP trackers, look in this session's tool list for `mcp__<server>__<tool>` names the recipe's Detect names. Then the tracker's own data: labels, issue types, statuses, teams, boards, milestones, through the recipe's read-only operations or the tracker CLI's list commands. |
| Forge | `git remote -v`; installed CLIs (`command -v gh tea glab`) and their auth status; each recipe's `## Detect` in `${CLAUDE_PLUGIN_ROOT}/recipes/forges/`; default branch; allowed merge styles and branch protection (for GitHub: `gh repo view --json squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed`); commit style, trailers and signing from `git log -30 --format='%s%n%b%n%G?'` and `git config --get commit.gpgsign`; branch naming from recent remote branches. |
| Bot reviewer | Review authors on the last 10 PRs, through the forge CLI. A login listed in the `## Identity` section of a recipe in `${CLAUDE_PLUGIN_ROOT}/recipes/bot-reviewers/` means that bot reviews here. |
| Docs pattern | `openspec/` plus the openspec recipe's Detect line; ADR folders (`docs/adr/`, `doc/adr/`, `docs/decisions/`, `adr/`) and an ADR template in them; design-doc folders (`docs/design/`, `docs/rfcs/`, `rfcs/`); behaviour docs (`docs/`, specs folders). |
| Verification | CI workflow files (`.github/workflows/`, `.gitea/workflows/`, `.gitlab-ci.yml`, `.circleci/`, and similar): every `run:` step that installs, lints, checks formatting, typechecks, tests or builds, with its file and line. Resolve script names through `package.json` scripts, `Makefile`, `justfile`, `Taskfile.yml`, `pyproject.toml`. Lockfiles name the package manager. Services and env vars CI sets up become prerequisites. |
| Testing | Test runner configs (`jest.config.*`, `vitest.config.*`, `playwright.config.*`, `cypress.config.*`, `pytest.ini`, `conftest.py`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `phpunit.xml`, `.rspec`), test folders and their naming, factories and fixtures folders, coverage thresholds. |
| Worktrees | `.claude/worktree-hooks/post-create.sh` and `pre-remove.sh` (read them); existing worktrees (`git worktree list`); the tracker's ID form. |
| Gates | Branch protection (required reviews), and any gate or approval rules in `CLAUDE.md`, `AGENTS.md` or `.claude/rules/`. |
| Database | Migration folders (`migrations/`, `db/migrate/`, `prisma/`, `alembic/`, `supabase/migrations/`), ORM or driver dependencies in manifests, database services in compose files, `DATABASE_URL`-style keys in `.env.example`. |
| Public surface | Server frameworks in manifests; route folders (`routes/`, `app/api/`, `pages/api/`, `controllers/`, `handlers/`); auth middleware; rate-limit libraries; cost-bearing SDKs (email, SMS, payments, storage, AI APIs). |
| QA | A web UI (frontend framework, dev-server script), compose files, seed scripts, `.env.example` login keys, and a browser automation MCP in this session's tool list. |
| Navigation | `graphify-out/` folders up to three levels deep (skip `node_modules` and the like), and any graph guidance in `CLAUDE.md`. |
| Conventions | `CLAUDE.md` (root and nested), `AGENTS.md`, `.claude/rules/`, `CONTRIBUTING.md`, patterns or architecture folders, and any glossary already in them. |

## Step 2: Confirm, one topic at a time

Order: tracker, forge and bot reviewer, docs pattern, verification, testing, worktrees, gates, database, public surface, QA, navigation, then glossary and conventions for `README.md`.

For each topic:

1. Show what was detected, with its evidence (file and line, command output).
2. Propose the values that template needs, and ask only for what detection left open. When two recipes match (for example a GitHub remote and a Linear MCP server), ask which one the project uses as its tracker.
3. Wait for the answer before the next topic. A correction from the user wins over detection.

Verification commands are proposed in their check-only form only: a CI step that rewrites tracked files (a formatter in write mode, `--fix`, codegen, an install that rewrites the lockfile) is proposed as its check-only or frozen equivalent (`--check`, no `--fix`, the lockfile-frozen install). When you know no such form, say so and ask the user for one.

The optional topics (database, public-surface, QA, navigation) are always asked, even when detection found nothing ("I found no database; correct?"). A "no" becomes a file with `status: none` (Step 3), so re-runs do not ask again. QA needs a web UI: for a project without one, propose `status: none`.

The QA topic also asks for the shared services: which services other worktrees or sessions share, and which commands would stop or reset them. Step 3 writes the answer into `## Shared services` in `qa.md`; an unanswered question becomes `<UNSET: shared-services — ask the user>` there and a `## Gaps` bullet.

## Step 3: Write

Create `<profile>` if needed and write each file from its template, with the Write or Edit tool on `<profile>/<file>.md` only. The files are `README.md`, `tracker.md`, `forge.md`, `docs-pattern.md`, `verification.md`, `testing.md`, `worktrees.md`, `gates.md`, `database.md`, `public-surface.md`, `qa.md` and `navigation.md`. Never write `reviewers/`; the user writes those by hand. Write `README.md` last, after every topic file exists, with its `## Last smoke test` line set to `pending: init has not finished its smoke tests`. `README.md` must exist before Step 4, because `flow:ticket-fetcher` resolves the profile through it. Flows read that line and stop before an integration that is pending or FAIL, so a profile whose smoke tests have not passed never looks ready. Step 4 replaces the line with the results.

### Optional files the user declined

Write only this (no other sections, no `## Gaps`), so a re-run knows the question was asked:

```markdown
---
status: none
---

<one line: the reason, e.g. "No database: the project stores nothing server-side (asked 2026-11-04).">
```

### Copying and tailoring a recipe

For `tracker.md`, `forge.md` (with its bot reviewer) and `docs-pattern.md`:

1. Read the chosen recipe from `${CLAUDE_PLUGIN_ROOT}/recipes/<kind>/<name>.md`.
2. Below the template's `<!-- recipe body: … -->` marker, copy every section from the recipe's first `## ` heading to its end. Keep every heading exactly; flows address sections by heading. Carry the recipe's opening rules (for example "Run a section exactly as written") into the file's intro paragraph, and drop its "Copied into … by `/flow:init`" sentence.
3. Fill every project-level placeholder: a value that is the same for every ticket or PR (`<owner>`, `<repo>`, `<server>`, `<team>`, `<team-key>`, `<default-branch>`, `<merge-style>`, state and label names, directories). In `forge.md`, set `file-url` in `## Project values` from the file URL form the forge recipe states, with its project-level parts filled. Record each value under `## Project values`. One that nothing settled becomes `<UNSET: <key> — ask the user>` in the body and in `## Project values`, and a bullet in `## Gaps`. Leave call-time placeholders as written (`<number>`, `<title>`, `<pr-number>`, `<body-file>`, `<head-branch>`, `<change>`, `<slug>`).
4. In `forge.md`, `## Request bot review` points at the `## Request` section copied below it. With `bot-reviewer: none`, keep the forge's skip sentence and omit the bot-reviewer marker and sections.
5. In `docs-pattern.md`, where a recipe points at the proposal template in `recipes/docs-patterns/none.md`, copy that fenced template into a `## Proposal template` section and point at it. Keep only the `## Project values` keys the chosen pattern uses; the template's comment lists each key's patterns, allowed values and default.

### MCP trackers: check against the live tool schema

When the tracker recipe's operations are MCP tool calls (Linear, for example), do this before writing `tracker.md`:

1. Set `<server>` to the connected server's name as this session shows it.
2. For every `mcp__<server>__<tool>` the tailored recipe calls, confirm the tool is in this session's tool list and read its live tool schema: parameter names, types, required fields. If the session lists MCP tools as deferred, load their schemas first (for example with ToolSearch `select:<tool names>`).
3. For each parameter the recipe passes:
   - present under the same name: keep it and remove its *unverified* mark;
   - present under another name (`issue_id` for `issueId`, `stateId` for `state`): correct it everywhere in `tracker.md`, remove the mark, and note the correction;
   - absent with no counterpart: keep the mark. The operation's own stop-and-ask rule applies at run time.
4. A tool missing from the session: if the session has a tool on the same server that plainly does the same job under another name, correct the name everywhere and note it; otherwise keep the mark.
5. Output shapes can only be confirmed by a real result: after the Step 4 smoke tests, remove the *unverified* mark from each output shape a result showed.
6. Rewrite the recipe's `## Verified against` list: add a line "live tool schema, `<date>`, server `<server>`" naming what was confirmed, what was corrected, and what is still unverified.
7. Tell the user each correction (`save_issue.state: recipe said state, live schema has stateId`) and each name still unverified, and what a flow will do when it reaches one (stop and ask).

## Step 4: Smoke test

Run after the files are written. The user may skip any test. Report each result as PASS, FAIL (with the error verbatim) or SKIPPED (with who skipped it). A failure is reported, never papered over, and init does not call the profile done while any integration fails. When the tests finish, replace the pending line under `## Last smoke test` in `<profile>/README.md` with the date and each result.

### Tracker

1. Run the `## Smoke test` section of `<profile>/tracker.md` in this session.
2. Ask the user for one real ticket ID to fetch, or offer to pick the newest open ticket with a read-only list call.
3. Dispatch the fetcher:

   ```text
   subagent_type: flow:ticket-fetcher
   prompt: profile: <abs path of <profile>>
           ticket: <id>
   ```

   Show the user the brief it returns.
4. If the agent cannot reach the tracker (tool not found, server not in its tool list, an auth error that the main session did not get) but step 1 passed, run the `## Fetch` section of `<profile>/tracker.md` yourself for the same ticket. If that works, set `delegation: inline` in the frontmatter of `<profile>/tracker.md` and tell the user: "plugin agents cannot reach <tracker>; flows will run ticket operations inline in the main session." If the agent failed for another reason (wrong ID, a recipe error), do not switch to inline: report the failure.
5. If step 1 failed too, leave `delegation: agents`, report the error, and name the fix (run `/mcp` and re-authenticate, `gh auth login`, restart the session so a new MCP server's tools load).

Re-runs test delegation afresh, and may set it back to `agents`.

### Forge

Run the `## Smoke test` section of `<profile>/forge.md`. A bot reviewer is not smoke-tested, because requesting a review is a write. Say so.

### Verification

1. Show the numbered list of commands from `<profile>/verification.md`, each with its slow mark, and ask which to skip (slow ones especially). Run nothing before the user answers.
2. Run `git status --porcelain` in the main worktree and keep the output.
3. Run each remaining command once, from the main worktree root, in its own Bash call with `; echo "exit=$?"` appended, and a timeout that fits the command. Show the command before running it. Never run a command that rewrites tracked files (a formatter in write mode, `--fix`, codegen, an install that rewrites the lockfile). Show it, propose its check-only or frozen form, and once the user agrees, write that replacement into `<profile>/verification.md` and run it. If the user has no replacement, write `<UNSET: <step> command — ask the user>` and a `## Gaps` bullet in its place.
4. Run `git status --porcelain` again. If tracked files changed, report which ones; do not revert them.
5. Write the date and each exit code, or "skipped by user", under `## Last smoke test` in `<profile>/verification.md`.

### The rest

- Worktree hooks named in `<profile>/worktrees.md` exist and are executable (`test -x`). Do not run them.
- Every path named in `database.md`, `navigation.md`, `testing.md` and `public-surface.md` exists.
- QA: init does not boot the stack. Check that the boot command's executable is on PATH. (The shared services were asked in Step 2.)

## Step 5: Re-run mode

When `<profile>/README.md` already exists:

1. Read `plugin-version` from its frontmatter and compare it with the current plugin version. List the templates in `${CLAUDE_PLUGIN_ROOT}/skills/init/templates/` with no file in `<profile>` (topics the newer plugin adds), and the template keys and sections missing from existing files. Tell the user these first.
2. Run Step 1 detection afresh.
3. Before applying any changed topic, set the line under `## Last smoke test` in `<profile>/README.md` to `pending: init has not finished its smoke tests`. Step 4 replaces it with the results, so an interrupted re-run never leaves the profile looking ready.
4. Go through the topics in Step 2 order. For each, build the proposed file under the ownership rule (Step 0): each init-owned part is rebuilt from fresh detection and the current template, and each recipe body from a fresh tailoring of the current plugin recipe with the file's current `## Project values`. Template sections and keys the file lacks are added, and `<UNSET:` entries the user can settle now are asked. Every user-owned line stays verbatim. For every topic whose proposed file differs from the existing one, run this and show its output before asking. Show it even when the user has said to apply changes without asking; a prose summary of the change does not replace it:

   ```bash
   diff -u "<profile>/<file>.md" - <<'PROPOSED'
   <proposed content>
   PROPOSED
   ```

   Then ask: apply, keep the existing file, or change something. A topic with no diff gets one line ("tracker.md: unchanged") and no question.
5. When an existing init-owned part differs from its rebuilt version, it may be a hand edit: show both and default to the existing one. A recipe body counts as changed only when it differs from the fresh tailoring, never merely because it differs from the raw recipe.
6. A `status: none` file is not asked again unless detection now finds the capability (a migrations folder appeared, say); then ask.
7. Never delete a profile file or anything under `reviewers/` unless the user asks for that specific removal.
8. Set `plugin-version` and `updated` in `README.md` to the current values.
9. Run Step 4 again; the user can skip any test.

## Hand-off

```text
Profile:      <abs path of <profile>>  (plugin <version>)
Files:        <file: present | none>, one per file
Smoke tests:  tracker <PASS|FAIL|SKIPPED>, ticket fetch <PASS via agents | PASS inline | FAIL | SKIPPED>,
              forge <PASS|FAIL|SKIPPED>, verification <step: exit code | skipped by user>, …
Delegation:   <agents | inline, and why>
Corrections:  <each live tool schema correction, or none>
Unverified:   <each tool or parameter still marked, or none>
Gaps:         <facts nobody settled, or none>
Outside the profile (not changed): <suggestions for CLAUDE.md, CI, hooks, or none>
```

End by saying whether `.claude/workflow/` is tracked by git and that committing it or adding it to `.gitignore` is the user's choice. Flows read it from the main worktree either way.
