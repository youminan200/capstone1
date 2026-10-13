import os
import sys
import socket
import qrcode

def get_local_ip():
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

if __name__ == "__main__":
    port = sys.argv[1] if len(sys.argv) > 1 else "5000"
    ip = get_local_ip()
    url = f"http://{ip}:{port}"

    print("\n" + "=" * 62)
    print(" 🍎 [아이폰 Safari 실시간 웹앱 실행 QR]")
    print("=" * 62)
    print(f"\n📡 아이폰 기본 카메라로 아래 QR 코드를 비추세요:\n")
    print_qr(url)
    print(f"\n🔗 직접 접속 주소: {url}")
    print("\n💡 [팁] 아이폰 Safari 하단 공유 버튼(네모+화살표) -> [홈 화면에 추가]를")
    print("      누르면 실제 아이폰 앱 아이콘처럼 설치되어 작동합니다!")
    print("=" * 62 + "\n")
