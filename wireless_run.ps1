# UTF-8 Encoding
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ADB = "C:\Users\youmi\AppData\Local\Android\Sdk\platform-tools\adb.exe"
$FLUTTER = "E:\flutter\bin\flutter.bat"

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  📶 Android Wireless Debugging (무선 디버깅) 연결 도우미" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. 휴대폰과 PC가 [동일한 Wi-Fi]에 연결되어 있어야 합니다." -ForegroundColor Yellow
Write-Host "2. 휴대폰 [설정] -> [개발자 옵션] -> [무선 디버깅] 활성화(ON)" -ForegroundColor Yellow
Write-Host "3. [페어링 코드로 기기 페어링] 클릭" -ForegroundColor Yellow
Write-Host ""

$pairIp = Read-Host "1. 화면의 IP 주소 및 포트 입력 (예: 192.168.0.15:43215)"
$pairCode = Read-Host "2. 화면의 6자리 페어링 코드 입력 (예: 123456)"

if (-not [string]::IsNullOrWhiteSpace($pairIp) -and -not [string]::IsNullOrWhiteSpace($pairCode)) {
    Write-Host "`n⏳ 페어링 시도 중..." -ForegroundColor Green
    & $ADB pair $pairIp $pairCode
}

Write-Host "`n3. 무선 디버깅 메인 화면에 표시된 [IP 주소 및 포트]를 확인하세요." -ForegroundColor Yellow
$connectIp = Read-Host "연결용 IP 및 포트 입력 (예: 192.168.0.15:37123)"

if (-not [string]::IsNullOrWhiteSpace($connectIp)) {
    Write-Host "`n⏳ 기기 연결 시도 중..." -ForegroundColor Green
    & $ADB connect $connectIp

    Write-Host "`n🔍 연결된 기기 목록:" -ForegroundColor Green
    & $ADB devices

    Write-Host "`n🚀 휴대폰으로 Findy 앱을 무선 실행합니다..." -ForegroundColor Magenta
    & $FLUTTER run -d $connectIp
} else {
    Write-Host "`n연결용 IP가 입력되지 않아 종료합니다." -ForegroundColor Red
}

Read-Host "`n종료하려면 Enter 키를 누르세요..."
