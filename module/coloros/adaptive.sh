#!/system/bin/sh
# ColorOS-only boot transaction. No automatic reboot, no package removal,
# no signature/SELinux/property changes, no late namespace changes.
ix_adaptive_write() {
    local name="$1" value="$2" tmp
    tmp="$IX_STATE_DIR/$name.new.$$"
    (umask 077; printf '%s\n' "$value" > "$tmp") || return 1
    mv -f "$tmp" "$IX_STATE_DIR/$name"
}
ix_adaptive_mode() {
    local previous mode token
    token="$(ix_boot_token)" || return 1
    [ -n "$token" ] || return 1
    previous="$(cat "$IX_STATE_DIR/adaptive_attempt" 2>/dev/null)"
    case "$previous" in
        "$token "*)
            # Duplicate execution during the same boot must not alter mounts.
            return 1 ;;
        *' direct'|*' existing')
            # Previous attempt did not finish Android's stability check.
            # Do not try another invasive backend automatically.
            mode=stock ;;
        *)
            mode="$(cat "$IX_STATE_DIR/adaptive_next" 2>/dev/null)"
            [ -n "$mode" ] || mode="$(cat "$MODDIR/adaptive_initial" 2>/dev/null)"
            ;;
    esac
    case "$mode" in direct|existing|stock) ;; *) mode=stock ;; esac
    ix_adaptive_write adaptive_attempt "$token $mode" || return 1
    # Crash-safe default. The stable service alone can arm a later attempt.
    ix_adaptive_write adaptive_next stock || return 1
    printf '%s\n' "$mode"
}
ix_adaptive_current() {
    local token record
    token="$(ix_boot_token)" || return 1
    [ -n "$token" ] || return 1
    record="$(cat "$IX_STATE_DIR/adaptive_attempt" 2>/dev/null)"
    case "$record" in
        "$token direct") echo direct ;;
        "$token existing") echo existing ;;
        "$token stock") echo stock ;;
        *) return 1 ;;
    esac
}
ix_adaptive_finish() {
    local mode="$1" next="$2"
    [ "$(ix_adaptive_current)" = "$mode" ] || return 1
    case "$next" in direct|existing|stock) ;; *) return 1 ;; esac
    ix_adaptive_write adaptive_next "$next" || return 1
    rm -f "$IX_STATE_DIR/adaptive_attempt"
}

# Only accept the AOSP layout when PMS actually registered that exact file
# and it is an existing ROM path. No synthetic directory or duplicate APK.
ix_adaptive_target() {
    local original="$1" alt
    alt="$(cat "$IX_STATE_DIR/adaptive_alt_target" 2>/dev/null)"
    case "$alt" in
        /system/priv-app/PackageInstaller/PackageInstaller.apk)
            printf '%s\n' "$alt" ;;
        *) printf '%s\n' "$original" ;;
    esac
}
ix_adaptive_arm_alt() {
    local active="$1" target="$2" pkg="$3"
    [ "$pkg" = com.android.packageinstaller ] || return 1
    [ "$active" = /system/priv-app/PackageInstaller/PackageInstaller.apk ] || return 1
    [ ! -e "$IX_STATE_DIR/adaptive_alt_target" ] || return 1
    ! ix_same_target "$active" "$target" || return 1
    [ "$(ix_target_kind_pid 1 "$active")" = rom ] || return 1
    ix_adaptive_write adaptive_alt_target "$active"
}
