# Quiet module extraction: avoid verbose unzip listings in the flash log.
# Magisk / KernelSU / APatch installers use this flag to skip their default extraction.
SKIPUNZIP=1

installerx_extract_quietly() {
    if [ -z "${ZIPFILE:-}" ] || [ ! -f "$ZIPFILE" ] || [ -z "${MODPATH:-}" ] || [ ! -d "$MODPATH" ]; then
        abort "- Error: InstallerX archive or module directory is unavailable"
    fi

    local errfile="$MODPATH/.installerx_extract_error"
    # Preserve installer errors for failures, but hide normal Archive:/inflating: lines.
    if ! unzip -oq "$ZIPFILE" -x 'META-INF/*' -d "$MODPATH" >/dev/null 2>"$errfile"; then
        ui_print "- Error: failed to extract InstallerX module files"
        if [ -f "$errfile" ]; then
            while IFS= read -r line; do
                ui_print "  $line"
            done < "$errfile"
        fi
        rm -f "$errfile"
        abort "- Installation aborted: incomplete module extraction"
    fi
    rm -f "$errfile"
    set_perm_recursive "$MODPATH" 0 0 0755 0644
}

ui_print "- Extracting module files"
installerx_extract_quietly



# Installation output is intentionally English-only.
# This avoids locale-dependent messages during module flashing.
t() {
    case "$1" in
        checking_support) echo "Checking support" ;;
        root_manager) echo "Root manager" ;;
        rom_family) echo "ROM family" ;;
        preparing) echo "Preparing" ;;
        preserve_data) echo "Preserving Package Installer app data" ;;
        installer_found) echo "Installer found" ;;
        base_apk) echo "ROM base APK" ;;
        variant) echo "Using variant" ;;
        existing_module) echo "Found existing InstallerX_Revived module" ;;
        update_not_conflict) echo "Treating it as an update, not a conflict" ;;
        replace_target) echo "Replace target" ;;
        done) echo "Done" ;;
        handle_partition) echo "Handle partition" ;;
        module_installed) echo "Module installed successfully" ;;
        engine_fix) echo "Engine: Fix (stable)" ;;
        engine_bind) echo "Engine: Default (unstable)" ;;
        engine_direct) echo "Engine: Direct APK bind (namespace-safe)" ;;
        meta_module) echo "Meta module" ;;
        mount_layout) echo "Mount layout" ;;
        not_detected) echo "Not detected" ;;
        err_pkg_not_found) echo "Error: Package Installer with the required package name was not found" ;;
        err_apk_path) echo "Error: failed to resolve APK path for" ;;
        err_unknown_variant) echo "Internal error: unknown variant for" ;;
        *) echo "$1" ;;
    esac
}

STATUS_OK="InstallerX_Revived application installer is the best of the best ✅"
STATUS_FAIL="InstallerX_Revived application installer is the best of the best 💢"

ts_now() { :; }

capture_runtime_snapshot() { :; }

capture_install_snapshot() { :; }

set_desc_for_dir() {
    local d="$1"
    local desc="$2"
    [ -d "$d" ] || return 0
    [ -f "$d/module.prop" ] || return 0
    sed -i "s|^description=.*|description=$desc|" "$d/module.prop" 2>/dev/null
}

set_install_status() {
    local desc="$1"
    set_desc_for_dir "$MODPATH" "$desc"

    local root mod
    for root in /data/adb/modules_update /data/adb/modules; do
        [ -d "$root" ] || continue
        for mod in "$root"/*; do
            [ -d "$mod" ] || continue
            [ -f "$mod/module.prop" ] || continue
            if grep -q '^id=InstallerX_Revived$' "$mod/module.prop" 2>/dev/null; then
                set_desc_for_dir "$mod" "$desc"
            fi
        done
    done
}

packages="com.miui.packageinstaller com.google.android.packageinstaller com.android.packageinstaller"
fallback_packages=""

mods_center() {
local module_ver
module_ver="$(grep -m1 '^version=' "$MODPATH/module.prop" 2>/dev/null | cut -d= -f2- | cut -d- -f1)"
[ -n "$module_ver" ] || module_ver="4.3.4"
ui_print ""
ui_print "==============================="
ui_print "      InstallerX Revived"
ui_print "      Version: $module_ver"
ui_print "==============================="
}

check_support() {
    android_ver=$(getprop ro.build.version.release)
    sdk=$(getprop ro.build.version.sdk)
    ui_print "- $(t checking_support)... (Android $android_ver / API $sdk)"
    # Written by scripts/pack.sh from the minSdkVersion of the bundled APK.
    min_sdk="$(cat "$MODPATH/payload_min_sdk" 2>/dev/null)"
    [ -n "$min_sdk" ] || min_sdk=26
    if [ "$sdk" -lt "$min_sdk" ]; then
        abort "- This InstallerX build requires Android API $min_sdk or higher (device: API $sdk)"
    fi
    if [ "$sdk" -eq 37 ]; then
        ui_print "- Android 17 / API 37 payload: compatible"
    fi
}

detect_meta_module() {
    HAS_META_MODULE=0
    META_MODULE_NAME=""
    META_MODULE_ID=""
    META_MODULE_TRUSTED=0
    local root mod id name desc modbase hay
    local exact_hits fuzzy_hits

    exact_hits='^(meta[._-]?module|metamodule|mountify|magicmount|magic_mount|hybrid[._ -]?mount|overlayfs)$'
    fuzzy_hits='meta[ -]?module|metamodule|mountify|magic mount|hybrid[ -]?mount|overlayfs|overlay[ -]?fs|magic[ -]?overlay|magic[ -]?overlayfs'

    for root in /data/adb/modules_update /data/adb/modules; do
        [ -d "$root" ] || continue
        for mod in "$root"/*; do
            [ -d "$mod" ] || continue
            [ "$mod" = "$MODPATH" ] && continue
            [ -f "$mod/disable" ] && continue
            [ -f "$mod/remove" ] && continue

            modbase="$(basename "$mod")"
            id=""
            name=""
            desc=""

            if [ -f "$mod/module.prop" ]; then
                id="$(grep -m1 '^id=' "$mod/module.prop" 2>/dev/null | cut -d= -f2-)"
                name="$(grep -m1 '^name=' "$mod/module.prop" 2>/dev/null | cut -d= -f2-)"
                desc="$(grep -m1 '^description=' "$mod/module.prop" 2>/dev/null | cut -d= -f2-)"
            fi

            [ "$id" = 'InstallerX_Revived' ] && continue
            echo "$id $modbase" | tr '[:upper:]' '[:lower:]' | grep -q 'installerx' && continue

            if echo "$id" | tr '[:upper:]' '[:lower:]' | grep -qE "$exact_hits"; then
                HAS_META_MODULE=1
                META_MODULE_TRUSTED=1
                META_MODULE_ID="${id:-$modbase}"
                META_MODULE_NAME="${name:-$modbase}"
                return 0
            fi

            if echo "$modbase" | tr '[:upper:]' '[:lower:]' | grep -qE "$exact_hits"; then
                HAS_META_MODULE=1
                META_MODULE_TRUSTED=1
                META_MODULE_ID="${id:-$modbase}"
                META_MODULE_NAME="${name:-$modbase}"
                return 0
            fi

            hay="$name $desc"
            if echo "$hay" | tr '[:upper:]' '[:lower:]' | grep -qE "$fuzzy_hits"; then
                HAS_META_MODULE=1
                META_MODULE_ID="${id:-$modbase}"
                META_MODULE_NAME="${name:-$modbase}"
                return 0
            fi
        done
    done
}

print_meta_module_status() {
    [ "$ROOT_MGR" = "Magisk" ] && return 0
    if [ "$HAS_META_MODULE" = "1" ] && [ -n "$META_MODULE_NAME" ]; then
        ui_print "- $(t meta_module): $META_MODULE_NAME"
    else
        ui_print "- $(t meta_module): $(t not_detected)"
    fi
}

detect_root_manager() {
    # Prefer explicit installer/runtime markers over leftover directories.
    # Old /data/adb/ksu or /data/adb/apatch directories may remain after
    # switching root solutions and must not override an active Magisk install.
    if [ -n "${APATCH:-}" ] || [ -n "${APATCH_VER_CODE:-}" ] || [ -n "${APATCH_VER:-}" ]; then
        ROOT_MGR="APatch"
    elif [ -n "${KSU:-}" ] || [ -n "${KSU_VER_CODE:-}" ] || [ -n "${KSU_KERNEL_VER_CODE:-}" ]; then
        ROOT_MGR="KernelSU"
    elif [ -n "${MAGISK_VER_CODE:-}" ] || [ -n "${MAGISK_VER:-}" ] || command -v magisk >/dev/null 2>&1; then
        ROOT_MGR="Magisk"
    elif command -v apd >/dev/null 2>&1 || command -v apatch >/dev/null 2>&1; then
        ROOT_MGR="APatch"
    elif command -v ksud >/dev/null 2>&1; then
        ROOT_MGR="KernelSU"
    elif [ -d /data/adb/magisk ]; then
        ROOT_MGR="Magisk"
    elif [ -d /data/adb/ap ] || [ -d /data/adb/apatch ]; then
        ROOT_MGR="APatch"
    elif [ -d /data/adb/ksu ]; then
        ROOT_MGR="KernelSU"
    else
        # Magisk is the default fallback for this Magisk-format installer.
        ROOT_MGR="Magisk"
    fi
    ui_print "- $(t root_manager): $ROOT_MGR"
}

detect_rom_family() {
    mi_os="$(getprop ro.mi.os.version.name)"
    miui_ui="$(getprop ro.miui.ui.version.name)"
    xiaomi_props="$(getprop ro.miui.ui.version.code) $(getprop ro.miui.region) $(getprop ro.mi.os.version.code)"
    build_id="$(getprop ro.build.version.incremental)"
    display_id="$(getprop ro.build.display.id)"
    oppo_rom="$(getprop ro.build.version.opporom)"
    oplus_ver="$(getprop ro.vendor.oplus.os.version)"
    oplus_rom="$(getprop ro.build.version.oplusrom)"
    oplus_rom_display="$(getprop ro.build.version.oplusrom.display)"
    oplus_sys="$(getprop ro.system.oplus.os.version)"
    oplus_base="$(getprop ro.oplus.version.base)"
    oplus_market="$(getprop ro.oplus.market.name) $(getprop ro.vendor.oplus.market.name) $(getprop ro.oppo.market.name)"
    oplus_image="$(getprop ro.oplus.image.my_stock.type) $(getprop ro.oplus.image.my_manifest.type) $(getprop ro.oplus.image.my_region.type)"
    oneui_ver="$(getprop ro.build.version.oneui)"
    samsung_pda="$(getprop ro.build.PDA)"
    color_props="$(getprop ro.rom.version) $(getprop ro.build.version.release_or_codename) $(getprop ro.build.display.full_id) $(getprop ro.build.display.ota)"
    brand="$(getprop ro.product.brand)"
    manufacturer="$(getprop ro.product.manufacturer)"
    system_name="$(getprop ro.product.system.name)"
    fingerprint="$(getprop ro.system.build.fingerprint) $(getprop ro.build.fingerprint) $(getprop ro.vendor.build.fingerprint)"
    pkg_list="$(pm list packages 2>/dev/null | grep -iE 'com\.(coloros|oplus|oppo)' | tr '
' ' ')"
    buildprop_hits="$(grep -siE 'coloros|oplus|oppo' /system/build.prop /vendor/build.prop /product/build.prop /system_ext/build.prop /my_product/build.prop 2>/dev/null | tr '
' ' ')"

    if [ -n "$mi_os" ] || echo "$build_id $display_id $xiaomi_props $fingerprint" | grep -qiE 'hyperos'; then
        ROM_FAMILY="hyperos"
    elif [ -n "$miui_ui" ] || echo "$build_id $display_id $xiaomi_props $fingerprint" | grep -qiE 'miui'; then
        ROM_FAMILY="miui"
    elif [ -n "$oppo_rom" ] || [ -n "$oplus_ver" ] || [ -n "$oplus_rom" ] || [ -n "$oplus_rom_display" ] || [ -n "$oplus_sys" ] || [ -n "$oplus_base" ] ||          echo "$brand $manufacturer $system_name $fingerprint $build_id $display_id $color_props $oplus_market $oplus_image $pkg_list $buildprop_hits" | grep -qiE 'oppo|oplus|coloros|oneplus|realme'; then
        ROM_FAMILY="coloros"
    elif [ -n "$oneui_ver" ] || echo "$brand $manufacturer $system_name $fingerprint $build_id $display_id $samsung_pda" | grep -qiE 'oneui|samsung'; then
        ROM_FAMILY="oneui"
    else
        ROM_FAMILY="aosp"
    fi

    ui_print "- $(t rom_family): $(pretty_rom_family "$ROM_FAMILY")"
}

pretty_rom_family() {
    case "$1" in
        hyperos) echo "HyperOS" ;;
        miui) echo "MIUI" ;;
        coloros) echo "ColorOS" ;;
        oneui) echo "OneUI" ;;
        aosp) echo "AOSP" ;;
        *) echo "$1" ;;
    esac
}

get_package_info() {
    pkg="$1"
    installed=$(pm list packages 2>/dev/null | grep -q "^package:$pkg$" && echo true || echo false)
    paths=$(pm path "$pkg" 2>/dev/null | sed 's/package://')
    path=$(echo "$paths" | grep -m1 '/base\.apk$')
    [ -z "$path" ] && path=$(echo "$paths" | head -n 1)

    if [ -z "$path" ]; then
        alt=$(cmd package path "$pkg" 2>/dev/null | sed 's/package://' | grep -m1 '/base\.apk$')
        [ -n "$alt" ] && path="$alt"
    fi

    [ -z "$path" ] && return 1

    folder=$(dirname "$path")
    apkname=$(basename "$path")
    return 0
}

find_best_installer_pkg() {
    local pkg

    for pkg in $packages; do
        if pm list packages 2>/dev/null | grep -q "^package:$pkg$"; then
            echo "$pkg"
            return 0
        fi
    done

    # Guard: only exact package IDs with a matching prebuilt APK are supported.
    # Never replace PermissionController or an unknown OEM installer with a mismatched package.
    return 1
}

package_registered() {
    local pkg="$1"
    pm list packages 2>/dev/null | grep -q "^package:$pkg$" && return 0
    cmd package list packages 2>/dev/null | grep -q "^package:$pkg$" && return 0
    return 1
}

get_package_uid() {
    local pkg="$1" uid
    uid="$(dumpsys package "$pkg" 2>/dev/null \
        | sed -n 's/^[[:space:]]*userId=\([0-9][0-9]*\).*/\1/p' \
        | head -n 1)"
    if [ -z "$uid" ]; then
        uid="$(cmd package list packages -U "$pkg" 2>/dev/null \
            | sed -n 's/.*uid:\([0-9][0-9]*\).*/\1/p' \
            | head -n 1)"
    fi
    [ -n "$uid" ] && echo "$uid"
}

ksu_package_unmount_seen() {
    local pkg="$1" uid
    [ "$ROOT_MGR" = "KernelSU" ] || return 1
    [ "${HAS_META_MODULE:-0}" = "1" ] || return 1
    uid="$(get_package_uid "$pkg")"
    [ -n "$uid" ] || return 1

    dmesg 2>/dev/null \
        | grep -qE "KernelSU: handle umount for uid: ${uid}([,[:space:]]|$)"
}

check_ksu_package_namespace() {
    local pkg="$1" uid
    [ "$ROOT_MGR" = "KernelSU" ] || return 0
    [ "${HAS_META_MODULE:-0}" = "1" ] || return 0
    uid="$(get_package_uid "$pkg")"

    # A KernelSU "handle umount" dmesg entry alone is not proof that the
    # Package Installer lost the meta-module overlay. Hybrid Mount can remain
    # visible in the app namespace even when KernelSU logs an unmount event.
    # Never abort installation from historical dmesg alone.
    if [ -n "$uid" ] && ksu_package_unmount_seen "$pkg"; then
        ui_print "- KernelSU namespace note: unmount event seen for $pkg (uid $uid)"
        ui_print "- Continuing: dmesg alone does not prove a mount-namespace mismatch"
    else
        ui_print "- KernelSU/SukiSU namespace check: no conflicting unmount event detected for $pkg"
    fi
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
                [ -n "$found" ] && echo "$found" && return 0
            done
            for d in /product/priv-app /system/product/priv-app /system/priv-app; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 2 -type f \( -iname '*Miui*PackageInstaller*.apk' -o -ipath '*MIUIPackageInstaller*/*.apk' \) 2>/dev/null | head -n 1)"
                [ -n "$found" ] && echo "$found" && return 0
            done
            ;;
        com.google.android.packageinstaller)
            for d in \
                /product/priv-app/GooglePackageInstaller \
                /system/product/priv-app/GooglePackageInstaller \
                /system/priv-app/GooglePackageInstaller \
                /system/priv-app/PackageInstallerGooglePrebuilt \
                /my_product/non_overlay/priv-app/GooglePackageInstaller \
                /my_product/priv-app/GooglePackageInstaller; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | head -n 1)"
                [ -n "$found" ] && echo "$found" && return 0
            done
            if [ "$ROM_FAMILY" = "coloros" ]; then
                for d in /my_product/non_overlay/priv-app /my_product/priv-app; do
                    [ -d "$d" ] || continue
                    found="$(find "$d" -maxdepth 2 -type f \( -iname 'GooglePackageInstaller.apk' -o -ipath '*GooglePackageInstaller*/*.apk' -o -ipath '*PackageInstallerGoogle*/*.apk' \) 2>/dev/null | head -n 1)"
                    [ -n "$found" ] && echo "$found" && return 0
                done
            fi
            ;;
        com.android.packageinstaller)
            for d in \
                /product/priv-app/PackageInstaller \
                /system/product/priv-app/PackageInstaller \
                /system/priv-app/PackageInstaller \
                /system_ext/priv-app/PackageInstaller \
                /my_product/non_overlay/priv-app/PackageInstaller \
                /my_product/priv-app/PackageInstaller; do
                [ -d "$d" ] || continue
                found="$(find "$d" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | head -n 1)"
                [ -n "$found" ] && echo "$found" && return 0
            done
            ;;
    esac
    return 1
}

# Select by the PackageManager registration AND a usable active code path.
# A file left on /product is NOT proof that the OEM package is registered.
# Conversely, some OEMs report their package after a short PackageManager delay;
# allow a few bounded retries without falling back to an unregistered package.
installer_pkg_has_path() {
    local p="$1" found
    package_registered "$p" || return 1
    found="$(pm path "$p" 2>/dev/null | sed -n 's/^package://p' | head -n 1)"
    [ -n "$found" ] || found="$(cmd package path "$p" 2>/dev/null | sed -n 's/^package://p' | head -n 1)"
    [ -n "$found" ] || return 1
    [ -f "$found" ] || { [ "$ROM_FAMILY" = coloros ] && ix_exec_pid 1 test -f "$found" >/dev/null 2>&1; }
}

choose_installer_pkg() {
    local attempt p
    attempt=0
    while [ "$attempt" -lt 4 ]; do
        # Real Xiaomi package wins on MIUI/HyperOS, but only if active.
        case "$ROM_FAMILY" in
            hyperos|miui)
                if installer_pkg_has_path com.miui.packageinstaller; then
                    echo com.miui.packageinstaller
                    return 0
                fi
                ;;
        esac

        # Prefer the registered default APK handler on OPlus if it is one
        # of our three exactly matching payload package IDs.
        if [ "$ROM_FAMILY" = coloros ]; then
            local handler
            handler="$(cmd package resolve-activity --brief --user 0 -a android.intent.action.VIEW -c android.intent.category.DEFAULT -t application/vnd.android.package-archive -d content://installerx.revived/test.apk 2>/dev/null | tail -n 1)"
            handler="${handler%%/*}"
            if ix_known_package "$handler" && installer_pkg_has_path "$handler"; then
                echo "$handler"
                return 0
            fi
        fi

        # A working previous choice is stronger than an inactive OEM image.
        case "$EXISTING_TARGET_PKG" in
            com.miui.packageinstaller|com.google.android.packageinstaller|com.android.packageinstaller)
                if installer_pkg_has_path "$EXISTING_TARGET_PKG"; then
                    echo "$EXISTING_TARGET_PKG"
                    return 0
                fi
                ;;
        esac

        # Keep the original preference order for other ROMs.
        for p in $packages; do
            if installer_pkg_has_path "$p"; then
                echo "$p"
                return 0
            fi
        done

        attempt=$((attempt+1))
        [ "$attempt" -lt 4 ] && sleep 1
    done

    # No file-only fallback: binding to an unregistered package makes the
    # module report success without providing any working APK installer.
    return 1
}

pick_variant_from_context() {
    local pkg="$1"
    local path="$2"
    local hay

    case "$pkg" in
        com.miui.packageinstaller) echo "MiuiPackageInstaller"; return 0 ;;
        com.google.android.packageinstaller) echo "GooglePackageInstaller"; return 0 ;;
        com.android.packageinstaller) echo "AndroidPackageInstaller"; return 0 ;;
    esac

    hay="$pkg $path"
    if echo "$hay" | grep -qiE 'miui|hyperos'; then
        echo "MiuiPackageInstaller"
    elif echo "$hay" | grep -qiE 'google|pixel|gms'; then
        echo "GooglePackageInstaller"
    else
        echo "AndroidPackageInstaller"
    fi
}

variant_to_apk_name() {
    case "$1" in
        MiuiPackageInstaller) echo "MiuiPackageInstaller.apk" ;;
        GooglePackageInstaller) echo "GooglePackageInstaller.apk" ;;
        AndroidPackageInstaller) echo "AndroidPackageInstaller.apk" ;;
        *) echo "$1.apk" ;;
    esac
}

find_existing_replace_folder() {
    local root mod replace_file replace_folder
    for root in /data/adb/modules_update /data/adb/modules; do
        [ -d "$root" ] || continue
        for mod in "$root"/*; do
            [ -d "$mod" ] || continue
            [ "$mod" = "$MODPATH" ] && continue
            [ -f "$mod/module.prop" ] || continue
            grep -q '^id=InstallerX_Revived$' "$mod/module.prop" 2>/dev/null || continue

            replace_file="$(find "$mod" -name '.replace' -type f 2>/dev/null | grep -v '/priv-app/ModPackageInstaller/' | head -n 1)"
            if [ -n "$replace_file" ]; then
                replace_folder="$(dirname "$replace_file")"
                replace_folder="${replace_folder#$mod}"
                [ -n "$replace_folder" ] && echo "$replace_folder" && return 0
            fi
        done
    done
    return 1
}

read_existing_targets() {
    EXISTING_TARGET_APK=""
    EXISTING_TARGET_FOLDER=""
    EXISTING_TARGET_PARTITION=""
    EXISTING_TARGET_PKG=""
    local root mod
    for root in /data/adb/modules_update /data/adb/modules; do
        [ -d "$root" ] || continue
        for mod in "$root"/*; do
            [ -d "$mod" ] || continue
            [ "$mod" = "$MODPATH" ] && continue
            [ -f "$mod/module.prop" ] || continue
            grep -q '^id=InstallerX_Revived$' "$mod/module.prop" 2>/dev/null || continue
            [ -f "$mod/target_apk" ] && EXISTING_TARGET_APK="$(cat "$mod/target_apk" 2>/dev/null)"
            [ -f "$mod/target_folder" ] && EXISTING_TARGET_FOLDER="$(cat "$mod/target_folder" 2>/dev/null)"
            [ -f "$mod/target_partition" ] && EXISTING_TARGET_PARTITION="$(cat "$mod/target_partition" 2>/dev/null)"
            [ -f "$mod/target_pkg" ] && EXISTING_TARGET_PKG="$(cat "$mod/target_pkg" 2>/dev/null)"
            return 0
        done
    done
    return 1
}


is_mountify_meta() {
    [ "${HAS_META_MODULE:-0}" = "1" ] || return 1
    [ "${META_MODULE_TRUSTED:-0}" = "1" ] || return 1
    echo "${META_MODULE_ID:-} ${META_MODULE_NAME:-}" | grep -qiE '(^|[^a-z])mountify([^a-z]|$)'
}

is_hybrid_meta() {
    [ "${HAS_META_MODULE:-0}" = "1" ] || return 1
    [ "${META_MODULE_TRUSTED:-0}" = "1" ] || return 1
    echo "${META_MODULE_ID:-} ${META_MODULE_NAME:-}" | grep -qiE 'hybrid[._ -]?mount'
}

is_oplus_meta_mount() {
    is_mountify_meta || is_hybrid_meta
}

# Validate the *actual* backing mount of an OPlus target.  ColorOS may
# expose /my_product as a bind/alias or put a separate mount below it; looking
# for an entry whose mountpoint is exactly /my_product rejects valid ROM APKs.
oplus_partition_is_readonly() {
    local p="${1:-/my_product}" real brand manufacturer
    [ -d /my_product ] || return 1
    [ "$ROM_FAMILY" = "coloros" ] || return 1
    brand="$(getprop ro.product.brand)"
    manufacturer="$(getprop ro.product.manufacturer)"

    # Follow OEM path aliases, but do NOT follow a symlink into writable user
    # storage.  The ROM APK must be backed by a read-only system filesystem.
    real="$(readlink -f "$p" 2>/dev/null)"
    [ -n "$real" ] || return 1
    case "$real" in
        /data|/data/*|/mnt/expand|/mnt/expand/*|/storage|/storage/*|/sdcard|/sdcard/*) return 1 ;;
        /dev|/dev/*|/proc|/proc/*|/sys|/sys/*) return 1 ;;
    esac

    # Longest-prefix mount: accepts a genuine read-only /my_product mount,
    # nested /my_product/non_overlay mount, or an OPlus alias on a ro system
    # partition.  Reject overlays/tmpfs/data-backed paths even when they
    # happen to be exposed below /my_product.
    awk -v target="$real" '
        {
            mp=$2
            if (mp=="/" || target==mp || index(target, mp "/")==1) {
                if (length(mp)>length(best)) {
                    best=mp; opts=$4; fstype=$3; device=$1
                }
            }
        }
        END {
            if (best=="") exit 1
            n=split(opts, arr, ",")
            ro=0
            for (i=1; i<=n; i++) if (arr[i]=="ro") ro=1
            if (!ro) exit 1
            if (fstype=="overlay" || fstype=="tmpfs" || fstype=="sdcardfs" ||
                fstype=="fuse" || fstype=="fuseblk" || fstype=="ramfs") exit 1
            if (device ~ /^\/data\// || device ~ /^\/storage\// ||
                device ~ /^\/mnt\/expand\//) exit 1
        }
    ' /proc/mounts 2>/dev/null
}

oplus_root_layout_supported() {
    # InstallerX uses its own init-namespace exact-file bind and skip_mount.
    # A parent system-mount metamodule is not required.  In particular,
    # KernelSU+NoMount is valid if the ROM APK itself passes the safety test.
    [ "$(choose_engine)" = "direct" ] || return 1
    case "$ROOT_MGR" in
        Magisk|KernelSU|APatch) return 0 ;;
    esac
    return 1
}

is_allowed_oplus_apk_path() {
    local p="$1"
    # Never guess a location outside the known privileged OEM installer tree.
    case "$p" in
        /my_product/non_overlay/priv-app/*/*.apk|/my_product/priv-app/*/*.apk) ;;
        *) return 1 ;;
    esac
    echo "$p" | grep -qE '(^|/)\.\.(/|$)' && return 1
    [ -f "$p" ] || return 1
    oplus_root_layout_supported || return 1
    oplus_partition_is_readonly "$p"
}

is_allowed_oplus_folder_path() {
    local p="$1"
    case "$p" in
        /my_product/non_overlay/priv-app/*|/my_product/priv-app/*) ;;
        *) return 1 ;;
    esac
    echo "$p" | grep -qE '(^|/)\.\.(/|$)' && return 1
    [ -d "$p" ] || return 1
    oplus_root_layout_supported || return 1
    oplus_partition_is_readonly "$p"
}


is_system_apk_path() {
    case "$1" in
        /system/*.apk|/product/*.apk|/system_ext/*.apk|/vendor/*.apk|/odm/*.apk) return 0 ;;
        /my_product/*.apk) is_allowed_oplus_apk_path "$1" && return 0 || return 1 ;;
        *) return 1 ;;
    esac
}

is_system_folder_path() {
    case "$1" in
        /system/*|/product/*|/system_ext/*|/vendor/*|/odm/*) return 0 ;;
        /my_product/*) is_allowed_oplus_folder_path "$1" && return 0 || return 1 ;;
        *) return 1 ;;
    esac
}

module_folder_to_runtime() {
    local f="$1"
    case "$f" in
        /system/product/*) echo "/product/${f#/system/product/}" ;;
        /system/system_ext/*) echo "/system_ext/${f#/system/system_ext/}" ;;
        /system/vendor/*) echo "/vendor/${f#/system/vendor/}" ;;
        /system/odm/*) echo "/odm/${f#/system/odm/}" ;;
        /system/my_product/*) echo "/my_product/${f#/system/my_product/}" ;;
        *) echo "$f" ;;
    esac
}

pick_apk_from_system_folder() {
    local f="$1"
    local variant="$2"
    local runtime base cand found
    runtime="$(module_folder_to_runtime "$f")"
    is_system_folder_path "$runtime" || return 1

    if [ -d "$runtime" ]; then
        case "$variant" in
            MiuiPackageInstaller)
                found="$(find "$runtime" -maxdepth 1 -type f \( -iname 'MIUIPackageInstallerVariants.apk' -o -iname 'MIUIPackageInstaller.apk' -o -iname 'MiuiPackageInstaller.apk' -o -iname '*Miui*PackageInstaller*.apk' \) 2>/dev/null | head -n 1)"
                ;;
            GooglePackageInstaller)
                found="$(find "$runtime" -maxdepth 1 -type f \( -iname 'GooglePackageInstaller.apk' -o -iname '*PackageInstaller*Google*.apk' \) 2>/dev/null | head -n 1)"
                ;;
            *)
                found="$(find "$runtime" -maxdepth 1 -type f -iname '*PackageInstaller*.apk' 2>/dev/null | head -n 1)"
                ;;
        esac
        [ -z "$found" ] && found="$(find "$runtime" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | head -n 1)"
        [ -n "$found" ] && echo "$found" && return 0
    fi

    # An already-active module may hide the real APK with .replace.  In that
    # case build a deterministic filename inside the known system directory;
    # the replacement directory itself is the authoritative target.
    base="$(basename "$runtime")"
    case "$variant" in
        MiuiPackageInstaller)
            # For an OEM-specific folder the folder basename is normally the
            # APK basename too (for example MIUIPackageInstallerVariants).
            for cand in "${base}.apk" MIUIPackageInstallerVariants.apk MIUIPackageInstaller.apk MiuiPackageInstaller.apk; do
                [ -n "$cand" ] && echo "$runtime/$cand" && return 0
            done
            ;;
        GooglePackageInstaller)
            for cand in GooglePackageInstaller.apk PackageInstallerGooglePrebuilt.apk "${base}.apk"; do
                [ -n "$cand" ] && echo "$runtime/$cand" && return 0
            done
            ;;
        *)
            for cand in PackageInstaller.apk AndroidPackageInstaller.apk "${base}.apk"; do
                [ -n "$cand" ] && echo "$runtime/$cand" && return 0
            done
            ;;
    esac
    return 1
}

recover_system_target() {
    local current="$1"
    local pkg="$2"
    local variant="$3"
    local old_replace candidate

    # A system path returned by PackageManager for the chosen package is the
    # strongest signal and may use an OEM-specific generic folder name.
    if is_system_apk_path "$current" && ! echo "$current" | grep -q '/ModPackageInstaller/'; then
        echo "$current"
        return 0
    fi

    # When the active package is an update under /data/app (or temporarily
    # unregistered after a failed overlay), recover the immutable ROM target
    # from known OEM system locations before consulting any saved module state.
    candidate="$(find_known_system_target "$pkg")"
    if is_system_apk_path "$candidate"; then
        echo "$candidate"
        return 0
    fi

    # Saved state is accepted only when it belongs to the same package. This
    # prevents stale AOSP state from a previous failed build from overriding
    # MIUI Package Installer on another HyperOS device/update.
    if [ "$EXISTING_TARGET_PKG" = "$pkg" ] && is_system_apk_path "$EXISTING_TARGET_APK" && ! echo "$EXISTING_TARGET_APK" | grep -q '/ModPackageInstaller/'; then
        echo "$EXISTING_TARGET_APK"
        return 0
    fi

    if [ "$EXISTING_TARGET_PKG" = "$pkg" ] && is_system_folder_path "$EXISTING_TARGET_FOLDER"; then
        candidate="$(pick_apk_from_system_folder "$EXISTING_TARGET_FOLDER" "$variant")"
        [ -n "$candidate" ] && echo "$candidate" && return 0
    fi

    old_replace="$(find_existing_replace_folder)"
    if is_system_folder_path "$old_replace"; then
        case "$variant:$old_replace" in
            MiuiPackageInstaller:*[Mm][Ii][Uu][Ii]*|GooglePackageInstaller:*[Gg]oogle*|AndroidPackageInstaller:*)
                candidate="$(pick_apk_from_system_folder "$old_replace" "$variant")"
                [ -n "$candidate" ] && echo "$candidate" && return 0
                ;;
        esac
    fi

    return 1
}

pick_variant() {
    case "$1" in
        com.miui.packageinstaller) echo "MiuiPackageInstaller" ;;
        com.google.android.packageinstaller) echo "GooglePackageInstaller" ;;
        com.android.packageinstaller) echo "AndroidPackageInstaller" ;;
        *) echo "" ;;
    esac
}

# OPlus Android 16+ can keep Google Package Installer under the dedicated
# /my_product partition. Magisk only supports its standard module partition
# layout, so never stage module files directly under MODPATH/my_product.
#
# Prefer an already-exposed /product mirror when the ROM provides one.
# For OPlus non_overlay packages there may be no /product mirror at all; in
# that case use the same supported /system privileged-app alias layout that
# made the original 4.1.8 module work, without .replace and without bind mounts.
resolve_oplus_magisk_target() {
    local src="$1"
    local rel candidate apk_name

    [ "$ROOT_MGR" = "Magisk" ] || return 1
    [ "$ROM_FAMILY" = "coloros" ] || return 1
    oplus_partition_is_readonly || return 1

    case "$src" in
        /my_product/non_overlay/priv-app/*/*.apk)
            rel="${src#/my_product/non_overlay/}"
            ;;
        /my_product/priv-app/*/*.apk)
            rel="${src#/my_product/}"
            ;;
        *)
            return 1
            ;;
    esac

    echo "$rel" | grep -qE '(^|/)\.\.(/|$)|^data/' && return 1
    candidate="/product/$rel"
    if [ -f "$candidate" ]; then
        OPLUS_LAYOUT="product"
        OPLUS_ROM_BASE="$src"
        echo "$candidate"
        return 0
    fi

    apk_name="$(basename "$src")"
    [ -n "$apk_name" ] || return 1
    OPLUS_LAYOUT="system_alias"
    OPLUS_ROM_BASE="$src"
    echo "/system/priv-app/ModPackageInstaller/$apk_name"
    return 0
}

normalize_module_path() {
    local p="$1"
    case "$p" in
        /mnt/vendor/my_product/*) echo "/system/my_product/${p#/mnt/vendor/my_product/}" ;;
        /mnt/my_product/*) echo "/system/my_product/${p#/mnt/my_product/}" ;;
        /system/*) echo "$p" ;;
        /product/*) echo "/system$p" ;;
        /system_ext/*) echo "/system$p" ;;
        /vendor/*) echo "/system$p" ;;
        /odm/*) echo "/system$p" ;;
        /my_product/*) echo "/system$p" ;;
        *) echo "$p" ;;
    esac
}

partition_for_apk_path() {
    local p="$1"
    case "$p" in
        *"/product/"*|/product/*|*"/system/product/"*) echo "/system/product" ;;
        *"/system_ext/"*|/system_ext/*|*"/system/system_ext/"*) echo "/system/system_ext" ;;
        *"/vendor/"*|/vendor/*|*"/system/vendor/"*) echo "/system/vendor" ;;
        *"/my_product/"*|/my_product/*|*"/system/my_product/"*) echo "/system" ;;
        *) echo "/system" ;;
    esac
}

choose_engine() {
    # Universal namespace-safe mode: do not let Magisk/KernelSU/APatch or a
    # meta-mount own the Package Installer replacement mount. The module binds
    # only the exact APK from post-fs-data, so parent system directories are not
    # added to root-manager clean-namespace/unmount lists by this module.
    echo "direct"
}

save_state() {
    local pkg="$1"
    local target="$2"
    local variant="$3"
    local engine="$4"
    local folder="$5"
    local partition="$6"
    local fix_name
    fix_name="$(variant_to_apk_name "$variant")"

    mkdir -p "$MODPATH/apk" >/dev/null 2>&1

    echo "$pkg" > "$MODPATH/target_pkg"
    echo "$target" > "$MODPATH/target_apk"
    echo "$variant" > "$MODPATH/variant"
    echo "$engine" > "$MODPATH/engine"
    echo "$folder" > "$MODPATH/target_folder"
    echo "$partition" > "$MODPATH/target_partition"
    echo "$fix_name" > "$MODPATH/fix_apk_name"
    echo "$META_MODULE_NAME" > "$MODPATH/meta_module_name"
    echo "$META_MODULE_ID" > "$MODPATH/meta_module_id"
    echo "${META_MODULE_TRUSTED:-0}" > "$MODPATH/meta_module_trusted"
    echo "$ROOT_MGR" > "$MODPATH/root_manager"
    get_package_uid "$pkg" > "$MODPATH/target_uid" 2>/dev/null || true

    cp -f "$MODPATH/files/${variant}.bin" "$MODPATH/apk/installer.apk" || abort "- Could not stage InstallerX payload"

    set_perm "$MODPATH/apk/installer.apk" 0 0 0644
    set_perm "$MODPATH/target_pkg" 0 0 0644
    set_perm "$MODPATH/target_apk" 0 0 0644
    set_perm "$MODPATH/variant" 0 0 0644
    set_perm "$MODPATH/engine" 0 0 0644
    set_perm "$MODPATH/target_folder" 0 0 0644
    set_perm "$MODPATH/target_partition" 0 0 0644
    set_perm "$MODPATH/fix_apk_name" 0 0 0644
    set_perm "$MODPATH/meta_module_name" 0 0 0644
    set_perm "$MODPATH/meta_module_id" 0 0 0644
    set_perm "$MODPATH/meta_module_trusted" 0 0 0644
    [ -f "$MODPATH/root_manager" ] && set_perm "$MODPATH/root_manager" 0 0 0644
    [ -f "$MODPATH/target_uid" ] && set_perm "$MODPATH/target_uid" 0 0 0644
    [ -f "$MODPATH/payload_version_code" ] && set_perm "$MODPATH/payload_version_code" 0 0 0644
    [ -f "$MODPATH/payload_version_name" ] && set_perm "$MODPATH/payload_version_name" 0 0 0644
}

write_whitelist_xml() {
    local partition="$1"
    local xml_path="$MODPATH${partition}/etc/permissions/privapp_whitelist_kilo3528.pkginstaller.xml"
    mkdir -p "$(dirname "$xml_path")"
    cat > "$xml_path" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<permissions>
    <privapp-permissions package="com.miui.packageinstaller">
        <permission name="android.permission.REAL_GET_TASKS"/>
        <permission name="android.permission.READ_INSTALL_SESSIONS"/>
        <permission name="android.permission.RECEIVE_BOOT_COMPLETED"/>
        <permission name="android.permission.USE_RESERVED_DISK"/>
        <permission name="android.permission.INSTALL_PACKAGES"/>
        <permission name="android.permission.PACKAGE_USAGE_STATS"/>
        <permission name="android.permission.WRITE_SECURE_SETTINGS"/>
        <permission name="android.permission.MANAGE_USERS"/>
        <permission name="android.permission.ACCESS_MTP"/>
        <permission name="android.permission.CLEAR_APP_CACHE"/>
        <permission name="android.permission.UPDATE_APP_OPS_STATS"/>
        <permission name="android.permission.DELETE_PACKAGES"/>
        <permission name="android.permission.QUERY_ALL_PACKAGES"/>
        <permission name="android.permission.SUBSTITUTE_NOTIFICATION_APP_NAME"/>
    </privapp-permissions>
    <privapp-permissions package="com.google.android.packageinstaller">
        <permission name="android.permission.REAL_GET_TASKS"/>
        <permission name="android.permission.READ_INSTALL_SESSIONS"/>
        <permission name="android.permission.RECEIVE_BOOT_COMPLETED"/>
        <permission name="android.permission.USE_RESERVED_DISK"/>
        <permission name="android.permission.INSTALL_PACKAGES"/>
        <permission name="android.permission.PACKAGE_USAGE_STATS"/>
        <permission name="android.permission.WRITE_SECURE_SETTINGS"/>
        <permission name="android.permission.MANAGE_USERS"/>
        <permission name="android.permission.ACCESS_MTP"/>
        <permission name="android.permission.CLEAR_APP_CACHE"/>
        <permission name="android.permission.UPDATE_APP_OPS_STATS"/>
        <permission name="android.permission.DELETE_PACKAGES"/>
        <permission name="android.permission.QUERY_ALL_PACKAGES"/>
        <permission name="android.permission.SUBSTITUTE_NOTIFICATION_APP_NAME"/>
    </privapp-permissions>
    <privapp-permissions package="com.android.packageinstaller">
        <permission name="android.permission.REAL_GET_TASKS"/>
        <permission name="android.permission.READ_INSTALL_SESSIONS"/>
        <permission name="android.permission.RECEIVE_BOOT_COMPLETED"/>
        <permission name="android.permission.USE_RESERVED_DISK"/>
        <permission name="android.permission.INSTALL_PACKAGES"/>
        <permission name="android.permission.PACKAGE_USAGE_STATS"/>
        <permission name="android.permission.WRITE_SECURE_SETTINGS"/>
        <permission name="android.permission.MANAGE_USERS"/>
        <permission name="android.permission.ACCESS_MTP"/>
        <permission name="android.permission.CLEAR_APP_CACHE"/>
        <permission name="android.permission.UPDATE_APP_OPS_STATS"/>
        <permission name="android.permission.DELETE_PACKAGES"/>
        <permission name="android.permission.QUERY_ALL_PACKAGES"/>
        <permission name="android.permission.SUBSTITUTE_NOTIFICATION_APP_NAME"/>
    </privapp-permissions>
</permissions>
XML
    set_perm "$xml_path" 0 0 0644
}

setup_direct_engine() {
    local target_file

    target_file="$(cat "$MODPATH/target_apk" 2>/dev/null)"
    [ -n "$target_file" ] || abort "- Error: empty system target"
    is_system_apk_path "$target_file" || abort "- Error: invalid non-system replacement target: $target_file"

    # Critical namespace fix: leave NO system/product/vendor/... payload tree
    # for Magisk, KernelSU meta-modules, APatch meta-modules, Mountify or Hybrid
    # Mount to convert into a parent directory mount. post-fs-data.sh owns the
    # exact-file bind instead.
    rm -rf \
        "$MODPATH/system" "$MODPATH/product" "$MODPATH/system_ext" \
        "$MODPATH/vendor" "$MODPATH/odm" "$MODPATH/my_product" \
        "$MODPATH/data/app" >/dev/null 2>&1
    find "$MODPATH" -type f -name '.replace' -delete >/dev/null 2>&1

    # Explicitly opt out of the root manager's module mount engine. Scripts are
    # still executed, while the replacement itself is owned only by our exact
    # file bind. This prevents parent-directory overlays from entering clean-
    # namespace/denylist unmount sets on Magisk/KSU/APatch-compatible managers.
    : > "$MODPATH/skip_mount"
    set_perm "$MODPATH/skip_mount" 0 0 0644

}

setup_bind_engine() {
    local variant target_file target_dir target_name alias_apk


    variant="$(cat "$MODPATH/variant" 2>/dev/null)"
    target_file="$(cat "$MODPATH/target_apk" 2>/dev/null)"
    target_name="$(basename "$target_file" 2>/dev/null)"

    [ -z "$variant" ] && return 0
    [ -z "$target_file" ] && return 0
    [ -z "$target_name" ] && target_name="$(apk_name_for_variant "$variant")"

    target_dir="$MODPATH$(dirname "$target_file")"
    alias_apk="$target_dir/$target_name"

    mkdir -p "$target_dir"
    rm -f "$target_dir"/*.apk >/dev/null 2>&1
    cp -f "$MODPATH/files/${variant}.bin" "$alias_apk" >/dev/null 2>&1
    set_perm_recursive "$target_dir" 0 0 0755 0644
}

setup_fix_engine() {
    # Stable systemless replacement:
    # put the payload only at the ROM's real APK path and let Magisk/Hybrid
    # Mount apply it before PackageManager scans system packages.
    # Do not use .replace or a second ModPackageInstaller directory: on
    # Hybrid Mount those can create a child-overlay failure and a late
    # userspace bind produces mismatched PackageManager metadata/resources.
    rm -rf "$MODPATH/data/app" >/dev/null 2>&1

    local variant="$1"
    local target_file target_name alias_dir alias_apk


    # Clean legacy layouts from older InstallerX_Revived builds.
    rm -rf \
        "$MODPATH/system/priv-app/ModPackageInstaller" \
        "$MODPATH/system/product/priv-app/ModPackageInstaller" \
        "$MODPATH/system/system_ext/priv-app/ModPackageInstaller" \
        "$MODPATH/product/priv-app/ModPackageInstaller" \
        "$MODPATH/system_ext/priv-app/ModPackageInstaller" \
        "$MODPATH/vendor/priv-app/ModPackageInstaller" \
        "$MODPATH/odm/priv-app/ModPackageInstaller" \
        "$MODPATH/my_product/priv-app/ModPackageInstaller" >/dev/null 2>&1
    find "$MODPATH" -type f -name '.replace' -delete >/dev/null 2>&1

    target_file="$(cat "$MODPATH/target_apk" 2>/dev/null)"
    target_name="$(basename "$target_file" 2>/dev/null)"
    [ -z "$target_file" ] && abort "- Error: empty system target"
    [ -z "$target_name" ] && target_name="$(apk_name_for_variant "$variant")"

    if ! is_system_apk_path "$target_file"; then
        abort "- Error: invalid non-system replacement target: $target_file"
    fi
    case "$target_file" in
        /my_product/*.apk)
            ui_print "- OPlus system partition: /my_product (read-only verified)"
            ;;
    esac

    if [ "$ROOT_MGR" = "Magisk" ]; then
        module_dir="$(normalize_module_path "$(dirname "$target_file")")"
        alias_dir="$MODPATH$module_dir"
    elif is_mountify_meta; then
        # Mountify copies only the module's system/ tree, then mounts known
        # partitions from there. Its supported target list includes my_product,
        # so OEM OPlus paths must be staged as system/my_product/... .
        module_dir="$(normalize_module_path "$(dirname "$target_file")")"
        alias_dir="$MODPATH$module_dir"
        case "$module_dir" in
            /system/product/*)
                rm -rf "$MODPATH/product" >/dev/null 2>&1
                ln -s ./system/product "$MODPATH/product" >/dev/null 2>&1 || true
                ;;
            /system/system_ext/*)
                rm -rf "$MODPATH/system_ext" >/dev/null 2>&1
                ln -s ./system/system_ext "$MODPATH/system_ext" >/dev/null 2>&1 || true
                ;;
            /system/vendor/*)
                rm -rf "$MODPATH/vendor" >/dev/null 2>&1
                ln -s ./system/vendor "$MODPATH/vendor" >/dev/null 2>&1 || true
                ;;
            /system/odm/*)
                rm -rf "$MODPATH/odm" >/dev/null 2>&1
                ln -s ./system/odm "$MODPATH/odm" >/dev/null 2>&1 || true
                ;;
            /system/my_product/*)
                # Do not create a top-level my_product symlink. Mountify reads
                # system/my_product directly and overlays it onto /my_product.
                rm -rf "$MODPATH/my_product" >/dev/null 2>&1
                ;;
        esac
    elif is_hybrid_meta; then
        # Hybrid Mount must receive the canonical Magisk-style
        # system/<partition> tree. Its metainstall promotes that partition at
        # the correct stage. Do NOT create the top-level partition symlink here:
        # doing so can race/conflict with Hybrid Mount and previously produced
        # product/product layouts on some releases/devices.
        module_dir="$(normalize_module_path "$(dirname "$target_file")")"

        # Drop every stale promoted/canonical layout from earlier InstallerX
        # builds. Hybrid Mount itself will recreate only the top-level symlink it
        # needs after install_module completes.
        rm -rf \
            "$MODPATH/product" "$MODPATH/system_ext" "$MODPATH/vendor" "$MODPATH/odm" "$MODPATH/my_product" \
            "$MODPATH/system/product" "$MODPATH/system/system_ext" "$MODPATH/system/vendor" "$MODPATH/system/odm" \
            "$MODPATH/system/my_product" >/dev/null 2>&1

        alias_dir="$MODPATH$module_dir"
    else
        alias_dir="$MODPATH$(dirname "$target_file")"
    fi
    alias_apk="$alias_dir/$target_name"
    mkdir -p "$alias_dir"
    rm -f "$alias_dir"/*.apk >/dev/null 2>&1
    cp -f "$MODPATH/files/${variant}.bin" "$alias_apk" >/dev/null 2>&1 \
        || abort "- Error: failed to stage InstallerX payload"
    set_perm_recursive "$alias_dir" 0 0 0755 0644

    REPLACE=""
}

scan_module_conflicts() {
    local target_apk="$1"
    local replace_folder="$2"
    local partition="$3"

    local root mod
    for root in /data/adb/modules_update /data/adb/modules; do
        [ -d "$root" ] || continue
        for mod in "$root"/*; do
            [ -d "$mod" ] || continue
            [ "$mod" = "$MODPATH" ] && continue
            [ -f "$mod/disable" ] && continue
            pf_is_removed "$mod" && continue

            if [ -f "$mod/module.prop" ] && grep -q '^id=InstallerX_Revived$' "$mod/module.prop" 2>/dev/null; then
                continue
            fi

            if [ -f "$mod$(normalize_module_path "$replace_folder")/.replace" ]; then
                set_install_status "$STATUS_FAIL"
                abort "- Conflict detected: module $(basename "$mod") already replaces $replace_folder"
            fi

            if [ -f "$mod/target_apk" ] && grep -Fxq "$target_apk" "$mod/target_apk" 2>/dev/null; then
                set_install_status "$STATUS_FAIL"
                abort "- Conflict detected: module $(basename "$mod") already targets $target_apk"
            fi

            if find "$mod${partition}/priv-app/ModPackageInstaller" -maxdepth 1 -type f -name '*.apk' 2>/dev/null | grep -q .; then
                set_install_status "$STATUS_FAIL"
                abort "- Conflict detected: module $(basename "$mod") already installs ModPackageInstaller in $partition"
            fi
        done
    done
}

capture_managed_previous_shadow() {
    local cpkg="$1" active="$2" root old oldpkg digest proof
    [ "$(cat /data/adb/installerx_revived/runtime_shadow_owned 2>/dev/null)" = "$cpkg" ] || return 0
    case "$active" in /data/app/*) ;; *) return 0 ;; esac
    [ -f "$active" ] || return 0
    for root in /data/adb/modules /data/adb/modules_update; do
        old="$root/InstallerX_Revived"
        [ -f "$old/apk/installer.apk" ] || continue
        [ "$old" = "$MODPATH" ] && continue
        oldpkg="$(cat "$old/target_pkg" 2>/dev/null)"
        [ "$oldpkg" = "$cpkg" ] || continue
        cmp -s "$active" "$old/apk/installer.apk" 2>/dev/null || continue
        digest="$(sha256sum "$active" 2>/dev/null | awk '{print $1}')"
        [ -n "$digest" ] || return 0
        mkdir -p /data/adb/installerx_revived >/dev/null 2>&1 || return 0
        proof="/data/adb/installerx_revived/managed_previous_sha256"
        printf '%s\n' "$digest" > "$proof" 2>/dev/null || true
        chmod 0600 "$proof" >/dev/null 2>&1 || true
        return 0
    done
}

add_installer() {
    ui_print "- $(t preparing) InstallerX for Android $android_ver"
    rm -f "$MODPATH/rom_base_apk" >/dev/null 2>&1

    # Read the previous module target before trusting PackageManager. A failed
    # overlay can temporarily make the OEM package disappear and expose the
    # AOSP fallback installer; in that state we must recover the original target.
    read_existing_targets
    pkg="$(choose_installer_pkg)"
    if [ -z "$pkg" ]; then
        set_install_status "$STATUS_FAIL"
        abort "- No registered Package Installer with a valid active APK; leaving ROM installer untouched"
    fi

    variant=$(pick_variant "$pkg")
    [ -z "$variant" ] && abort "- $(t err_unknown_variant) $pkg"

    ui_print "- Namespace strategy: universal exact APK bind"

    # Do not remove installed system-app updates here. Android can migrate from an
    # updated system app to a newer system image while retaining app data.
    # The payload carries a high versionCode so /data/app does not need a destructive rollback.
    ui_print "- $(t preserve_data)..."

    if get_package_info "$pkg"; then
        active_path="$path"
    else
        set_install_status "$STATUS_FAIL"
        abort "- PackageManager lost the active APK path for $pkg; keeping ROM installer intact"
    fi

    payload="$MODPATH/files/${variant}.bin"
    [ -s "$payload" ] || abort "- Payload missing: ${variant}.bin"
    if command -v unzip >/dev/null 2>&1; then
        unzip -t "$payload" >/dev/null 2>&1 || abort "- Payload is corrupted: ${variant}.bin"
    fi

    partition=""
    replace_folder=""
    [ -z "$active_path" ] && active_path="$path"

    system_path="$(recover_system_target "$path" "$pkg" "$variant")"

    if [ "$ROM_FAMILY" = coloros ]; then
        ix_candidate_ok "$system_path" || abort "- Could not verify ColorOS ROM APK in init namespace for $pkg; leaving ROM installer untouched"
    elif [ -z "$system_path" ]; then
        case "$path" in
            /data/app/*|*/ModPackageInstaller/*)
                set_install_status "$STATUS_FAIL"
                abort "- Could not verify ROM system base for $pkg; refusing to modify /data/app"
                ;;
        esac
        system_path="$path"
    fi
    # Never bind over a guessed, non-existent path. Some MIUI/ColorOS ROMs
    # retain inactive PackageInstaller directories for OTA compatibility.
    if [ "$ROM_FAMILY" != coloros ] && { ! is_system_apk_path "$system_path" || [ ! -f "$system_path" ]; }; then
        set_install_status "$STATUS_FAIL"
        abort "- System Package Installer target is absent or unsafe: $system_path"
    fi


    path="$system_path"
    OPLUS_ROM_BASE=""
    OPLUS_LAYOUT=""

    # Direct exact-file bind works on the real runtime path, including OPlus
    # /my_product. Do not rewrite it to a product mirror and do not require a
    # meta-mount solely for InstallerX.
    case "$path" in
        /my_product/*.apk|/system/my_product/*.apk|/mnt/vendor/my_product/*.apk|/mnt/my_product/*.apk)
            echo "$path" > "$MODPATH/rom_base_apk"
            set_perm "$MODPATH/rom_base_apk" 0 0 0644
            ;;
    esac

    folder="$(dirname "$path")"
    partition=$(partition_for_apk_path "$path")
    replace_folder=$(normalize_module_path "$folder")
    engine=$(choose_engine)

    if [ "$engine" = "unsupported_a17" ]; then
        set_install_status "$STATUS_FAIL"
        abort "- Compatibility stop: Android 17 with $ROOT_MGR requires a trusted system-mount meta-module; early bind is disabled"
    fi

    case "$path $pkg" in
        *OppoPackageInstaller*|*oppo*|*oplus*|*coloros*) : ;;
        *MiuiPackageInstaller*|*miui*|*hyperos*) [ "$ROM_FAMILY" = "aosp" ] && ROM_FAMILY="miui" ;;
        *samsung*|*oneui*) [ "$ROM_FAMILY" = "aosp" ] && ROM_FAMILY="oneui" ;;
    esac

    if [ -n "$EXISTING_TARGET_PKG" ] && [ "$EXISTING_TARGET_PKG" != "$pkg" ]; then
        ui_print "- Ignoring stale previous target: $EXISTING_TARGET_PKG"
    fi
    ui_print "- $(t installer_found): $pkg"
    scan_module_conflicts "$path" "$replace_folder" "$partition"
    # Before replacing the old module, capture proof that an active /data/app
    # update really came from that module. Only this proven copy may later be
    # upgraded automatically by service.sh; an unrelated OEM update is left.
    capture_managed_previous_shadow "$pkg" "$active_path"
    save_state "$pkg" "$path" "$variant" "$engine" "$replace_folder" "$partition"
    if [ "$ROM_FAMILY" = coloros ]; then
        local script
        printf '%s\n' coloros > "$MODPATH/rom_family"
        for script in mount-helper post-fs-data early-guard service uninstall target-guard adaptive; do
            cp -f "$MODPATH/coloros/$script.sh" "$MODPATH/$script.sh" || abort "- Could not stage ColorOS engine"
        done
        set_perm "$MODPATH/target-guard.sh" 0 0 0644
        set_perm "$MODPATH/adaptive.sh" 0 0 0644
        # Prefer an already installed, verified matching/managed update. Never
        # create a new /data/app shadow on OPlus just to work around a mount.
        INITIAL_MODE=direct
        case "$active_path" in
            /data/app/*)
                if ix_file_matches "$MODPATH/apk/installer.apk" "$active_path"; then
                    INITIAL_MODE=existing
                elif printf '%s' "$PF_REPLACE" | grep -q "^$pkg "; then
                    # The user confirmed the replacement: service.sh rolls the copy
                    # back after boot, and the bind must already be active by then.
                    INITIAL_MODE=direct
                elif [ "$(cat /data/adb/installerx_revived/runtime_shadow_owned 2>/dev/null)" = "$pkg" ]; then
                    old_hash="$(cat /data/adb/installerx_revived/managed_previous_sha256 2>/dev/null)"
                    active_hash="$(ix_hash "$active_path")"
                    if [ -n "$old_hash" ] && [ "$old_hash" = "$active_hash" ]; then
                        INITIAL_MODE=existing
                    else
                        INITIAL_MODE=stock
                    fi
                else
                    # Foreign or unproven system-app updates must be left alone.
                    INITIAL_MODE=stock
                fi
                ;;
        esac
        printf '%s\n' "$INITIAL_MODE" > "$MODPATH/adaptive_initial"
        set_perm "$MODPATH/adaptive_initial" 0 0 0644
        ui_print "- ColorOS adaptive strategy: $INITIAL_MODE"
    fi
    [ -f "$MODPATH/mount-helper.sh" ] && set_perm "$MODPATH/mount-helper.sh" 0 0 0755
    [ -f "$MODPATH/early-guard.sh" ] && set_perm "$MODPATH/early-guard.sh" 0 0 0755
    [ -f "$MODPATH/post-fs-data.sh" ] && set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
    [ -f "$MODPATH/service.sh" ] && set_perm "$MODPATH/service.sh" 0 0 0755
    [ -f "$MODPATH/action.sh" ] && set_perm "$MODPATH/action.sh" 0 0 0755
    [ -f "$MODPATH/uninstall.sh" ] && set_perm "$MODPATH/uninstall.sh" 0 0 0755

    case "$engine" in
        direct) setup_direct_engine ;;
        fix) setup_fix_engine "$variant" "$partition" "$replace_folder" ;;
        *) setup_bind_engine ;;
    esac
    set_install_status "$STATUS_OK"
    return
}

cleanup_installer_caches() {
    for d in /data/resource-cache /data/system/package_cache; do
        [ -d "$d" ] || continue
        find "$d" -maxdepth 3 \( -iname '*packageinstaller*' -o -iname '*googlepackageinstaller*' -o -iname '*miuipackageinstaller*' -o -iname '*androidpackageinstaller*' \) -exec rm -rf {} + 2>/dev/null
    done
}

clean_files() {
    rm -rf "$MODPATH/addon" "$MODPATH/files" "$MODPATH/coloros" 2>/dev/null
    rm -f "$MODPATH/install.sh" "$MODPATH/preflight.sh" 2>/dev/null
    [ "$ROM_FAMILY" = coloros ] || cleanup_installer_caches
}

clear_stale_installerx_markers() {
    # A previously removed/disabled installed copy can survive while a new copy
    # is being staged in modules_update. KernelSU/KernelSU Next may otherwise
    # honor the stale marker on the next boot and remove/skip the fresh update.
    local base d
    rm -f "$MODPATH/disable" "$MODPATH/remove" >/dev/null 2>&1
    for base in /data/adb/modules /data/adb/modules_update; do
        [ -d "$base" ] || continue
        for d in "$base"/*; do
            [ -d "$d" ] || continue
            [ -f "$d/module.prop" ] || continue
            grep -q '^id=InstallerX_Revived$' "$d/module.prop" 2>/dev/null || continue
            rm -f "$d/disable" "$d/remove" >/dev/null 2>&1
        done
    done
}

register_with_mountify() {
    # This build intentionally has no system tree for meta-mount engines.
    # Remove stale allowlisting left by older builds so Mountify cannot turn a
    # previous InstallerX layout into a parent directory overlay.
    local list tmp
    list="/data/adb/mountify/modules.txt"
    [ -f "$list" ] || return 0
    tmp="${list}.installerx.$$"
    grep -vxF 'InstallerX_Revived' "$list" > "$tmp" 2>/dev/null || : > "$tmp"
    cat "$tmp" > "$list" 2>/dev/null || true
    rm -f "$tmp" >/dev/null 2>&1
}

run_install() {
    mods_center
    rm -f /data/adb/installerx_revived/ksu_umount_candidates \
          /data/adb/installerx_revived/namespace_compat_status >/dev/null 2>&1
    check_support
    . "$MODPATH/preflight.sh" || abort "- Missing preflight checks"
    pf_find_modules
    pf_find_copies
    pf_ask
    detect_root_manager
    if [ "$ROOT_MGR" != "Magisk" ]; then
        detect_meta_module
        print_meta_module_status
    else
        HAS_META_MODULE=0
        META_MODULE_NAME=""
        META_MODULE_ID=""
        META_MODULE_TRUSTED=0
    fi
    detect_rom_family
    [ "$ROM_FAMILY" = coloros ] || clear_stale_installerx_markers
    if [ "$ROM_FAMILY" = coloros ]; then
        # ColorOS target checks require the conflicting mounts to be gone.
        [ -z "$PF_REMOVE" ] || pf_second_pass
        local previous_moddir conflict
        previous_moddir="${MODDIR-}"
        MODDIR="$MODPATH/coloros"
        . "$MODPATH/coloros/mount-helper.sh" || abort "- Missing ColorOS mount checks"
        MODDIR="$previous_moddir"
        . "$MODPATH/coloros/install-target.sh" || abort "- Missing ColorOS target resolver"
        conflict="$(ix_find_conflict install "$MODPATH")"
        [ -z "$conflict" ] || abort "- Conflict detected: ${conflict##*/}. Disable/remove the other installer module and reboot first."
    fi
    add_installer
    pf_check_target
    if [ "$ROM_FAMILY" = coloros ]; then
        clear_stale_installerx_markers
        rm -f /data/adb/installerx_revived/boot_attempt /data/adb/installerx_revived/boot_bind_ready \
            /data/adb/installerx_revived/adaptive_next /data/adb/installerx_revived/adaptive_attempt \
            /data/adb/installerx_revived/adaptive_alt_target >/dev/null 2>&1
    fi
    register_with_mountify
    # An explicit flash/update must not inherit a previous boot-guard disable
    # marker into the newly staged module.
    rm -f "$MODPATH/disable" "$MODPATH/remove" >/dev/null 2>&1
    clean_files
    capture_install_snapshot
    pf_finish
}

run_install
