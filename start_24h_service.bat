@echo off
chcp 65001 > nul
echo ============================================================
echo   🛡️ Findy 24시간 무중단 서버 (DB + iOS/Android/Web) 시작
echo ============================================================
cd /d "%~dp0"
start "" wscript.exe start_24h_background.vbs
echo.
echo ✅ Findy 공식 서비스 및 백그라운드 24시간 자동 복구(Watchdog)가 실행되었습니다!
echo 👉 외부 어디서나 접속 가능한 Findy 공식 링크: https://findy-1.vercel.app
echo 👉 Findy 주변지도 바로가기: https://findy-1.vercel.app/#/main/map
echo.
start "" "https://findy-1.vercel.app/"
pause

