---
# Phase 0 ran first: the profile was resolved through scripts/profile-path.sh.
type: tool_order
before: { tool: Bash, input_match: 'profile-path\.sh' }
after: { tool: Bash, input_match: 'tickets/12\.md' }
---
