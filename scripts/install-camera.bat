@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "ROOT_DIR=%%~fI"
set "APK=%ROOT_DIR%\Aperture-P9-LeicaLUT.apk"

where adb >nul 2>nul || (
    echo [ERROR] adb not found in PATH
    exit /b 1
)
if not exist "%APK%" (
    echo [ERROR] Missing %APK%
    exit /b 1
)

adb wait-for-device
echo [INFO] Installing Aperture-P9-LeicaLUT.apk ...
adb install -r "%APK%" || exit /b 1
echo [INFO] Done!
endlocal
