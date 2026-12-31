# Sourced by customize.sh before anything on the device is changed.
# Finds other InstallerX modules and InstallerX copies in /data/app that this payload
# cannot update (another signing key or a newer version), asks once, and after a
# successful installation schedules their removal and reboots.
IX_MODULES_DIR="${IX_MODULES_DIR:-/data/adb/modules}"
IX_KEY_TIMEOUT="${IX_KEY_TIMEOUT:-30}"
PF_REMOVE=""    # newline separated module directories
PF_REPLACE=""   # lines "<package> <sha256 of the old copy>"

# 0 = Volume Up, 1 = Volume Down, 2 = no key before the timeout.
pf_wait_key() {
    local end ev
    end=$(( $(date +%s) + IX_KEY_TIMEOUT ))
    while [ "$(date +%s)" -lt "$end" ]; do
        ev="$(timeout 1 getevent -lqc 1 2>/dev/null)"
        case "$ev" in
            *KEY_VOLUMEUP*DOWN*) return 0 ;;
            *KEY_VOLUMEDOWN*DOWN*) return 1 ;;
        esac
    done
    return 2
}

pf_prop() { sed -n "s/^$2=//p" "$1/module.prop" 2>/dev/null | head -n 1; }

# Modules with another id would be installed next to this one and fight for the same APK.
pf_find_modules() {
    local m id name
    for m in "$IX_MODULES_DIR"/* "${IX_MODULES_DIR}_update"/*; do
        [ -f "$m/module.prop" ] || continue
        [ -f "$m/disable" ] && continue
        id="$(pf_prop "$m" id)"; name="$(pf_prop "$m" name)"
        [ "$id" = InstallerX_Revived ] && continue
        case "$id" in
            # com.android.packageinstaller is the id of ByteJuno/InstallerX-Revived-AOSP-Module.
            com.android.packageinstaller|com.google.android.packageinstaller|com.miui.packageinstaller) ;;
            *) echo "$name" | grep -qiE 'installerx[ _-]*revived' || continue ;;
        esac
        PF_REMOVE="$PF_REMOVE$m
"
        ui_print "! Conflicting module: $name $(pf_prop "$m" version) (id $id)"
    done
}

pf_find_copies() {
    local new_code new_cert own="$IX_MODULES_DIR/InstallerX_Revived" pkg path info code cert why sum
    new_code="$(cat "$MODPATH/payload_version_code" 2>/dev/null)"
    new_cert="$(cat "$MODPATH/payload_cert_hash" 2>/dev/null)"
    [ -f "$own/module.prop" ] && ui_print "- Installed module: $(pf_prop "$own" version) by $(pf_prop "$own" author)"

    for pkg in com.android.packageinstaller com.google.android.packageinstaller com.miui.packageinstaller; do
        path="$(pm path "$pkg" 2>/dev/null | sed -n 's/^package://p' | head -n 1)"
        case "$path" in /data/app/*) ;; *) continue ;; esac
        info="$(dumpsys package "$pkg" 2>/dev/null)"
        # An ordinary ROM installer update is not ours to touch.
        echo "$info" | grep -q 'com\.rosan\.installer' || continue
        # The first match is the active package, the hidden system one goes later.
        code="$(echo "$info" | sed -n 's/^ *versionCode=\([0-9]*\).*/\1/p' | head -n 1)"
        cert="$(echo "$info" | sed -n 's/^ *signatures=[^[]*\[\([0-9a-f]*\).*/\1/p' | head -n 1)"
        why=""
        [ -n "$cert" ] && [ "$cert" = "$new_cert" ] || why="signed with another key"
        if [ -n "$code" ] && [ -n "$new_code" ] && [ "$code" -gt "$new_code" ]; then
            why="${why:+$why, }newer than this build ($code > $new_code)"
        fi
        [ -n "$why" ] || continue
        sum="$(sha256sum "$path" 2>/dev/null | cut -d ' ' -f 1)"
        [ -n "$sum" ] || abort "- Could not read the installed InstallerX: $path"
        PF_REPLACE="$PF_REPLACE$pkg $sum
"
        ui_print "! Installed InstallerX cannot be updated in place ($pkg):"
        ui_print "  $why"
    done
}

pf_ask() {
    [ -n "$PF_REMOVE$PF_REPLACE" ] || return 0
    ui_print " "
    ui_print "  If you continue:"
    [ -z "$PF_REMOVE" ] || ui_print "  * conflicting modules will be removed"
    [ -z "$PF_REPLACE" ] || ui_print "  * the old InstallerX will be replaced, its settings may be reset"
    ui_print "  * the device will REBOOT 5 seconds after installation"
    ui_print " "
    ui_print "  Volume Up   = continue"
    ui_print "  Volume Down = cancel"
    ui_print "  No key for ${IX_KEY_TIMEOUT}s = cancel"
    pf_wait_key
    case $? in
        0) ui_print "- Volume Up: continuing" ;;
        1) abort "- Cancelled, nothing was changed" ;;
        *) abort "- No key pressed, cancelled, nothing was changed" ;;
    esac
}

pf_is_removed() { printf '%s' "$PF_REMOVE" | grep -Fxq "$1"; }

# Does the ROM itself have this file, without the module mounted over it? Checked in
# a private mount namespace. Any failure means "unknown" and is treated as "no".
pf_rom_has() {
    local real
    real="$(readlink -f "$1" 2>/dev/null)"
    [ -n "$real" ] || return 1
    # shellcheck disable=SC2016
    unshare -m sh -c '
        mount --make-rprivate / || exit 1
        p="$1"
        while [ -n "$p" ]; do
            fs="$(awk -v p="$p" "\$2 == p { t = \$3 } END { print t }" /proc/mounts)"
            case "$p:$fs" in
                *:) p="${p%/*}"; continue ;;
                "$1":*|*:tmpfs|*:overlay) umount -l "$p" || exit 1 ;;
                *) break ;;
            esac
        done
        [ -s "$1" ]
    ' sh "$real" >/dev/null 2>&1
}

pf_mark_removed() {
    local m
    printf '%s' "$PF_REMOVE" | while IFS= read -r m; do
        touch "$m/disable" "$m/remove" || ui_print "! Could not mark for removal: $m"
    done
}

pf_reboot() {
    ui_print "- Rebooting in 5 seconds"
    sync
    # Detached, so that the root manager can finish the installation first.
    setsid sh -c 'sleep 5; sync; svc power reboot || reboot' </dev/null >/dev/null 2>&1 &
}

# The target was chosen while the conflicting module was still mounted. If its APK
# does not exist in the ROM, it has to be chosen again without that module.
pf_check_target() {
    [ -n "$PF_REMOVE" ] || return 0
    pf_rom_has "$(cat "$MODPATH/target_apk" 2>/dev/null)" && return 0
    pf_second_pass
}

pf_second_pass() {
    pf_mark_removed
    ui_print "! The ROM installer is hidden by the conflicting module"
    pf_reboot
    abort "- Flash this zip once more after the reboot"
}

# Last step of a successful installation. The old copy is replaced by service.sh after
# the reboot, when the old module is no longer mounted.
pf_finish() {
    [ -n "$PF_REMOVE$PF_REPLACE" ] || return 0
    if [ -n "$PF_REPLACE" ]; then
        printf '%s' "$PF_REPLACE" > "$MODPATH/approved_replace" || abort "- Could not save the replacement list"
    fi
    pf_mark_removed
    pf_reboot
}
