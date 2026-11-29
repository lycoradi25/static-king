# Fairy-Stockfish 한 스레드 판 (브라우저에 SharedArrayBuffer 가 없을 때)

- 원본: https://github.com/fairy-stockfish/Fairy-Stockfish (GPLv3) · 커밋 = `commit.txt`
- 고친 것 = `static-king.patch` (스레드 없이 그 자리에서 탐색 · 한 줄씩 명령 받는 `sk_cmd`)
- 만들기 (emscripten):
  `em++ -O3 -std=c++17 -DNDEBUG -DSK_SINGLE -DNNUE_EMBEDDING_OFF <src 의 .cpp, main.cpp 대신 sk_main.cpp> -o fsf1.js -s MODULARIZE=1 -s EXPORT_NAME=FSF -s ENVIRONMENT=web,worker,node -s ALLOW_MEMORY_GROWTH=1 -s INITIAL_MEMORY=64MB -s STACK_SIZE=8MB -s FORCE_FILESYSTEM=1 -s EXPORTED_FUNCTIONS='["_sk_init","_sk_cmd"]' -s EXPORTED_RUNTIME_METHODS='["ccall","FS"]' --no-entry`
