import os
import sys
import socket
import http.server
import socketserver
from pathlib import Path

try:
    import qrcode
except ImportError:
    qrcode = None

# 멀티스레딩 HTTP 서버 (아이폰의 다중 리소스 동시 요청 처리)
class ThreadingHTTPServer(socketserver.ThreadingMixIn, socketserver.TCPServer):
    daemon_threads = True
    allow_reuse_address = True

def safe_print(msg):
    try:
        if sys.stdout is not None:
            print(msg)
    except Exception:
        pass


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
        try:
            if sys.stderr is not None:
                sys.stderr.write(f"[{self.client_address[0]}] {format % args}\n")
        except Exception:
            pass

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
    if qrcode is None or sys.stdout is None:
        safe_print(f"QR URL: {text}")
        return
    try:
        qr = qrcode.QRCode()
        qr.add_data(text)
        qr.make()
        qr.print_ascii(invert=True)
    except Exception:
        pass


def main():
    port = 5050
    ip = get_wifi_ip()
    root_dir = Path(__file__).resolve().parent.parent
    web_dir = (root_dir / "build" / "web").resolve()

    if not web_dir.exists():
        safe_print("[ERROR] build/web folder not found.")
        return

    url = f"http://{ip}:{port}/"

    safe_print("\n" + "=" * 62)
    safe_print(" [Findy iOS / Android / Web High-Speed Server]")
    safe_print("=" * 62)
    safe_print(f"\nURL: {url}")
    print_qr(url)

    os.chdir(web_dir)
    with ThreadingHTTPServer(("", port), SafariCompatibleHandler) as httpd:
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            safe_print("\nServer stopped.")

if __name__ == "__main__":
    main()
