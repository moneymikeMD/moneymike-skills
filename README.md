# moneymike-skills

Personal workflow skills for Claude Code, written to be environment-neutral. Each skill first reads `~/.claude/skill-context/<skill>.md` if it exists; that file supplies the sites, IDs, hosts and
devices for the machine it runs on and is kept outside this repo.

Two shared context files are optional. `memory.md` tells the skills how to recall and store memories; without it they skip those steps and say what was not stored. `research.md` names the
directory for per-product research files; without it they skip research appends, and `research-file-update` stops. Samples are in `examples/`.

Published through [moneymikeMD/moneymike-plugins](https://github.com/moneymikeMD/moneymike-plugins). Install with:

```sh
claude plugin marketplace add moneymikeMD/moneymike-plugins
claude plugin install moneymike-skills@moneymike-plugins
```

## A second plugin in this repo

[`plugins/bash-lsp/`](plugins/bash-lsp/README.md) is a separate plugin, `bash-lsp@moneymike-plugins`: the bash language server for Claude Code. It has its own `plugin.json` and version, and installing
`moneymike-skills` does not install it.

## `assistant/`: the same skills for a chat assistant

[`assistant/`](assistant/) holds tool-neutral copies of the skills a personal chat assistant (Hermes Agent) can use: `review-writer`, `voice-draft`, `jira-author`, `writing-for-agents`,
`lamplighter` and `humanizer`. A deployment mounts the directory
read-only. Wording that names Claude Code tools is replaced with neutral wording, and the context file is looked up as `skill-context/<skill>.md` in a directory the deployment supplies instead of
`~/.claude/skill-context/`. With no context
file, a skill works with its defaults and says what it lacks. The repo is public, so no voice file, writing samples or hosts live here.

The Claude Code plugin does not load `assistant/`: it discovers skills only under `skills/`, so there is no second copy in a session. `humanizer` is a copy (section C moved to `references/`) of
[blader/humanizer](https://github.com/blader/humanizer) (MIT, licence kept beside it).
`lamplighter` is copied from the lamplighter plugin.

Keeping it from drifting: `skills/` is the source for `review-writer`, `voice-draft`, `jira-author` and `writing-for-agents`. Change one there, then make the same change in its `assistant/` copy
in the same commit, keeping the neutral wording.
`scripts/check-assistant.sh` runs in CI and fails on a description over 1023 characters, a `SKILL.md` outside a skill's top folder, `$ARGUMENTS`, inline shell, or a Claude Code tool name.
