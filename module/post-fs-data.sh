#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/mount-helper.sh" || exit 0

APK_SRC="$MODDIR/apk/installer.apk"
TARGET_FILE="$(cat "$MODDIR/target_apk" 2>/dev/null)"
PKG="$(cat "$MODDIR/target_pkg" 2>/dev/null)"

mkdir -p "$IX_STATE_DIR" >/dev/null 2>&1
: > "$IX_STATE_DIR/direct_bind.log" 2>/dev/null || true

# Boot-safe primary mechanism: touch only init's mount namespace before
# PackageManager scans system apps. Processes created afterwards inherit it.
# Never nsenter into zygote/system_server during their startup: some ColorOS /
# OxygenOS Android 15 builds are sensitive to mount activity in those namespaces
# while native framework services are still registering.
if [ -f "$APK_SRC" ] && [ -f "$TARGET_FILE" ]; then
    ix_apply_bind_init "$APK_SRC" "$TARGET_FILE" >/dev/null 2>&1 || true
    ix_log "post-fs-data init-only bind complete target=$TARGET_FILE"
else
    ix_log "post-fs-data target unavailable target=$TARGET_FILE"
fi

# Other meta-mount modules may run after this module. Reassert only in PID 1 for
# a short period; no system_server/zygote namespace is entered before boot.
[ -x "$MODDIR/early-guard.sh" ] && "$MODDIR/early-guard.sh" >/dev/null 2>&1 &

exit 0
