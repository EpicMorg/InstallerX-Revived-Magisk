#!/usr/bin/env bash
# Print a JSON array of upstream releases to build, oldest first.
# Env: UPSTREAM REPO GH_TOKEN; optional ONLY_TAG (rebuilds that one tag; raise MODULE_VERSION first).
set -euo pipefail
. "$(dirname "$0")/variants.sh"
: "${UPSTREAM:?}" "${REPO:?}"
upstream=$(gh api --paginate "repos/$UPSTREAM/releases?per_page=100" | jq -s 'add | map(select(.draft | not) | {tag_name, prerelease, published_at})')
built=$(gh api --paginate "repos/$REPO/releases?per_page=100" | jq -s 'add // [] | map(.tag_name)')
# The archive starts at v2.3.2. The channel comes from the prerelease flag: a preview tag
# such as 26.12.2616556 looks exactly like a stable one. Only the newest preview exists.
# A release is missing if no module version was published for it. The newest stable and the
# newest preview are also rebuilt when MODULE_VERSION is raised; older ones stay as they are.
plan=$(jq -cn --argjson up "$upstream" --argjson built "$built" --arg only "${ONLY_TAG:-}" --arg mod "$MODULE_VERSION" '
  ($up | map(select(.tag_name == "v2.3.2")) | .[0].published_at) as $first
  | ($up | map(select(.prerelease)) | sort_by(.published_at) | .[-1:]) as $preview
  | ($up | map(select((.prerelease | not) and .published_at >= $first)) | sort_by(.published_at)) as $stable
  | [$stable[-1:][], $preview[] | .tag_name] as $newest
  | $stable + $preview
  | sort_by(.published_at)
  | map({tag: .tag_name, flavor: (if .prerelease then "Preview" else "Stable" end)})
  | if $only != "" then map(select(.tag == $only))
    else map(select(.tag as $tag | ($tag | ltrimstr("v")) as $t
      | if any($newest[]; . == $tag) then any($built[]; . == "\($mod)-\($t)")
        else any($built[]; sub("^[0-9]+\\.[0-9]+\\.[0-9]+-"; "") == $t) end | not)) end')
[ -z "${ONLY_TAG:-}" ] || [ "$plan" != "[]" ] || { echo "Tag not found among supported releases: $ONLY_TAG" >&2; exit 1; }
jq -e 'all(.[]; .tag | test("^v?[0-9]+(\\.[0-9a-f]+)+$"))' <<<"$plan" >/dev/null || { echo "Unexpected tag format: $plan" >&2; exit 1; }
# Pin commits now: upstream deletes the previous preview tag on every push.
while read -r tag; do
  sha=$(gh api "repos/$UPSTREAM/commits/$tag" --jq .sha)
  plan=$(jq -c --arg t "$tag" --arg s "$sha" 'map(if .tag == $t then .sha = $s else . end)' <<<"$plan")
done < <(jq -r '.[].tag' <<<"$plan")
echo "$plan"
