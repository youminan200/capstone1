# UTF-8 Encoding
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$PYTHON = "C:\Users\youmi\.local\bin\python3.14.exe"

# 빌드된 정적 웹앱을 파이썬 고속 서버로 아이폰에 즉시 제공
& $PYTHON scripts\serve_iphone.py
