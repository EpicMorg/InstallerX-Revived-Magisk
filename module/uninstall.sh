#!/system/bin/sh
MODDIR=${0%/*}
[ -f "$MODDIR/mount-helper.sh" ] && . "$MODDIR/mount-helper.sh"
IX_STATE_DIR="${IX_STATE_DIR:-/data/adb/installerx_revived}"
APK_SRC="$MODDIR/apk/installer.apk"
PKG="$(cat "$MODDIR/target_pkg" 2>/dev/null)"
TARGET_FILE="$(cat "$MODDIR/target_apk" 2>/dev/null)"

# Stop the package before removing either code path.
[ -n "$PKG" ] && am force-stop "$PKG" >/dev/null 2>&1 || true

# Root managers run this script early at boot, when PackageManager is not available yet,
# and delete the module right after it. The /data/app copy is therefore rolled back by a
# one-shot service.d script, and only if it is still byte for byte our payload.
CLEANUP_DIR="${CLEANUP_DIR:-/data/adb/service.d}"
CLEANUP="$CLEANUP_DIR/installerx_revived_cleanup.sh"
SUM="$(sha256sum "$APK_SRC" 2>/dev/null | cut -d ' ' -f 1)"
if [ -n "$PKG" ] && [ -n "$SUM" ] && mkdir -p "$CLEANUP_DIR"; then
    {
        echo '#!/system/bin/sh'
        echo "PKG='$PKG'"
        echo "SUM='$SUM'"
        cat <<'EOF'
# Left by the removed InstallerX Revived module, deletes itself.
rm -f "$0"
i=0
while [ "$(getprop sys.boot_completed)" != 1 ]; do
    i=$((i + 1)); [ "$i" -lt 300 ] || exit 0
    sleep 2
done
# Installed again in the meantime: the copy is in use.
[ -d /data/adb/modules/InstallerX_Revived ] && exit 0
active="$(pm path "$PKG" 2>/dev/null | sed -n 's/^package://p' | head -n 1)"
case "$active" in /data/app/*) ;; *) exit 0 ;; esac
[ "$(sha256sum "$active" | cut -d ' ' -f 1)" = "$SUM" ] || exit 0
pm uninstall-system-updates "$PKG" >/dev/null 2>&1
log -t InstallerX_Revived "removed module: $PKG restored to $(pm path "$PKG" 2>/dev/null | head -n 1)"
EOF
    } > "$CLEANUP"
    chmod 0755 "$CLEANUP"
    # Removed from a running system: there is no reason to wait for a reboot.
    [ "$(getprop sys.boot_completed)" = 1 ] && sh "$CLEANUP" </dev/null >/dev/null 2>&1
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
