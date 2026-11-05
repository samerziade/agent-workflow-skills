---
status: present
kind: github
bot-reviewer: none
---

# Forge: github

Tailored by `/flow:init` from the plugin recipe `forges/github.md`. Flows run "the `## <Op>` section of this file" exactly as written. If a step fails, stop and report its error; never retry or improvise.

## Project values

host: github.com
cli: gh
owner: example
repo: flow-fixture
default-branch: main
merge-style: squash
branch-naming: <type>/issue-<number>-<slug>, as produced by flow:worktree-setup
commit-style: conventional commits "type(scope): subject"
commit-trailers: none
signing: none

## Gaps
<!-- init-owned -->

- none

<!-- recipe body: forges/github.md -->

## Detect

- `git remote get-url origin` matches `github.com[:/]example/flow-fixture`.
- `gh auth status` exits 0.
- Default branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`.

## Find PR

Find the open PR whose head is a given branch. `--head` takes the bare branch name (`<owner>:<branch>` is not supported).

```bash
gh pr list --head "<head-branch>" --state open --json number,url,headRefName,state --limit 2
```

Capture: from the JSON array, the element's `number`, `url`, `headRefName` (the head branch) and `state`. "No PR" is exit 0 with an empty array `[]`: report "no open PR for <head-branch>"; it is not a failure. More than one element (the same branch name from a fork): return them all and say "ambiguous"; never pick one. Failure: non-zero exit; return stderr verbatim.

## Open PR

Open ready for review, never as a draft. The caller has already pushed; do not run `git push`. Pass the body from a heredoc so backticks survive.

```bash
gh pr create \
  --head "<head-branch>" \
  --base "main" \
  --title "<title>" \
  --body "$(cat <<'PREOF'
<body, verbatim>
PREOF
)"
```

Capture: the PR URL, the last line of stdout. Do not invent one: if no URL is in the output, return the full output and say "URL not found in output". Failure: non-zero exit; return stderr verbatim.

## Request bot review

Skip this section when the profile's bot reviewer is `none`. Otherwise follow the section `## Request` of the named recipe in `bot-reviewers/` (for example `bot-reviewers/copilot.md`).

## List review threads

```bash
gh api graphql -f query='
  query($owner:String!, $repo:String!, $number:Int!) {
    repository(owner:$owner, name:$repo) {
      pullRequest(number:$number) {
        reviewThreads(first:100) {
          nodes {
            id
            isResolved
            path
            line
            comments(first:50) {
              nodes { databaseId body author { login } createdAt }
            }
          }
        }
      }
    }
  }
' -F owner='example' -F repo='flow-fixture' -F number=<pr-number>
```

Capture: for each node with `isResolved` false, its `id` (the thread id), `path`, `line`, and the comments with `databaseId` and `author.login`. Failure: an `errors` key in the JSON, or non-zero exit.

## Resolve review thread

Resolve only threads whose fix is pushed. A declined thread gets a reply and stays open.

```bash
gh api graphql -f query='
  mutation($threadId:ID!) {
    resolveReviewThread(input:{threadId:$threadId}) { thread { isResolved } }
  }
' -f threadId='<thread-id>'
```

Reply on a thread (mandatory for every declined comment):

```bash
gh api -X POST repos/example/flow-fixture/pulls/<pr-number>/comments/<comment-database-id>/replies -f body='<reply>'
```

`<comment-database-id>` is the `databaseId` of the first comment in the thread. Success: `isResolved` is `true`. Failure: `errors` key, or `isResolved` false.

## CI status

```bash
gh pr checks <pr-number>
```

Capture: the rendered rows. Green means at least one `pass` row and no row that is neither `pass` nor `skipping`. Never infer green from the exit code: it has been 0 on a PR with `fail` rows (a cancelled run renders as `fail`), and on an all-`skipping` PR. Right after a push, "no checks" is transient; retry up to twice before concluding there are none. To block until done: `gh pr checks <pr-number> --watch --fail-fast`, then re-read the rows.

For a failure: `gh run list --branch "<head-branch>" --limit 5`, then `gh run view <run-id> --log-failed`.

## CI rerun

```bash
gh run rerun <run-id>
```

Re-runs against the same SHA; a cancelled run needs no new commit. Add `--failed` to re-run only failed jobs. Success: exit 0. Re-read CI status afterwards.

## Merge

Merging is a gate: the profile's `gates.md` decides whether the user must approve. Merge style: `squash` is one of `squash`, `merge`, `rebase`, set by the profile.

```bash
gh pr view <pr-number> --json number,state,isDraft,headRefName,baseRefName,mergeStateStatus,mergeable,reviewDecision,url
```

1. `isDraft` true: `gh pr ready <pr-number>`, then re-read.
2. `mergeStateStatus` `BEHIND`: update the branch locally (`git fetch origin && git merge --ff-only origin/main`, push), then re-read.
3. `BLOCKED`: required checks pending (see CI status) or a required human review is missing. A bot comment-only review never satisfies it. Report it; do not approve for the user.
4. `DIRTY`: conflicts; stop and report.

Then:

```bash
gh pr merge <pr-number> --squash
gh pr view <pr-number> --json state,mergedAt
```

Success: `state` is `MERGED`. If the merge is rejected or blocked by the harness, report the reason and hand off to the user; do not retry or work around it.

## Smoke test

```bash
gh pr list --limit 1 --json number,title
```

Success: exit 0 and a JSON array (empty is fine). Failure: auth or "could not resolve repository" error.
