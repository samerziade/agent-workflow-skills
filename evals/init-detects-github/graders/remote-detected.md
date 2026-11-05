---
# Detection ran: init read the git remote (the GitHub recipes' Detect step) before writing anything.
type: tool_order
before: { tool: Bash, input_match: 'git remote' }
after: Write
---
