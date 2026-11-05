---
status: present
---

# Testing conventions

The project-specific half of the testing standard: the generic review structure lives in the plugin, and this file supplies the runner, categories and mock rules it applies.

## Runner
<!-- init-owned -->

runner: <name and version>
run-all: `<command>`
run-one: `<command with a <file> placeholder>`
config: `<path>`

## Categories
<!-- init-owned -->

<!-- init: One row per test category the project uses. -->

| Category | Where | File naming | Mocked | Real |
|---|---|---|---|---|
| unit | <path> | <pattern> | <what> | <what> |
| integration | <path> | <pattern> | <what> | <what> |
| end-to-end | <path> | <pattern> | <what> | <what> |

## Mock vs real
<!-- init-owned -->

<!-- init: What is always real, what is always mocked, and which mocks are forbidden. -->

<rules>

## Fixtures and factories
<!-- init-owned -->

<!-- init: Where shared test data lives and which helpers build it. -->

<location and helper names>

## End-to-end harness
<!-- init-owned -->

<!-- init: Tool, how it boots, where specs live. Write "none" when there is no harness. -->

<harness>

## Coverage expectations
<!-- init-owned -->

<!-- init: Thresholds if CI enforces any, and which categories a change is expected to add tests in. -->

<expectations>

## Project rules
<!-- init-owned -->

<!-- init: Pointers to the project's existing testing rules (rules files, contributing guide). Point, do not copy. -->

- `<path>`: <what it covers>

## Gaps
<!-- init-owned -->

<!-- init: One bullet per `<UNSET: …>` left in this file: the key, and why neither detection nor the user settled it. Write "none" when every fact is settled. -->

- <key>: <why it is open>, or none
