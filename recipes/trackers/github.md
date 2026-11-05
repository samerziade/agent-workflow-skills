# Tracker recipe: GitHub Issues

Copied into `tracker.md` by `/flow:init`. Replace every `<placeholder>`. Run a section exactly as written. If a command exits non-zero, stop and report its stderr; never retry or improvise.

## Detect

- `git remote get-url origin` matches `github.com[:/]<owner>/<repo>`.
- `gh --version` succeeds and `gh auth status` exits 0.
- `gh --version` is 2.80 or newer (needed for `gh issue create --type`). If older, Create uses the fallback below.
- `gh` reads the repo from the working directory, so do not hard-code owner or repo in commands that omit them.

## Fetch

Ticket ID format, for this and every section below: `issue-<number>`. Strip `issue-` before passing the number to `gh`.

```bash
gh issue view <number> --json number,title,body,state,url,labels,assignees,milestone,author,comments
```

Capture: `title`, `body`, `state`, `labels`, `comments` (oldest first; later comments override the body).

Parent epic, when the caller gave none:

```bash
gh api graphql -f query='query($o:String!,$r:String!,$n:Int!){repository(owner:$o,name:$r){issue(number:$n){parent{number title}}}}' \
  -F o='<owner>' -F r='<repo>' -F n=<number> -q .data.repository.issue.parent
```

Capture: `number` and `title` of the parent; `null` means no parent. Fetch the parent with the first command and read its `body` only.

Failure: non-zero exit, or empty `title`.

## Create

Type and labels are both required. Write the body to a file first; never inline it.

```bash
URL=$(gh issue create \
  --title '<title>' \
  --body-file <body-file> \
  --type '<Feature|Task|Bug|Epic>' \
  --label '<label-a,label-b>' \
  --milestone '<milestone-title>')
NUMBER=$(basename "$URL")
DB_ID=$(gh api repos/<owner>/<repo>/issues/$NUMBER --jq '.id')
gh api repos/<owner>/<repo>/issues/$NUMBER --jq '"type=\(.type.name // "MISSING") labels=\([.labels[].name]|join(","))"'
```

`--milestone` takes the milestone's title (its name), not its number. Omit `--milestone` when none applies. Issue types exist only on organization-owned repos; on a user-owned repo omit `--type` and use labels. With `gh` older than 2.80, also omit `--type` and set it afterwards with the PATCH repair below (org repos only). Capture: `NUMBER`, `URL`, `DB_ID` (the integer database id; the parent and blocked-by calls below need it, not the node id).

Failure: the last line prints `type=MISSING` or `labels=` (empty). Fix with `gh issue edit $NUMBER --add-label '<label>'` or `gh api -X PATCH repos/<owner>/<repo>/issues/$NUMBER -f 'type=<Name>'`. The type name is case-sensitive and must be an enabled issue type: `gh api /orgs/<owner>/issue-types --jq '.[].name'` lists them.

Backticks in a title: use single quotes. If the title still comes out wrong, create with a placeholder title, then `gh api -X PATCH repos/<owner>/<repo>/issues/$NUMBER -f 'title=<exact title>'`.

## Comment

```bash
gh issue comment <number> --body-file <comment-file>
```

Capture: the comment URL printed on success. Failure: non-zero exit.

## Transition

GitHub has only open and closed, so the workflow states are labels. Map the requested state:

| State | Commands |
|---|---|
| `<in-progress-state>` | `gh label create "<in-progress-label>" --color FBCA04 --force` then `gh issue edit <number> --add-label "<in-progress-label>" --remove-label "<todo-label>"` |
| `<todo-state>` | `gh label create "<todo-label>" --color C5DEF5 --force` then `gh issue edit <number> --add-label "<todo-label>" --remove-label "<in-progress-label>"` |
| `<done-state>` | `gh issue close <number> --reason completed` then `gh issue edit <number> --remove-label "<in-progress-label>"` |
| `<cancelled-state>` | `gh issue close <number> --reason "not planned"` then `gh issue edit <number> --remove-label "<in-progress-label>"` |

Any other state: stop and report; do not guess. A `--remove-label` failure because the label is absent is fine; any other failure is not. Capture: nothing. Success is exit 0.

## Link parent

Needs `DB_ID` of the child (see Create).

```bash
gh api -X POST repos/<owner>/<repo>/issues/<parent-number>/sub_issues -F sub_issue_id=<child-db-id>
```

The API takes the integer database id, not the GraphQL node id; the wrong one returns 422. `gh issue edit` has no parent flag. Capture: nothing. Failure: non-zero exit; report the stderr and continue, the parent is also named in the issue body.

## Link blocked-by

```bash
gh api -X POST repos/<owner>/<repo>/issues/<number>/dependencies/blocked_by -F issue_id=<blocker-db-id>
```

Capture: nothing. Failure: a non-zero exit may mean the plan lacks native dependencies. Report it and continue; the dependency must already be written in the issue body.

## Update body

Replaces a ticket's whole body. Fetch the current body first (see Fetch), apply the replacement to it, write the result to a file, and send that. Never pass a file path as the body.

```bash
gh api -X PATCH repos/<owner>/<repo>/issues/<number> -F "body=@<body-file>"
```

`-F body=@<file>` reads the body from the file, so backticks and newlines survive. Capture: nothing. Failure: non-zero exit, or a response whose `body` is empty. To change only the title: `gh api -X PATCH repos/<owner>/<repo>/issues/<number> -f 'title=<exact title>'`.

## Close keyword

Put `Fixes #<number>` on its own line in the PR body. GitHub links the PR to the issue and closes it on merge. No ticket key is needed in the branch name.

## Search

Finds open tickets that already cover a topic (used to dedup before filing a follow-up).

```bash
gh issue list --state open --search "<keywords> in:title,body" [--label <label>] --json number,title,url
```

Add `--label <label>` when the caller names a label; if that returns nothing, run it again without `--label` (the unlabelled fallback). Capture: each hit's number, title and URL. Zero hits is a valid result: report "none found". Failure: a non-zero exit, or output that is not JSON; report it and do not treat it as "none found".

## Smoke test

```bash
gh issue list --limit 1 --json number,title
```

Success: exit 0 and a JSON array (empty is fine). Failure: auth or "could not resolve repository" error.
