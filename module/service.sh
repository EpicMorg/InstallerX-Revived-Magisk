#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/mount-helper.sh" || exit 0

STATUS_OK="InstallerX_Revived application installer is the best of the best ✅"
STATUS_FAIL="InstallerX_Revived application installer is the best of the best 💢"
APK_SRC="$MODDIR/apk/installer.apk"
TARGET_FILE="$(cat "$MODDIR/target_apk" 2>/dev/null)"
PKG="$(cat "$MODDIR/target_pkg" 2>/dev/null)"
SHADOW_OWNER_FILE="$IX_STATE_DIR/runtime_shadow_owned"
SHADOW_STATUS_FILE="$IX_STATE_DIR/runtime_shadow_status"
TMP_APK="/data/local/tmp/InstallerX_Revived.runtime.apk"

set_module_desc() {
    [ -f "$MODDIR/module.prop" ] || return 0
    sed -i "s|^description=.*|description=$1|" "$MODDIR/module.prop" 2>/dev/null || true
}

pm_path_first() {
    local p
    p="$(pm path "$1" 2>/dev/null | sed 's/^package://' | grep -m1 '/base\.apk$')"
    [ -z "$p" ] && p="$(pm path "$1" 2>/dev/null | sed 's/^package://' | head -n1)"
    [ -n "$p" ] && echo "$p"
}

prepare_pm_source() {
    [ -f "$APK_SRC" ] || return 1
    rm -f "$TMP_APK" >/dev/null 2>&1
    cp -f "$APK_SRC" "$TMP_APK" >/dev/null 2>&1 || return 1
    chown 2000:2000 "$TMP_APK" >/dev/null 2>&1 || true
    chmod 0644 "$TMP_APK" >/dev/null 2>&1 || true
    chcon u:object_r:shell_data_file:s0 "$TMP_APK" >/dev/null 2>&1 || true
    echo "$TMP_APK"
}

is_verified_previous_shadow() {
    local active="$1" expected actual
    [ "$(cat "$SHADOW_OWNER_FILE" 2>/dev/null)" = "$PKG" ] || return 1
    expected="$(cat "$IX_STATE_DIR/managed_previous_sha256" 2>/dev/null)"
    [ -n "$expected" ] || return 1
    actual="$(ix_hash "$active")"
    [ -n "$actual" ] && [ "$actual" = "$expected" ]
}

ensure_runtime_shadow() {
    local active tmp out j
    [ -n "$PKG" ] && [ -f "$APK_SRC" ] || return 1
    active="$(pm_path_first "$PKG")"
    [ -n "$active" ] || { echo "no-active-path" > "$SHADOW_STATUS_FILE"; return 1; }

    case "$active" in
        /data/app/*)
            if ix_file_matches "$APK_SRC" "$active"; then
                echo "active:$active" > "$SHADOW_STATUS_FILE"
                ix_log "runtime-shadow already active path=$active"
                return 0
            fi
            if ! is_verified_previous_shadow "$active"; then
                echo "foreign-data-update:$active" > "$SHADOW_STATUS_FILE"
                ix_log "runtime-shadow skipped unverified /data update path=$active"
                return 2
            fi
            ix_log "runtime-shadow: verified previous InstallerX update; requesting signature-checked pm -r"
            ;;
    esac

    [ "$(getprop sys.boot_completed)" = "1" ] || return 1
    cmd package list packages "$PKG" 2>/dev/null | grep -q "^package:$PKG$" || return 1

    tmp="$(prepare_pm_source)" || return 1
    # PackageManager checks signatures/version and rejects incompatible APKs.
    # No uninstall-system-updates, data wipe, or raw /data/app replacement.
    out="$(pm install -r "$tmp" 2>&1)"
    rm -f "$tmp" >/dev/null 2>&1

    if echo "$out" | grep -q '^Success'; then
        echo "$PKG" > "$SHADOW_OWNER_FILE" 2>/dev/null
        chmod 0600 "$SHADOW_OWNER_FILE" >/dev/null 2>&1 || true
        j=0
        while [ $j -lt 20 ]; do
            active="$(pm_path_first "$PKG")"
            case "$active" in
                /data/app/*)
                    if ix_file_matches "$APK_SRC" "$active"; then
                        echo "installed:$active" > "$SHADOW_STATUS_FILE"
                        ix_hash "$active" > "$IX_STATE_DIR/managed_previous_sha256" 2>/dev/null || true
                        chmod 0600 "$IX_STATE_DIR/managed_previous_sha256" >/dev/null 2>&1 || true
                        ix_log "runtime-shadow installed path=$active"
                        am force-stop "$PKG" >/dev/null 2>&1 || true
                        return 0
                    fi
                    ;;
            esac
            j=$((j+1))
            sleep 1
        done
        echo "install-not-active:${active:-unknown}" > "$SHADOW_STATUS_FILE"
        ix_log "runtime-shadow install returned Success but path not active: ${active:-unknown}"
        return 1
    fi

    printf '%s\n' "install-failed:$out" > "$SHADOW_STATUS_FILE" 2>/dev/null
    ix_log "runtime-shadow unavailable: $out"
    return 1
}

verify_running_package() {
    local p bad=0
    for p in $(ix_package_pids "$PKG"); do
        if ! ix_namespace_ok "$p" "$APK_SRC" "$TARGET_FILE"; then
            ix_log "package namespace mismatch pid=$p; repairing"
            ix_apply_bind_all "$APK_SRC" "$TARGET_FILE" "$PKG" >/dev/null 2>&1 || true
            if ! ix_namespace_ok "$p" "$APK_SRC" "$TARGET_FILE"; then
                bad=1
            fi
        fi
    done
    return $bad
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

write_compat_report() {
    local out="$IX_STATE_DIR/compat_report" p ns cmd state t seen=" "
    {
        echo "version=$(grep -m1 '^version=' "$MODDIR/module.prop" 2>/dev/null | cut -d= -f2-)"
        echo "root_manager=$(cat "$MODDIR/root_manager" 2>/dev/null)"
        echo "engine=$(cat "$MODDIR/engine" 2>/dev/null)"
        echo "package=$PKG"
        echo "target=$TARGET_FILE"
        echo "pm_path=$(pm_path_first "$PKG")"
        resolver="$(cmd package resolve-activity --brief --user 0 -a android.intent.action.VIEW -c android.intent.category.DEFAULT -t application/vnd.android.package-archive -d content://installerx.revived/test.apk 2>/dev/null | tail -n 1)"
        echo "apk_view_resolver=${resolver:-unknown}"
        echo "boot_completed=$(getprop sys.boot_completed)"
        for t in $(ix_target_aliases "$TARGET_FILE"); do
            echo "target_alias=$t"
        done
        for p in 1 $(ix_named_pids) $(ix_package_pids "$PKG"); do
            [ -d "/proc/$p" ] || continue
            ns="$(ix_ns_id "$p")"
            [ -n "$ns" ] || continue
            case "$seen" in *" $ns "*) continue ;; esac
            seen="$seen$ns "
            cmd="$(tr '\000' ' ' < "/proc/$p/cmdline" 2>/dev/null | awk '{print $1}')"
            if ix_namespace_ok "$p" "$APK_SRC" "$TARGET_FILE"; then state=OK; else state=FAIL; fi
            echo "namespace pid=$p ns=$ns cmd=$cmd payload=$state"
        done
    } > "$out" 2>/dev/null
    chmod 0600 "$out" >/dev/null 2>&1 || true
}

mkdir -p "$IX_STATE_DIR" >/dev/null 2>&1

# Boot-safe stage: do not enter or modify zygote/system_server mount namespaces
# while Android is starting. The post-fs-data PID1 bind is inherited by normal
# framework processes and is sufficient for the PackageManager system-app scan.
# This avoids ColorOS/OxygenOS Android 15 watchdog bootloops seen while native
# framework services (notably SensorService) are still registering.
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $i -lt 240 ]; do
    i=$((i+1))
    sleep 1
done

if [ "$(getprop sys.boot_completed)" != "1" ]; then
    ix_log "service deferred: boot_completed not reached; no runtime namespace mounts attempted"
    exit 0
fi

# Android is fully booted now. Reassert only PID1 once in case a late meta-mount
# covered the exact APK after post-fs-data. Runtime isolation is handled below by
# the /data/app updated-system-app copy, which is namespace independent.
[ -f "$TARGET_FILE" ] && ix_apply_bind_init "$APK_SRC" "$TARGET_FILE" >/dev/null 2>&1 || true

# Stage 3: make the active runtime code independent from all systemless mount
# namespaces. The exact-file bind remains the system/base copy seen by PMS at
# boot (and therefore preserves system/priv-app identity and permissions), but
# after Android is fully up we install the exact same signed payload as the
# updated-system-app copy under /data/app. Future launches from file managers,
# browsers, Sharesheet, PackageInstaller sessions, etc. then load classes from
# /data/app, which Magisk/KSU/APatch module hiding does not unmount.
#
# This is intentionally attempted even when core namespaces look healthy: a
# root manager can create a new clean per-app namespace hours later, when the
# user taps an APK. A boot-time namespace check cannot predict that event.
apply_approved_replace
shadow_try=0
while [ $shadow_try -lt 5 ]; do
    ACTIVE="$(pm_path_first "$PKG")"
    case "$ACTIVE" in
        /data/app/*)
            if ix_file_matches "$APK_SRC" "$ACTIVE"; then
                ix_log "runtime-shadow primary path already active: $ACTIVE"
                break
            fi
            # Only a previous runtime copy verified against a saved hash may be
            # upgraded. Signatures are checked by PackageManager itself.
            if is_verified_previous_shadow "$ACTIVE"; then
                ix_log "runtime-shadow primary: proven old InstallerX update, attempting safe upgrade"
                # A signature rejection cannot improve by retrying the same
                # APK. Keep the old active update untouched and report failure.
                ensure_runtime_shadow
                break
            else
                ix_log "runtime-shadow primary skipped foreign data update: $ACTIVE"
                break
            fi
            ;;
        /system/*|/product/*|/system_ext/*|/vendor/*|/odm/*|/my_product/*)
            ix_log "runtime-shadow primary attempt $((shadow_try+1)) from system base: $ACTIVE"
            if ensure_runtime_shadow; then
                break
            fi
            # Retry only transient PackageManager readiness errors, not a
            # verified install rejection (e.g. signatures differ).
            if grep -q '^install-failed:' "$SHADOW_STATUS_FILE" 2>/dev/null; then
                break
            fi
            ;;
        *)
            ix_log "runtime-shadow waiting for PackageManager path (attempt $((shadow_try+1)))"
            ;;
    esac
    shadow_try=$((shadow_try+1))
    sleep 2
done

# Re-assert the system/base bind after package installation in PID1 only. If
# the runtime shadow failed, namespace-specific repair is allowed now because the
# system has already completed boot and can no longer trigger the early watchdog.
[ -f "$TARGET_FILE" ] && ix_apply_bind_init "$APK_SRC" "$TARGET_FILE" >/dev/null 2>&1 || true
ACTIVE_AFTER_SHADOW="$(pm_path_first "$PKG")"
case "$ACTIVE_AFTER_SHADOW" in
    /data/app/*)
        if ! ix_file_matches "$APK_SRC" "$ACTIVE_AFTER_SHADOW"; then
            ix_log "post-boot fallback: foreign data update active; namespace repair skipped"
        fi
        ;;
    /system/*|/product/*|/system_ext/*|/vendor/*|/odm/*|/my_product/*)
        ix_log "post-boot fallback: system APK registered; repairing runtime namespaces"
        ix_apply_bind_all "$APK_SRC" "$TARGET_FILE" "$PKG" >/dev/null 2>&1 || true
        ;;
    *)
        ix_log "post-boot fallback: package absent; no runtime namespace changes"
        ;;
esac

# Best-effort component enable/reset. Installing the /data update normally
# reparses all intent filters; these calls fix ROMs that carry a disabled state
# for the old stock installer component across replacement.
pm enable --user 0 "$PKG/com.rosan.installer.ui.activity.InstallerActivity" >/dev/null 2>&1 || true
cmd package compile --reset "$PKG" >/dev/null 2>&1 || true

ACTIVE="$(pm_path_first "$PKG")"
BOOT_OK=0
REASON=""

case "$ACTIVE" in
    /data/app/*)
        if ix_file_matches "$APK_SRC" "$ACTIVE"; then
            BOOT_OK=1
            REASON="runtime shadow active: $ACTIVE"
        else
            REASON="foreign /data app is active: $ACTIVE"
        fi
        ;;
    /system/*|/product/*|/system_ext/*|/vendor/*|/odm/*|/my_product/*)
        if ix_core_namespaces_ok "$APK_SRC" "$TARGET_FILE" && verify_running_package; then
            BOOT_OK=1
            REASON="universal exact APK bind active: $TARGET_FILE"
        else
            REASON="one or more runtime namespaces do not see InstallerX: $TARGET_FILE"
        fi
        ;;
    *)
        # A valid mount does not mean PackageManager registered the package.
        # Do not report false success for an unregistered/dormant ROM target.
        REASON="PackageManager path unavailable for $PKG: ${ACTIVE:-none}"
        ;;
esac

write_compat_report

if [ $BOOT_OK -eq 1 ]; then
    rm -f "$MODDIR/disable" "$MODDIR/bootguard_reason" >/dev/null 2>&1
    set_module_desc "$STATUS_OK"
    ix_log "bootguard OK: $REASON"
else
    # Never create a boot loop by disabling/re-enabling mount layouts behind the
    # user's back. Leave diagnostics and keep the module recoverable by action.
    printf '%s\n' "$REASON" > "$MODDIR/bootguard_reason" 2>/dev/null
    set_module_desc "$STATUS_FAIL"
    ix_log "bootguard FAIL: $REASON"
fi

exit 0
