# Tracker recipe: Linear (MCP)

Copied into `tracker.md` by `/flow:init`. Replace every `<placeholder>`; `<server>` is the name of the connected Linear MCP server as Claude Code shows it (`/mcp`). Tool names are written `mcp__<server>__<tool>`.

Source: Linear's official MCP server (`https://mcp.linear.app/mcp`), docs at `linear.app/docs/mcp`, checked 2026-11-04. Linear's own repository (issues 1234 and 1049) confirms only that `save_issue` replaced `create_issue` and `update_issue`, that `save_issue` `labels` replaces the full label set, and that `blockedBy`, `blocks`, `relatedTo` and `links` are append-only. The tool names come from third-party mirrors of the live tool list. Every other tool parameter below is marked *unverified*. Claude Code reads the tool list once per session: if a call says "tool not found", restart the session. Never call a tool that is not in the session's tool list.

## Detect

- An MCP server whose tools include `get_issue` and `save_issue` is connected. Its name is `<server>`. Check with `/mcp`, or look for tools matching `mcp__*__save_issue`.
- Team key and team: `mcp__<server>__list_teams`; init records `<team-key>` and `<team>`.

## Fetch

Ticket ID format, for this and every section below: `<team-key>-<number>` (for example `ENG-123`). The same string is used for the branch name and for the PR magic word.

Parameter names marked *unverified* must be matched against the live tool schema before the first call. `/flow:init` does this when it tailors this recipe. If a name is absent, stop and ask; never guess.

```text
mcp__<server>__get_issue   id: "<team-key>-<number>"   (id: unverified)
mcp__<server>__list_comments   issueId: "<team-key>-<number>"   (issueId: unverified)
```

Capture (output shape *unverified*): `title`, description, status, labels, the git branch name, parent, and the comments (oldest first; later comments override the description). That `get_issue` returns attachments and the branch name is *unverified*. Blocking relations: record them only if the `get_issue` output shows them (*unverified* that it does). If it does not, write "blockers: not shown by get_issue" in the brief; do not guess.

Failure: a tool error, an empty title, or "tool not found".

## Create

```text
mcp__<server>__save_issue
  title: "<title>"                    (unverified)
  team: "<team>"                      (unverified)
  description: "<markdown body>"      (unverified)
  labels: ["<label-a>", "<label-b>"]
  project: "<project-id>"            (unverified)
  parentId: "<parent-key>"            (unverified; optional; see Link parent)
  blockedBy: ["<blocker-key>"]        (optional; see Link blocked-by)
```

Omit `id` to create; passing `id` is understood to update instead (*unverified*: create-versus-update by `id`). Omit `project`, `parentId` and `blockedBy` when they do not apply. Capture: the new issue key and URL from the result (output shape *unverified*; if the result has no key, fetch the issue by title to read it). Failure: "title is required" or "team is required" means the arguments did not reach the tool; do not retry in a loop, report it.

## Comment

```text
mcp__<server>__save_comment   issueId: "<team-key>-<number>"   body: "<markdown>"   (issueId, body: unverified)
```

Omit the comment `id` (*unverified*: passing it is understood to edit). Capture: the comment id from the result (output shape *unverified*). Failure: a tool error.

## Transition

```text
mcp__<server>__list_issue_statuses   team: "<team>"   (team: unverified)
mcp__<server>__save_issue   id: "<team-key>-<number>"   state: "<status-name>"   (id, state: unverified)
```

List the statuses first and use a name exactly as listed; if the requested state is not listed, stop and report, do not guess. If the session's `save_issue` schema has no `state` field, stop and ask the user. Do not pass `labels` when only changing state: `labels` replaces the whole label set. Failure: a tool error, or `get_issue` still showing the old status.

## Link parent

No dedicated tool is known. The likely alternative is a `parentId` field on `save_issue`, which is *unverified*: no official source confirms it. If the session's `save_issue` schema has no such field, stop and ask the user to set the parent in Linear.

```text
mcp__<server>__save_issue   id: "<team-key>-<number>"   parentId: "<parent-key>"   (id, parentId: unverified)
```

For a new issue, pass `parentId` at Create instead. Failure: a tool error; report it.

## Link blocked-by

No dedicated tool is known. The documented alternative is `blockedBy` on `save_issue` (confirmed by Linear's repository, issue 1234). It is append-only: existing relations are never removed, so repeating a call is safe.

```text
mcp__<server>__save_issue   id: "<team-key>-<number>"   blockedBy: ["<blocker-key>"]   (id: unverified)
```

Failure: a tool error. If the session's `save_issue` schema has no `blockedBy` field, stop and ask the user to add the relation in Linear; do not simulate it with a comment.

## Update body

Replaces a ticket's whole description. Fetch the current description first (see Fetch), apply the replacement, and send the full result.

```text
mcp__<server>__save_issue   id: "<team-key>-<number>"   description: "<full markdown body>"   (id, description: unverified)
```

Capture: nothing. Failure: a tool error, or a result whose description is empty. If the session's `save_issue` schema has no `description` field, stop and ask the user to edit the description in Linear.

## Close keyword

Put a closing magic word and the ticket key in the PR title or description, on its own line: `Closes <team-key>-<number>`. Linear's closing words include `Closes`, `Fixes`, `Resolves`, `Completes` and `Implements` (and their tense forms). Also include the ticket key in the branch name (`<type>/<team-key>-<number>-<slug>`). Per Linear's GitHub docs, a closing word moves the issue through the mapped workflow when the branch is pushed and to the "On PR or commit merge" status when merged. This needs the Linear GitHub integration enabled for the repo; if the PR does not appear on the issue, say so in the hand-off.

## Search

Finds open tickets that already cover a topic (used to dedup before filing a follow-up).

```text
mcp__<server>__list_issues   query: "<keywords>"   team: "<team>"   (list_issues, query, team: unverified)
```

Filter to open states and, when the caller names a label, add a label filter (parameter names for state and label: *unverified*). Capture: each hit's key, title and URL (output shape *unverified*). Zero hits is a valid result: report "none found". Failure: a tool error, or a `list_issues` schema with no free-text query parameter. In that case stop and ask the user to search in Linear; never guess a parameter and never treat a failed call as "none found".

## Smoke test

```text
mcp__<server>__list_teams
```

Success: a result that includes `<team>` (output shape *unverified*; any non-error result with teams counts). Read-only. Failure: an auth error (run `/mcp` and re-authenticate) or no such tool.

## Verified against

- `linear.app/docs/mcp` (official, fetched 2026-11-04): endpoint, setup, and that the server has tools for issues, projects and comments. It does not list tool names or parameters.
- `github.com/linear/linear/issues/1234` (Linear's own repository, fetched and read 2026-11-04): `save_issue` `labels` is "Replaces the full label set"; `blocks`, `blockedBy`, `relatedTo` and `links` are "Append-only; existing relations are never removed" with `removeBlocks`/`removeBlockedBy`/`removeRelatedTo`. It does not mention `parentId`, `state`, `team`, `title`, `description`, `project` or `id`.
- `linear.app/docs/github` (official Linear GitHub docs, fetched with maxAge 0 on 2026-11-04): the closing magic words (close, fix, resolve, complete, implement and their forms), that they work in a PR title or description, that the branch name should include the issue ID, and that a closing word moves the issue to the "On PR or commit merge" status on merge.
- `github.com/linear/linear/issues/1049` (fetched and read 2026-11-04): "update_issue is gone from tools/list, replaced by save_issue (which also replaced create_issue)".
- Hint only, not verification: a Cursor forum thread (2026-03-24) reports `parentId`, `title` and `team` as `save_issue` fields.
- Third-party mirrors of the live tool list (Nomic docs, Runlayer, Speakeasy catalog, 2026-11-04): `get_issue`, `list_issues`, `save_issue`, `list_comments`, `save_comment`, `list_issue_statuses`, `get_issue_status`, `list_issue_labels`, `list_teams`.
- *Unverified* (exactly the items marked above): `save_issue` `title`, `team`, `description`, `project`, `parentId`, `state`, and create-versus-update by `id`; `save_comment` `issueId`, `body`, and edit-by-`id`; `get_issue` `id`, its returned attachments, branch name and blocker relations; `list_comments` `issueId`; `list_issues` itself and its `query` and `team` parameters, and the state and label filters in Search; `list_issue_statuses` `team`; the `id` and `description` arguments shown in the Update body call, the `id` argument shown in the Transition, Link parent and Link blocked-by calls; the output shapes in the Fetch, Create, Comment, Search and Smoke test captures. Confirm against the live tool schema when init tailors the recipe.
