import os
import sys
import time
import subprocess
import urllib.request
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
SERVER_DIR = ROOT_DIR / "server"
WEB_DIR = ROOT_DIR / "build" / "web"
PYTHON_EXE = sys.executable


def is_port_alive(url):
    try:
        with urllib.request.urlopen(url, timeout=3) as resp:
            return resp.status == 200
    except Exception:
        return False


def main():
    db_proc = None
    web_proc = None

    while True:
        # 1. Flask DB 서버 (포트 5000) 상태 점검 및 자동 복구
        if not is_port_alive("http://127.0.0.1:5000/health"):
            if db_proc and db_proc.poll() is None:
                try:
                    db_proc.terminate()
                except Exception:
                    pass
            db_proc = subprocess.Popen(
                [PYTHON_EXE, "server.py"],
                cwd=str(SERVER_DIR),
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )

        # 2. 아이폰/안드로이드/웹 스트리밍 서버 (포트 5050) 상태 점검 및 자동 복구
        if WEB_DIR.exists() and not is_port_alive("http://127.0.0.1:5050/"):
            if web_proc and web_proc.poll() is None:
                try:
                    web_proc.terminate()
                except Exception:
                    pass
            web_proc = subprocess.Popen(
                [PYTHON_EXE, str(ROOT_DIR / "scripts" / "serve_iphone.py")],
                cwd=str(ROOT_DIR),
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )

        time.sleep(10)


if __name__ == "__main__":
    main()

