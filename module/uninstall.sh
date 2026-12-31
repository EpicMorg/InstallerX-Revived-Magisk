#!/system/bin/sh
MODDIR=${0%/*}
[ -f "$MODDIR/mount-helper.sh" ] && . "$MODDIR/mount-helper.sh"
IX_STATE_DIR="${IX_STATE_DIR:-/data/adb/installerx_revived}"
APK_SRC="$MODDIR/apk/installer.apk"
PKG="$(cat "$MODDIR/target_pkg" 2>/dev/null)"
TARGET_FILE="$(cat "$MODDIR/target_apk" 2>/dev/null)"
OWNER="$IX_STATE_DIR/runtime_shadow_owned"

pm_path_first() {
    local p
    p="$(pm path "$1" 2>/dev/null | sed 's/^package://' | grep -m1 '/base\.apk$')"
    [ -z "$p" ] && p="$(pm path "$1" 2>/dev/null | sed 's/^package://' | head -n1)"
    [ -n "$p" ] && echo "$p"
}

payload_matches() {
    [ -f "$1" ] && [ -f "$2" ] || return 1
    if command -v cmp >/dev/null 2>&1; then cmp -s "$1" "$2"; return $?; fi
    [ "$(sha256sum "$1" 2>/dev/null | awk '{print $1}')" = "$(sha256sum "$2" 2>/dev/null | awk '{print $1}')" ]
}

# Stop the package before removing either code path.
[ -n "$PKG" ] && am force-stop "$PKG" >/dev/null 2>&1 || true

# Revert only a /data/app shadow that this module positively owns and that still
# matches the module payload. A later OEM/user update is left untouched.
if [ -n "$PKG" ] && [ -f "$OWNER" ] && [ "$(cat "$OWNER" 2>/dev/null)" = "$PKG" ]; then
    ACTIVE="$(pm_path_first "$PKG")"
    case "$ACTIVE" in
        /data/app/*)
            if payload_matches "$APK_SRC" "$ACTIVE"; then
                HELP="$(cmd package help 2>/dev/null)"
                if echo "$HELP" | grep -q 'uninstall-system-updates'; then
                    cmd package uninstall-system-updates "$PKG" >/dev/null 2>&1 || pm uninstall -k "$PKG" >/dev/null 2>&1 || true
                else
                    pm uninstall -k "$PKG" >/dev/null 2>&1 || true
                fi
            fi
            ;;
    esac
fi

# Remove the untracked exact bind from all namespaces we can reach.
if command -v ix_unmount_all >/dev/null 2>&1; then
    ix_unmount_all "$TARGET_FILE" "$PKG" >/dev/null 2>&1 || true
fi
rm -rf /dev/.installerx_revived >/dev/null 2>&1

# Remove stale Mountify allowlisting created by older InstallerX builds.
MOUNTIFY_LIST="/data/adb/mountify/modules.txt"
if [ -f "$MOUNTIFY_LIST" ]; then
    TMP="${MOUNTIFY_LIST}.installerx.$$"
    grep -vxF 'InstallerX_Revived' "$MOUNTIFY_LIST" > "$TMP" 2>/dev/null || : > "$TMP"
    cat "$TMP" > "$MOUNTIFY_LIST" 2>/dev/null || true
    rm -f "$TMP" >/dev/null 2>&1
fi

for pkg in com.miui.packageinstaller com.google.android.packageinstaller com.android.packageinstaller; do
    am force-stop "$pkg" >/dev/null 2>&1 || true
    cmd package compile --reset "$pkg" >/dev/null 2>&1 || true
done

for d in /data/resource-cache /data/system/package_cache; do
    [ -d "$d" ] || continue
    find "$d" -maxdepth 3 \( -iname '*packageinstaller*' -o -iname '*googlepackageinstaller*' -o -iname '*miuipackageinstaller*' -o -iname '*androidpackageinstaller*' \) -exec rm -rf {} + 2>/dev/null
done

rm -rf "$IX_STATE_DIR" >/dev/null 2>&1
exit 0
