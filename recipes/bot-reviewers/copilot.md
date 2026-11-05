# Bot reviewer recipe: GitHub Copilot

Copied into the bot-reviewer part of `forge.md` by `/flow:init`. Used by the `flow:bot-review-waiter` agent. Observe and report only: no code edits, no PR comments.

## Identity

Copilot is one reviewer seen through two APIs under two logins. They are the same reviewer; do not "fix" one to match the other.

| Surface | Login | Used for |
|---|---|---|
| GraphQL / `gh pr view --json reviews` | `copilot-pull-request-reviewer` | the summary review (state `COMMENTED`) |
| REST `gh api repos/<owner>/<repo>/pulls/<pr>/comments` | `Copilot` (match case-insensitively) | inline comments |

Copilot reviews are comment-only and never satisfy a required approval. Ignore the transient placeholder summary whose body matches `is reviewing|will provide feedback`.

## Request

Non-fatal: a failure here must never block the PR. Do not retry in a loop.

```bash
gh pr edit <pr-number> --add-reviewer "@copilot" \
  || gh api --method POST -H "Accept: application/vnd.github+json" \
       "/repos/<owner>/<repo>/pulls/<pr-number>/requested_reviewers" \
       -f 'reviewers[]=copilot-pull-request-reviewer[bot]'
```

Record whether the request succeeded. Exit 0 does not prove the reviewer attached: `gh pr view --json reviewRequests` shows `[]` even for a request that landed. To confirm, read the timeline:

```bash
gh api /repos/<owner>/<repo>/issues/<pr-number>/timeline -q '[.[] | select(.event=="review_requested") | .requested_reviewer.login]'
```

The strongest confirmation is the effect: Copilot posting a review (see Settled when). On failure, report "bot review request failed; request it manually".

## Settled when

Settled means the summary review is posted AND the bot's activity has been quiet for ≥ 90 s. Existence of a review is not enough: the summary and the inline comments arrive as separate objects seconds apart, and a check that fires when the summary lands misses the trailing inline comments.

Quiet means: now minus the later of (summary `submittedAt`, newest inline comment `created_at`) is at least 90 s.

Snapshot command. Run it each cycle; pass a pre-sleep in seconds as `$1` (0 on the first cycle, 60 after).

```bash
PR="<pr-number>"
sleep "${1:-0}"
now=$(date -u +%s)
iso2epoch() { date -j -u -f "%Y-%m-%dT%H:%M:%SZ" "$1" +%s 2>/dev/null || date -u -d "$1" +%s; }

summary_iso=$(gh pr view "$PR" --json reviews -q '
  [ .reviews[]
    | select(.author.login == "copilot-pull-request-reviewer")
    | select(.state == "COMMENTED")
    | select((.body | length) > 0 and (.body | test("is reviewing|will provide feedback") | not))
    | .submittedAt ] | max // empty')

inline=$(gh api repos/<owner>/<repo>/pulls/"$PR"/comments --paginate -q '
  [ .[] | select(.user.login | test("copilot"; "i")) ]
  | "\(length)\t\((max_by(.created_at).created_at) // "")"' 2>/dev/null)
count=${inline%%$'\t'*};  count=${count:-0}
comment_iso=${inline#*$'\t'}

latest=0
[ -n "$summary_iso" ] && latest=$(iso2epoch "$summary_iso")
if [ -n "$comment_iso" ]; then c=$(iso2epoch "$comment_iso"); [ "$c" -gt "$latest" ] && latest=$c; fi
[ -n "$summary_iso" ] && present=yes || present=no
[ "$latest" -gt 0 ] && since=$(( now - latest )) || since=na

echo "SUMMARY_PRESENT=$present"
echo "BOT_COMMENT_COUNT=$count"
echo "SECONDS_SINCE_ACTIVITY=$since"
```

Procedure:

1. Run the snapshot with pre-sleep 0.
2. READY when `SUMMARY_PRESENT=yes` and `SECONDS_SINCE_ACTIVITY` is a number ≥ 90.
3. Otherwise (summary absent, activity under 90 s, or `na`) run it again with pre-sleep 60 and re-judge.
4. Stop after 20 cycles (about 20 minutes) with TIMEOUT: the request likely never took effect.

Do not shorten the 90 s window or the 20-cycle cap.

Report: `VERDICT=READY` plus `BOT_COMMENT_COUNT=<n>`, or `VERDICT=TIMEOUT`, then one short sentence. If both `date` forms fail, report TIMEOUT rather than looping on bad math. If `gh` is not found, source the shell profile and retry once.
