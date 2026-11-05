---
status: present
---

<!-- init: When the project exposes no network surface (a library, a CLI, an offline tool), write only the frontmatter with `status: none` and one line giving the reason. -->

# Public surface

The abuse reviewer's standard: what a caller without a session, or with one ordinary account, can reach and what it costs.

## Route declarations
<!-- init-owned -->

<!-- init: Where public and authenticated routes, handlers or procedures are declared, and the registry or convention that marks a route as unauthenticated. -->

<locations>

## Auth model
<!-- init-owned -->

<!-- init: Session or token type, how a handler learns the caller, roles and tenancy boundaries. -->

<model>

## Rate limits
<!-- init-owned -->

<!-- init: Where limits are declared, the default, and which routes must carry one. -->

<conventions>

## Cost-bearing calls
<!-- init-owned -->

<!-- init: Every call that costs money or quota per request: email, SMS, payments, storage, third-party AI or search APIs. -->

| Call | Where | Guard |
|---|---|---|
| <provider and operation> | <path> | <rate limit, quota, auth> |

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
