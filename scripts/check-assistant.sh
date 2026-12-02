#!/usr/bin/env bash
# Checks the tool-neutral rules for assistant/: description length, stray SKILL.md files, argument and inline-shell syntax, Claude Code tool names.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root/assistant"
fail=0
err() { echo "assistant: $*" >&2; fail=1; }

for dir in */; do
  dir="${dir%/}"
  [ -f "$dir/SKILL.md" ] || err "$dir has no SKILL.md"
done

while IFS= read -r f; do
  rel="${f#./}"
  parts=$(awk -F/ '{print NF}' <<<"$rel")
  if [ "$parts" -gt 2 ]; then
    sub=$(cut -d/ -f2 <<<"$rel")
    case "$sub" in references|templates|assets|scripts) ;; *) err "$rel is a SKILL.md in a subfolder Hermes registers as its own skill" ;; esac
  fi
done < <(find . -name SKILL.md)

for f in */SKILL.md; do
  len=$(python3 -I - "$f" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
m = re.search(r'^description:\s*(.*?)(?=^\w[\w-]*:|^---)', s, re.S | re.M)
d = m.group(1).strip()
if d.startswith(('|', '>')):
    d = re.sub(r'\s+', ' ', d[1:])
print(len(d.strip('"')))
PY
)
  [ "$len" -lt 1024 ] || err "$f description is $len characters (limit 1023)"
done

if grep -rnE '\$ARGUMENTS|!`' --include='*.md' . >&2; then err "argument substitution or inline shell found"; fi
if grep -rnE '~/\.claude|AskUserQuestion|ToolSearch|Skill tool|/humanizer|herdr' --include='*.md' . | grep -v '^./humanizer/' >&2; then err "Claude Code tool name found"; fi

exit "$fail"
