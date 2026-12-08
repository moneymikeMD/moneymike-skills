#!/usr/bin/env bash
# Removes <root>/<repo>-pr-<n> worktrees whose PR has merged. Silent on success.
# Skips a worktree with a Herdr space open in it or any change other than untracked *.log files.
set -euo pipefail

root='' dry=0
while (($#)); do
  case $1 in
    --root) root=${2%/}; shift 2 ;;
    --dry-run) dry=1; shift ;;
    *) echo "usage: prune-merged.sh --root <clones-dir> [--dry-run]" >&2; exit 2 ;;
  esac
done
[[ -n $root ]] || { echo "usage: prune-merged.sh --root <clones-dir> [--dry-run]" >&2; exit 2; }

open_folders=$(herdr-app ls | jq -r '.spaces[].folder // empty')

for main in "$root"/*/; do
  main=${main%/}
  [[ -d $main/.git ]] || continue
  slug=$(git -C "$main" remote get-url origin 2>/dev/null | sed -E 's#^.*github\.com[:/]##; s#\.git$##') || continue
  [[ -n $slug ]] || continue
  repo=$(basename "$main")
  while read -r wt; do
    [[ $wt =~ ^$root/$repo-pr-([0-9]+)$ ]] || continue
    n=${BASH_REMATCH[1]}
    grep -qxF "$wt" <<<"$open_folders" && continue
    grep -qv '^?? .*\.log$' < <(git -C "$wt" status --porcelain) && continue
    [[ $(gh pr view "$n" -R "$slug" --json state -q .state) == MERGED ]] || continue
    if ((dry)); then echo "WOULD-PRUNE $wt"; continue; fi
    git -C "$main" worktree remove --force "$wt"
    if git -C "$main" show-ref -q --verify "refs/heads/pr-$n"; then git -C "$main" branch -q -D "pr-$n"; fi
  done < <(git -C "$main" worktree list --porcelain | sed -n 's/^worktree //p')
done
