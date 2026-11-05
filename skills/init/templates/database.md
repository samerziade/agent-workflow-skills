---
status: present
---

<!-- init: When the project has no database, write only the frontmatter with `status: none` and one line giving the reason, so re-runs do not ask again. -->

# Database

The database reviewer's standard. It runs when a proposal touches the database or a diff matches the detection rule below.

## Project values

engine: <e.g. PostgreSQL 16, SQLite, MySQL 8>
orm: <name, or none for raw SQL>
schema-location: <path>
migrations-dir: <path>
migration-generate: `<command>`
migration-apply: `<command>` (a gate: see gates.md)

## Schema conventions
<!-- init-owned -->

<!-- init: Naming, primary keys, timestamps, soft deletes, enum handling. Point at an existing conventions file instead when one exists. -->

<conventions>

## Migrations
<!-- init-owned -->

<!-- init: How a migration is written and reviewed: generated or hand-written, reversibility, backfills, lock-taking DDL. -->

<rules>

## Detection rule
<!-- init-owned -->

<!-- init: Paths and content patterns that mean "this diff touches the database". A diff matching any line here gets the database review. -->

- paths: `<glob>`, `<glob>`
- content: `<regex>`, `<regex>`

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
