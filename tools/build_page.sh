#!/usr/bin/env bash
# Claude 페이지 (아티팩트) 용 웹판 → build/page/
# - 엔진 = 한 스레드 판 (SharedArrayBuffer 없음) · PWA 끔
# - 올릴 수 있는 파일 형식 · 크기 (15MB) 때문에: index.wasm 을 4MB… 조각으로 나누고, index.pck 는 game-pck.wasm 으로 이름을 바꿈.
#   index.html 의 fetch 를 가로채서 다시 붙임.
set -e
cd "$(dirname "$0")/.."
. tools/godot_path.sh
rm -rf build/page && mkdir -p build/page
"$G" --headless --path . --import >/dev/null 2>&1 || true
"$G" --headless --path . --export-release "WebPage" build/page/index.html 2>&1 | grep -E "ERROR|error" | grep -v -i "alsa\|audio" || true
cd build/page
split -b 12m -d -a 1 index.wasm part && rm index.wasm
n=$(ls part? | wc -l)
for f in part?; do mv "$f" "$f.wasm"; done
mv index.pck game-pck.wasm
rm -f *.import
cp ../../engine/Copying.txt ENGINE_LICENSE_GPL3.txt
python3 - "$n" <<'PY'
import sys
n=int(sys.argv[1])
hook = """<script>
(() => {
  const of = window.fetch.bind(window);
  const parts = %d;
  window.fetch = async (u, o) => {
    const s = String(u && u.url ? u.url : u);
    if (s.endsWith('index.wasm')) {
      const bufs = await Promise.all([...Array(parts).keys()].map(i => of('part' + i + '.wasm').then(r => r.arrayBuffer())));
      return new Response(new Blob(bufs, {type: 'application/wasm'}), {headers: {'Content-Type': 'application/wasm'}});
    }
    if (s.endsWith('index.pck')) {
      const r = await of('game-pck.wasm');
      return new Response(await r.arrayBuffer(), {headers: {'Content-Type': 'application/octet-stream'}});
    }
    return of(u, o);
  };
})();
</script>
""" % n
h=open('index.html').read()
i=h.index('<script src="index.js"')
h=h[:i]+hook+h[i:]
open('index.html','w').write(h)
PY
ls -la
