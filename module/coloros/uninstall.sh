#!/system/bin/sh
# Root manager removes the module at boot. Avoid changing a live PackageManager
# namespace or uninstalling a system-app update while the framework is running.
# Existing updated APKs are left intact; ownership proof is kept for upgrades.
MODDIR=${0%/*}
STATE=/data/adb/installerx_revived
rm -f "$STATE/adaptive_next" "$STATE/adaptive_attempt" "$STATE/adaptive_alt_target" \
      "$STATE/boot_attempt" "$STATE/boot_bind_ready" \
      "$STATE/direct_bind_status" >/dev/null 2>&1
exit 0
