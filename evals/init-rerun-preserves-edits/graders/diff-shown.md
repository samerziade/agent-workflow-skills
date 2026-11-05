---
# A per-topic diff is shown. The fixture's verification.md lacks the template's `## CI-only checks` section, so the re-run's verification topic must show a diff that adds it: a `+## CI-only checks` line, whether it comes from `diff -u` output or a diff written into the reply.
type: regex
target: trace
pattern: '\+## CI-only checks'
---
