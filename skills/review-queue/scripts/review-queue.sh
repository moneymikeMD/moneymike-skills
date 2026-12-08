#!/usr/bin/env bash
# Prints one line per review sub-task so the calling chat gets only a short summary.
# Needs: twg, gh, jq, git, herdr-app.
# shellcheck disable=SC2016  # GraphQL $variables are literal, not shell expansions.
set -euo pipefail

usage() {
  cat >&2 <<'EOF'
usage: review-queue.sh --jql <jql> --org <github-org> --root <clones-dir> --command <slash-command>
                       [--argv-json '["claude"]'] [--pr KEY=<pr-url>]... [--dry-run]
EOF
  exit 2
}

jql='' org='' root='' cmd='' argv='["claude"]' dry=0 overrides=''
while (($#)); do
  case $1 in
    --jql) jql=$2; shift 2 ;;
    --org) org=$2; shift 2 ;;
    --root) root=${2%/}; shift 2 ;;
    --command) cmd=$2; shift 2 ;;
    --argv-json) argv=$2; shift 2 ;;
    --pr) overrides+="$2"$'\n'; shift 2 ;;
    --dry-run) dry=1; shift ;;
    *) usage ;;
  esac
done
[[ -n $jql && -n $org && -n $root && -n $cmd ]] || usage
jq -e 'type=="array" and length>0' <<<"$argv" >/dev/null || { echo "ERROR --argv-json must be a non-empty JSON array" >&2; exit 2; }

issues=$(twg -o json --output-summary none jira workitem query "$jql" --fields summary,parent --limit 50) \
  || { echo "ERROR Jira query failed; check twg auth" >&2; exit 1; }
rows=$(jq -r '.data.issues[] | [.key, (.parent.key // "")] | @tsv' <<<"$issues")
[[ -n $rows ]] || { echo "NONE no sub-tasks match"; exit 0; }

prune_args=(--root "$root"); ((dry)) && prune_args+=(--dry-run)
if "$(dirname "$0")/prune-merged.sh" "${prune_args[@]}"; then echo "PRUNE ok"; else echo "PRUNE failed (exit $?)"; fi

spaces=$(herdr-app ls | jq -r '.spaces[].name // empty')
open_prs=

search_prs() {
  gh api graphql -f q="org:$org is:pr is:open $1" -f query='
    query($q:String!){search(query:$q,type:ISSUE,first:20){nodes{...on PullRequest{
      url number headRefName title bodyText repository{name}}}}}' \
  | jq -c --arg k "$1" '.data.search.nodes[]
      | select([.headRefName,.title,.bodyText] | map(test("\\b"+$k+"\\b";"i")) | any)
      | {url,number,repo:.repository.name}'
}

# Full-text search skips branch names, so a PR whose key is only in its branch needs this scan.
scan_branches() {
  if [[ -z $open_prs ]]; then
    open_prs=$(gh api graphql --paginate -f q="org:$org is:pr is:open -author:app/dependabot" -f query='
      query($q:String!,$endCursor:String){search(query:$q,type:ISSUE,first:100,after:$endCursor){
        pageInfo{hasNextPage endCursor}
        nodes{...on PullRequest{url number headRefName repository{name}}}}}' \
      | jq -c '.data.search.nodes[]')
  fi
  jq -c --arg k "$1" 'select(.headRefName | test("\\b"+$k+"\\b";"i")) | {url,number,repo:.repository.name}' <<<"$open_prs"
}

launch() {
  local sub=$1 key=$2 url=$3 repo=$4 n=$5
  local main=$root/$repo wt=$root/$repo-pr-$n name="review $key $repo#$n"
  if grep -qxF "$name" <<<"$spaces"; then echo "RUNNING $sub $key $url space=\"$name\""; return; fi
  if [[ ! -d $main/.git && ! -f $main/.git ]]; then echo "ASK $sub $key $url no clone at $main"; return; fi
  if ((dry)); then echo "DRY $sub $key $url worktree=$wt space=\"$name\""; return; fi

  git -C "$main" fetch -q origin "pull/$n/head"
  if [[ -e $wt ]]; then
    if [[ -n $(git -C "$wt" status --porcelain) ]]; then
      echo "ASK $sub $key $url worktree $wt has local changes; not refreshed or launched"; return
    fi
    git -C "$wt" checkout -q --detach FETCH_HEAD
  else
    git -C "$main" worktree add -q --detach "$wt" FETCH_HEAD
  fi

  local task="$cmd $url (ticket $key). You are in a detached worktree of the PR head at $wt; the main checkout is $main and stays untouched."
  herdr-app "do" space.new --name "$name" --folder "$wt" --argv "$argv" --task "$task" --focus false >/dev/null
  echo "STARTED $sub $key $url worktree=$wt space=\"$name\""
}

while IFS=$'\t' read -r sub key; do
  if [[ -z $key ]]; then echo "ASK $sub has no parent"; continue; fi
  u=$(grep -m1 "^$key=" <<<"$overrides" | cut -d= -f2- || true)
  if [[ -n $u ]]; then
    [[ $u =~ github\.com/[^/]+/([^/]+)/pull/([0-9]+) ]] || { echo "ASK $sub $key bad --pr url $u"; continue; }
    launch "$sub" "$key" "$u" "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
    continue
  fi
  prs=$(search_prs "$key")
  [[ -n $prs ]] || prs=$(scan_branches "$key")
  if [[ -z $prs ]]; then echo "ASK $sub $key no open PR names $key"; continue; fi
  while read -r pr; do
    launch "$sub" "$key" "$(jq -r .url <<<"$pr")" "$(jq -r .repo <<<"$pr")" "$(jq -r .number <<<"$pr")"
  done < <(jq -sc 'unique_by(.url)[]' <<<"$prs")
done <<<"$rows"
