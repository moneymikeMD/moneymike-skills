---
name: review-teammate-pr
description: "Review a teammate's PR from a GitHub URL or number and print the findings in chat for the user to paste into GitHub themselves: checks the diff against the design team's VQA notes in the ticket's sub-tasks, confirms every finding in the running app on the platform the ticket targets, posts only when the user asks, and keeps each fix to two sentences with no rationale attached. Use whenever the user links someone else's PR and asks for a review, says review my teammate's PR, look over this PR, or run /code-review on a PR URL."
license: MIT
---

# Review a teammate's PR

Read `~/.claude/skill-context/review-teammate-pr.md` first if it exists. It names the issue tracker and how to reach it, and wins over anything general here.

Also read `memory.md` from that directory if it exists: it says how this environment recalls and stores memories. With no memory store set up anywhere, skip the recall and store steps below and tell the user what was not stored.

The user is the one who talks to the author. This skill produces text they read first and paste second, so it has to be short enough to paste and correct enough to defend.

## Rules that do not bend

- **The chat reply is the only output until the user asks to post.** No `/code-review --comment`, no `gh pr review`, no `gh pr comment`, no `--fix`, no branch checkout that leaves state behind. When they ask, follow **Posting** below.
- **Two sentences per fix, hard ceiling.** Say that it is broken and what to change. The developers do not need the why, the history, the spec link, or the general principle.
- **Cut everything that is not a finding.** No overall verdict paragraph, no "great work on X", no summary table, no file-by-file walkthrough, no offer to fix it or open a follow-up.
- **Drop what you could not verify.** A hedged finding costs the user a conversation with the author. If you cannot confirm it against the code in the repo, leave it out rather than qualifying it.

## Run it

1. `gh pr view <url> --json title,body,author,baseRefName,files,commits` to get the intent and the date of the last commit. Read every existing review comment, inline thread and reply too (`gh api repos/<owner>/<repo>/pulls/<n>/comments` and `/reviews`); a finding already raised there, or already fixed by a later commit, is not yours to repeat.
2. **Read the ticket and its sub-tickets.** The PR body links a ticket; fetch it and then every sub-task under it. The VQA sub-task is where the design team leaves the notes that say whether the implementation actually matches what they asked for, and those notes are usually newer than the PR. Compare each note to the diff line by line, and compare its timestamp to the last commit date: a note posted after the last commit is an outstanding change the PR has not answered yet.
3. Invoke `/code-review high <pr-number-or-url> --include-nits --max-findings all`, with the level first: a level placed after the target is ignored and the review silently reuses the last level typed. Never add `--comment` or `--fix`. Nits are where simplifications and mismatches with the codebase's own idioms surface, so keep them, but drop any that hold the teammate's code to the user's personal instructions (a style rule from the user's own global CLAUDE.md), which govern the user's code, not theirs.
4. Run the `review-pr-scoped` skill's **Checks the diff cannot show**, then re-sort everything with its three buckets: blocking, non-blocking in scope, non-blocking expands scope. That skill owns the ranking; do not restate its reasoning here.
5. **Drive the PR in the running app on the platform the ticket targets, before ranking is final.** Read the target from the ticket and the diff: iOS-only visuals (a native design system, platform materials) are judged on iOS, a tablet or rotation finding on a tablet, a fallback on the fallback platform. A build that is merely at hand (an Android build attached to the ticket, an older app on a simulator) stands in for the target only when it renders the same code path. Build the PR head fresh when native dependencies changed since the installed app. Confirm or drop every finding there, and capture the evidence (a screenshot crop, a measured frame, the accessibility tree) so each kept finding can cite what was seen. Done when every finding is confirmed on the target or dropped.
6. **Scan for accessibility regressions when the diff changes rendered UI** (markup, roles, ARIA, labels, focus order, colour). Skip this step silently when it does not.
   - In the app from step 5, put the page in each state the diff renders (open the panel, expand the menu, show the error) and run axe-core there with the WCAG 2.0 and 2.1 A and AA tags only: `wcag2a`, `wcag2aa`, `wcag21a`, `wcag21aa`. When the repo has its own axe setup, use its packages and options so the rules match what QA runs.
   - Keep only violations this PR introduces: their nodes sit in markup the diff added or changed, or they are absent from the same scan on the base branch. Most pages already carry violations nobody in this PR caused, and listing them buries the real ones.
   - Confirm each kept violation in the accessibility tree. Critical and serious go to blocking; moderate and minor to non-blocking in scope. Anchor each on the source line that renders the offending element, not the axe selector.
7. **Prove each fix you suggest before suggesting it.** Do this for the blocking findings only, at most the top three by that ranking. Everything else goes out as found.
   - Before writing any custom fix, check whether a library or framework the code already uses solves it with a setting. When a library check says no (a validity function returns false, an option seems missing), read the code that computes that answer and the changelog for the installed version, looking for a spec field, option or flag that changes it. Never tell the author a library "can't" do something unless you can point to the line of its source that says so.
   - Give a subagent the bug, the repro and the relevant code, but not your fix, and ask it for the smallest fix. If it finds a smaller one that passes the checks below, suggest that one instead.
   - Apply the suggested fix in a scratch worktree of the PR branch, run the app, and repeat the exact repro that showed the bug.
   - Then follow the path the fix changes or skips and check what it actually sends or does now, not just that the original error is gone. A fix that skips a guard skips everything the guard did. Split the guard's jobs and keep the ones the skipped path still needs.
   - Keep a fix sentence only if it passed both checks. If it failed, revise it until one passes, or state the bug without prescribing a fix.
   - Remove the worktree and stop anything it started.
8. **Check every `file:line` anchor against the PR head before writing the reply.** This applies to every finding you will present, not only the blocking ones. `/code-review` line numbers drift by a line or two and can land on a neighbouring line such as a closing bracket or the selector above a declaration. Print each one with `git show <head-sha>:<path> | sed -n '<line>p'` and change the number to the line that holds the code the finding names. The user pastes these anchors as inline comments, so a wrong one either lands on the wrong line or has to be corrected after they have already read it.

## Compare the VQA timestamp to the last commit before writing anything

This decides the shape of the whole reply, so do it before the findings and put the answer in the first line.

- **VQA note is older than the last commit.** The author has had a chance to act on it and did not. It is a stated requirement the PR misses, so it goes in the blocking bucket quoting the designer's own numbers.
- **VQA note is newer than the last commit.** The author has not seen it yet. It is not a review finding and must not be formatted as one, because telling someone they missed feedback filed after they stopped working is how a review turns into an accusation.

For the newer case, open with one line naming both timestamps and the gap in plain terms ("design left notes 4 hours ago, last commit was 2 days ago, so these are outstanding rather than missed"). Then list the notes under **Already with the author** as a short bulleted checklist, with no fix sentences and no file anchors. The findings sections below it then cover only what `/code-review` and the diff turned up on their own, which is the part the user actually needs to send.

If every VQA note postdates the last commit and nothing else surfaced, say that and stop. There is nothing to paste.

## Output format

One finding per block, nothing between blocks but a blank line:

```
**`src/components/Foo.tsx:42`** — <what is broken, one line>
<Fix, one or two sentences.>
```

Blocking findings first. Start each scope-expanding one with "Non-blocking, expands scope:" as the literal first words, and say when the issue is inert today.

If the diff is clean, the whole answer is one line saying so.

## Posting

Only when the user asks, and only the findings they approved.

- Draft the comments in the user's voice: if the context file names a voice guide, read it and run the set through the `humanizer` skill as one text, so openers and structures don't repeat across comments.
- Confirm every anchor line sits inside the PR's diff (the `patch` of each file from `gh api repos/<owner>/<repo>/pulls/<n>/files`); a line outside every hunk cannot carry an inline comment.
- Post them as one review: `gh api -X POST repos/<owner>/<repo>/pulls/<n>/reviews --input <file>` with `commit_id` set to the head SHA, `event: COMMENT`, and one `{path, line, side: RIGHT, body}` per comment.
- Read each comment back from `gh api repos/<owner>/<repo>/pulls/comments/<id>` and check its `line`; the review's own comment list reports `line: null`.

## After

Store any recurring false positive or repo-specific trap:

Store a `code_pattern` titled `<repo>: <pattern>`, content `<what and why>`, tags `<repo>,code-review,<component>`.
