import os
import sys
import socket
import http.server
import socketserver
import qrcode
from pathlib import Path

def get_local_ip():
    """PC의 로컬 네트워크 IP 주소 획득"""
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        # 외부 통신 시도(실제 패킷 미전송)를 통해 LAN IP 식별
        s.connect(('8.8.8.8', 80))
        ip = s.getsockname()[0]
    except Exception:
        ip = '127.0.0.1'
    finally:
        s.close()
    return ip

def print_qr(text):
    """콘솔 터미널에 아스키 QR 코드 출력"""
    qr = qrcode.QRCode()
    qr.add_data(text)
    qr.make()
    qr.print_ascii(invert=True)

def main():
    port = 8080
    local_ip = get_local_ip()

    # APK 파일 경로 탐색
    apk_rel_dir = Path("build/app/outputs/flutter-apk")
    apk_file = apk_rel_dir / "app-release.apk"
    if not apk_file.exists():
        apk_file = apk_rel_dir / "app-debug.apk"

    print("=" * 60)
    print(" 🚀 Findy 앱 로컬 배포 & 무선 APK 다운로드 서버")
    print("=" * 60)

    if apk_file.exists():
        serve_dir = apk_file.parent.resolve()
        filename = apk_file.name
        download_url = f"http://{local_ip}:{port}/{filename}"

        print(f"\n✅ 빌드된 APK 파일 발견: {apk_file}")
        print(f"📡 스마트폰 브라우저/카메라로 아래 QR 코드를 스캔하세요:\n")
        print_qr(download_url)
        print(f"\n🔗 직접 다운로드 주소: {download_url}")
        print("\n💡 주의: 스마트폰이 PC와 동일한 Wi-Fi 네트워크에 연결되어 있어야 합니다.")
        print("서버를 종료하려면 Ctrl + C 를 누르세요.\n")

        os.chdir(serve_dir)
        Handler = http.server.SimpleHTTPRequestHandler
        with socketserver.TCPServer(("", port), Handler) as httpd:
            try:
                httpd.serve_forever()
            except KeyboardInterrupt:
                print("\n서버가 종료되었습니다.")
    else:
        print("\n❌ APK 빌드 파일을 찾을 수 없습니다.")
        print("먼저 'flutter build apk'를 실행해 주세요.")

if __name__ == "__main__":
    main()
