---
status: present
kind: <forge recipe name, e.g. github>
bot-reviewer: <bot-reviewer recipe name, e.g. copilot, or none>
---

# Forge: <kind>

Tailored by `/flow:init` from the plugin recipe `forges/<kind>.md` and, when a bot reviewer is named, `bot-reviewers/<bot-reviewer>.md`. Flows run "the `## <Op>` section of this file" exactly as written. If a step fails, stop and report its error; never retry or improvise.

## Project values

<!-- init: One `key: value` per line. -->

host: <e.g. github.com>
cli: <e.g. gh>
owner: <owner>
repo: <repository name>
default-branch: <branch>
file-url: <the forge recipe's file URL form, project parts filled, e.g. https://github.com/<owner>/<repo>/blob/<branch>/<path>>
merge-style: <squash, merge or rebase>
branch-naming: <e.g. <type>/issue-<number>-<slug>, as produced by flow:worktree-setup>
commit-style: <e.g. conventional commits "type(scope): subject", or free-form imperative>
commit-trailers: <trailer lines every commit carries, or none>
signing: <required, optional or none>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none

<!-- init: Below the marker comes the forge recipe body: every section from its first `## ` heading to its end, headings unchanged, project-level placeholders filled. In `## Request bot review`, point at `## Request` below instead of the plugin's bot-reviewers folder. Keep the marker line. -->

<!-- recipe body: forges/<kind>.md -->

<!-- init: Only when bot-reviewer is not none: the bot-reviewer recipe body (its `## Identity`, `## Request` and `## Settled when` sections) below this marker. When it is none, omit the marker and the sections. -->

<!-- recipe body: bot-reviewers/<bot-reviewer>.md -->
