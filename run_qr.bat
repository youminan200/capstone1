@echo off
chcp 65001 > nul
setlocal enabledelayedexpansion

echo ============================================================
echo   📱 Findy 앱 APK 빌드 및 터미널 QR 코드 배포 실행기
echo ============================================================
echo.

set FLUTTER_CMD=E:\flutter\bin\flutter.bat
set PYTHON_CMD=C:\Users\youmi\.local\bin\python3.14.exe

echo [1/2] Flutter APK 빌드를 시작합니다... (debug 모드)
call "%FLUTTER_CMD%" build apk --debug

if %ERRORLEVEL% neq 0 (
    echo.
    echo ❌ APK 빌드에 실패했습니다. 로그를 확인해 주세요.
    pause
    exit /b %ERRORLEVEL%
)

echo.
echo [2/2] 로컬 다운로드 웹서버 구동 및 터미널 QR 코드를 생성합니다...
echo.
"%PYTHON_CMD%" scripts\serve_qr.py

pause
