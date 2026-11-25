@echo off
chcp 65001 > nul
echo ============================================================
echo   🚀 Findy Flask DB 서버 실행기
echo ============================================================
cd /d "%~dp0server"

python -m pip install -r requirements.txt
echo.
echo DB 및 서버를 시작합니다...
echo 관리자 뷰어 페이지: http://localhost:5000/admin
echo.
python server.py
pause
