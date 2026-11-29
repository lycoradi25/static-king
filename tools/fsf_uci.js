// Fairy-Stockfish 웹판 (engine/stockfish.js) 을 node 에서 UCI 프로그램처럼 돌림 (클라우드 시험 · PC 에 node 가 있을 때).
// 사용: node tools/fsf_uci.js <engine 폴더>   표준 입력 = UCI 명령, 표준 출력 = 엔진 답
globalThis.fetch = undefined;           // node 의 fetch 가 있으면 wasm 을 URL 로 받으려다 실패함
const path = require("path");
const fs = require("fs");
const readline = require("readline");
const dir = path.resolve(process.argv[2] || path.join(__dirname, "..", "engine"));
const Stockfish = require(path.join(dir, "stockfish.js"));
(async () => {
  const sf = await Stockfish({ wasmBinary: fs.readFileSync(path.join(dir, "stockfish.wasm")) });
  sf.addMessageListener((l) => process.stdout.write(l + "\n"));
  const rl = readline.createInterface({ input: process.stdin });
  for await (const line of rl) {
    const c = line.trim();
    if (c === "quit") break;
    // VariantPath 는 실제 파일 → 엔진 안 파일 체계로 복사해서 넘김
    const m = c.match(/^setoption name VariantPath value (.+)$/);
    if (m) {
      sf.FS.writeFile("/v.ini", fs.readFileSync(m[1]));
      sf.postMessage("setoption name VariantPath value /v.ini");
      continue;
    }
    sf.postMessage(c);
  }
  sf.postMessage("quit");
  process.exit(0);
})();
