---
name: review-queue
description: "Start a review agent for every code-review sub-task assigned to the user that has not been started: find each sub-task's parent ticket and that ticket's open PR, put the PR head in its own git worktree, and open one background terminal-multiplexer space per PR running the review skill. Prints one line per sub-task, so it is cheap to rerun all day. Use when the user says kick off my code reviews, start the review queue, launch reviews for my code review tickets, or a teammate tagged them on new PRs."
license: MIT
---

# Review queue

Read `~/.claude/skill-context/review-queue.md` first. It gives the exact arguments for this environment (tracker query, GitHub org, clones directory, review command, agent command) and wins over anything general here. Without it, ask the user for those values before running anything.

Everything runs inside `scripts/review-queue.sh` in this skill's base directory, so the chat gets only its summary. Do not repeat its lookups by hand.

1. Run the script with the context file's arguments. Add `--dry-run` when the user asks for a dry run or a preview. It first removes `<root>/<repo>-pr-<n>` worktrees whose PR has merged (skipping any with a space open or changes other than untracked `*.log` files) and prints `PRUNE ok` or `PRUNE failed (exit N)`; a dry run lists them as `WOULD-PRUNE` instead. Then it prints one line per sub-task:
   - `STARTED`: worktree created or refreshed, space opened with the review running.
   - `RUNNING`: a space with that name is already open; nothing was touched. Rerunning the skill is safe.
   - `DRY`: what a real run would do.
   - `ASK`: it would not guess. Usually no open PR names the parent key, so the PR is not linked.
   - `NONE`: nothing is waiting.
2. Reply with the lines as a short table (sub-task, parent, PR, result) and nothing else from the run.
3. For each `ASK` line, ask the user which PR belongs to that parent. Never pick one by topic. When they answer, rerun with `--pr <parent-key>=<pr-url>` for each answer; started reviews come back as `RUNNING` and are left alone.
4. Report `PRUNE` as one cell: ok, or failed with its exit code. Do not investigate a failure unless the user asks. Worktrees of unmerged PRs stay; the user may keep testing in them.

Do not follow the review agents or read their screens unless the user asks. Their findings stay in their own spaces.
