@echo off
chcp 65001 > nul
echo ============================================================
echo   🛑 Findy DB 서버 종료 중...
echo ============================================================

for /f "tokens=5" %%a in ('netstat -aon ^| findstr :5000 ^| findstr LISTENING') do (
    echo 포트 5000 사용 프로세스(PID %%a)를 종료합니다.
    taskkill /F /PID %%a > nul 2>&1
)

echo Findy DB 서버가 종료되었습니다.
pause
