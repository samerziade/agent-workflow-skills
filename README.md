# flow

Samer's personal Claude Code plugin for the ticket-to-merge workflow: fetch a ticket, work in
a worktree, write a proposal behind an approval gate, implement, open a PR, run an unbiased
review panel, resolve comments, merge and clean up. Every project-specific fact (tracker, code
host, test commands, conventions) lives in a per-repo profile, so the skills stay generic.
Private; not for the plugin directory.

Requires the `superpowers` plugin (declared as a dependency in `plugin.json`).

## Install

This machine (local clone):

```sh
claude plugin marketplace add /Users/samer/github/samerziade/agent-workflow-skills
claude plugin install flow@agent-workflow-skills
```

Other machines (needs GitHub credentials that can read the private repo; cloning and adding
the local path also works):

```sh
claude plugin marketplace add samerziade/agent-workflow-skills
claude plugin install flow@agent-workflow-skills
```

## Update

```sh
claude plugin marketplace update agent-workflow-skills
claude plugin update flow@agent-workflow-skills
```

## Development

Load a working copy for a single session:

```sh
claude --plugin-dir <path to worktree>
```

## Getting started in a repo: `/flow:init`

Run `/flow:init` once per repository. It detects the tracker, code host, docs pattern,
verification commands and optional capabilities, copies the matching recipes into the repo, and
writes the project profile to `.claude/workflow/`. Re-running it refreshes the profile and
preserves hand edits. Whether to commit or ignore the profile is decided per repo.

The profile is always read from the main worktree, never from a feature worktree. A flow with
no profile stops and offers `/flow:init`; it never guesses a project fact. A capability whose
profile file is absent (or marked `status: none`) is skipped, and the hand-off names the
skipped step.

### Profile files (`.claude/workflow/`)

| File | Always? | Contents |
|---|---|---|
| `README.md` | yes | index of present files; plugin version init ran against; glossary of project terms; where the project's conventions live |
| `tracker.md` | yes | tracker kind; exact operations (fetch, create, comment, transition, link parent, link blocked-by, update body, search); ID format; types/labels; epic structure; PR wording that closes a ticket |
| `forge.md` | yes | code host + CLI; default branch; merge style; find PR; open PR; bot review; review threads; CI status/rerun; branch naming; commit style; signing; `file-url` (the code host's file-link form); bot reviewer kind or `none` |
| `docs-pattern.md` | yes | `openspec` / `adr` / `design-doc` / `none`; where proposals go and how they are archived; where behaviour-of-record docs live |
| `verification.md` | yes | the local gate: install/lint/format/typecheck/test/build commands, prerequisites, how to capture exit codes |
| `testing.md` | yes | runner; test categories; mock vs real; fixtures; e2e harness; coverage expectations |
| `worktrees.md` | yes | layout (default sibling `<repo>-worktrees/<name>`); whether `post-create.sh` / `pre-remove.sh` hooks exist |
| `gates.md` | yes | actions that always need the user (merge, migrations, production ops, dependency adds); whether merge without human review is authorized |
| `database.md` | if present | engine, ORM, migration location and command, schema conventions, detection rule for "this diff touches the DB" |
| `public-surface.md` | if present | public/authenticated routes, auth model, rate limits, cost-bearing calls |
| `qa.md` | if present | how to boot the stack, URLs, logins/seed data, shared services (never stop or reset them), teardown, known noise |
| `navigation.md` | if present | graph path(s) and when to use them; otherwise flows use grep |
| `reviewers/*.md` | optional | extra project reviewers; each declares when it runs and its prompt (shape below) |

### Project reviewers (`.claude/workflow/reviewers/*.md`)

Written by hand; init never writes them. `/flow:implement-issue` (at proposal time) and
`/flow:review-fanout` (at PR time) read each file whole and dispatch it alongside their panel:

- a `runs when:` line: `always`, `proposal time`, `PR time`, or a condition the flow checks
  against the proposal or the diff. A file with no `runs when` line is skipped, and the
  hand-off says so;
- an optional `agent:` line naming the `subagent_type` (default `general-purpose`);
- an optional `model:` line (default `sonnet`);
- the rest of the file is the reviewer's prompt. The flow appends the worktree, the diff base
  or the proposal artifact, `profile:` and the unbiased suffix; it never adds the author's
  rationale.

```markdown
# Translations reviewer

runs when: the diff or proposal touches user-visible text
agent: general-purpose
model: sonnet

Check that every new or changed user-visible string goes through the project's translation
helper and has an entry in each locale file. Report each miss with file:line.
```

## Components

### Skills (`/flow:<name>`)

| Skill | What it does |
|---|---|
| `flow:init` | Detects the project and writes or refreshes the profile in `.claude/workflow/` |
| `flow:implement-issue` | Ticket to PR end to end: fetch, worktree, proposal with approval gate, implement, gate, push, open PR |
| `flow:review-fanout` | Post-PR review pass: dispatches the unbiased reviewer panel over the diff |
| `flow:resolve-pr-comments` | Addresses unresolved review threads, bot comments included |
| `flow:merge-cleanup` | Confirms CI green, merges if the gates allow, tears down the worktree |
| `flow:create-ticket` | Files a single well-structured ticket in the tracker |
| `flow:create-epic` | Turns a superpowers spec and plan into an epic with child tickets |
| `flow:proposal-audits` | Gap, lifecycle and wiring, deferral and consolidation audits on a proposal |
| `flow:pattern-consolidation-audit` | Detects when a change creates the Nth uncentralized copy of a pattern |
| `flow:design-review` | Reviewer panel for a spec or plan before hand-over |
| `flow:testing-review` | Reviews tests or test strategy for coverage that can actually fail |
| `flow:qa` | Browser QA of a PR's feature against the local stack (needs `qa.md`) |

### Agents (`subagent_type: flow:<name>`)

| Agent | What it does |
|---|---|
| `flow:ticket-fetcher` | Fetches a ticket (and parent epic) into a structured brief |
| `flow:ticket-updater` | One ticket update: a transition or a link comment. Ships for callers; no flow dispatches it in v1 |
| `flow:ticket-batch-creator` | Mechanically creates an epic and its children, with links |
| `flow:pr-creator` | Opens a ready-for-review PR from a pre-drafted title and body |
| `flow:bot-review-waiter` | Waits until the bot review is settled (summary posted and quiet for 90 s) |
| `flow:worktree-setup` | Creates a sibling worktree off the remote default branch |
| `flow:worktree-teardown` | Removes a merged worktree and its branch |
| `flow:proposal-reviewer` | Reviews a proposal artifact against the real code |
| `flow:blast-radius-reviewer` | Finds consumers and twins affected outside the change's own edits |
| `flow:database-reviewer` | Reviews schema, migrations, indexes and queries (needs `database.md`) |
| `flow:abuse-reviewer` | Reviews the public surface for abuse and cost amplification (needs `public-surface.md`) |

### Recipes (`recipes/<kind>/<name>.md`)

`/flow:init` copies the matching recipe into the profile; flows then run its sections as written.

| Kind | Recipes |
|---|---|
| `trackers` | `github`, `linear` |
| `forges` | `github` |
| `bot-reviewers` | `copilot` |
| `docs-patterns` | `openspec`, `adr`, `design-doc`, `none` |

## Adding a tracker or forge = one recipe

Add a Markdown file under `recipes/trackers/` or `recipes/forges/`. No skill or agent changes.
`scripts/check-recipes.sh` requires these exact `## ` headings:

- trackers: `Detect`, `Fetch`, `Create`, `Comment`, `Transition`, `Link parent`, `Link blocked-by`, `Update body`, `Close keyword`, `Search`, `Smoke test`
- forges: `Detect`, `Find PR`, `Open PR`, `Request bot review`, `List review threads`, `Resolve review thread`, `CI status`, `CI rerun`, `Merge`, `Smoke test`
- bot-reviewers: `Identity`, `Request`, `Settled when`
- docs-patterns: `Proposal artifact`, `Behaviour docs`, `Follow-up marker location`, `After merge`

## Tests and evals

```sh
bash scripts/test-all.sh
```

Runs `tests/*.test.sh`, `scripts/check-*.sh` (contracts, namespacing, profile references,
recipe headings) and `claude plugin validate --strict` on the plugin and on
`.claude-plugin/marketplace.json`. CI runs exactly this on push and PR to `main`
(`.github/workflows/ci.yml`, Claude Code CLI pinned to 2.1.318). It needs no secrets.
Never validate with `--profile directory`.

Evals need a model, so they are never run in CI. Run them locally:

```sh
evals/run-local.sh --runs 1 --ablation none --no-publish --max-cost-usd 15 \
  --trust-plugin --scaffold --allow-tools Bash Read Glob Grep Write Edit
```

The script header explains the three workarounds it applies on this machine.

## Relationship to the global `~/.claude` setup

The worktree agents and scripts here are copies. The global `~/.claude` worktree agents,
`worktree-*.sh` scripts and `CLAUDE.md` stay authoritative until Samer retires them after v1;
retiring them is his step, not part of this repo. The plugin's components are always addressed
by their namespaced form (`flow:<name>`) so they never collide with the global ones.
