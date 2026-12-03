@echo off
setlocal enabledelayedexpansion

REM One-click deployment & flasher for LineageOS 20 (Android 13) + GMS + 8GB ZRAM
REM Target: HUAWEI P9 (EVA-AL10, Kirin 955 / hi3650, EMUI 8 base, Unlocked Bootloader)

set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "ROOT_DIR=%%~fI"

set "ROM_ZIP=%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip"
set "IMG_DIR=%ROOT_DIR%\images"
set "CAMERA_APK=%ROOT_DIR%\Aperture-P9-LeicaLUT.apk"

where adb >nul 2>nul || (
    echo [ERROR] adb not found in PATH. Install Android Platform Tools first.
    exit /b 1
)
where fastboot >nul 2>nul || (
    echo [ERROR] fastboot not found in PATH. Install Android Platform Tools first.
    exit /b 1
)

if not exist "%ROM_ZIP%" (
    if exist "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.00" (
        echo [INFO] Merging split ROM parts into lineage-20.0-eva-GMS-8GZRAM-signed.zip...
        copy /b "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.00" + "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.01" + "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.02" + "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.03" + "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.04" + "%ROOT_DIR%\lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.05" "%ROM_ZIP%" >nul || exit /b 1
    )
)

for %%F in ("%ROM_ZIP%" "%IMG_DIR%\boot.img" "%IMG_DIR%\boot_ramdisk.img" "%IMG_DIR%\recovery.img" "%IMG_DIR%\recovery_vendor.img") do (
    if not exist %%F (
        echo [ERROR] Missing required file: %%~F
        exit /b 1
    )
)

echo ======================================================================
echo  HUAWEI P9 (EVA-AL10) - LineageOS 20.0 + GMS + 8GB ZRAM + Dynamic Super
echo  WARNING: Never erase oeminfo / nvme / modemnvm* / secure_storage.
echo ======================================================================

set "HAS_FB="
for /f "tokens=1,2" %%A in ('fastboot devices') do (
    if "%%B"=="fastboot" set "HAS_FB=1"
)

if defined HAS_FB goto :flash_fastboot

for /f "delims=" %%S in ('adb get-state 2^>nul') do set "ADB_STATE=%%S"
if "%ADB_STATE%"=="device" (
    echo [INFO] Rebooting device from Android OS to bootloader...
    adb reboot bootloader
    timeout /t 5 /nobreak >nul
    goto :flash_fastboot
)
if "%ADB_STATE%"=="sideload" goto :do_sideload
if "%ADB_STATE%"=="recovery" goto :prompt_sideload

echo.
echo Please boot your Huawei P9 into Fastboot mode:
echo   Power off -^> Hold [Volume Down] while plugging in USB cable.
pause

:flash_fastboot
echo [INFO] Flashing signed kernel, ramdisk, recovery_ramdisk, recovery_vendor...
fastboot flash kernel "%IMG_DIR%\boot.img" || exit /b 1
fastboot flash ramdisk "%IMG_DIR%\boot_ramdisk.img" || exit /b 1
fastboot flash recovery_ramdisk "%IMG_DIR%\recovery.img" || exit /b 1
fastboot flash recovery_vendor "%IMG_DIR%\recovery_vendor.img" || exit /b 1

echo.
echo ======================================================================
echo  Fastboot images flashed! Now enter LineageOS Recovery manually:
echo   1. Unplug the USB cable.
echo   2. Hold [Volume Up] + [Power] until screen lights up, release Power
echo      and keep holding [Volume Up] until LineageOS Recovery appears.
echo   3. Reconnect USB cable.
echo   4. First-time EMUI -^> LineageOS install: tap
echo        Factory reset -^> Format data/factory reset -^> Format data
echo   5. Tap: Apply update -^> Apply from ADB
echo ======================================================================

:prompt_sideload
echo [INFO] Waiting for ADB sideload mode...
:wait_sideload
set "HAS_SL="
for /f "tokens=1,2" %%A in ('adb devices') do (
    if "%%B"=="sideload" set "HAS_SL=1"
)
if not defined HAS_SL (
    timeout /t 2 /nobreak >nul
    goto :wait_sideload
)

:do_sideload
echo [INFO] Sideloading %ROM_ZIP% ...
adb sideload "%ROM_ZIP%" || exit /b 1

echo [INFO] Rebooting system...
adb reboot >nul 2>nul

if exist "%CAMERA_APK%" (
    echo.
    echo ======================================================================
    echo  Optional Step: Install Custom Dual-Camera Filter App (Aperture-P9-LeicaLUT.apk)
    echo   1. Complete Setup Wizard and enable USB debugging in Developer options.
    echo   2. Authorize this PC on the phone screen.
    echo ======================================================================
    pause
    adb wait-for-device
    echo [INFO] Installing %CAMERA_APK% ...
    adb install -r "%CAMERA_APK%" || exit /b 1
    adb shell "echo Android: $(getprop ro.build.version.release) Tags: $(getprop ro.build.tags) VerifiedBoot: $(getprop ro.boot.verifiedbootstate); echo ZRAM: $(cat /sys/block/zram0/disksize 2>/dev/null)"
)

echo [INFO] Deployment complete!
endlocal
