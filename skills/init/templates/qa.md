---
status: present
driver: browser
---

<!-- init: QA is browser-only: a browser automation MCP drives the app. A project with no web UI gets only the frontmatter with `status: none` and one line giving the reason. -->

# QA stack

How to boot the app locally, reach it in a browser, sign in, and tear it down.

## Boot
<!-- init-owned -->

boot: `<command>`
ready-check: `<command or URL that answers once the stack is up>`
modes: <boot variants and when to use each, or "one mode">

## URLs
<!-- init-owned -->

- app: <http://localhost:<port>>
- <other service>: <url>

## Logins and seed data
<!-- init-owned -->

<!-- init: Never write a password, token or key here. Name the env var or .env key that holds it. -->

- <role>: user from `<ENV_VAR>`, password from `<ENV_VAR>`
- seed: `<command>`, or none

## Shared services
<!-- init-owned -->

<!-- init: Services other worktrees or sessions use (for example a shared database or container group), and the commands that must never run because they would stop or reset them. Write "none" when nothing is shared. -->

- <service>: <why others depend on it>; never run `<command that would stop or reset it>`
- <UNSET: shared-services — ask the user>

## Teardown
<!-- init-owned -->

teardown: `<command>`

## Known noise
<!-- init-owned -->

<!-- init: Console errors or warnings that are expected locally and are not findings. Write "none" when there are none. -->

- <message pattern>: <why it is expected>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
