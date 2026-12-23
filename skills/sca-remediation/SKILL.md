---
name: sca-remediation
description: "Pull Software Composition Analysis (SCA) findings for a set of repos, roll them up into an actionable upgrade table by declared direct dependency, and remediate by relocking before editing any manifest. Use for any dependency vulnerability, CVE backlog, lockfile drift, Dependabot config, security findings digest or 'what do we need to upgrade' request."
license: MIT
---

# SCA remediation

Read `~/.claude/skill-context/sca-remediation.md` first if it exists. It names the repos in scope, the findings source this environment actually uses, and the cost constraints, and wins over anything general here.

Also read `memory.md` and `research.md` from that directory if they exist: they say how this environment recalls and stores memories and where its research files live. With no memory store set up anywhere, skip the recall and store steps below and tell the user what was not stored; with no research directory, do the same for research-file appends.

One backlog audit found that 90% of the findings were stale lockfiles, not upgrade work, and two repos needed zero manifest edits. Start from that assumption and prove otherwise per finding.

## Recall

Recall from the memory store before anything else (how: `memory.md`): query `sca <repo> dependencies`, limit 10.

## 0. Confirm the read path is live

Do not assume a findings endpoint is enabled. Call it first; an empty or 403 result means disabled, not clean. Never enable a paid scanning product, or add a repo to one, to get data for a ticket.
Per-committer billing means the whole org pays. If Dependabot alerts are off and the context file names no other source, say so and stop: there is nothing to read.

## 1. Pull findings (Dependabot alerts)

`gh api "repos/<owner>/<repo>/dependabot/alerts?state=open&per_page=100" --paginate`, unless the context file names another source. A 403 saying alerts are disabled is not a clean repo.

- Keep per alert: `dependency.package`, `dependency.manifest_path`, `dependency.scope`, `dependency.relationship`, `security_advisory.ghsa_id`, `security_advisory.severity`,
  `security_vulnerability.vulnerable_version_range` and `security_vulnerability.first_patched_version.identifier`.
- Dedupe on `(manifest_path, package.name, ghsa_id, vulnerable_version_range)`. One advisory can carry a range per major line, and each line is its own finding.
- A null `first_patched_version` means no fix is published. A fix version can be a prerelease; check for `-alpha`, `-canary`, `-beta`.

## 2. Group by the declared direct dependency

An alert usually names a transitive package with no line to edit. For each `relationship` other than `direct`, find the parents in the lockfile (`npm ls <pkg> --all`, `yarn why <pkg>`) and intersect
them with the repo manifest, case-insensitively (`django` vs `Django`). The threshold is the fix version of the VULNERABLE package, not of the parent.

A parent with no newer release is not proof of a block: the declared range may already permit the fix. Verify with `npm view <pkg> dependencies` before recording a row as blocked.

## 3. Relock before editing anything

Copy `package.json` alone to a scratch dir, `npm install --package-lock-only --ignore-scripts`, compare every resolved copy under `node_modules` against each threshold WITHIN THE SAME MAJOR LINE (minor for 0.x). Two lines of `minimatch` are two independent findings. Yarn 1 repos: npm's resolver is a proxy; regenerate the real `yarn.lock` before trusting counts (`yarn install` first, then `yarn upgrade`; never `yarn upgrade --latest`).

Only what survives the relock needs a manifest edit. Take the MINIMUM version that clears, not latest, and check plugin `peerDependencies` before crossing a major.

## 4. Package-manager traps

- 0.x carets are pins on the minor.
- A range on the parent cannot fix the child; use `resolutions` (yarn) or `overrides` (npm). npm does not read yarn's `resolutions`; declare both when a Dockerfile npm-installs a yarn repo.
- Find the ceiling before picking an override version; test candidates.
- Exact pins break builds, not just updates (aws-sdk family drift). Unpinning can be load-bearing.
- A relock is not source-neutral; expect a formatting commit.
- Vite 6 ignores `includePaths`; rename to `loadPaths`.
- **A green build is not evidence for a runtime library.** Smoke-test anything on the request path before committing.
- Scanned artifact may differ from deployed artifact (Dockerfile copying only `package.json`).

## 5. Scope before reporting

Only production-scope findings are exposure. A shared library whose findings are all devDependencies does not propagate them to consumers, and overlapping package names across repos are separate installs, not propagation. Report critical counts with scope attached.

## 6. Dependabot

`versioning-strategy: increase-if-necessary`. Security is paramount and lockfile-only suppresses a security PR that needs a range bump. One entry per (ecosystem, directory, target-branch). Split majors from minor/patch groups. Diagnose silent failures with `gh pr list --author app/dependabot`: an unknown key invalidates the whole file, and a full PR cap jams opening forever.

## 7. Deliver

One branch per repo, one commit, via `ship-pr`. No merge offers. Store the baseline and per-repo results as `solution` memories and append product behaviour to the research file.
