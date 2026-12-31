#!/system/bin/sh

IX_STATE_DIR="/data/adb/installerx_revived"
IX_STAGE_DIR="/dev/.installerx_revived"
IX_STAGE_APK="$IX_STAGE_DIR/installer.apk"
IX_TAG="InstallerX_Revived"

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

    if [ "$(ix_ns_id "$pid")" = "$(ix_ns_id $$)" ]; then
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

ix_bind_pid_one() {
    local pid="$1" src="$2" target="$3" use_src rc
    [ -n "$pid" ] && [ -n "$src" ] && [ -n "$target" ] || return 1
    [ -d "/proc/$pid" ] || return 1
    ix_exec_pid "$pid" test -f "$target" >/dev/null 2>&1 || return 1

    # Avoid mount churn when the namespace already sees the exact payload.
    if ix_file_matches_pid "$pid" "$src" "$target"; then
        return 0
    fi

    use_src="$(ix_source_for_pid "$pid" "$src")" || return 1

    if ix_exact_mount_present_pid "$pid" "$target"; then
        ix_exec_pid "$pid" umount "$target" >/dev/null 2>&1 || \
            ix_exec_pid "$pid" umount -l "$target" >/dev/null 2>&1 || true
    fi

    ix_exec_pid "$pid" mount -o bind "$use_src" "$target" >/dev/null 2>&1
    rc=$?
    if [ $rc -ne 0 ]; then
        ix_exec_pid "$pid" mount --bind "$use_src" "$target" >/dev/null 2>&1
        rc=$?
    fi
    [ $rc -eq 0 ] || return $rc

    # Best effort hardening. Failure is harmless on kernels that reject a bind
    # remount of a file.
    ix_exec_pid "$pid" mount -o remount,bind,ro "$target" >/dev/null 2>&1 || true
    ix_exec_pid "$pid" chcon u:object_r:system_file:s0 "$target" >/dev/null 2>&1 || true
    ix_file_matches_pid "$pid" "$src" "$target"
}

ix_bind_pid() {
    local pid="$1" src="$2" target="$3" t ok=0
    for t in $(ix_target_aliases "$target"); do
        ix_exec_pid "$pid" test -f "$t" >/dev/null 2>&1 || continue
        if ix_bind_pid_one "$pid" "$src" "$t"; then
            ok=1
        fi
    done
    [ $ok -eq 1 ]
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
    if ix_bind_pid 1 "$stage" "$target"; then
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
    stage="$(ix_prepare_stage "$src")" || return 1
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
        if ix_exact_mount_present_pid "$pid" "$t"; then
            ix_exec_pid "$pid" umount "$t" >/dev/null 2>&1 || \
                ix_exec_pid "$pid" umount -l "$t" >/dev/null 2>&1 || true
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
