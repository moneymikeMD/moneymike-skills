---
name: push-it
description: "Push the current branch and open its PR with the title and body ship-pr prepared. Typing it is the user's go-ahead for that one push."
disable-model-invocation: true
license: MIT
---

# Push it

Read `~/.claude/skill-context/push-it.md` first if it exists, then `~/.claude/skill-context/ship-pr.md`. They hold this environment's specifics and win over anything general here.

The user typing this skill is the go-ahead for one push of the current branch and, when the branch has no PR yet, one `gh pr create`. It covers what the checks below confirm, in this repo, now. A later commit, another branch or another repo needs the user to type it again.

## Check

Run these read-only checks in one pass:

```bash
git rev-parse --abbrev-ref HEAD
git status --porcelain
git fetch origin
git log --oneline origin/<default>..HEAD
git log --oneline @{upstream}..HEAD
gh pr list --head <branch> --state open --json number,url,title
```

Send only when every check holds:

- HEAD is a work branch named by `ship-pr`'s convention.
- The working tree is clean, so what the user reviewed is what goes out.
- The branch has commits ahead of the default branch.
- With no open PR: this conversation holds the PR title and the body file `ship-pr` wrote, and that file still exists.

When a check fails, stop, name it, and point at its fix (`ship-pr` for a missing title or body). Nothing is sent.

## Send

Run each as its own command, so any outbound gate sees it:

```bash
git push -u origin <branch>
gh pr create --base <default> --title "<title>" --body-file <body file>
```

- Branch with an open PR: push only. Its title and body stay as they are; changing them is `gh pr edit`, which needs its own go-ahead.
- The push is a plain fast-forward. When it is rejected, stop and report git's message. Rewriting a pushed branch takes the user's words "force push".

## Report

The PR URL, whether it was opened or updated, and the commits sent. CI has only just started, so report it as started. Merging belongs to a human reviewer, so the report ends at the URL or at the handoff below.

## Hand off a remaining check

When the work still needs a long check that is separate from writing it (a pass on a real device, a deploy to verify, a rollout to measure), offer a prompt for a fresh session. Every call re-reads the whole conversation, and the check needs only a few facts from this one.

Write it in one fenced block the user can paste, and make it stand alone:

- the PR URL, branch and repo path
- what to check, with the expected result and any baseline already measured
- where to check it: the URL, device or build, and the script or notes file that drives it
- what to change once it passes, such as a testing caveat in the PR body

Then stop. The user decides whether to paste it or continue here. With nothing left to check, skip this section.

## Memory

Store a `fact` titled `<repo> PR #N: <what>`: the branch, the commits, and the decisions a reviewer will ask about. Tags `<repo>,pull-request,<component>`. How to store: `memory.md` from the context directory; with none, say what was not stored.
