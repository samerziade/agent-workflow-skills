---
status: present
---

# Testing conventions

The project-specific half of the testing standard: the generic review structure lives in the plugin, and this file supplies the runner, categories and mock rules it applies.

## Runner
<!-- init-owned -->

runner: node:test (built into Node.js 20)
run-all: `npm test`
run-one: `node --test <file>`
config: `package.json` (`scripts.test`)

## Categories
<!-- init-owned -->

| Category | Where | File naming | Mocked | Real |
|---|---|---|---|---|
| unit | `test/` | `*.test.js` | nothing | the module under test |

## Mock vs real
<!-- init-owned -->

Everything is real: the CLI has no I/O beyond stdout. Do not mock `console` to test output; test the pure function and run the binary for the CLI surface.

## Fixtures and factories
<!-- init-owned -->

none

## End-to-end harness
<!-- init-owned -->

none

## Coverage expectations
<!-- init-owned -->

No enforced threshold. Every change adds unit tests in `test/`.

## Project rules
<!-- init-owned -->

- `README.md`: how to run the tests

## Gaps
<!-- init-owned -->

- none
