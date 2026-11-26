@echo off
chcp 65001 > nul
echo ============================================================
echo   🚀 Findy v2.0 웹 빌드 및 GitHub / Vercel 원클릭 배포기
echo ============================================================
cd /d "%~dp0"

echo [1/3] Flutter Web 릴리즈 빌드를 생성합니다...
call E:\flutter\bin\flutter.bat build web --release
copy /Y web\404.html build\web\404.html > nul
copy /Y web\vercel.json build\web\vercel.json > nul

echo [2/3] GitHub (youminan200/capstone1) 저장소에 커밋 및 푸시합니다...
set GIT_EXE=C:\Users\youmi\AppData\Local\GitHubDesktop\app-3.6.5\resources\app\git\cmd\git.exe
if not exist "%GIT_EXE%" set GIT_EXE=git
"%GIT_EXE%" add -A
"%GIT_EXE%" commit -m "Deploy Findy v2.0 update and 404 refresh fix"
"%GIT_EXE%" push --force origin main
"%GIT_EXE%" push --force origin main:gh-pages

echo [3/3] Vercel 프로덕션 서버(https://findy-1.vercel.app)에 배포합니다...
call npx vercel --prod

echo.
echo ✅ 모든 배포가 완료되었습니다! https://findy-1.vercel.app 에서 확인하세요.
pause

