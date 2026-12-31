#!/system/bin/sh
# Shared by the installer and the boot scripts. No mounts are performed here.

ix_known_package() {
    case "$1" in
        com.android.packageinstaller|com.google.android.packageinstaller|com.miui.packageinstaller) return 0 ;;
        *) return 1 ;;
    esac
}

# OPlus OEM partitions are also exposed through /mnt/vendor or system aliases.
# Accept only installer-style APK paths within the actual privileged-app tree.
# The same policy applies to OnePlus, OPPO and realme.
ix_oplus_path_shape() {
    local rel
    case "$1" in
        /my_product/*|/system/my_product/*|/mnt/vendor/my_product/*|/mnt/my_product/*) ;;
        *) return 1 ;;
    esac
    case "$1" in */../*|*/./*|*//*|*/ModPackageInstaller/*) return 1 ;; esac
    rel="${1#*/my_product/}"
    case "$rel" in
        non_overlay/priv-app/*) rel="${rel#non_overlay/priv-app/}" ;;
        priv-app/*) rel="${rel#priv-app/}" ;;
        *) return 1 ;;
    esac
    case "$rel" in
        */*/*|/*|*/.apk) return 1 ;;
        */*.apk) return 0 ;;
        *) return 1 ;;
    esac
}

ix_system_path_shape() {
    case "$1" in
        /my_product/*|/system/my_product/*|/mnt/vendor/my_product/*|/mnt/my_product/*)
            ix_oplus_path_shape "$1"; return $? ;;
        /system/*.apk|/product/*.apk|/system_ext/*.apk|/vendor/*.apk|/odm/*.apk) ;;
        *) return 1 ;;
    esac
    case "$1" in
        */../*|*/./*|*//*|*/ModPackageInstaller/*) return 1 ;;
    esac
    return 0
}

# OEM mount aliases, never fabricate a new APK or select a /data/app path.
ix_oplus_aliases() {
    local t="$1" rel prefix
    ix_oplus_path_shape "$t" || return 1
    case "$t" in
        /my_product/*) rel="${t#/my_product/}" ;;
        /system/my_product/*) rel="${t#/system/my_product/}" ;;
        /mnt/vendor/my_product/*) rel="${t#/mnt/vendor/my_product/}" ;;
        /mnt/my_product/*) rel="${t#/mnt/my_product/}" ;;
        *) return 1 ;;
    esac
    echo "$t"
    for prefix in /my_product /system/my_product /mnt/vendor/my_product /mnt/my_product; do
        [ "$prefix/$rel" = "$t" ] || echo "$prefix/$rel"
    done
}

# Classify the longest covering mount of the canonical file. A synthetic
# PackageInstaller folder created by Magic Mount is NOT a ROM base.
# Also recognize this module's own exact-file bind for updates/rechecks.
ix_mount_kind() {
    local real="$1" info="${2:-/proc/self/mountinfo}" require_ro="${3:-0}"
    awk -v t="$real" -v readonly="$require_ro" '
        {
            mp=$5
            if (mp != "/" && t != mp && index(t,mp "/") != 1) next
            if (length(mp)<length(best)) next
            best=mp; root=$4; opts=$6; fs=""; src=""; super=""
            for(i=7;i<=NF;i++) if($i=="-") {fs=$(i+1);src=$(i+2);super=$(i+3);break}
        }
        END {
            if (best=="") exit 1
            if(best==t && (root=="/.installerx_revived/installer.apk" ||
                root ~ /\/adb\/modules\/InstallerX_Revived\/apk\/installer\.apk$/)) {
                print "owned"; exit 0
            }
            if (fs !~ /^(erofs|ext4|f2fs|squashfs)$/) exit 1
            if (src !~ /^\/dev\/(block\/|root$)/) exit 1
            if (root ~ /(^|\/)(data|adb|modules|modules_update|\.installerx_revived)(\/|$)/) exit 1
            if ((readonly==1 || t ~ /^\/(my_product|system\/my_product|mnt\/vendor\/my_product|mnt\/my_product)\//) &&
                opts !~ /(^|,)ro(,|$)/ && super !~ /(^|,)ro(,|$)/ &&
                fs !~ /^(erofs|squashfs)$/) exit 1
            print "rom"
        }
    ' "$info" 2>/dev/null
}

ix_target_kind() {
    local p="$1" real readonly=0
    ix_system_path_shape "$p" && [ -f "$p" ] && [ -s "$p" ] || return 1
    real="$(readlink -f "$p" 2>/dev/null)" || return 1
    case "$real" in
        /system/*|/system_ext/*|/product/*|/vendor/*|/odm/*|/my_product/*|/mnt/vendor/my_product/*|/mnt/my_product/*) ;;
        *) return 1 ;;
    esac
    # Preserve the read-only requirement even if readlink resolves an OEM
    # alias into a generic /system or /product path.
    ix_oplus_path_shape "$p" && readonly=1
    ix_mount_kind "$real" /proc/self/mountinfo "$readonly"
}

# The three layouts share the same logical role on the device. Detect another
# installer mod even if it mounts a different directory and has no .replace.
# Search pending copies at installation as well; do not alter foreign modules.
ix_find_conflict() {
    local phase="$1" own="$2" root m mid p name hit
    for root in /data/adb/modules /data/adb/modules_update; do
        [ "$phase" = boot ] && [ "$root" = /data/adb/modules_update ] && continue
        [ -d "$root" ] || continue
        for m in "$root"/*; do
            [ -d "$m" ] && [ -f "$m/module.prop" ] || continue
            [ "$m" = "$own" ] && continue
            mid="$(sed -n 's/^id=//p' "$m/module.prop" | head -n 1)"
            [ "$mid" = InstallerX_Revived ] && continue
            [ -f "$m/disable" ] && continue
            # At install, a remove marker need not mean its current mounts
            # are gone; require a reboot before installing over them.
            if [ "$phase" = boot ] && [ -f "$m/remove" ]; then continue; fi
            if ix_known_package "$mid"; then echo "$m"; return 0; fi
            name="$(sed -n 's/^name=//p' "$m/module.prop" | head -n 1)"
            if echo "$name" | grep -qiE 'installerx[ _-]*revived'; then echo "$m"; return 0; fi
            p="$(cat "$m/target_pkg" 2>/dev/null)"
            if ix_known_package "$p"; then echo "$m"; return 0; fi
            p="$(cat "$m/target_apk" 2>/dev/null)"
            case "$p" in
                *[Pp]ackage[Ii]nstaller*.apk) echo "$m"; return 0 ;;
            esac
            for name in system product system_ext vendor odm my_product; do
                [ -d "$m/$name" ] || continue
                hit="$(find "$m/$name" -maxdepth 7 -type f -iname '*packageinstaller*.apk' 2>/dev/null | grep -E '/(priv-app|app)/' | head -n 1)"
                [ -n "$hit" ] && { echo "$m"; return 0; }
                hit="$(find "$m/$name" -maxdepth 7 -type f -name '.replace' 2>/dev/null | grep -iE '/[^/]*packageinstaller[^/]*/\.replace$' | head -n 1)"
                [ -n "$hit" ] && { echo "$m"; return 0; }
            done
        done
    done
    return 1
}
