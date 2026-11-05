---
status: present
---

# Gates

Actions a flow never takes on its own. It stops, says what it is about to do, and waits for the user's explicit yes, even mid-flow and even when an earlier step was approved.

## Project values

merge-without-human-review: <no or yes>

<!-- init: Default no. yes means the user authorises merging a PR whose CI is green and whose review threads are resolved without asking again. Branch protection that requires a human approval forces no. -->

## Always ask first
<!-- init-owned -->

- Merging a pull request (unless merge-without-human-review is yes).
- Running a migration against any shared or deployed database.
- Production operations: deploys, data fixes, secret or key rotation.
- Adding, removing or upgrading a dependency.
- Force-pushing, rewriting published history, or deleting a remote branch.
- <project-specific action>

## Never
<!-- init-owned -->

<!-- init: Actions the project forbids outright. Write "none" when there are none. -->

- <action>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
