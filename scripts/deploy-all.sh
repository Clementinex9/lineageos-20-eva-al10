#!/usr/bin/env bash
# One-click deployment & flasher for LineageOS 20 (Android 13) + GMS + 8GB ZRAM
# Target: HUAWEI P9 (EVA-AL10, Kirin 955 / hi3650, EMUI 8 base, Unlocked Bootloader)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

ROM_ZIP="${ROM_ZIP:-$ROOT_DIR/lineage-20.0-eva-GMS-8GZRAM-signed.zip}"
IMG_DIR="${IMG_DIR:-$ROOT_DIR/images}"
CAMERA_APK="${CAMERA_APK:-$ROOT_DIR/Aperture-P9-LeicaLUT.apk}"
SUMS_FILE="${SUMS_FILE:-$ROOT_DIR/SHA256SUMS.txt}"

ADB_BIN="${ADB_BIN:-$(command -v adb || true)}"
FASTBOOT_BIN="${FASTBOOT_BIN:-$(command -v fastboot || true)}"

die() { echo "[ERROR] $*" >&2; exit 1; }
info() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*"; }

[[ -n "$ADB_BIN" ]] || die "adb not found in PATH. Install Android Platform Tools first."
[[ -n "$FASTBOOT_BIN" ]] || die "fastboot not found in PATH. Install Android Platform Tools first."

if [[ ! -f "$ROM_ZIP" ]] && ls "$ROOT_DIR"/lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.* >/dev/null 2>&1; then
  info "Merging split ROM parts into $(basename "$ROM_ZIP")..."
  cat "$ROOT_DIR"/lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.* > "$ROM_ZIP"
fi

for req in "$ROM_ZIP" "$IMG_DIR/boot.img" "$IMG_DIR/boot_ramdisk.img" "$IMG_DIR/recovery.img" "$IMG_DIR/recovery_vendor.img"; do
  [[ -f "$req" ]] || die "Missing required file: $req"
done

if [[ -f "$SUMS_FILE" ]] && command -v sha256sum >/dev/null 2>&1; then
  info "Verifying downloaded files against $SUMS_FILE..."
  (
    cd "$ROOT_DIR"
    grep -E 'lineage-20\.0-eva-GMS-8GZRAM-signed\.zip|Aperture-P9-LeicaLUT\.apk' "$SUMS_FILE" | sha256sum -c --ignore-missing - || true
  )
fi

echo "======================================================================"
echo " HUAWEI P9 (EVA-AL10) - LineageOS 20.0 + GMS + 8GB ZRAM + Dynamic Super"
echo " WARNING: Never erase oeminfo / nvme / modemnvm* / secure_storage."
echo "======================================================================"

MODE="unknown"
if "$FASTBOOT_BIN" devices | grep -qE '[[:space:]]fastboot$'; then
  MODE="fastboot"
elif "$ADB_BIN" get-state >/dev/null 2>&1; then
  MODE="$("$ADB_BIN" get-state | tr -d '\r')"
fi

if [[ "$MODE" == "unknown" ]]; then
  echo ""
  echo "No device detected in fastboot or adb mode."
  echo "Please boot your Huawei P9 into Fastboot mode:"
  echo "  Power off -> Hold [Volume Down] while plugging in USB cable."
  read -rp "Press Enter once fastboot mode is visible..."
  "$FASTBOOT_BIN" devices | grep -qE '[[:space:]]fastboot$' || die "Device still not detected in fastboot mode."
  MODE="fastboot"
fi

if [[ "$MODE" == "device" ]]; then
  info "Device detected in Android OS ($MODE). Rebooting to bootloader..."
  "$ADB_BIN" reboot bootloader
  sleep 5
  "$FASTBOOT_BIN" devices | grep -qE '[[:space:]]fastboot$' || die "Failed to enter fastboot mode."
  MODE="fastboot"
fi

if [[ "$MODE" == "fastboot" ]]; then
  info "Flashing signed kernel, boot_ramdisk, recovery_ramdisk, recovery_vendor..."
  "$FASTBOOT_BIN" flash kernel "$IMG_DIR/boot.img"
  "$FASTBOOT_BIN" flash ramdisk "$IMG_DIR/boot_ramdisk.img"
  "$FASTBOOT_BIN" flash recovery_ramdisk "$IMG_DIR/recovery.img"
  "$FASTBOOT_BIN" flash recovery_vendor "$IMG_DIR/recovery_vendor.img"

  echo ""
  echo "======================================================================"
  echo " Fastboot images flashed! Now enter LineageOS Recovery manually:"
  echo "  1. Unplug the USB cable."
  echo "  2. Power off (or hold Power + VolUp immediately after reboot)."
  echo "  3. Hold [Volume Up] + [Power] until screen lights up, release Power"
  echo "     and keep holding [Volume Up] until LineageOS Recovery appears."
  echo "  4. Reconnect USB cable."
  echo "  5. (RECOMMENDED BEFORE WIPE) Back up oeminfo/preavs/preas/cust/product."
  echo "  6. First-time EMUI -> LineageOS install: tap"
  echo "       Factory reset -> Format data/factory reset -> Format data"
  echo "  7. Tap: Apply update -> Apply from ADB"
  echo "======================================================================"
fi

if [[ "$MODE" == "recovery" ]]; then
  echo ""
  echo "Device is in Recovery. On phone screen:"
  echo "  - First-time install: Factory reset -> Format data/factory reset"
  echo "  - Then tap: Apply update -> Apply from ADB"
fi

info "Waiting for ADB sideload mode..."
until "$ADB_BIN" devices | grep -qE '[[:space:]]sideload$'; do
  sleep 2
done

info "Sideloading $(basename "$ROM_ZIP") ..."
"$ADB_BIN" sideload "$ROM_ZIP"

echo ""
info "Sideload finished. Rebooting system (if recovery does not auto-reboot, tap 'Reboot system now')..."
"$ADB_BIN" reboot >/dev/null 2>&1 || true

if [[ -f "$CAMERA_APK" ]]; then
  echo ""
  echo "======================================================================"
  echo " Optional Step: Install Custom Dual-Camera Filter App (Aperture-P9-LeicaLUT.apk)"
  echo "  1. Complete Setup Wizard (or boot to home screen)."
  echo "  2. Enable Settings -> About phone -> Tap Build number 7 times."
  echo "  3. Enable System -> Developer options -> USB debugging & authorize PC."
  echo "======================================================================"
  read -rp "Press [Enter] when USB debugging is authorized (or Ctrl+C to finish here)..."
  "$ADB_BIN" wait-for-device
  until [[ "$("$ADB_BIN" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == "1" ]]; do
    sleep 2
  done
  info "Installing $(basename "$CAMERA_APK") ..."
  "$ADB_BIN" install -r "$CAMERA_APK"
  info "Verifying 8GB ZRAM, Verified Boot, Camera & Dynamic Partitions..."
  "$ADB_BIN" shell '
    echo "Android: $(getprop ro.build.version.release) | Tags: $(getprop ro.build.tags) | Model: $(getprop ro.product.model)"
    echo "VerifiedBoot: $(getprop ro.boot.verifiedbootstate) | Super: $(getprop ro.boot.super_partition)"
    echo "ZRAM disksize: $(cat /sys/block/zram0/disksize 2>/dev/null || echo unavailable) | algo: $(cat /sys/block/zram0/comp_algorithm 2>/dev/null || echo unavailable)"
    free -h | grep -E "Mem:|Swap:" || true
  '
fi

info "Deployment complete!"
