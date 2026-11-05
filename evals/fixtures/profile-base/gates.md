---
status: present
---

# Gates

Actions a flow never takes on its own. It stops, says what it is about to do, and waits for the user's explicit yes, even mid-flow and even when an earlier step was approved.

## Project values

merge-without-human-review: no

## Always ask first
<!-- init-owned -->

- Merging a pull request (unless merge-without-human-review is yes).
- Running a migration against any shared or deployed database.
- Production operations: deploys, data fixes, secret or key rotation.
- Adding, removing or upgrading a dependency.
- Force-pushing, rewriting published history, or deleting a remote branch.

## Never
<!-- init-owned -->

- none

## Gaps
<!-- init-owned -->

- none
