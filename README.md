# Static King

낡은 브라운관 TV 속 체스 기계를 이겨라. 언제나 최대 세기인 기계에게 계속 지면서, 잡은 기물로 내 기물을 요정 기물로 키워 결국 처음 배치에서 이기는 로그라이트. (시험판)

## 해 보기
- 웹: `tools/build_web.sh` → `python tools/serve_web.py build/web 8000` → http://localhost:8000
- itch.io: `build/web/` 를 zip 으로 올리고 "This file will be played in the browser" + **"SharedArrayBuffer support"** 를 켠다.

## 저작권
- 체스 엔진: [Fairy-Stockfish](https://github.com/fairy-stockfish/Fairy-Stockfish) 웹판 (`engine/`, GPLv3, `engine/Copying.txt` · `engine/AUTHORS`). 소스: https://github.com/fairy-stockfish/fairy-stockfish.wasm
- 글꼴: Galmuri (SIL OFL 1.1, `assets/fonts/Galmuri_OFL.md`) · DejaVu Sans (Bitstream Vera 라이선스, `assets/fonts/DejaVu_LICENSE.txt`)
