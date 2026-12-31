#!/system/bin/sh

IX_STATE_DIR="/data/adb/installerx_revived"
IX_STAGE_DIR="/dev/.installerx_revived"
IX_STAGE_APK="$IX_STAGE_DIR/installer.apk"
IX_TAG="InstallerX_Revived"
IX_GUARD="$MODDIR/target-guard.sh"
[ -f "$IX_GUARD" ] && . "$IX_GUARD" || return 1

ix_log() {
    local msg="$*"
    mkdir -p "$IX_STATE_DIR" >/dev/null 2>&1 || true
    command -v log >/dev/null 2>&1 && log -t "$IX_TAG" "$msg" >/dev/null 2>&1
    echo "$msg" >> "$IX_STATE_DIR/direct_bind.log" 2>/dev/null || true
}

ix_hash() {
    local f="$1"
    [ -f "$f" ] || return 1
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$f" 2>/dev/null | awk '{print $1}'
        return
    fi
    if command -v busybox >/dev/null 2>&1; then
        busybox sha256sum "$f" 2>/dev/null | awk '{print $1}'
        return
    fi
    return 1
}

ix_file_matches() {
    local a="$1" b="$2" ha hb
    [ -f "$a" ] && [ -f "$b" ] || return 1
    if command -v cmp >/dev/null 2>&1; then
        cmp -s "$a" "$b"
        return $?
    fi
    ha="$(ix_hash "$a")"
    hb="$(ix_hash "$b")"
    [ -n "$ha" ] && [ "$ha" = "$hb" ]
}

ix_prepare_stage() {
    local src="$1" ctx="" oldhash newhash
    [ -f "$src" ] || return 1
    mkdir -p "$IX_STATE_DIR" "$IX_STAGE_DIR" >/dev/null 2>&1 || return 1

    # Do not rewrite the staging inode when it already contains the payload.
    # Existing bind mounts keep pointing at this inode across later checks.
    if [ -f "$IX_STAGE_APK" ] && ix_file_matches "$src" "$IX_STAGE_APK"; then
        echo "$IX_STAGE_APK"
        return 0
    fi

    rm -f "$IX_STAGE_APK.new" >/dev/null 2>&1
    cp -f "$src" "$IX_STAGE_APK.new" >/dev/null 2>&1 || return 1
    chown 0:0 "$IX_STAGE_APK.new" >/dev/null 2>&1 || true
    chmod 0644 "$IX_STAGE_APK.new" >/dev/null 2>&1 || true
    chcon u:object_r:system_file:s0 "$IX_STAGE_APK.new" >/dev/null 2>&1 || true
    mv -f "$IX_STAGE_APK.new" "$IX_STAGE_APK" >/dev/null 2>&1 || return 1

    # Prefer a system_file-labelled source where the ROM exposes labels.
    ctx="$(ls -Zd "$IX_STAGE_APK" 2>/dev/null)"
    if echo "$ctx" | grep -q 'u:object_r:system_file:s0'; then
        echo "$IX_STAGE_APK"
        return 0
    fi
    ctx="$(ls -Zd "$src" 2>/dev/null)"
    if echo "$ctx" | grep -q 'u:object_r:system_file:s0'; then
        echo "$src"
        return 0
    fi

    echo "$IX_STAGE_APK"
    return 0
}

ix_ns_id() {
    readlink "/proc/$1/ns/mnt" 2>/dev/null
}

ix_exec_pid() {
    local pid="$1"
    shift
    [ -d "/proc/$pid" ] || return 1

    local want have bb
    want="$(ix_ns_id "$pid")"
    have="$(ix_ns_id $$)"
    [ -n "$want" ] && [ -n "$have" ] || return 1
    if [ "$want" = "$have" ]; then
        "$@"
        return $?
    fi
    if command -v nsenter >/dev/null 2>&1; then
        nsenter -t "$pid" -m -- "$@"
        return $?
    fi
    if command -v busybox >/dev/null 2>&1; then
        busybox nsenter -t "$pid" -m -- "$@"
        return $?
    fi
    for bb in /data/adb/magisk/busybox /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox; do
        [ -x "$bb" ] || continue
        "$bb" nsenter -t "$pid" -m -- "$@"
        return $?
    done
    return 127
}

ix_exact_mount_present_pid() {
    local pid="$1" target="$2"
    ix_exec_pid "$pid" sh -c 'awk -v t="$1" '\''$5==t{f=1} END{exit !f}'\'' /proc/self/mountinfo' sh "$target" >/dev/null 2>&1
}

ix_file_matches_pid() {
    local pid="$1" src="$2" target="$3"
    ix_exec_pid "$pid" sh -c '
        s="$1"; t="$2"
        [ -f "$t" ] || exit 1
        if [ ! -f "$s" ] && [ -f "/proc/1/root$s" ]; then s="/proc/1/root$s"; fi
        [ -f "$s" ] || exit 1
        if command -v cmp >/dev/null 2>&1; then cmp -s "$s" "$t"; exit $?; fi
        if command -v sha256sum >/dev/null 2>&1; then
            a="$(sha256sum "$s" 2>/dev/null | awk "{print \\$1}")"
            b="$(sha256sum "$t" 2>/dev/null | awk "{print \\$1}")"
            [ -n "$a" ] && [ "$a" = "$b" ]; exit $?
        fi
        exit 1
    ' sh "$src" "$target" >/dev/null 2>&1
}

# Print all equivalent Android partition paths that actually exist. Some ROMs
# report /product while another namespace exposes the same file as
# /system/product (and likewise for system_ext/vendor/odm).
ix_target_aliases() {
    local t="$1" alt="" seen=" "
    [ -n "$t" ] || return 1
    if ix_oplus_path_shape "$t"; then ix_oplus_aliases "$t"; return $?; fi
    for p in "$t"; do
        case "$p" in
            /product/*) alt="/system/product/${p#/product/}" ;;
            /system/product/*) alt="/product/${p#/system/product/}" ;;
            /system_ext/*) alt="/system/system_ext/${p#/system_ext/}" ;;
            /system/system_ext/*) alt="/system_ext/${p#/system/system_ext/}" ;;
            /vendor/*) alt="/system/vendor/${p#/vendor/}" ;;
            /system/vendor/*) alt="/vendor/${p#/system/vendor/}" ;;
            /odm/*) alt="/system/odm/${p#/odm/}" ;;
            /system/odm/*) alt="/odm/${p#/system/odm/}" ;;
            *) alt="" ;;
        esac
        case "$seen" in *" $p "*) ;; *) echo "$p"; seen="$seen$p " ;; esac
        if [ -n "$alt" ]; then
            case "$seen" in *" $alt "*) ;; *) echo "$alt"; seen="$seen$alt " ;; esac
        fi
    done
}

ix_source_for_pid() {
    local pid="$1" src="$2"
    if ix_exec_pid "$pid" test -f "$src" >/dev/null 2>&1; then
        echo "$src"
        return 0
    fi
    if ix_exec_pid "$pid" test -f "/proc/1/root$src" >/dev/null 2>&1; then
        echo "/proc/1/root$src"
        return 0
    fi
    return 1
}

ix_target_kind_pid() {
    local pid="$1" target="$2"
    ix_exec_pid "$pid" sh -c '. "$1" || exit 1; ix_target_kind "$2"' sh "$IX_GUARD" "$target" 2>/dev/null
}

ix_bind_pid_one() {
    local pid="$1" src="$2" target="$3" use_src rc kind
    [ -n "$pid" ] && [ -n "$src" ] && [ -n "$target" ] || return 1
    [ -d "/proc/$pid" ] || return 1
    kind="$(ix_target_kind_pid "$pid" "$target")" || return 1
    case "$kind" in rom|owned) ;; *) return 1 ;; esac

    # Existing matching content is sufficient. Never detach a foreign bind
    # or replace a target that became a synthetic overlay directory.
    if ix_file_matches_pid "$pid" "$src" "$target"; then
        return 0
    fi
    [ "$kind" = rom ] || return 1
    use_src="$(ix_source_for_pid "$pid" "$src")" || return 1

    ix_exec_pid "$pid" mount -o bind "$use_src" "$target" >/dev/null 2>&1
    rc=$?
    if [ $rc -ne 0 ]; then
        ix_exec_pid "$pid" mount --bind "$use_src" "$target" >/dev/null 2>&1
        rc=$?
    fi
    [ $rc -eq 0 ] || return $rc
    ix_exec_pid "$pid" mount -o remount,bind,ro "$target" >/dev/null 2>&1 || true
    if ix_file_matches_pid "$pid" "$src" "$target"; then
        return 0
    fi
    # Roll back only the exact bind we just created if verification failed.
    ix_exec_pid "$pid" umount "$target" >/dev/null 2>&1 || true
    return 1
}

ix_bind_pid() {
    local pid="$1" src="$2" target="$3" t ok=0
    for t in $(ix_target_aliases "$target"); do
        ix_exec_pid "$pid" test -f "$t" >/dev/null 2>&1 || continue
        if ix_bind_pid_one "$pid" "$src" "$t"; then
            return 0
        fi
    done
    return 1
}

ix_named_pids() {
    local p name cmd
    for p in /proc/[0-9]*; do
        [ -d "$p" ] || continue
        p="${p#/proc/}"
        [ "$p" = "1" ] && continue
        cmd="$(tr '\000' ' ' < "/proc/$p/cmdline" 2>/dev/null | awk '{print $1}')"
        name="${cmd##*/}"
        case "$name" in
            system_server|zygote|zygote32|zygote64|zygote_secondary|usap32|usap64)
                echo "$p"
                ;;
        esac
    done
}

ix_package_pids() {
    local pkg="$1" p cmd
    [ -n "$pkg" ] || return 0
    for p in /proc/[0-9]*; do
        [ -d "$p" ] || continue
        p="${p#/proc/}"
        cmd="$(tr '\000' ' ' < "/proc/$p/cmdline" 2>/dev/null | awk '{print $1}')"
        case "$cmd" in
            "$pkg"|"$pkg":*) echo "$p" ;;
        esac
    done
}

ix_apply_bind_init() {
    local src="$1" target="$2" stage
    [ -f "$src" ] && [ -n "$target" ] || return 1
    stage="$(ix_prepare_stage "$src")" || return 1
    if ix_bind_pid 1 "$stage" "$target" && ix_file_matches_pid 1 "$stage" "$target"; then
        ix_log "direct-bind-init OK pid=1 ns=$(ix_ns_id 1) target=$target"
        echo "ok=1 fail=0 target=$target source=$stage mode=init-only" > "$IX_STATE_DIR/direct_bind_status" 2>/dev/null
        return 0
    fi
    ix_log "direct-bind-init FAIL pid=1 ns=$(ix_ns_id 1) target=$target"
    echo "ok=0 fail=1 target=$target source=$stage mode=init-only" > "$IX_STATE_DIR/direct_bind_status" 2>/dev/null
    return 1
}

ix_apply_bind_all() {
    local src="$1" target="$2" pkg="$3" stage pid ns seen=" " ok=0 fail=0
    [ -f "$src" ] && [ -n "$target" ] || return 1
    stage="$(ix_prepare_stage "$src")" || return 1

    # Deduplicate by mount namespace, not PID. PID 1 is always first so the
    # replacement is inherited by processes created later in boot.
    for pid in 1 $(ix_named_pids) $(ix_package_pids "$pkg"); do
        [ -n "$pid" ] && [ -d "/proc/$pid" ] || continue
        ns="$(ix_ns_id "$pid")"
        [ -n "$ns" ] || continue
        case "$seen" in *" $ns "*) continue ;; esac
        seen="$seen$ns "
        if ix_bind_pid "$pid" "$stage" "$target"; then
            ok=$((ok+1))
            ix_log "direct-bind OK pid=$pid ns=$ns target=$target"
        else
            fail=$((fail+1))
            ix_log "direct-bind FAIL pid=$pid ns=$ns target=$target"
        fi
    done

    echo "ok=$ok fail=$fail target=$target source=$stage" > "$IX_STATE_DIR/direct_bind_status" 2>/dev/null
    [ $ok -gt 0 ]
}

ix_namespace_ok() {
    local pid="$1" src="$2" target="$3" stage
    # Post-boot check is read-only. Reuse an existing verified stage, never
    # recreate/relabel a staging inode after Android has started.
    stage="$src"
    if ix_file_matches "$src" "$IX_STAGE_APK"; then stage="$IX_STAGE_APK"; fi
    ix_file_matches_pid "$pid" "$stage" "$target"
}

ix_core_namespaces_ok() {
    local src="$1" target="$2" pid ns seen=" "
    [ -f "$src" ] && [ -n "$target" ] || return 1
    for pid in 1 $(ix_named_pids); do
        [ -d "/proc/$pid" ] || continue
        ns="$(ix_ns_id "$pid")"
        [ -n "$ns" ] || continue
        case "$seen" in *" $ns "*) continue ;; esac
        seen="$seen$ns "
        ix_namespace_ok "$pid" "$src" "$target" || return 1
    done
    return 0
}

ix_unmount_pid() {
    local pid="$1" target="$2" t
    [ -d "/proc/$pid" ] || return 0
    for t in $(ix_target_aliases "$target"); do
        if [ "$(ix_target_kind_pid "$pid" "$t")" = owned ] && ix_exact_mount_present_pid "$pid" "$t"; then
            ix_exec_pid "$pid" umount "$t" >/dev/null 2>&1 || true
        fi
    done
}

ix_unmount_all() {
    local target="$1" pkg="$2" pid ns seen=" "
    [ -n "$target" ] || return 0
    for pid in 1 $(ix_named_pids) $(ix_package_pids "$pkg"); do
        [ -n "$pid" ] && [ -d "/proc/$pid" ] || continue
        ns="$(ix_ns_id "$pid")"
        [ -n "$ns" ] || continue
        case "$seen" in *" $ns "*) continue ;; esac
        seen="$seen$ns "
        ix_unmount_pid "$pid" "$target"
    done
}

# Guard against stale state from a previous boot. Only post-fs-data can mark
# an early bind ready; service must not invent or select a different target.
ix_boot_token() {
    cat /proc/sys/kernel/random/boot_id 2>/dev/null
}

# Persistent one-attempt safety latch. If a previous boot with an attempted
# bind never reached verified success, skip the next attempt until reflashed.
# This does not reboot the phone or disable any other module.
ix_begin_boot_attempt() {
    local token previous tmp
    token="$(ix_boot_token)"
    [ -n "$token" ] || return 1
    previous="$(cat "$IX_STATE_DIR/boot_attempt" 2>/dev/null || true)"
    [ -z "$previous" ] || return 1
    tmp="$IX_STATE_DIR/boot_attempt.new"
    (umask 077; printf '%s\n' "$token" > "$tmp") || return 1
    mv -f "$tmp" "$IX_STATE_DIR/boot_attempt"
}

ix_finish_boot_attempt() {
    local token
    token="$(ix_boot_token)"
    [ -n "$token" ] && [ "$(cat "$IX_STATE_DIR/boot_attempt" 2>/dev/null)" = "$token" ] || return 1
    rm -f "$IX_STATE_DIR/boot_attempt"
}

ix_mark_boot_ready() {
    local token
    token="$(ix_boot_token)"
    [ -n "$token" ] || return 1
    printf '%s\n' "$token" > "$IX_STATE_DIR/boot_bind_ready"
}

ix_boot_ready() {
    local token
    token="$(ix_boot_token)"
    [ -n "$token" ] && [ "$(cat "$IX_STATE_DIR/boot_bind_ready" 2>/dev/null)" = "$token" ]
}

ix_same_target() {
    local p="$1" t="$2" a b
    [ "$p" = "$t" ] && return 0
    # Canonical aliases of the exact same ROM file, not just same APK bytes.
    a="$(readlink -f "$p" 2>/dev/null)"
    b="$(readlink -f "$t" 2>/dev/null)"
    [ -n "$a" ] && [ "$a" = "$b" ] && return 0
    # Some ROMs expose the alias as a bind, not a symlink.
    for a in $(ix_target_aliases "$t"); do
        [ "$a" = "$p" ] || continue
        a="$(stat -c '%d:%i' "$p" 2>/dev/null)"
        b="$(stat -c '%d:%i' "$t" 2>/dev/null)"
        [ -n "$a" ] && [ "$a" = "$b" ] && return 0
    done
    return 1
}

ix_runtime_blocked() {
    local msg="$1"
    printf '%s\n' "$msg" > "$MODDIR/bootguard_reason" 2>/dev/null || true
    sed -i 's|^description=.*|description=InstallerX_Revived application installer is the best of the best 💢|' "$MODDIR/module.prop" 2>/dev/null || true
    ix_log "bootguard FAIL: $msg"
}
