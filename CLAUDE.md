# Static King (고도) — 작업 규칙

> inkmate 와 따로인 두 번째 게임. 3D 작은 방, 낡은 브라운관 TV 속 체스 기계 (Fairy-Stockfish, 최대 세기) 를 계속 지면서 키운 기물로 이기는 로그라이트.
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
| `scripts/rules/` | 규칙만 (RefCounted): `board.gd` 판 · `betza.gd` 걸음 글 읽기 (엔진과 같은 뜻) · `pieces.gd` 기물표 · 판마다 엔진 설정 · `run_state.gd` 내 군대 (칸마다) · 돈 · 업그레이드 · 합체 · `tactics.gd` 전술 찾기 · `pinball.gd` 핀볼 (공 · 범퍼 · 버팀 · 구멍 · 장애물, 결정적) · `slot.gd` 777 릴 · 맞춤 · `tonight.gd` 777 셋 → 오늘 밤 대국 보너스 · `odds.gd` 확률 단말기 (무게 · 기계 퀸 · 종족 강화) · `weekly.gd` 주간 미션 · `tribute.gd` 상납금 · `charms.gd` 부적 · `store.gd` 사기 · 가게 · `monsters.gd` 괴물 능력 (엔진은 모름) |
| `scripts/engine/engine.gd` | Fairy-Stockfish 연결 (웹 = 브라우저 안 · PC/클라우드 = 따로 돌리는 프로그램) |
| `scripts/view/` | 화면 (14차 = 3D 방): `main.gd` 시작점 · `room3d.gd` 3D 방 · 시선 · TV 유리 · 책상 · `machine3d.gd` 오른쪽 기계 (브라운관 · 릴 · 레버 · 끌어 놓기) · `goods3d.gd` 티켓 · 쇠공 (대국 끝 → 책상 → 아침에 기계에 넣기) · 동전 받이 · `pin_screen.gd` 핀볼 브라운관 속 (판 · 기물 · 공 · 손) · `back3d.gd` 뒤 벽 (게시판 · 단말기 · 자판기) · `term_screen.gd` 단말기 화면 · `b3.gd` 3D 모양 도우미 · `screen.gd` TV 속 (판 · 끌기) · `pin_tv.gd` 아침 TV 화면 · `pinball_flow.gd` 아침 흐름 (레버 → 놓기 → 공) · `side.gd` 오른쪽 칸 (설명 · 주간 미션 · 상점) · `charm_view.gd` 상점 부적 · `shop_flow.gd` 상점 흐름 · `money_flow.gd` 판 안 돈 (잡기 · 전술 · 장애물 · 트로피) · `menu_flow.gd` 버튼 · 단축키 · 이어 하기 · 상납 · `cheat_flow.gd` · `cheat_view.gd` 판 중 사기 · `mission_flow.gd` 주간 미션 (사건 · 바꾸기) · `tutorial.gd` 안내 · `tree_view.gd` 진화 트리 · `save.gd` 저장 · `game.gd` 흐름 · `play_log.gd` 플레이 기록 (`logs/play_날짜.jsonl`, 편집기 = 프로젝트 폴더 · exe = user://logs, 밸런스 볼 때 읽음) · `powers.gd` 능력 연출 · `text.gd` 글 · `sfx.gd` 소리 · (`room.gd` 예전 2D 방, 안 씀) |
| (12-02 시범판) | 체스 벽돌깨기 (스와이프 방식 · 내려오는 버티기 · 적은 체스 걸음 · 부수면 돈 · N판마다 상납) = 시작 씬 `scenes/brick.tscn`: `rules/brick.gd` 공 · 턴 · 돈 · 칸 지도 (`brick_at` · `ball_hit`, 기물이 바뀌면 `touch()`) · `rules/brick_react.gd` 연쇄 · 적의 수 (plan) · 2×2 거대 · 변형 기물 (A · C · Z) · 내려오기 · 새 줄 · `view/brick_tv.gd` 브라운관 TV · `brick_view.gd` 조작 · 손맛 · `brick_draw.gd` 그리기 · `brick_sprites.gd` 도트 기물 · `brick_fx.gd` · `brick_sfx.gd` · `data/brick.cfg` · `tests/brick_test.gd` · 속도 `tests/brick_bench.gd`. 14차 3D 방 (`scenes/main.tscn`) 은 보류 |
| `shaders/` | `tv3d.gdshader` 3D TV · 단말기 유리 · `crt.gdshader` · `room.gdshader` (예전 2D) |
| `data/` | `pieces.cfg` 기물 49종 · `tree.cfg` 진화 트리 · 합체 · 값 · `pinball.cfg` 핀볼 · 777 · 하루 · 상납금 · 단말기 숫자 · `weekly.cfg` 주간 미션 · `charms.cfg` 부적 · `store.cfg` 사기 · 가게 값 (메모장으로 고침) |
| `engine/` | Fairy-Stockfish 웹판 (GPLv3, npm `fairy-stockfish-nnue.wasm` 1.1.12) |
| `tests/` · `tools/` | 시험 · 화면 찍기 · 웹 만들기 |

## 4. 규칙
- 기물 걸음은 `pieces.cfg` 의 Betza 글 하나 → 우리 규칙 (`betza.gd`) 과 엔진이 같은 글을 읽는다. 새 걸음은 Fairy-Stockfish 가 읽는 글만 (`tests` 수 세기 시험이 엔진과 맞춰 봄).
- 엔진 글자는 판마다 내 군대 걸음에만 붙임 (`Pieces.build_engine`). 칸에는 기물 이름 (낱말, 백 = 대문자) · FEN 은 "(LANCE)" 괄호.
- 킹은 잡지 않는다: 이기는 건 메이트로만.
- 매 판 처음 배치 16 대 16. 질 때마다 상점에서 내 기물 (칸) 하나씩 영구 업그레이드, 값은 살 때마다 오름.
- 돈 (14차): 아침 기계 (777 레버 → 핀볼, 부딪힐 때마다) + 대국 (잡기 = 기물 값 · 포크 · 디스커버드 +3 · 체크 +1) + 주간 미션. 5일마다 상납금, 못 내면 끝 (`docs/핀볼_설계.md`).
- 규칙은 결정적: 난수는 시드 받은 RNG 하나.
- GDScript 타입을 적는다. 파일이 300줄을 넘으면 나눌 자리를 찾는다.
- 이름 주의: `Engine` · `_set` · `_ready` 같은 고도 안 이름을 쓰지 않는다 (11-29 실수).

## 5. 시험과 확인
- 규칙 · 엔진: `tools/test.sh` (엔진 시험은 node 가 있을 때 · 화면 흐름 `tests/flow.gd` · 괴물 군대로 오래 두기 `tests/soak.gd`)
- 핀볼 돈 재기: `godot --headless --path . -s res://tests/pinball_sim.gd -- --days=200 --levers=3 --balls=3 --holes=0 --obst=0`
- 화면: `tools/shot.sh out/a.png --lang=0 --scene=play|shop|result|intro|boot|gamble --view=front|tv|machine|back|desk|board|term|vend --pulls=2 (레버 + 손 기물 놓기) --tray --balls=1 --ballt=0.6 --wait=0.05 --reelt=0.5 --army=g1:forkrider --moves=e2e4 --select=g1 --charms=bounty,frame --offers --games=4 --coins=10 …` → 그림을 직접 열어 본다
- 3D 마우스 시험: `tests/view3d.gd` (test.sh 가 xvfb 로 돌림)
- (14차부터 웹 · Claude 페이지판은 안 만듦: PC 3D → 스팀. `tools/build_web.sh` · `build_page.sh` 는 예전 것)
- 고도 = 4.7.2 stable · 렌더러 = Compatibility (클라우드에 그래픽 카드가 없어 화면 찍기 때문. 다듬을 때 Forward+)

## 6. 저장 (git)
- 원본 = `lycoradi25/static-king`. Claude 는 작업 가지 (`claude/…`) 에 푸시 → 사용자가 한 줄로 합침.
- 커밋 메시지 = 작업 로그 (한국어, 무엇을 왜).
