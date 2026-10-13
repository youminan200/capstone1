import os
import sys
import socket
import http.server
import socketserver
import qrcode
from pathlib import Path

# 멀티스레딩 HTTP 서버 (아이폰의 다중 리소스 동시 요청 처리)
class ThreadingHTTPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    daemon_threads = True
    allow_reuse_address = True

class SafariCompatibleHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        super().end_headers()

    def do_GET(self):
        # Flutter SPA: 파일이 존재하지 않으면 index.html로 폴백
        path = self.path.split('?')[0].split('#')[0]
        file_path = Path(os.getcwd()) / path.lstrip('/')
        if not file_path.exists() and not path.startswith('/flutter') and '.' not in Path(path).name:
            self.path = '/index.html'
        super().do_GET()

    # Safari가 연결을 조기 종료할 때 터미널 에러 로그 무시
    def handle_one_request(self):
        try:
            super().handle_one_request()
        except (ConnectionResetError, ConnectionAbortedError, BrokenPipeError):
            pass


    def log_message(self, format, *args):
        # 성공 요청 및 주요 요청만 깔끔히 로깅
        sys.stderr.write(f"[{self.client_address[0]}] {format % args}\n")

def get_wifi_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(('8.8.8.8', 80))
        ip = s.getsockname()[0]
    except Exception:
        ip = '127.0.0.1'
    finally:
        s.close()
    return ip

def print_qr(text):
    qr = qrcode.QRCode()
    qr.add_data(text)
    qr.make()
    qr.print_ascii(invert=True)

def main():
    port = 5050
    ip = get_wifi_ip()
    web_dir = Path("build/web").resolve()

    if not web_dir.exists():
        print("❌ build/web 폴더를 찾을 수 없습니다.")
        return

    url = f"http://{ip}:{port}/"

    print("\n" + "=" * 62)
    print(" 🍎 [Findy 아이폰 고속 스트리밍 서버 가동]")
    print("=" * 62)
    print(f"\n✅ 멀티스레딩 지원 활성화 (동시 다중 파일 전송 최적화)")
    print(f"📡 아이폰 카메라로 아래 QR 코드를 비춰주세요:\n")
    print_qr(url)
    print(f"\n🔗 직접 Safari 주소 입력: {url}")
    print("\n💡 중요: 아이폰과 PC가 동일한 Wi-Fi 네트워크에 연결되어 있어야 합니다.")
    print("서버를 종료하려면 Ctrl + C 를 누르세요.\n")

    os.chdir(web_dir)
    with ThreadingHTTPServer(("", port), SafariCompatibleHandler) as httpd:
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\n서버가 종료되었습니다.")

if __name__ == "__main__":
    main()
