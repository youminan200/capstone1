@echo off
echo ============================================================
echo   Google Play Store (.aab) Release Builder - Findy
echo ============================================================
cd /d "%~dp0"

if not exist "android\key.properties" (
    echo [ERROR] android\key.properties not found.
    echo Copy android\key.properties.example to android\key.properties and fill in passwords.
    pause
    exit /b 1
)

echo Stopping Gradle daemon and verifying caches...
if exist "android\gradlew.bat" call "android\gradlew.bat" --stop >nul 2>&1
rmdir /S /Q "android\.gradle" >nul 2>&1
set "CORRUPT_8143="
if exist "%USERPROFILE%\.gradle\caches\8.14.3\kotlin-dsl\scripts" (
    for /d %%D in ("%USERPROFILE%\.gradle\caches\8.14.3\kotlin-dsl\scripts\*") do (
        if not exist "%%D\metadata.bin" set "CORRUPT_8143=1"
    )
)
if exist "%USERPROFILE%\.gradle\caches\8.14.3\groovy-dsl" (
    for /d %%D in ("%USERPROFILE%\.gradle\caches\8.14.3\groovy-dsl\*") do (
        if not exist "%%D\metadata.bin" set "CORRUPT_8143=1"
    )
)
if exist "%USERPROFILE%\.gradle\caches\8.14.3\transforms" (
    for /d %%D in ("%USERPROFILE%\.gradle\caches\8.14.3\transforms\*") do (
        if not exist "%%D\metadata.bin" set "CORRUPT_8143=1"
    )
)
if defined CORRUPT_8143 (
    echo [INFO] Corrupted Gradle 8.14.3 cache detected. Rebuilding clean cache...
    rmdir /S /Q "%USERPROFILE%\.gradle\caches\8.14.3" >nul 2>&1
)

set FLUTTER_ROOT=E:\flutter

echo Syncing app version metadata...
python "scripts\sync_app_version.py" %*
if errorlevel 1 (
    echo [ERROR] Version sync failed.
    pause
    exit /b 1
)

echo Building signed Android App Bundle (.aab)...
"E:\flutter\bin\cache\dart-sdk\bin\dart.exe" --packages="E:\flutter\packages\flutter_tools\.dart_tool\package_config.json" "E:\flutter\bin\cache\flutter_tools.snapshot" build appbundle --release --obfuscate --split-debug-info=build/app/outputs/symbols
if errorlevel 1 (
    echo [ERROR] App bundle build failed.
    pause
    exit /b 1
)

echo.
echo [SUCCESS] Play Store bundle created:
echo   e:\findy\build\app\outputs\bundle\release\app-release.aab
echo.
pause
