@echo off
echo ============================================================
echo   Findy Android APK + Web SEO Build and Vercel Deploy
echo ============================================================
cd /d "%~dp0"

if not exist "android\key.properties" (
    echo [ERROR] android\key.properties not found.
    echo Copy android\key.properties.example to android\key.properties and fill in passwords.
    pause
    exit /b 1
)

echo [1/6] Stopping Gradle daemon and verifying caches...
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

echo [1.5/6] Syncing app version metadata...
python "scripts\sync_app_version.py" %*
if errorlevel 1 (
    echo [ERROR] Version sync failed.
    pause
    exit /b 1
)

echo [2/6] Building signed Android APK (release)...
"E:\flutter\bin\cache\dart-sdk\bin\dart.exe" --packages="E:\flutter\packages\flutter_tools\.dart_tool\package_config.json" "E:\flutter\bin\cache\flutter_tools.snapshot" build apk --release --obfuscate --split-debug-info=build/app/outputs/symbols
if errorlevel 1 (
    echo [ERROR] APK build failed.
    pause
    exit /b 1
)

echo [3/6] Building Flutter Web (release)...
rmdir /S /Q ".dart_tool\flutter_build" >nul 2>&1
rmdir /S /Q "build\web" >nul 2>&1
"E:\flutter\bin\cache\dart-sdk\bin\dart.exe" --packages="E:\flutter\packages\flutter_tools\.dart_tool\package_config.json" "E:\flutter\bin\cache\flutter_tools.snapshot" build web --release --no-wasm-dry-run
if errorlevel 1 (
    echo [ERROR] Web build failed.
    pause
    exit /b 1
)

echo [4/6] Copying static SEO, API, and Findy.apk into build\web...
copy /Y "web\kakao_map.html" "build\web\" >nul
copy /Y "web\404.html" "build\web\" >nul
copy /Y "web\vercel.json" "build\web\" >nul
copy /Y "web\package.json" "build\web\" >nul
copy /Y "web\privacy.html" "build\web\" >nul
copy /Y "web\download.html" "build\web\" >nul
copy /Y "web\qr.html" "build\web\" >nul
copy /Y "web\robots.txt" "build\web\" >nul
copy /Y "web\sitemap.xml" "build\web\" >nul
xcopy /E /I /Y "web\api" "build\web\api\" >nul
copy /Y "build\app\outputs\flutter-apk\app-release.apk" "build\web\Findy.apk" >nul
if errorlevel 1 (
    echo [ERROR] Failed to copy Findy.apk.
    pause
    exit /b 1
)

echo [5/6] Syncing build\web_deploy and deploying to Vercel...
robocopy "build\web" "build\web_deploy" /MIR /XD ".vercel"
cd /d "%~dp0build\web_deploy"
call vercel --prod --yes
if errorlevel 1 (
    echo [ERROR] Vercel deploy failed.
    cd /d "%~dp0"
    pause
    exit /b 1
)

echo [6/6] Pushing source and web changes to GitHub (APK excluded via .gitignore)...
cd /d "%~dp0"
set GCM_INTERACTIVE=never
set "GIT_EXE=C:\Users\youmi\AppData\Local\GitHubDesktop\app-3.6.5\resources\app\git\cmd\git.exe"
if not exist "%GIT_EXE%" set "GIT_EXE=git"
"%GIT_EXE%" add -A
"%GIT_EXE%" commit -m "feat: add SEO metadata, sitemap, Android APK download page, and signed APK"
"%GIT_EXE%" push origin main
"%GIT_EXE%" push origin main:gh-pages

echo.
echo [SUCCESS] Web App, SEO files, and Findy.apk deployed!
echo   Web App:       https://findy-1-nine.vercel.app
echo   APK Download:  https://findy-1-nine.vercel.app/download.html
echo   Direct APK:    https://findy-1-nine.vercel.app/Findy.apk
echo   Sitemap XML:   https://findy-1-nine.vercel.app/sitemap.xml
echo.
pause

