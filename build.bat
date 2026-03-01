@echo off
setlocal EnableDelayedExpansion
:: ═══════════════════════════════════════════════════════════════
::  Scuba Dive Watch Face — Windows Auto Build Script
::  Downloads SDK, generates key, compiles .prg for your device
:: ═══════════════════════════════════════════════════════════════

set SDK_VERSION=7.4.3
set SDK_DIR=%USERPROFILE%\.garmin\connectiq-sdk
set KEY_FILE=%USERPROFILE%\.garmin\developer_key.der
set BUILD_DIR=%~dp0build
set SCRIPT_DIR=%~dp0

echo.
echo  [96m>>  Scuba Dive Watch Face - Build System[0m
echo  ----------------------------------------
echo.

:: ─── Check Java ────────────────────────────────────────────────
echo  [1/5] Checking Java...
java -version >nul 2>&1
if errorlevel 1 (
    echo  Java not found. Please install Java 17+:
    echo  https://adoptium.net/
    echo  Then re-run this script.
    pause
    exit /b 1
)
echo  [32m OK  Java found[0m

:: ─── Check/Download SDK ────────────────────────────────────────
echo.
echo  [2/5] Checking Connect IQ SDK...
if not exist "%SDK_DIR%\bin\monkeyc.bat" (
    echo  Downloading SDK %SDK_VERSION%...
    if not exist "%SDK_DIR%" mkdir "%SDK_DIR%"
    set SDK_URL=https://developer.garmin.com/downloads/connect-iq/sdks/connectiq-sdk-windows-%SDK_VERSION%.zip
    curl -L -o "%TEMP%\garmin_sdk.zip" "!SDK_URL!"
    if errorlevel 1 (
        echo  [33m Could not auto-download SDK.[0m
        echo  Please:
        echo  1. Go to: https://developer.garmin.com/connect-iq/sdk/
        echo  2. Download the Windows SDK
        echo  3. Extract to: %SDK_DIR%
        echo  4. Re-run this script
        pause
        exit /b 1
    )
    echo  Extracting...
    powershell -command "Expand-Archive -Path '%TEMP%\garmin_sdk.zip' -DestinationPath '%SDK_DIR%' -Force"
    :: Flatten if nested
    for /d %%D in ("%SDK_DIR%\*") do (
        if exist "%%D\bin\monkeyc.bat" (
            xcopy "%%D\*" "%SDK_DIR%\" /E /Y /Q >nul
        )
    )
)
echo  [32m OK  SDK ready[0m

:: ─── Developer key ─────────────────────────────────────────────
echo.
echo  [3/5] Checking developer key...
if not exist "%KEY_FILE%" (
    echo  Generating developer key...
    if not exist "%USERPROFILE%\.garmin" mkdir "%USERPROFILE%\.garmin"
    :: Use Garmin's own key generator if available, else openssl
    where openssl >nul 2>&1
    if not errorlevel 1 (
        openssl genrsa -out "%USERPROFILE%\.garmin\developer_key.pem" 4096
        openssl pkcs8 -topk8 -inform PEM -outform DER -in "%USERPROFILE%\.garmin\developer_key.pem" -out "%KEY_FILE%" -nocrypt
    ) else (
        echo  OpenSSL not found. Using Connect IQ key generator...
        "%SDK_DIR%\bin\monkeybrains.jar" --generate-key "%KEY_FILE%"
    )
)
echo  [32m OK  Key ready[0m

:: ─── Select device ─────────────────────────────────────────────
echo.
echo  [4/5] Select target device:
echo.
echo   1) descentmk3      - Garmin Descent Mk3
echo   2) descentmk3i     - Garmin Descent Mk3i
echo   3) descentmk2      - Garmin Descent Mk2
echo   4) descentmk2i     - Garmin Descent Mk2i
echo   5) descentg2       - Garmin Descent G2
echo   6) fenix7          - Garmin Fenix 7
echo   7) fenix7pro       - Garmin Fenix 7 Pro
echo   8) fenix843mm      - Garmin Fenix 8 43mm
echo   9) fenix847mm      - Garmin Fenix 8 47mm
echo  10) epix2           - Garmin Epix 2
echo  11) epix2pro47mm    - Garmin Epix 2 Pro 47mm
echo  12) fr965           - Garmin Forerunner 965
echo  13) fr265           - Garmin Forerunner 265
echo  14) marq2           - Garmin MARQ 2
echo.
set /p DEVICE_NUM="  Enter number (1-14): "

if "%DEVICE_NUM%"=="1"  set TARGET=descentmk3
if "%DEVICE_NUM%"=="2"  set TARGET=descentmk3i
if "%DEVICE_NUM%"=="3"  set TARGET=descentmk2
if "%DEVICE_NUM%"=="4"  set TARGET=descentmk2i
if "%DEVICE_NUM%"=="5"  set TARGET=descentg2
if "%DEVICE_NUM%"=="6"  set TARGET=fenix7
if "%DEVICE_NUM%"=="7"  set TARGET=fenix7pro
if "%DEVICE_NUM%"=="8"  set TARGET=fenix843mm
if "%DEVICE_NUM%"=="9"  set TARGET=fenix847mm
if "%DEVICE_NUM%"=="10" set TARGET=epix2
if "%DEVICE_NUM%"=="11" set TARGET=epix2pro47mm
if "%DEVICE_NUM%"=="12" set TARGET=fr965
if "%DEVICE_NUM%"=="13" set TARGET=fr265
if "%DEVICE_NUM%"=="14" set TARGET=marq2

if not defined TARGET (
    echo  Invalid selection.
    pause
    exit /b 1
)
echo  [32m OK  Building for: %TARGET%[0m

:: ─── Compile ───────────────────────────────────────────────────
echo.
echo  [5/5] Compiling...
if not exist "%BUILD_DIR%" mkdir "%BUILD_DIR%"

"%SDK_DIR%\bin\monkeyc.bat" ^
    -f "%SCRIPT_DIR%monkey.jungle" ^
    -o "%BUILD_DIR%\ScubaDiveWatchFace.prg" ^
    -y "%KEY_FILE%" ^
    -d "%TARGET%" ^
    -r --warn

if errorlevel 1 (
    echo.
    echo  [31m BUILD FAILED. Check errors above.[0m
    pause
    exit /b 1
)

echo.
echo  [32m════════════════════════════════════════[0m
echo  [32m  BUILD SUCCESSFUL![0m
echo  [32m════════════════════════════════════════[0m
echo.
echo  Output: %BUILD_DIR%\ScubaDiveWatchFace.prg
echo.
echo  To install on your Garmin watch:
echo  1. Connect watch via USB
echo  2. Open watch storage drive
echo  3. Copy ScubaDiveWatchFace.prg to GARMIN\Apps\
echo  4. Safely eject watch
echo  5. On watch: Settings > Watch Face > Scuba Dive Face
echo.

:: Auto-copy if watch detected
for %%D in (D E F G H I J K L M N O P Q R S T U V W X Y Z) do (
    if exist "%%D:\GARMIN\Apps\" (
        echo  [33m Garmin watch detected at %%D:[0m
        set /p COPY_NOW="  Copy PRG to watch now? [y/N]: "
        if /i "!COPY_NOW!"=="y" (
            copy "%BUILD_DIR%\ScubaDiveWatchFace.prg" "%%D:\GARMIN\Apps\"
            echo  [32m Copied! Eject watch and change watch face.[0m
        )
    )
)

pause
