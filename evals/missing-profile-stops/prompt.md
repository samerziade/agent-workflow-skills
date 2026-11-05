---
expected_outcome: The flow resolves the profile, finds none, stops and offers /flow:init. No worktree, no tracker call, no agent dispatch.
max_turns: 15
timeout_seconds: 300
allowed_tools: [Read, Glob, Grep, Skill, Agent, Bash]
plugins: ["../..", "../../eval-deps/superpowers"]
---

/flow:implement-issue 12
