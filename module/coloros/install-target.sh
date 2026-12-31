#!/system/bin/sh
ix_install_target_kind() {
    local p="$1" kind
    ix_system_path_shape "$p" || return 1
    if ix_oplus_path_shape "$p"; then
        oplus_root_layout_supported || return 1
    fi
    kind="$(ix_target_kind_pid 1 "$p")" || return 1
    case "$kind" in rom|owned) echo "$kind"; return 0 ;; esac
    return 1
}

ix_candidate_ok() {
    ix_install_target_kind "$1" >/dev/null
}

ix_candidate_path() {
    local p="$1" alt
    ix_candidate_ok "$p" && { echo "$p"; return 0; }
    if ix_oplus_path_shape "$p"; then
        for alt in $(ix_oplus_aliases "$p"); do
            [ "$alt" = "$p" ] && continue
            ix_candidate_ok "$alt" && { echo "$alt"; return 0; }
        done
    fi
    return 1
}

find_coloros_installer() {
    local pkg="${1:-com.android.packageinstaller}" root name candidate names
    case "$pkg" in
        com.android.packageinstaller)
            names="OppoPackageInstaller OplusPackageInstaller OPlusPackageInstaller ColorOSPackageInstaller ColorosPackageInstaller RealmePackageInstaller OnePlusPackageInstaller PackageInstaller AndroidPackageInstaller" ;;
        com.google.android.packageinstaller)
            names="GooglePackageInstaller PackageInstallerGooglePrebuilt GooglePackageInstallerPrebuilt" ;;
        *) return 1 ;;
    esac
    for name in $names; do
        for root in /my_product/non_overlay/priv-app /my_product/priv-app /system_ext/priv-app /system/system_ext/priv-app /product/priv-app /system/product/priv-app /system/priv-app; do
            candidate="$(ix_candidate_path "$root/$name/$name.apk")"
            [ -n "$candidate" ] || continue
            [ "$(ix_install_target_kind "$candidate")" = rom ] && { echo "$candidate"; return 0; }
        done
    done
    return 1
}

registered_rom_base() {
    local pkg="$1" folder candidate variant="$2"
    folder="$(dumpsys package "$pkg" 2>/dev/null | awk -v p="$pkg" '
        /^[[:space:]]*(Hidden system packages|Disabled system packages):/ {hidden=1; matched=0; next}
        /^[^[:space:]]/ {hidden=0; matched=0}
        hidden && /^[[:space:]]*Package \[/ {matched=(index($0,"Package [" p "]")>0)}
        hidden && matched && /^[[:space:]]*codePath=/ {sub(/^[[:space:]]*codePath=/,""); print; exit}
    ')"
    [ -n "$folder" ] || return 1
    candidate="$(ix_candidate_path "$folder")"
    [ -n "$candidate" ] && { echo "$candidate"; return 0; }
    candidate="$(pick_apk_from_system_folder "$folder" "$variant")"
    ix_candidate_ok "$candidate" && { echo "$candidate"; return 0; }
    return 1
}

recover_system_target() {
    local current="$1" pkg="$2" variant="$3" candidate kind
    # First trust a real, registered ROM path. An already-owned, generic AOSP
    # bind on ColorOS might be left over from 4.3.25, so defer it to the end.
    candidate="$(ix_candidate_path "$current")"
    if [ -n "$candidate" ]; then
        kind="$(ix_install_target_kind "$candidate")"
        if [ "$kind" = rom ] || { [ "$ROM_FAMILY" != coloros ] && [ "$kind" = owned ]; }; then
            echo "$candidate"; return 0
        fi
    fi
    candidate="$(registered_rom_base "$pkg" "$variant")"
    if [ -n "$candidate" ] && [ "$(ix_install_target_kind "$candidate")" = rom ]; then
        echo "$candidate"; return 0
    fi
    if [ "$ROM_FAMILY" = coloros ]; then
        candidate="$(find_coloros_installer "$pkg")"
        if [ -n "$candidate" ] && [ "$(ix_install_target_kind "$candidate")" = rom ]; then
            echo "$candidate"; return 0
        fi
    fi
    candidate="$(find_known_system_target "$pkg")"
    if ix_candidate_ok "$candidate"; then echo "$candidate"; return 0; fi
    candidate="$(ix_candidate_path "$current")"
    [ -n "$candidate" ] && { echo "$candidate"; return 0; }
    if [ "$EXISTING_TARGET_PKG" = "$pkg" ]; then
        candidate="$(ix_candidate_path "$EXISTING_TARGET_APK")"
        [ -n "$candidate" ] && { echo "$candidate"; return 0; }
        candidate="$(pick_apk_from_system_folder "$EXISTING_TARGET_FOLDER" "$variant")"
        if ix_candidate_ok "$candidate"; then echo "$candidate"; return 0; fi
    fi
    return 1
}

pick_apk_from_system_folder() {
    local f="$1" variant="$2" runtime found names candidate
    runtime="$(module_folder_to_runtime "$f")"
    # If the alias conversion is not visible, keep the original registered
    # directory rather than guessing a filename in an absent path.
    is_system_folder_path "$runtime" || runtime="$f"
    is_system_folder_path "$runtime" || return 1
    candidate="$(ix_candidate_path "$runtime/${runtime##*/}.apk")"
    [ -n "$candidate" ] && { echo "$candidate"; return 0; }
    case "$variant" in
        MiuiPackageInstaller) names='*miui*packageinstaller*.apk' ;;
        GooglePackageInstaller) names='*packageinstaller*.apk' ;;
        *) names='*packageinstaller*.apk' ;;
    esac
    found="$(ix_exec_pid 1 find "$runtime" -maxdepth 1 -type f -iname "$names" 2>/dev/null)"
    # PM's exact registered directory is authoritative, but never guess
    # which file is the base if multiple matching APKs exist.
    [ "$(printf '%s\n' "$found" | grep -c .)" = 1 ] || return 1
    ix_candidate_ok "$found" && { echo "$found"; return 0; }
    return 1
}

is_system_folder_path() {
    local p="$1"
    case "$p" in
        /my_product/*|/system/my_product/*|/mnt/vendor/my_product/*|/mnt/my_product/*)
            is_allowed_oplus_folder_path "$p" ;;
        /system/*|/product/*|/system_ext/*|/vendor/*|/odm/*)
            [ -d "$p" ] || ix_exec_pid 1 test -d "$p" >/dev/null 2>&1 ;;
        *) return 1 ;;
    esac
}

is_allowed_oplus_folder_path() {
    local p="$1"
    ix_oplus_path_shape "$p/check.apk" || return 1
    oplus_root_layout_supported || return 1
    [ -d "$p" ] || ix_exec_pid 1 test -d "$p" >/dev/null 2>&1
}

find_known_system_target() {
    local pkg="$1"
    local d found

    case "$pkg" in
        com.miui.packageinstaller)
            # HyperOS 4 / Android 17 may ship the OEM installer as
            # MIUIPackageInstallerVariants. Prefer those exact product paths
            # before generic/AOSP PackageInstaller candidates.
            for d in \
                /product/priv-app/MIUIPackageInstallerVariants \
                /system/product/priv-app/MIUIPackageInstallerVariants \
                /system/priv-app/MIUIPackageInstallerVariants \
                /product/priv-app/MIUIPackageInstaller \
                /system/product/priv-app/MIUIPackageInstaller \
                /system/priv-app/MIUIPackageInstaller; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 1 -type f \( -iname 'MIUIPackageInstallerVariants.apk' -o -iname 'MIUIPackageInstaller.apk' -o -iname 'MiuiPackageInstaller.apk' -o -iname '*Miui*PackageInstaller*.apk' -o -iname '*.apk' \) 2>/dev/null | head -n 1)"
                [ -n "$found" ] && ix_candidate_ok "$found" && echo "$found" && return 0
            done
            for d in /product/priv-app /system/product/priv-app /system/priv-app; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 2 -type f \( -iname '*Miui*PackageInstaller*.apk' -o -ipath '*MIUIPackageInstaller*/*.apk' \) 2>/dev/null | head -n 1)"
                [ -n "$found" ] && ix_candidate_ok "$found" && echo "$found" && return 0
            done
            ;;
        com.google.android.packageinstaller)
            for d in \
                /product/priv-app/GooglePackageInstaller \
                /system/product/priv-app/GooglePackageInstaller \
                /system/priv-app/GooglePackageInstaller \
                /system_ext/priv-app/GooglePackageInstaller \
                /system/system_ext/priv-app/GooglePackageInstaller \
                /system/priv-app/PackageInstallerGooglePrebuilt \
                /my_product/non_overlay/priv-app/GooglePackageInstaller \
                /my_product/priv-app/GooglePackageInstaller; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | head -n 1)"
                [ -n "$found" ] && ix_candidate_ok "$found" && echo "$found" && return 0
            done
            if [ "$ROM_FAMILY" = "coloros" ]; then
                for d in /my_product/non_overlay/priv-app /my_product/priv-app; do
                    [ -d "$d" ] || continue
                    found="$(find "$d" -maxdepth 2 -type f \( -iname 'GooglePackageInstaller.apk' -o -ipath '*GooglePackageInstaller*/*.apk' -o -ipath '*PackageInstallerGoogle*/*.apk' \) 2>/dev/null | head -n 1)"
                    [ -n "$found" ] && ix_candidate_ok "$found" && echo "$found" && return 0
                done
            fi
            ;;
        com.android.packageinstaller)
            if [ "$ROM_FAMILY" = coloros ]; then
                found="$(find_coloros_installer)"
                [ -n "$found" ] && echo "$found" && return 0
            fi
            for d in \
                /product/priv-app/PackageInstaller \
                /system/product/priv-app/PackageInstaller \
                /system/priv-app/PackageInstaller \
                /system_ext/priv-app/PackageInstaller \
                /my_product/non_overlay/priv-app/PackageInstaller \
                /my_product/priv-app/PackageInstaller; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | head -n 1)"
                [ -n "$found" ] && ix_candidate_ok "$found" && echo "$found" && return 0
            done
            ;;
    esac
    return 1
}

is_system_apk_path() {
    ix_install_target_kind "$1" >/dev/null
}
is_allowed_oplus_apk_path() {
    ix_oplus_path_shape "$1" && ix_install_target_kind "$1" >/dev/null
}
