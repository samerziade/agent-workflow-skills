# Forge recipe: GitHub

Copied into `forge.md` by `/flow:init`. Replace every `<placeholder>`. Run a section exactly as written. If a command exits non-zero, stop and report its stderr; never retry or improvise.

## Detect

- `git remote get-url origin` matches `github.com[:/]<owner>/<repo>`.
- `gh auth status` exits 0.
- Default branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`.
- File URL form, recorded as `file-url` in `## Project values`: `https://<host>/<owner>/<repo>/blob/<branch>/<path>`. `<branch>` and `<path>` are filled at call time.

## Find PR

Find the open PR whose head is a given branch. `--head` takes the bare branch name (`<owner>:<branch>` is not supported).

```bash
gh pr list --head "<head-branch>" --state open --json number,url,headRefName,headRefOid,state,title,body --limit 2
```

Capture: from the JSON array, the element's `number`, `url`, `headRefName` (the head branch), `headRefOid` (the PR's head commit), `state`, `title` and `body`. "No PR" is exit 0 with an empty array `[]`: report "no open PR for <head-branch>"; it is not a failure. More than one element (the same branch name from a fork): return them all and say "ambiguous"; never pick one. A caller that also accepts an already merged PR runs the same command once more with `--state merged` in place of `--state open` when the first run finds none; an element found that way has `state` `MERGED`, and the same capture and ambiguity rules apply. Failure: non-zero exit; return stderr verbatim.

## Open PR

Open ready for review, never as a draft. The caller has already pushed; do not run `git push`. Pass the body from a heredoc so backticks survive.

```bash
gh pr create \
  --head "<head-branch>" \
  --base "<default-branch>" \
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
' -F owner='<owner>' -F repo='<repo>' -F number=<pr-number>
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
gh api -X POST repos/<owner>/<repo>/pulls/<pr-number>/comments/<comment-database-id>/replies -f body='<reply>'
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

Merging is a gate: the profile's `gates.md` decides whether the user must approve. Merge style: `<merge-style>` is one of `squash`, `merge`, `rebase`, set by the profile.

```bash
gh pr view <pr-number> --json number,state,isDraft,headRefName,baseRefName,mergeStateStatus,mergeable,reviewDecision,url
```

1. `isDraft` true: `gh pr ready <pr-number>`, then re-read.
2. `mergeStateStatus` `BEHIND`: in the feature worktree, merge the default branch into the branch, then push it with a plain push. A merge adds a commit and rewrites no history, so it is not a gate.

   ```bash
   git fetch origin && git merge --no-edit origin/<default-branch>
   git push
   ```

   If the merge stops on a conflict, stop and report the conflicting paths (`git diff --name-only --diff-filter=U`); never resolve them blindly. Otherwise re-read.
3. `BLOCKED`: required checks pending (see CI status) or a required human review is missing. A bot comment-only review never satisfies it. Report it; do not approve for the user.
4. `DIRTY`: conflicts; stop and report.

Then:

```bash
gh pr merge <pr-number> --<merge-style>
gh pr view <pr-number> --json state,mergedAt,headRefOid
```

Success: `state` is `MERGED`. Capture `headRefOid`, the head commit that was merged. If the merge is rejected or blocked by the harness, report the reason and hand off to the user; do not retry or work around it.

## Smoke test

```bash
gh pr list --limit 1 --json number,title
```

Success: exit 0 and a JSON array (empty is fine). Failure: auth or "could not resolve repository" error.
