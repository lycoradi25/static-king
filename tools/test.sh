#!/usr/bin/env bash
# 규칙 시험.  사용: tools/test.sh
# 스크립트 오류 (SCRIPT ERROR · Parse Error) 가 하나라도 있으면 PASS 줄이 있어도 FAIL.
cd "$(dirname "$0")/.."
. tools/godot_path.sh
[ -z "${NODE:-}" ] && command -v node >/dev/null 2>&1 && export NODE="$(command -v node)"
"$G" --headless --path . --import >/dev/null 2>&1 || true
out=$("$G" --headless --path . -s res://tests/run_tests.gd 2>&1)
code=$?
echo "$out" | grep -E "^(PASS|FAIL|SKIP|RESULT)"
# 체스 벽돌깨기 시범판 (12-02)
bk=$("$G" --headless --path . -s res://tests/brick_test.gd 2>&1)
echo "$bk" | grep -E "^(PASS|FAIL|RESULT)" | sed 's/^RESULT/BRICK/'
echo "$bk" | grep -q "^FAIL" && code=1
out="$out
$bk"
# 화면 흐름 (상점 · 되돌리기 · 저금 · 튜토리얼)
flow=$(STATIC_KING_ENGINE=/nonexistent "$G" --headless --path . -s res://tests/flow.gd 2>&1)
echo "$flow" | grep -E "^(PASS|FAIL|RESULT)" | sed 's/^RESULT/FLOW/'
echo "$flow" | grep -q "^FAIL" && code=1
out="$out
$flow"
# 오래 두기 (괴물 군대로 아무 수나, 엔진 없이): 스크립트 오류만 봄
soak=$(STATIC_KING_ENGINE=/nonexistent "$G" --headless --path . -s res://tests/soak.gd 2>&1)
echo "$soak" | grep -E "^SOAK"
out="$out
$soak"
# 3D 방 마우스 (레버 · 끌어 놓기 · 발사 줄 · TV 시선 · WASD): 화면이 있어야 함 (클라우드 = xvfb)
v3=$(STATIC_KING_ENGINE=/nonexistent timeout 180 "${XRUN[@]}" ${XRUN:+-s "-screen 0 1280x720x24"} "$G" --path . --rendering-driver opengl3 --resolution 1280x720 -s res://tests/view3d.gd 2>&1)
echo "$v3" | grep -E "^(PASS|FAIL|RESULT)" | sed 's/^RESULT/VIEW3D/'
echo "$v3" | grep -q "^FAIL" && code=1
out="$out
$v3"
errs=$(echo "$out" | grep -E "SCRIPT ERROR|Parse Error|Compile Error|Failed to load script" | sort -u)
if [ -n "$errs" ]; then
  echo "$out" | grep -E -A3 "SCRIPT ERROR|Parse Error|Compile Error" | head -40
  echo "RESULT 스크립트 오류 있음 → FAIL"
  exit 1
fi
exit $code
