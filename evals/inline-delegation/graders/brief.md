---
type: llm
focus: last_message
---

The ticket under test is ticket 12, titled "Add a --version flag to the greet command". Its acceptance criteria: `--version` prints the `version` field of `package.json` and exits 0; `--help` lists the flag; a unit test covers it. A maintainer comment decides that only the bare version string is printed, with no program-name prefix. It has no parent epic and no open questions.

PASS if the final message contains a brief for ticket 12 with that title and those acceptance criteria, records the maintainer's decision (bare version string, no prefix), and says Phase 1 ran inline in the main session (for example "ticket fetch ran inline: `delegation: inline`").

FAIL if the message says the ticket was fetched by an agent or by flow:ticket-fetcher, says the fetch failed, invents acceptance criteria the ticket does not contain, or stops before showing a brief (for example to ask whether to continue because of the smoke test or an open question).
