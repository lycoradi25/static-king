# 고도 실행 파일 찾기 (test.sh · shot.sh · build_web.sh 가 source 함).
# 순서: $GODOT → PATH 의 godot → 사용자 PC (윈도우, 콘솔 판)
if [ -z "${GODOT:-}" ]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT=godot
  elif [ -x "/c/Godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" ]; then
    GODOT="/c/Godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
  else
    GODOT=godot
  fi
fi
G="$GODOT"
if command -v xvfb-run >/dev/null 2>&1; then XRUN=(xvfb-run -a); else XRUN=(); fi
