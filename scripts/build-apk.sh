#!/usr/bin/env bash
# Build one APK variant from an upstream checkout (full history required).
# Usage: build-apk.sh <upstream-dir> <tag> <Stable|Preview> <variant> <out-dir>
# The result carries a throwaway debug signature; scripts/pack.sh signs it.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/variants.sh"
src=$1 tag=$2 flavor=$3 variant=$4; mkdir -p "$5"; out=$(cd "$5" && pwd)
app_id=${VARIANTS[$variant]:?unknown variant}
cd "$src"

[ "$(git rev-parse --is-shallow-repository)" = false ] || { echo "Full history is required"; exit 1; }
commits=$(git rev-list --count HEAD)
code=$((APK_VERSION_CODE_OFFSET + commits))
gradle=app/build.gradle.kts
[ "$(grep -cE '^\s*versionCode = ' $gradle)" = 1 ] || { echo "Unexpected versionCode in $gradle"; exit 1; }
grep -q 'findProperty("APP_ID")' $gradle || { echo "$tag has no APP_ID support"; exit 1; }
sed -i -E "s/^(\s*)versionCode = .*/\1versionCode = $code/" $gradle

# 26.05 and 26.05.01 use a miuix snapshot that was deleted from GitHub Packages.
# 0.9.1 is 12 commits older (minor UI changes); 0.9.2 no longer compiles with this code.
sed -i 's/^miuix = "0\.9\.1-5e75455e-SNAPSHOT"$/miuix = "0.9.1"/' gradle/libs.versions.toml

# Before 26.09 upstream had separate online/offline flavors; use online.
conn=""; grep -q 'create("online")' $gradle && conn=Online
args=("-PAPP_ID=$app_id")
[ "$flavor" = Stable ] && args+=("-PVERSION_NAME=${tag#v}")
chmod +x gradlew
./gradlew --no-daemon --no-configuration-cache "assemble${conn}${flavor}Release" "${args[@]}"

mapfile -t apks < <(find app/build/outputs/apk -name '*.apk')
[ ${#apks[@]} = 1 ] || { printf 'Expected one APK, got:\n%s\n' "${apks[*]}"; exit 1; }
cp "${apks[0]}" "$out/$variant.apk"
jq -n --arg tag "$tag" --arg commit "$(git rev-parse HEAD)" --argjson commits "$commits" --argjson code "$code" \
  '{tag:$tag, commit:$commit, commits:$commits, apkVersionCode:$code}' > "$out/$variant.json"
