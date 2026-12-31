# shellcheck shell=bash
# Payload file name (without .apk) -> application ID it replaces.
# shellcheck disable=SC2034  # used by the sourcing scripts
declare -A VARIANTS=(
  [AndroidPackageInstaller]=com.android.packageinstaller
  [GooglePackageInstaller]=com.google.android.packageinstaller
  [MiuiPackageInstaller]=com.miui.packageinstaller
)
# Added to the upstream commit count. Must stay >= the 4.3.x modules (2000001677),
# otherwise PackageManager prefers the older copy left in /data/app.
export APK_VERSION_CODE_OFFSET=2000000000

# Our own module version, raised by hand when module/ changes. Digits are packed into the
# last four places of versionCode, so 5.0.0 on commit 1553 becomes 15535000.
MODULE_VERSION=$(cat "$(dirname "${BASH_SOURCE[0]}")/../MODULE_VERSION")
[[ $MODULE_VERSION =~ ^([1-9])\.([0-9])\.([0-9]{1,2})$ ]] || { echo "Bad MODULE_VERSION: $MODULE_VERSION" >&2; exit 1; }
MODULE_CODE=$((BASH_REMATCH[1] * 1000 + BASH_REMATCH[2] * 100 + 10#${BASH_REMATCH[3]}))
# 26.09 -> 5.0.0-26.09, v2.3.2 -> 5.0.0-2.3.2
module_release() { echo "$MODULE_VERSION-${1#v}"; }
