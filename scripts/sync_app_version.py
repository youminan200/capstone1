"""Synchronize version from pubspec.yaml across AppUpdateChecker, download.html, and index.html."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
CHECKER = ROOT / "lib" / "core" / "utils" / "app_update_checker.dart"
DOWNLOAD_HTML = ROOT / "web" / "download.html"
INDEX_HTML = ROOT / "web" / "index.html"


def main():
    bump = "--bump" in sys.argv
    pub_text = PUBSPEC.read_text(encoding="utf-8")
    m = re.search(r"^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$", pub_text, re.MULTILINE)
    if not m:
        print("[ERROR] Could not parse version in pubspec.yaml")
        sys.exit(1)

    major, minor, patch, build = map(int, m.groups())
    if bump:
        patch += 1
        build += 1
        new_line = f"version: {major}.{minor}.{patch}+{build}"
        pub_text = re.sub(
            r"^version:\s*\d+\.\d+\.\d+\+\d+\s*$",
            new_line,
            pub_text,
            count=1,
            flags=re.MULTILINE,
        )
        PUBSPEC.write_text(pub_text, encoding="utf-8")

    ver_str = f"{major}.{minor}.{patch}"
    print(f"[Version Sync] Active version: v{ver_str} (build {build})")

    if CHECKER.exists():
        c_text = CHECKER.read_text(encoding="utf-8")
        c_text = re.sub(
            r"static const String currentVersion = '[^']+';",
            f"static const String currentVersion = '{ver_str}';",
            c_text,
        )
        c_text = re.sub(
            r"static const int currentBuildNumber = \d+;",
            f"static const int currentBuildNumber = {build};",
            c_text,
        )
        CHECKER.write_text(c_text, encoding="utf-8")

    if DOWNLOAD_HTML.exists():
        d_text = DOWNLOAD_HTML.read_text(encoding="utf-8")
        d_text = re.sub(r'/Findy\.apk\?v=[0-9.]+', f'/Findy.apk?v={ver_str}', d_text)
        d_text = re.sub(r'Findy-v[0-9.]+\.apk', f'Findy-v{ver_str}.apk', d_text)
        d_text = re.sub(r'버전 v[0-9.]+', f'버전 v{ver_str}', d_text)
        d_text = re.sub(r'"softwareVersion":\s*"[^"]+"', f'"softwareVersion": "{ver_str}"', d_text)
        DOWNLOAD_HTML.write_text(d_text, encoding="utf-8")

    if INDEX_HTML.exists():
        i_text = INDEX_HTML.read_text(encoding="utf-8")
        i_text = re.sub(r'/Findy\.apk\?v=[0-9.]+', f'/Findy.apk?v={ver_str}', i_text)
        i_text = re.sub(r'"softwareVersion":\s*"[^"]+"', f'"softwareVersion": "{ver_str}"', i_text)
        INDEX_HTML.write_text(i_text, encoding="utf-8")


if __name__ == "__main__":
    main()

