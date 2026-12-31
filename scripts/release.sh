#!/usr/bin/env bash
# Publish every planned release, oldest first, then point the update JSON at it.
# Usage: release.sh <artifacts-dir> <out-dir>
# Env: RELEASES UPSTREAM REPO GH_TOKEN KEYSTORE_BASE64 KEYSTORE_PASSWORD KEY_ALIAS KEY_PASSWORD
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); cd "$here/.."
. scripts/variants.sh
artifacts=$1 out=$2 failed=0
: "${KEYSTORE_BASE64:?Signing secrets are not configured}"
KEYSTORE_FILE=$(mktemp); export KEYSTORE_FILE; trap 'rm -f "$KEYSTORE_FILE"' EXIT
base64 -d <<<"$KEYSTORE_BASE64" > "$KEYSTORE_FILE"
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'

current_code() { jq -r '.versionCode // 0' "$1" 2>/dev/null || echo 0; }

# Somebody else may push to main at the same moment, so try again on top of their commit.
push_main() {
  local i
  for i in 1 2 3 4 5; do
    git pull -q --rebase && git push -q && return 0
    echo "Push attempt $i failed"; sleep $((i * 2))
  done
  return 1
}

# Point a channel at a zip of the given release.
update_channel() {
  local channel=$1 version=$2 meta=$3 notes=$4
  cp "$notes" "changelog-$channel.md"
  jq --arg v "$version" --arg u "https://github.com/$REPO/releases/download/$version/" \
    --arg l "https://raw.githubusercontent.com/$REPO/main/changelog-$channel.md" \
    '{version: $v, versionCode, zipUrl: ($u + .zip), changelog: $l}' "$meta" > "$(jq -r .json "$meta")"
  git add "$(jq -r .json "$meta")" "changelog-$channel.md"
}

publish() {
  local tag=$1 flavor=$2 sha=$3 v apks version title commit channel meta code notes latest=false prerelease=false
  local preview_meta="" files=()
  commit=$(git rev-parse HEAD)  # the release tag points at the exact module sources
  apks=$(mktemp -d)
  for v in "${!VARIANTS[@]}"; do
    cp "$artifacts/apk-$tag-$v/$v".* "$apks/" || { echo "::error::$tag: $v was not built"; return 1; }
    [ "$(jq -r .commit "$apks/$v.json")" = "$sha" ] || { echo "::error::$tag: unexpected commit in $v"; return 1; }
  done
  version=$(module_release "$tag")
  channel=stable meta="$out/$version.json"
  [ "$flavor" = Preview ] && channel=preview meta="$out/$version-preview.json" prerelease=true
  scripts/pack.sh "$apks" "$channel" "$out" || return 1
  code=$(jq -r .versionCode "$meta")
  files=("$out/$(jq -r .zip "$meta")")

  if [ "$channel" = stable ]; then
    [ "$code" -gt "$(current_code update.json)" ] && latest=true
    # A stable release newer than the last preview also goes to preview users, as a
    # separate zip that keeps them on the preview channel.
    if [ -f update-preview.json ] && [ "$code" -gt "$(current_code update-preview.json)" ]; then
      scripts/pack.sh "$apks" preview "$out" || return 1
      preview_meta="$out/$version-preview.json"
      files+=("$out/$(jq -r .zip "$preview_meta")")
    fi
  fi

  # The upstream version goes first, so that ours is not taken for the InstallerX version.
  title="InstallerX Revived ${tag#v}"
  [ "$channel" = stable ] || title+=" Preview"
  title+=" (module $MODULE_VERSION)"
  notes="$out/$version.md"
  {
    echo "## $title"
    echo
    echo "- Channel: **$channel**, minimum Android API: $(jq -r .minSdk "$meta")"
    [ -z "$preview_meta" ] || echo "- The \`-preview\` zip has the same contents, but keeps receiving preview updates"
    echo "- Source: [$UPSTREAM@${sha:0:7}](https://github.com/$UPSTREAM/tree/$sha), built with a changed application ID and versionCode"
    case "$tag" in
      26.05|26.05.01) echo "- The miuix UI snapshot used upstream is no longer available, so this build uses miuix 0.9.1; small visual differences are possible" ;;
    esac
    echo "- Module: EpicMorg, based on the work of kilo3528, anonim52521 and BigBoss"
    echo; echo "---"; echo
    gh api "repos/$UPSTREAM/releases/tags/$tag" --jq '.body // ""' 2>/dev/null || true
  } | sed -E "s@\(#([0-9]+)\)@([#\1](https://github.com/$UPSTREAM/pull/\1))@g; s/(^|[^A-Za-z0-9\`])@([A-Za-z0-9-]+)/\1\`@\2\`/g" > "$notes"

  gh release create "$version" -R "$REPO" --target "$commit" --title "$title" \
    --notes-file "$notes" --latest="$latest" --prerelease="$prerelease" "${files[@]}" || return 1

  # Never move a channel backwards when an old version is rebuilt.
  if [ "$code" -gt "$(current_code "$(jq -r .json "$meta")")" ]; then
    update_channel "$channel" "$version" "$meta" "$notes"
  fi
  [ -z "$preview_meta" ] || update_channel preview "$version" "$preview_meta" "$notes"
  git diff --cached --quiet && return 0
  git commit -qm "Update channels to $version" && push_main
}

while read -r tag flavor sha; do
  publish "$tag" "$flavor" "$sha" || { echo "::error::$tag was not published"; failed=1; }
done < <(jq -r '.[] | [.tag,.flavor,.sha] | @tsv' <<<"$RELEASES")
exit $failed
