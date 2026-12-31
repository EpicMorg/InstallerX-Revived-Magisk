#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/mount-helper.sh" || exit 0
APK_SRC="$MODDIR/apk/installer.apk"
TARGET_FILE="$(cat "$MODDIR/target_apk" 2>/dev/null)"

[ -f "$APK_SRC" ] && [ -n "$TARGET_FILE" ] || exit 0

# PID1-only ordering guard. It catches a parent overlay applied after our
# post-fs-data hook without touching system_server/zygote during boot.
i=0
stable=0
while [ $i -lt 20 ]; do
    if [ -f "$TARGET_FILE" ]; then
        stage="$(ix_prepare_stage "$APK_SRC" 2>/dev/null)"
        if [ -n "$stage" ] && ix_file_matches_pid 1 "$stage" "$TARGET_FILE"; then
            stable=$((stable+1))
        else
            ix_apply_bind_init "$APK_SRC" "$TARGET_FILE" >/dev/null 2>&1 || true
            stable=0
        fi
    fi

    # Once system_server exists and PID1 has stayed correct for several checks,
    # meta-mount ordering is settled; stop generating boot-time work.
    if [ -n "$(pidof system_server 2>/dev/null)" ] && [ $stable -ge 3 ]; then
        break
    fi
    i=$((i+1))
    sleep 1
done
ix_log "early-guard finished mode=init-only iterations=$i stable=$stable"
exit 0
