#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/mount-helper.sh" || exit 0
. "$MODDIR/adaptive.sh" || exit 0
APK_SRC="$MODDIR/apk/installer.apk"
TARGET_FILE="$(ix_adaptive_target "$(cat "$MODDIR/target_apk" 2>/dev/null)")"
PKG="$(cat "$MODDIR/target_pkg" 2>/dev/null)"
mkdir -p "$IX_STATE_DIR" >/dev/null 2>&1 || exit 0
chmod 0700 "$IX_STATE_DIR" 2>/dev/null || true
[ ! -f "$MODDIR/disable" ] && [ ! -f "$MODDIR/remove" ] || exit 0
MODE="$(ix_adaptive_mode)" || exit 0
: > "$IX_STATE_DIR/direct_bind.log" 2>/dev/null || true
rm -f "$IX_STATE_DIR/boot_bind_ready" "$IX_STATE_DIR/direct_bind_status" 2>/dev/null
ix_log "adaptive: mode=$MODE"
[ "$MODE" = direct ] || exit 0
conflict="$(ix_find_conflict boot "$MODDIR")"
if [ -n "$conflict" ]; then
    ix_runtime_blocked "another installer module is enabled: ${conflict##*/}"
    exit 0
fi
if ! ix_known_package "$PKG" || [ ! -s "$APK_SRC" ] || ! ix_target_kind_pid 1 "$TARGET_FILE" >/dev/null; then
    ix_runtime_blocked "ROM target unavailable or unsafe: $TARGET_FILE"
    exit 0
fi
if [ -n "$(pidof system_server 2>/dev/null)" ]; then
    ix_runtime_blocked "system_server already running; early bind skipped"
    exit 0
fi
if ix_apply_bind_init "$APK_SRC" "$TARGET_FILE" && ix_mark_boot_ready; then
    ix_log "adaptive: initial verified bind complete"
else
    ix_runtime_blocked "initial bind failed: $TARGET_FILE"
fi
exit 0
