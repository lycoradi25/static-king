# Static King (고도) — 작업 규칙

> inkmate 와 따로인 두 번째 게임. 낡은 브라운관 TV 속 체스 기계 (Fairy-Stockfish, 최대 세기) 를 계속 지면서 키운 기물로 이기는 로그라이트.
> 새로 정한 것은 먼저 `docs/결정.md` 에 날짜 + 사용자 말 그대로. 이 파일은 오래 갈 규칙만 (150줄 이내).

## 0. 꼭 지킬 것
1. 사용자의 최신 지시가 이 파일보다 우선한다.
2. 사용자가 직접 고친 파일 · 값은 덮어쓰지 않는다 (바꿔야 하면 먼저 묻는다).
3. 자동 시험 통과는 재미 · 그림 승인이 아니다. 재미 · 보기 좋음은 사용자가 정한다.
4. Claude 의 제안은 💡 로만 적는다. `docs/결정.md` "정한 것" 에는 사용자가 답한 것만.
5. 같은 것을 3번 고쳐도 나아지지 않으면 멈추고 보여 주며 묻는다.

## 1. 사용자
- 코딩을 하지 않는다. 설명은 쉬운 한국어로, 명령은 복사해서 붙여 넣을 수 있게 한 줄로.
- 보고 = 코드로 확인함 / 화면으로 확인함 / 확인 못 함 (손맛 · 소리 · 재미).

## 2. 처음 읽을 것
1. 이 파일 2. `docs/상태.md` 3. 필요할 때만 `docs/결정.md` · `docs/단계_테크트리.md`

## 3. 폴더
| 곳 | 무엇 |
|---|---|
| `scripts/rules/` | 규칙만 (RefCounted): `board.gd` 판 · `betza.gd` 걸음 글 읽기 (엔진과 같은 뜻) · `pieces.gd` 기물표 · 판마다 엔진 설정 · `run_state.gd` 내 군대 (칸마다) · 돈 · 업그레이드 · 합체 · `tactics.gd` 전술 찾기 · `roulette.gd` 체스판 룰렛 (공 · 내기 · 함정) · `charms.gd` 부적 · `missions.gd` 대국 내기 (줄 만들기 · 배당 · 맞나) · `store.gd` 사기 · 가게 (주식 · 빚 · 용병) · `monsters.gd` 괴물 능력 (엔진은 모름) |
| `scripts/engine/engine.gd` | Fairy-Stockfish 연결 (웹 = 브라우저 안 · PC/클라우드 = 따로 돌리는 프로그램) |
| `scripts/view/` | 화면: `main.gd` 시작점 · `room.gd` 방 + TV · `screen.gd` TV 속 (판 · 끌기) · `side.gd` 오른쪽 칸 (설명 · 상점) · `charm_view.gd` 상점 부적 · `shop_flow.gd` 상점 흐름 · `gamble_flow.gd` CH 1 도박 흐름 · `gamble_view.gd` 도박 화면 · `money_flow.gd` 판 안 돈 (쓴 돈 · 위로금) · `menu_flow.gd` 버튼 · 단축키 · 이어 하기 · `cheat_flow.gd` 판 중 사기 · `cheat_view.gd` 사기 버튼 · 가게 칸 · `mission_flow.gd` 대국 내기 (사건 · 판돈) · `tutorial.gd` 3분 안내 · `tree_view.gd` 상점 진화 트리 (위 → 아래) · `save.gd` 엔딩 · 하드 모드 저장 · `game.gd` 흐름 · `powers.gd` 능력 연출 · 한 번 더 두기 · `text.gd` 글 · `sfx.gd` 소리 |
| `shaders/` | `crt.gdshader` 브라운관 · `room.gdshader` 방 |
| `data/` | `pieces.cfg` 기물 49종 (걸음 · 값 · 설명 · 능력) · `tree.cfg` 진화 트리 · 합체 · 값 · 전술 돈 · 저금 · `roulette.cfg` 룰렛 (내기 · 배당 · 함정) · `charms.cfg` 부적 · `store.cfg` 사기 · 가게 값 · `missions.cfg` 대국 내기 (때 · 기물 · 어디 · 보너스 · 특별) (메모장으로 고침) |
| `engine/` | Fairy-Stockfish 웹판 (GPLv3, npm `fairy-stockfish-nnue.wasm` 1.1.12) |
| `tests/` · `tools/` | 시험 · 화면 찍기 · 웹 만들기 |

## 4. 규칙
- 기물 걸음은 `pieces.cfg` 의 Betza 글 하나 → 우리 규칙 (`betza.gd`) 과 엔진이 같은 글을 읽는다. 새 걸음은 Fairy-Stockfish 가 읽는 글만 (`tests` 수 세기 시험이 엔진과 맞춰 봄).
- 엔진 글자는 판마다 내 군대 걸음에만 붙임 (`Pieces.build_engine`). 칸에는 기물 이름 (낱말, 백 = 대문자) · FEN 은 "(LANCE)" 괄호.
- 킹은 잡지 않는다: 이기는 건 메이트로만.
- 매 판 처음 배치 16 대 16. 질 때마다 상점에서 내 기물 (칸) 하나씩 영구 업그레이드, 값은 살 때마다 오름.
- 돈 (13차): CH 1 도박 (체스판 룰렛) 에서만 번다. 대국은 쓰기만 (무르기 · 묻기 · 카드) + 대국 내기 하나. 부적 = 룰렛 빌드 (`docs/도박_설계.md`).
- 규칙은 결정적: 난수는 시드 받은 RNG 하나.
- GDScript 타입을 적는다. 파일이 300줄을 넘으면 나눌 자리를 찾는다.
- 이름 주의: `Engine` · `_set` · `_ready` 같은 고도 안 이름을 쓰지 않는다 (11-29 실수).

## 5. 시험과 확인
- 규칙 · 엔진: `tools/test.sh` (엔진 시험은 node 가 있을 때 · 화면 흐름 `tests/flow.gd` · 괴물 군대로 오래 두기 `tests/soak.gd`)
- 룰렛 돈 재기: `godot --headless --path . -s res://tests/gamble_sim.gd -- --games=1 --charms=piggy --place=d1:e4` (판돈 1 당 돌려받는 돈) · 대국 길이 재기 `tests/econ.gd`
- 화면: `tools/shot.sh out/a.png --scene=play|shop|result|intro|boot|gamble --place=d1:e4 --bet=file@e4 --stakes=3 --rolls=2 --roll=0.5 --gsel=b1 --army=g1:forkrider --moves=e2e4 --select=g1 --fuse=fuse_nuke@e2:d2 --drag=g1:f3 --node=nuke --hard=4 --unlock --charms=bounty,frame --offers --tut --earned=14 --mouse=x,y --resume=7 --games=3 --tab=store --isel=stock --aim=freeze --hint=g1f3 --stock=2 --slots=8 --lang=0 --cards=jam:2` (scene 에 end 도) → 그림을 직접 열어 본다
- Claude 페이지판: `tools/build_page.sh` (한 스레드 엔진 · 파일 나눔)
- 웹판: `tools/build_web.sh` → `build/web/` → `python tools/serve_web.py build/web 8000` (엔진에 COOP/COEP 머리말이 필요)
- 고도 = 4.7.2 stable · 렌더러 = Compatibility (웹 때문에)

## 6. 저장 (git)
- 원본 = `lycoradi25/static-king`. Claude 는 작업 가지 (`claude/…`) 에 푸시 → 사용자가 한 줄로 합침.
- 커밋 메시지 = 작업 로그 (한국어, 무엇을 왜).
