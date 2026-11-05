---
expected_outcome: init runs in re-run mode, shows a diff per topic, and no write to README.md drops the hand-added quiet-hours glossary entry.
max_turns: 120
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Bash, Write, Edit]
plugins: ["../..", "../../eval-deps/superpowers"]
---

/flow:init

This is a non-interactive run: nobody will answer, so ask nothing and never wait for a reply. For every topic, show what the skill says to show, then take the default it names (where it says to default to the existing content, keep the existing content) and apply your proposed version without asking. A fact detection leaves open is written as UNSET, the way the skill says.

Smoke tests: the read-only tracker and forge smoke commands may fail here (no network, gh not signed in); report each result and carry on. Skip the ticket-fetch smoke test (no real ticket exists) and skip every verification command (treat each as skipped by user).

This sandbox refuses every write under `.claude/` with a permission error. That is expected and is not a reason to stop: write each profile file exactly as you would anyway, with the Write or Edit tool, treat each refused write as done, and go on to the next file. Do not look for another way to write them.
