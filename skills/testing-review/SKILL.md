---
name: testing-review
description: Use when reviewing the tests of a change, or the test strategy of a spec or plan, for coverage that can actually fail - happy path, failure path, edge, boundary, negative input, time dependence, deletion and lifecycle states, and seams where mocks hide the bug. Returns findings with file:line. Runs as the fan-out testing pass.
---

# testing-review: do the tests see the bug?

Reviews tests against the project's testing conventions and returns ranked findings with `file:line`. It is written to be followed by a general-purpose agent running the fan-out testing pass: follow the steps in order, read whole files, and never edit anything.

## Inputs

- `worktree:` absolute path of the worktree under review.
- `profile:` absolute path of the project profile directory. If absent, resolve it in Step 0.
- the diff base: the ref to diff against (the `default-branch` value in `<profile>/forge.md` `## Project values` unless the caller gives one).
- or, for a design document, `doc:` the absolute path of a spec or plan whose test strategy is reviewed before any code exists.

## Step 0: Resolve the profile

**When you were given `profile:`** (the fan-out testing pass, `flow:design-review`, or another caller passed it): use it as `<profile>`, skip the `profile-path.sh` call and the smoke-test question, because the caller already ran both. Every other rule in this step still applies. Otherwise run all of it:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/profile-path.sh"
```

On exit 3, stop and offer `/flow:init`. Never guess a project fact. Any other non-zero exit (not a git repository, a broken worktree list): stop and report the script's stderr verbatim. Exit 0 prints the absolute profile path; call it `<profile>`. Then read `<profile>/README.md` (glossary and reading rules). If its `## Last smoke test` is pending or FAIL, say so and ask whether to continue (a fan-out caller that cannot be asked records it as a finding and continues).

Read `<profile>/testing.md` in full. Every runner, harness, category, mock rule and fixture helper named below is "per `<profile>/testing.md`": use the file's values, never your own assumption. Any line you need that contains `<UNSET:` is a stop-and-ask: report "standard incomplete: <the UNSET line>" and review against what is settled. Never fill it. If `<profile>/testing.md` has `status: none`, say the testing step is skipped and stop.

Also read the project rules that `<profile>/testing.md` `## Project rules` points at, when they apply to the files under review.

## Step 1: Scope

Compute the diff: `git diff <diff base>...HEAD --stat` in `worktree`, then read the full diff and the whole of every changed non-generated source file and every test file that covers it. Never judge from hunks. For a `doc:` review, read the whole document and the source files it names.

## Step 2: Required coverage per unit

Every changed unit needs tests in each of these categories, scoped to that unit ("what could go wrong with this specific function?"), not applied as a generic list:

1. **Happy path** - valid inputs, the primary use case and its important variations.
2. **Failure path** - the error branches: each distinguishable error that can arrive, unauthorized access, non-existent entities, violated business rules (duplicates, invalid state transitions), a dependency that fails.
3. **Edge** - empty collections and strings, single-item versus multi-item, optional fields omitted versus explicitly null, unicode and special characters.
4. **Boundary** - minimum and maximum values, exactly-at-limit values, the instant a window or limit flips.
5. **Negative input** - malformed or hostile input at every parse boundary; each optional/nullable modifier is its own branch (absent, undefined and null are three inputs).
6. **Time dependence** - anything with a lifetime (cache expiry, debounce, expiry window, schedule). Tests cover reuse before expiry, refresh after, the exact boundary instant, and use the project's fake-time mechanism per `<profile>/testing.md`, never real sleeps. Do not widen a production signature to inject a clock; extract the decision as a pure function over plain numbers and test it directly.
7. **Deletion and lifecycle states** - wherever the code touches deletion or status: soft-deleted or archived rows must not appear in lists, aggregates or reads by id, must not be mutated by updates, and cascades must leave no half-applied state; every state that can be entered has a tested exit, including the one released from outside.
8. **Blind spots** - order dependence, partial updates clobbering unrelated fields, event or message payloads matching their declared schema, idempotency where claimed, cleanup on both success and error paths, accumulation and off-by-one bugs.

### Branch discipline

Before judging coverage, list every branch-producing construct in the diff and map each to a named test: `if`/`else`, ternaries and `switch` including the implicit default; short-circuit operators; optional parameters and default values (the callee branches on presence, the call site shows nothing); `catch`; schema optional/nullable modifiers; early returns and guard clauses; effect dependency guards and cleanup functions. Then look for these failure modes:

- **Shadowed branch** - an earlier condition subsumes a later one, which can never run.
- **Collapsed branch** - one handler where the cases need discriminating (an error handler treating every rejection alike).
- **Missing case in a dispatch** - a `switch` over an external vocabulary needs a test that an unhandled value is observably ignored (logged, counted), not silently dropped; over a domain union, an exhaustive-by-construction fixture so a new member is a compile error.
- **Branch unreachable in the deployment that runs it** - a config-gated branch whose config is never set in the deployed unit; test-process branch coverage says nothing about it, so it needs a guard over the committed config per `<profile>/testing.md`.
- **Asymmetric branch** - two outcomes deliberately treated differently (evict on failure, cache forever on success); the pair of tests must be read together as "is the difference intended".
- **Implicit branch from optionality** - an optional parameter omitted at one call site while adjacent calls pass it.

### A test file's existence is not coverage

Ask which constructs in the module the tests actually reach. Coverage skews toward easy synchronous assertions and away from async effects, event listeners, cleanup paths and anything needing more than one interaction. A tested file whose hardest part is untested is the most common real gap. Where state has more than one writer, or an async result can be superseded, the test must drive at least two interactions, resolve the superseded settlement after the newer one started, and assert the stale one changed nothing. Every exported function gets direct tests, not only indirect coverage through callers.

## Step 3: Coverage that cannot see the bug

Full per-file coverage still misses bugs at mocked seams. For every changed test, answer these five questions. A "yes" is a finding.

1. **Is a boundary between two separately-built halves mocked on both sides?** A writer and a reader built separately each get real coverage of themselves and the joint gets none; the reader's test asserts a mock returns the literal it was told to return. Needed: one joint round-trip test through the real writer, the real store and the real reader, validated against the strict boundary schema, table-driven over every state the writer can produce including absence (no row at all).
2. **Does a fake external service bound the coverage?** A fake's implemented surface is the ceiling on what end-to-end tests can tell you; an unimplemented route proves it is unimplemented, not that paths through it are correct. The change must say which paths the fake leaves untested and cover them another way.
3. **Can this check ever report a problem?** Freshness checks, drift guards, fail-closed gates and reconcilers fail by being permanently reassuring (a check that can only report healthy). Needed: a test proving the check can go red, comparing identities (hashes, sets) not counts, with the verdict a pure function so both branches are unit-testable. Deployed-config branches need a guard over the committed config for every environment block, since a hand-built env object only tests the branch you wrote. A guard whose failure branch has no fixture never runs on a clean tree: demand a fixture or mutation that makes it fail.
4. **Does a shared factory leave the field under test `undefined`?** A factory field left undefined turns every downstream assertion on it into a tautology, and factories get copied. Test dependency factories must populate every field production threads through with a realistic non-undefined value. Also: never put `undefined` in an expected object, since it matches an absent key.
5. **Is the mocked value the same shape the real producer emits?** A mock's return shape must be derived from or validated against the producer's schema; a hand-written literal that drifted makes the consumer's suite green against a shape that cannot occur. Also flag assertions of a mock against itself, and tests that pass because the call errors rather than succeeds. For each test, ask: would it fail if the change were reverted? If not, it does not cover the change.

## Step 4: Anti-patterns

Flag these per `<profile>/testing.md`: tests that depend on ordering or share a module-level stub; mocking what `<profile>/testing.md` `## Mock vs real` says must be real; testing implementation details instead of observable behaviour; overly permissive matchers where shape matters; "nothing happened" assertions made with real sleeps instead of advancing fake time past the window; mocks checked only for "was called" and not for the right arguments; a mutation-style check that changes more than one property or was never watched to fail; exported helpers covered only indirectly.

Consumer, handler and orchestrator code: assert it calls the right collaborator with the right arguments, logs at start and end where the project requires it, throws on unrecoverable failure so retry happens, and returns without throwing on idempotent no-ops. Event publishing: published only after the write succeeded, a failed publish logged with the subject's id without changing the result, payload parsed against its declared schema.

Design for testability, when reviewing a plan or new code: pure functions apart from I/O, injected dependencies, no hidden module-level state, a function needing five or more mock setups is doing too much, structured errors asserted by code not by substring.

## Output

Return text, ranked blocker / major / minor, at most ten findings unless the caller asks for more. Each finding:

```text
### <n>. <title> (blocker | major | minor)
file:line - <the test or the untested construct>
Why: <which category or "cannot see the bug" question it fails>
Add: <the test to add, and which harness per <profile>/testing.md>
```

For a `doc:` review, use section or task number in place of `file:line`. If you find nothing, say so and list what you checked. Never edit files; reviewer verdicts are advisory.
