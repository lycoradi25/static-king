#!/usr/bin/env bash
# 화면 찍기 (클라우드 리눅스 = Xvfb, PC Git Bash = 창이 잠깐 뜸).
# 사용: tools/shot.sh out/a.png [--scene=play|shop|keep|result|boot] [--stage=N] [--moves=e2e4,...] [--select=e2] [--buy=n_h,r_c]
set -e
cd "$(dirname "$0")/.."
. tools/godot_path.sh
[ -z "${NODE:-}" ] && command -v node >/dev/null 2>&1 && export NODE="$(command -v node)"
mkdir -p out && touch out/.gdignore
"$G" --headless --path . --import >/dev/null 2>&1 || true
out="$1"; shift
timeout 120 "${XRUN[@]}" ${XRUN:+-s "-screen 0 1280x720x24"} "$G" --path . --rendering-driver opengl3 --resolution 1280x720 \
  -- --shot="$out" "$@" 2>&1 | grep -E -A3 "SHOT|SCRIPT ERROR|Parse Error|ERROR" | head -30 || true
