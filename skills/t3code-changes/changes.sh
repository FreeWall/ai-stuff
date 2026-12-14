#!/usr/bin/env bash
# Usage: changes.sh <build-number>
# Prints PRs merged after nightly build <N> (excluded) up to the latest nightly, grouped by type.
set -euo pipefail

owner=pingdotgg name=t3code repo=pingdotgg/t3code
from_build=${1:?usage: changes.sh <build-number>}

tags=$(gh api --paginate "repos/$repo/git/matching-refs/tags/v" --jq '.[].ref' |
  sed 's#refs/tags/##' | grep -E -- '-nightly\.[0-9]+\.[0-9]+$' | sort -t. -k5,5n)

from=$(grep -E "\.${from_build}\$" <<<"$tags" | tail -1 || true)
to=$(tail -1 <<<"$tags")
[[ -n $from ]] || { echo "no nightly tag for build $from_build" >&2; exit 1; }
[[ $from != "$to" ]] || { echo "$from is already the latest nightly"; exit 0; }

prs=$(gh api --paginate "repos/$repo/compare/$from...$to?per_page=100" \
  --jq '.commits[].commit.message | split("\n")[0]' |
  jq -Rn '[inputs | capture("^(?<type>[a-z]+)(\\((?<scope>[^)]*)\\))?!?:\\s*(?<title>.*) \\(#(?<pr>[0-9]+)\\)$")?] | unique_by(.pr)
    | map(select(.type != "fix" or .scope != "mobile"))')  # fix(mobile) not of interest

# Size + author via GraphQL, 100 PRs per query, queries in parallel.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pids=() i=0
while read -r fields; do
  gh api graphql -f query="{repository(owner:\"$owner\",name:\"$name\"){$fields}}" --jq '.data.repository[]' >"$tmp/$i.json" &
  pids+=($!) i=$((i + 1))
done < <(jq -r '[.[].pr] as $n | range(0; $n | length; 100) | $n[.:.+100] | map("p\(.):pullRequest(number:\(.)){number additions deletions author{login}}") | join(" ")' <<<"$prs")
for p in "${pids[@]}"; do wait "$p"; done
meta=$(cat "$tmp"/*.json | jq -s 'map({key: (.number | tostring), value: .}) | from_entries')

printf '%s' "$prs" >"$tmp/prs.json"
printf '%s' "$meta" >"$tmp/meta.json"
jq -rn --slurpfile prs "$tmp/prs.json" --slurpfile meta "$tmp/meta.json" --arg from "$from" --arg to "$to" --arg repo "$repo" '
  $prs[0] as $prs | $meta[0] as $meta
  | def esc: gsub("(?<c>[\\[\\]|])"; "\\\(.c)");
  def row: $meta[.pr] as $m
    | "| \(.scope // "—" | esc) | [\(.title | esc)](https://github.com/\($repo)/pull/\(.pr)) | @\($m.author.login // "ghost") | +\($m.additions)/−\($m.deletions) |";
  ($prs | group_by(.type) | map({key: .[0].type, value: .}) | from_entries) as $g
  | "# \($from) → \($to)\n\($prs | length) PRs\n",
    (("feat", "perf", "fix") as $t | ($g[$t] // []) | select(length > 0)
      | sort_by(-($meta[.pr] | .additions + .deletions))
      | "\n## \($t) (\(length))\n\n| Env | Title | Author | Line changes |\n| --- | --- | --- | --- |", (.[] | row)),
    "\nOther: " + ([$g | to_entries[] | select(.key | IN("feat", "perf", "fix") | not)
      | "\(.key) \(.value | length)"] | join(", "))
'
