#!/usr/bin/env bash
# Sign the three APKs, verify them and pack the flashable zip.
# Usage: pack.sh <apk-dir> <stable|preview> <out-dir>
# The channel only changes the module name, zip name and update JSON, never the APKs.
# Env: KEYSTORE_FILE KEYSTORE_PASSWORD KEY_ALIAS KEY_PASSWORD ANDROID_HOME REPO
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/variants.sh"
apks=$1 channel=$2 out=$3
: "${KEYSTORE_FILE:?}" "${KEYSTORE_PASSWORD:?}" "${KEY_ALIAS:?}" "${KEY_PASSWORD:?}" "${ANDROID_HOME:?}" "${REPO:?}"
export KEYSTORE_PASSWORD KEY_PASSWORD
bt=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n1)

stage=$(mktemp -d); trap 'rm -rf "$stage"' EXIT
cp -a "$root/module/." "$stage/"; mkdir -p "$stage/files" "$out"
min_sdk="" version_name="" tag="" commits="" code=""
# Payloads are named *.bin: InstallerX offers every *.apk inside a module zip as a separate app.
for v in "${!VARIANTS[@]}"; do
  id=${VARIANTS[$v]} meta="$apks/$v.json" apk="$stage/files/$v.bin"
  t=$(jq -r .tag "$meta") n=$(jq -r .commits "$meta") c=$(jq -r .apkVersionCode "$meta")
  [ -z "$tag" ] || [ "$tag/$commits/$code" = "$t/$n/$c" ] || { echo "Variants come from different builds"; exit 1; }
  tag=$t commits=$n code=$c

  "$bt/zipalign" -P 16 -f 4 "$apks/$v.apk" "$apk"
  "$bt/apksigner" sign --ks "$KEYSTORE_FILE" --ks-key-alias "$KEY_ALIAS" \
    --ks-pass env:KEYSTORE_PASSWORD --key-pass env:KEY_PASSWORD \
    --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false "$apk"
  "$bt/apksigner" verify "$apk"

  badging=$("$bt/aapt2" dump badging "$apk")
  grep -q "^package: name='$id' versionCode='$code'" <<<"$badging" || { echo "$v: wrong package or versionCode"; exit 1; }
  min_sdk=$(sed -nE "s/^(minSdkVersion|sdkVersion):'([0-9]+)'.*/\2/p" <<<"$badging" | head -n1)
  version_name=$(sed -nE "1s/.*versionName='([^']*)'.*/\1/p" <<<"$badging")
  [ -n "$min_sdk" ] || { echo "$v: minSdkVersion not found"; exit 1; }
  # No grep -q here: closing the pipe early makes unzip fail under pipefail.
  # The bug of repackaged builds: code must use the provider declared in the manifest.
  unzip -p "$apk" 'classes*.dex' | grep -aF "$id.fileprovider" >/dev/null || { echo "$v: code does not use $id.fileprovider"; exit 1; }
done

version=$(module_release "$tag") version_code=$((commits * 10000 + MODULE_CODE))
case "$channel" in
  stable) json=update.json name="InstallerX Revived" suffix="" ;;
  preview) json=update-preview.json name="InstallerX Revived (Preview)" suffix=-preview ;;
  *) echo "Unknown channel: $channel"; exit 1 ;;
esac
printf '%s' "$min_sdk" > "$stage/payload_min_sdk"
printf '%s' "$code" > "$stage/payload_version_code"
printf '%s' "$version_name" > "$stage/payload_version_name"
# Same value as in "dumpsys package": java.util.Arrays.hashCode() of the certificate, in hex.
keytool -exportcert -keystore "$KEYSTORE_FILE" -alias "$KEY_ALIAS" -storepass:env KEYSTORE_PASSWORD 2>/dev/null |
  od -An -v -tu1 -w1 | awk 'BEGIN { h = 1 } { b = $1 > 127 ? $1 - 256 : $1; h = (31 * h + b + 4294967296) % 4294967296 }
    END { printf "%.0f", h }' | xargs printf '%x' > "$stage/payload_cert_hash"
[ "$(cat "$stage/payload_cert_hash")" != 1 ] || { echo "Could not read the signing certificate"; exit 1; }
cat > "$stage/module.prop" <<EOF
id=InstallerX_Revived
name=$name
version=$version
versionCode=$version_code
author=EpicMorg, kilo3528, anonim52521, BigBoss (module), wxxsfxyzm (app)
description=InstallerX Revived as the system package installer for AOSP, ColorOS, MIUI and HyperOS
updateJson=https://raw.githubusercontent.com/$REPO/main/$json
EOF
zip="InstallerX-Revived-$version$suffix.zip"
out=$(cd "$out" && pwd); rm -f "$out/$zip"
(cd "$stage" && zip -qr9 "$out/$zip" .)
jq -n --arg v "$version" --argjson c "$version_code" --arg z "$zip" --arg j "$json" --arg m "$min_sdk" --argjson a "$code" \
  '{version:$v, versionCode:$c, zip:$z, json:$j, minSdk:$m, apkVersionCode:$a}' | tee "$out/$version$suffix.json"
