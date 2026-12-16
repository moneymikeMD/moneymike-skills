---
name: review-pr-scoped
description: "Review a PR or diff the way the user weighs findings: ranked by fit to the PR's stated intent, with scope-expanding suggestions labelled non-blocking up front and inert latent issues said to be inert. Use whenever asked to review a PR, review a branch, look over a diff, check a colleague's PR, or run /code-review; wrap the built-in review with this ranking."
license: MIT
---

# Review scoped to intent

Read `~/.claude/skill-context/review-pr-scoped.md` first if it exists. It holds this environment's known false positives and wins over anything general here.

Also read `memory.md` from that directory if it exists: it says how this environment recalls and stores memories. With no memory store set up anywhere, skip the recall and store steps below and tell the user what was not stored.

The user once dropped a correct finding because it recommended deleting a dead function inside a PR whose intent was a mechanical helper swap. The finding was right and still unwelcome: deleting code is a larger blast radius than the PR meant to take on. Severity alone is the wrong sort key.

## Before reading the diff

1. State the PR's intent in one sentence, from its title, body and linked ticket. If the PR is a mechanical change (dependency bump, helper swap, rename, config), say so; that narrows what counts as blocking.
2. Recall from the memory store (how: `memory.md`): query `<repo> code review`, limit 10. Some false positives recur, and a reviewer repeating one does not make it right.

## Run the review

Use `/code-review` or read the diff directly. Then re-sort.

## Checks the diff cannot show

A diff review judges the change against the code as it stands today. Three defect classes only show up against teammates' parallel branches or the next person to edit the code, and a systems architect once caught all three on a PR that a diff-only review had passed. Run all three; each finding then goes into the buckets below.

1. **Parallel work.** The deep check is expensive, so gate it on the tracker first.
   - Gate: find the PR ticket's parent epic (a sub-task goes up two levels), then run one query for that epic's children that are in progress or moved to a done status in the last 14 days, fetching only assignee and status. The context file holds the query. Continue only when someone other than the PR author holds one of them; otherwise write one line, `Parallel-work check skipped: <no epic | only the author active on it>`, and move on.
   - Deep check, limited to the assignees the gate returned: list their open, merged, closed and reverted PRs from the last 30 days across the repos the context file names. For every API field, schema field, CMS field or shared file the PR adds or reads, check whether one of those PRs adds, renames, moves or removes it. Done when every such field has been checked against every listed PR.
   - A PR that breaks once theirs lands, or that has to deploy after one of theirs, is blocking: name the other PR and the deploy order.
2. **Borrowed internals.** A new import of another component's private stylesheet or internals is a hidden contract: whoever edits the owner restyles or breaks this one without knowing. Ask for a shared module, as non-blocking in scope. Sharing the styles while keeping behaviour separate, where the owner carries heavy lifecycle logic, is a fair answer.
3. **Duplicated sources.** For each field the PR adds to a query or fragment, and each id or flag it derives inline, search for a context, provider, store or hook that already carries it. Non-blocking in scope.

## Rank and label

Three buckets, in this order in the write-up:

1. **Blocking.** Defects the diff introduces: wrong behaviour, broken build, a monitor or consumer that will silently break, a security regression. These get plain language.
2. **Non-blocking, in scope.** Improvements to lines the PR already touches.
3. **Non-blocking, expands scope.** Deletions, refactors, DRY consolidation, new abstractions, fixes to pre-existing defects the diff merely passed by. Label them as such in the first words, and say when the issue is inert today so deferring is cheap. Offer to file a ticket rather than asking for it in this PR.

Do not pad. If the diff is fine, say it is fine. If a build script is inlined as a `node -e` one-liner, that IS worth raising: the user takes the readable artifact over the minimal diff when the thing will be edited again.

## Verify before asserting

A finding that says "this will break X" gets checked against X (the live monitor, the consumer, the schema) before it is written. Confident findings that turned out wrong on re-check have cost more than the bugs they described.

## Memory

Store any finding pattern that could recur:

Store a `code_pattern` titled `<repo>: <pattern>`, content `<what and why>`, tags `<repo>,code-review,<component>`.
