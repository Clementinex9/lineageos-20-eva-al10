#!/usr/bin/env bash
# Standalone installer for the custom P9 Dual-Camera Filter App (Aperture-P9-LeicaLUT.apk)
# Optional: --with-libui pushes libui-system64-eva.so / libui-vndk33-eva.so (root required)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APK="${APK:-$ROOT_DIR/Aperture-P9-LeicaLUT.apk}"
ADB_BIN="${ADB_BIN:-$(command -v adb || true)}"

[[ -n "$ADB_BIN" ]] || { echo "[ERROR] adb not found in PATH" >&2; exit 1; }
[[ -f "$APK" ]] || { echo "[ERROR] Missing $APK" >&2; exit 1; }

"$ADB_BIN" wait-for-device
echo "[INFO] Installing $(basename "$APK")..."
"$ADB_BIN" install -r "$APK"

if [[ "${1:-}" == "--with-libui" ]]; then
  LIB_SYS="$ROOT_DIR/libui-system64-eva.so"
  LIB_VNDK="$ROOT_DIR/libui-vndk33-eva.so"
  [[ -f "$LIB_SYS" && -f "$LIB_VNDK" ]] || { echo "[ERROR] Missing libui-*.so files" >&2; exit 1; }
  echo "[INFO] Requesting adb root & remount to push libui-*-eva.so..."
  "$ADB_BIN" root
  "$ADB_BIN" wait-for-device
  "$ADB_BIN" remount || { echo "[ERROR] adb remount failed (requires userdebug/unlocked verity)" >&2; exit 1; }
  "$ADB_BIN" push "$LIB_SYS" /system/lib64/libui.so
  "$ADB_BIN" push "$LIB_VNDK" /apex/com.android.vndk.current/lib64/libui.so || \
    echo "[WARN] /apex/com.android.vndk.current is read-only; runtime APEX override skipped (already baked into ROM)."
  "$ADB_BIN" shell chmod 0644 /system/lib64/libui.so
  echo "[INFO] Rebooting to apply libui.so changes..."
  "$ADB_BIN" reboot
fi

echo "[INFO] Done!"
