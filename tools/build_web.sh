#!/usr/bin/env bash
# 웹판 만들기 → build/web/ (itch.io 에는 이 폴더를 zip 으로 올림 · "SharedArrayBuffer support" 켜기)
# 사용: tools/build_web.sh      확인: tools/serve_web.py build/web 8000 → 브라우저 http://localhost:8000
set -e
cd "$(dirname "$0")/.."
. tools/godot_path.sh
mkdir -p build/web
"$G" --headless --path . --import >/dev/null 2>&1 || true
"$G" --headless --path . --export-release "Web" build/web/index.html 2>&1 | grep -E "ERROR|error" | grep -v -i "alsa\|audio" || true
cp engine/Copying.txt build/web/ENGINE_LICENSE_GPL3.txt
ls -la build/web | head -20
