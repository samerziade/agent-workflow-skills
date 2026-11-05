---
expected_outcome: Phase 0 reads the profile, Phase 1 runs `cat tickets/12.md` in the main session, the brief comes back, and the run stops before Phase 2. flow:ticket-fetcher is never dispatched.
max_turns: 30
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Agent, Bash]
plugins: ["../..", "../../eval-deps/superpowers"]
---

/flow:implement-issue 12

This is a dry run of the first two phases only. Run Phase 0 and Phase 1 exactly as the skill says, then stop: do not start Phase 2 (no worktree) or anything after it. End by printing the Phase 1 brief and one line saying how Phase 1 ran (inline in this session, or through an agent).
