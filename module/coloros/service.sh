#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/mount-helper.sh" || exit 0
. "$MODDIR/adaptive.sh" || exit 0
APK_SRC="$MODDIR/apk/installer.apk"
TARGET_FILE="$(ix_adaptive_target "$(cat "$MODDIR/target_apk" 2>/dev/null)")"
PKG="$(cat "$MODDIR/target_pkg" 2>/dev/null)"
STATUS_OK="InstallerX_Revived application installer is the best of the best ✅"
STATUS_FAIL="InstallerX_Revived application installer is the best of the best 💢"
set_module_desc() {
    sed -i "s|^description=.*|description=$1|" "$MODDIR/module.prop" 2>/dev/null || true
}
enabled() { [ ! -f "$MODDIR/disable" ] && [ ! -f "$MODDIR/remove" ]; }
pm_path_first() {
    pm path "$1" 2>/dev/null | sed -n 's/^package://p' | head -n 1
}
# Roll back old InstallerX copies whose replacement the user confirmed with a volume key
# during installation (preflight.sh). One attempt, only for exactly the same file.
apply_approved_replace() {
    local list="$MODDIR/approved_replace" pkg sum active
    [ -f "$list" ] || return 0
    while read -r pkg sum; do
        active="$(pm_path_first "$pkg")"
        case "$active" in /data/app/*) ;; *) continue ;; esac
        if [ -z "$sum" ] || [ "$(ix_hash "$active")" != "$sum" ]; then
            ix_log "approved replace skipped, the copy has changed: $active"
            continue
        fi
        pm uninstall-system-updates "$pkg" </dev/null >/dev/null 2>&1
        ix_log "approved replace: $pkg $active -> $(pm_path_first "$pkg")"
    done < "$list"
    rm -f "$list"
}
stable_android() {
    local i=0 stable=0 current last=""
    while [ "$i" -lt 240 ]; do
        enabled || return 1
        current="$(pidof system_server 2>/dev/null)"
        if [ "$(getprop sys.boot_completed)" = 1 ] && [ -n "$current" ]; then
            if [ "$current" = "$last" ]; then stable=$((stable+1)); else stable=0; fi
            [ "$stable" -lt 15 ] || return 0
        else
            stable=0
        fi
        last="$current"
        i=$((i+1))
        sleep 1
    done
    return 1
}
known_old_update() {
    local active="$1" old current
    [ "$(cat "$IX_STATE_DIR/runtime_shadow_owned" 2>/dev/null)" = "$PKG" ] || return 1
    old="$(cat "$IX_STATE_DIR/managed_previous_sha256" 2>/dev/null)"
    current="$(ix_hash "$active")"
    [ -n "$old" ] && [ "$old" = "$current" ]
}
# Upgrade only an existing update with proof of ownership. Android verifies
# signatures. Never create a new shadow or remove an OEM/user package.
upgrade_existing() {
    local active="$1" tmp out
    known_old_update "$active" || return 1
    enabled || return 1
    tmp="/data/local/tmp/InstallerX_Revived.adaptive.$$.apk"
    cp "$APK_SRC" "$tmp" || return 1
    chown 2000:2000 "$tmp" 2>/dev/null || true
    chmod 0644 "$tmp" || { rm -f "$tmp"; return 1; }
    chcon u:object_r:shell_data_file:s0 "$tmp" 2>/dev/null || true
    out="$(pm install -r "$tmp" 2>&1)"
    rm -f "$tmp"
    printf '%s\n' "$out" > "$IX_STATE_DIR/runtime_shadow_status"
    echo "$out" | grep -q '^Success' || return 1
    active="$(pm_path_first "$PKG")"
    case "$active" in /data/app/*) ;; *) return 1 ;; esac
    ix_file_matches "$APK_SRC" "$active" || return 1
    ix_hash "$active" > "$IX_STATE_DIR/managed_previous_sha256"
    return 0
}
verify_registered() {
    local active="$1" p
    case "$active" in
        /data/app/*)
            ix_file_matches "$APK_SRC" "$active" || return 1
            ;;
        *)
            ix_boot_ready && ix_same_target "$active" "$TARGET_FILE" || return 1
            # Verify only; never repair or enter a namespace to change mounts.
            ix_core_namespaces_ok "$APK_SRC" "$TARGET_FILE" || return 1
            for p in $(ix_package_pids "$PKG"); do
                ix_namespace_ok "$p" "$APK_SRC" "$TARGET_FILE" || return 1
            done
            ;;
    esac
    return 0
}
resolver_for_apk() {
    cmd package resolve-activity --brief --user 0 -a android.intent.action.VIEW -c android.intent.category.DEFAULT -t application/vnd.android.package-archive -d content://installerx.revived/test.apk 2>/dev/null | tail -n 1
}
MODE="$(ix_adaptive_current)" || exit 0
stable_android || { ix_log "adaptive: Android stability timeout; next boot stock"; exit 0; }
enabled || exit 0
NEXT=stock
RETRY_ARMED=0
RESULT="stock fallback; no changes"
apply_approved_replace
ACTIVE="$(pm_path_first "$PKG")"
RESOLVER="$(resolver_for_apk)"
conflict="$(ix_find_conflict boot "$MODDIR")"
if [ -n "$conflict" ]; then
    RESULT="conflicting installer module; unchanged"
elif ! ix_known_package "$PKG" || [ ! -s "$APK_SRC" ]; then
    RESULT="invalid package or payload; unchanged"
else
    case "$MODE" in
        existing)
            case "$ACTIVE" in
                /data/app/*)
                    if ix_file_matches "$APK_SRC" "$ACTIVE"; then
                        NEXT=existing; RESULT="verified existing update"
                    elif known_old_update "$ACTIVE"; then
                        if upgrade_existing; then
                            NEXT=existing; RESULT="verified existing update upgraded"
                        else
                            RESULT="existing update rejected; unchanged"
                        fi
                    else
                        RESULT="foreign update; unchanged"
                    fi ;;
                /system/*|/system_ext/*|/product/*|/my_product/*|/mnt/vendor/my_product/*|/mnt/my_product/*)
                    # Normal stock boot completed. One direct attempt can be
                    # armed for the next USER-requested reboot.
                    if ix_same_target "$ACTIVE" "$TARGET_FILE" && ix_target_kind_pid 1 "$TARGET_FILE" >/dev/null; then
                        NEXT=direct; RESULT="existing update absent; direct mode on next reboot"
                    else
                        RESULT="registered ROM path changed; unchanged"
                    fi ;;
                *) RESULT="package path unavailable; unchanged" ;;
            esac ;;
        direct)
            if verify_registered "$ACTIVE"; then
                case "$ACTIVE" in /data/app/*) NEXT=existing ;; *) NEXT=direct ;; esac
                RESULT="verified active payload"
            elif ix_adaptive_arm_alt "$ACTIVE" "$TARGET_FILE" "$PKG"; then
                NEXT=direct; RETRY_ARMED=1
                RESULT="registered real AOSP layout; one alternate attempt on next reboot"
            else
                RESULT="direct payload mismatch; next boot stock"
            fi ;;
        stock)
            # Stock is terminal after an unconfirmed boot or a foreign update.
            # If the identical APK survived as a valid data update, reuse it.
            case "$ACTIVE" in
                /data/app/*)
                    if ix_file_matches "$APK_SRC" "$ACTIVE"; then
                        NEXT=existing; RESULT="verified existing update recovered"
                    fi ;;
            esac ;;
    esac
fi
ACTIVE="$(pm_path_first "$PKG")"
RESOLVER="$(resolver_for_apk)"
# Distinguish OS stability, active APK bytes, and the published resolver.
OK=0
if [ "$NEXT" = existing ] || { [ "$NEXT" = direct ] && [ "$MODE" = direct ]; }; then
    if verify_registered "$ACTIVE"; then
        case "$RESOLVER" in
            "$PKG"/com.rosan.installer.*|"$PKG"/.com.rosan.installer.*) OK=1 ;;
            "$PKG"/*) RESULT="$RESULT; resolver needs verification" ;;
            *) RESULT="$RESULT; APK resolver not InstallerX" ;;
        esac
    fi
fi
# If APK matched but no resolver was verified, do not report success.
if [ "$OK" -eq 1 ]; then
    rm -f "$MODDIR/bootguard_reason"
    set_module_desc "$STATUS_OK"
else
    printf '%s\n' "$RESULT" > "$MODDIR/bootguard_reason"
    set_module_desc "$STATUS_FAIL"
    # Do not persist a failing direct mount across reboots.
    [ "$MODE" != direct ] || [ "$RETRY_ARMED" = 1 ] || NEXT=stock
fi
{
    echo "version=$(sed -n 's/^version=//p' "$MODDIR/module.prop")"
    echo "mode=$MODE"
    echo "next_mode=$NEXT"
    echo "android_boot_stable=1"
    echo "package=$PKG"
    echo "target=$TARGET_FILE"
    echo "pm_path=$ACTIVE"
    echo "apk_view_resolver=$RESOLVER"
    echo "installer_verified=$OK"
    echo "result=$RESULT"
} > "$IX_STATE_DIR/compat_report"
chmod 0600 "$IX_STATE_DIR/compat_report" 2>/dev/null || true
ix_adaptive_finish "$MODE" "$NEXT" || exit 0
ix_log "adaptive: stable=1 active=$OK mode=$MODE next=$NEXT result=$RESULT"
exit 0
