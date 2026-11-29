class_name FishEngine
extends Node
## Fairy-Stockfish (GPLv3) 연결. 언제나 최대 세기 (Skill Level 을 낮추지 않음).
## - 웹: engine/ 의 stockfish.js · .wasm · .worker.js 를 pck 에서 읽어 브라우저에서 돌림 (JavaScriptBridge).
##   SharedArrayBuffer 가 있으면 (itch.io "SharedArrayBuffer support") 여러 스레드 판,
##   없으면 (Claude 페이지 등) engine/single/ 의 한 스레드 판을 Web Worker 에서 돌림.
## - PC · 클라우드: 따로 돌리는 프로그램 (UCI). $STATIC_KING_ENGINE (실행 파일) 또는 node + tools/fsf_uci.js.
## 없으면 available() = false → 화면이 "엔진 없음" 을 띄우고 아무 수나 둠 (시험용).

signal ready_changed(ok: bool)
signal best_move(uci: String, white_cp: int, mate: int)   # mate: 백 기준 메이트 수 (0 = 없음)
signal line(text: String)   # 엔진이 쓴 줄 그대로 (시험용)

var think_ms := 900
var _mode := ""            # "web" | "pipe" | ""
var _ok := false
var _busy := false
var _last_score := [0, 0]  # [cp, mate] (움직일 쪽 기준)
var _side_white := false
var _pipe: Dictionary = {}
var _thread: Thread
var _lines: Array[String] = []
var _lock := Mutex.new()
var _js_cb: JavaScriptObject
var _variant: Array = []    # [이름, ini 글] — 판마다 내 군대 걸음으로 새로 (Pieces.build_engine)

func available() -> bool:
	return _ok

func busy() -> bool:
	return _busy

func start() -> void:
	if OS.has_feature("web"):
		_start_web()
	else:
		_start_pipe()

# ---------- 웹 ----------
func _start_web() -> void:
	JavaScriptBridge.eval("window.SK = {lines: [], ok: false, err: ''};", true)
	var sab: Variant = JavaScriptBridge.eval("self.crossOriginIsolated ? 1 : 0", true)
	if sab != null and int(sab) == 1:
		_start_web_threads()
	else:
		_start_web_single()
	_mode = "web"

## 여러 스레드 판 (npm fairy-stockfish-nnue.wasm)
func _start_web_threads() -> void:
	var js := FileAccess.get_file_as_string("res://engine/stockfish.js")
	var wk := FileAccess.get_file_as_string("res://engine/stockfish.worker.js")
	var wasm := FileAccess.get_file_as_bytes("res://engine/stockfish.wasm")
	if js == "" or wasm.is_empty():
		push_warning("engine files missing")
		return
	var code := """
(async () => {
  try {
	const js = %s, wk = %s, b64 = %s;
	const bin = Uint8Array.from(atob(b64), c => c.charCodeAt(0)).buffer;
	const jsUrl = URL.createObjectURL(new Blob([js], {type: 'text/javascript'}));
	const wkUrl = URL.createObjectURL(new Blob([wk], {type: 'text/javascript'}));
	(0, eval)(js);
	const sf = await Stockfish({mainScriptUrlOrBlob: jsUrl, locateFile: f => f.endsWith('.worker.js') ? wkUrl : f, wasmBinary: bin});
	sf.addMessageListener(l => SK.lines.push(l));
	SK.send = c => sf.postMessage(c);
	SK.fs = sf.FS;
	SK.ok = true;
  } catch (e) { SK.err = String(e); }
})();
""" % [JSON.stringify(js), JSON.stringify(wk), JSON.stringify(Marshalls.raw_to_base64(wasm))]
	JavaScriptBridge.eval(code, true)

## 한 스레드 판 (engine/single, Web Worker 하나에서 탐색)
func _start_web_single() -> void:
	var js := FileAccess.get_file_as_string("res://engine/single/fsf1.js")
	var wasm := FileAccess.get_file_as_bytes("res://engine/single/fsf1.wasm")
	if js == "" or wasm.is_empty():
		push_warning("single engine files missing")
		return
	var code := """
(() => {
  try {
	const js = %s, b64 = %s;
	const bin = Uint8Array.from(atob(b64), c => c.charCodeAt(0)).buffer;
	const glue = js + `
let M = null, q = [];
function run(d) { if (d && d.w) { M.FS.writeFile(d.w[0], d.w[1]); return; } M.ccall('sk_cmd', null, ['string'], [d]); }
onmessage = e => {
  const d = e.data;
  if (d && d.init) {
    FSF({instantiateWasm: (imp, ok) => { WebAssembly.instantiate(d.init, imp).then(r => ok(r.instance, r.module), err => postMessage('__err ' + err)); return {}; }, locateFile: f => f, print: l => postMessage(l), printErr: () => {}}).then(m => {
      M = m; m.ccall('sk_init', null, [], []); postMessage('__ready'); q.splice(0).forEach(run);
    }, err => postMessage('__err ' + err));
    return;
  }
  if (!M) { q.push(d); return; }
  run(d);
};`;
	const w = new Worker(URL.createObjectURL(new Blob([glue], {type: 'text/javascript'})));
	w.onmessage = e => {
	  const l = String(e.data);
	  if (l === '__ready') { SK.ok = true; return; }
	  if (l.startsWith('__err')) { SK.err = l; return; }
	  SK.lines.push(l);
	};
	w.onerror = e => { SK.err = 'worker ' + (e.message || e); };
	SK.send = c => w.postMessage(c);
	SK.fs = {writeFile: (p, t) => w.postMessage({w: [p, t]})};
	w.postMessage({init: bin}, [bin]);
  } catch (e) { SK.err = String(e); }
})();
""" % [JSON.stringify(js), JSON.stringify(Marshalls.raw_to_base64(wasm))]
	JavaScriptBridge.eval(code, true)

func _web_poll() -> void:
	if not _ok:
		var ok: Variant = JavaScriptBridge.eval("(window.SK && SK.ok) ? 1 : 0", true)
		if ok != null and int(ok) == 1:
			_ok = true
			_apply_variant()
			ready_changed.emit(true)
		return
	var got: Variant = JavaScriptBridge.eval("SK.lines.splice(0).join('\\n')", true)
	if got is String and got != "":
		for l in (got as String).split("\n"):
			_on_line(l)

# ---------- 프로그램 (PC · 클라우드) ----------
func _start_pipe() -> void:
	var path := OS.get_environment("STATIC_KING_ENGINE")
	var args := PackedStringArray()
	if path == "":
		var native := ProjectSettings.globalize_path("res://engine/native/fairy-stockfish" + (".exe" if OS.get_name() == "Windows" else ""))
		if FileAccess.file_exists(native):
			path = native
		else:
			var script := ProjectSettings.globalize_path("res://tools/fsf_uci.js")
			var node := OS.get_environment("NODE") if OS.get_environment("NODE") != "" else "node"
			path = node
			args = PackedStringArray([script, ProjectSettings.globalize_path("res://engine")])
	_pipe = OS.execute_with_pipe(path, args, true)
	if _pipe.is_empty():
		push_warning("engine not found: " + path)
		return
	_mode = "pipe"
	_thread = Thread.new()
	_thread.start(_read_loop)
	_send("uci")
	_apply_variant()

func _read_loop() -> void:
	var io: FileAccess = _pipe["stdio"]
	while io.is_open() and io.get_error() == OK:
		var l := io.get_line()
		if l == "" and io.eof_reached():
			break
		_lock.lock()
		_lines.append(l)
		_lock.unlock()

func _pipe_poll() -> void:
	_lock.lock()
	var got := _lines.duplicate()
	_lines.clear()
	_lock.unlock()
	for l in got:
		if OS.is_debug_build() and OS.get_environment("SK_DEBUG") == "1": print("ENG ", l)
		if not _ok and l.strip_edges() == "readyok":
			_ok = true
			ready_changed.emit(true)
			continue
		_on_line(l)

# ---------- 같이 쓰는 것 ----------
## 이번 판 기물 걸음을 엔진에 알림 (판마다 새 이름: 엔진은 같은 이름을 다시 읽지 않음)
func set_variant(vname: String, ini: String) -> void:
	_variant = [vname, ini]
	if (_mode == "web" and _ok) or _mode == "pipe":
		_apply_variant()

func _apply_variant() -> void:
	if _variant.is_empty():
		_variant = Pieces.build_engine([])
	var vname: String = _variant[0]
	var ini: String = _variant[1]
	var path := "/%s.ini" % vname
	if _mode == "web":
		JavaScriptBridge.eval("SK.fs.writeFile(%s, %s)" % [JSON.stringify(path), JSON.stringify(ini)], true)
	else:
		path = OS.get_user_data_dir().path_join(vname + ".ini")
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(ini)
		f.close()
	_send("setoption name VariantPath value " + path)
	_send("setoption name UCI_Variant value " + vname)
	_send("ucinewgame")
	_send("isready")

## 시험용: 엔진에 명령을 그대로 보냄
func send_raw(cmd: String) -> void:
	_send(cmd)

func _send(cmd: String) -> void:
	if _mode == "web":
		JavaScriptBridge.eval("SK.send(%s)" % JSON.stringify(cmd), true)
	elif _mode == "pipe":
		var io: FileAccess = _pipe["stdio"]
		io.store_string(cmd + "\n")
		io.flush()

func _process(_dt: float) -> void:
	if _mode == "web":
		_web_poll()
	elif _mode == "pipe":
		_pipe_poll()

func _on_line(l: String) -> void:
	l = l.strip_edges()
	line.emit(l)
	if l.begins_with("info") and " score " in l:
		var w := l.split(" ")
		var i := w.find("score")
		if i >= 0 and i + 2 < w.size():
			if w[i + 1] == "cp":
				_last_score = [int(w[i + 2]), 0]
			elif w[i + 1] == "mate":
				_last_score = [0, int(w[i + 2])]
	elif l.begins_with("bestmove"):
		_busy = false
		var mv := l.split(" ")[1] if l.split(" ").size() > 1 else ""
		var sgn := 1 if _side_white else -1
		best_move.emit(mv, _last_score[0] * sgn, _last_score[1] * sgn)

## 이 판에서 둘 수를 물음 (답은 best_move 신호로)
## moves = 이 수들 중에서만 고름 (기절 · 킹만 움직이기). 비면 아무 수나
func think(fen: String, moves: Array = []) -> void:
	_busy = true
	_last_score = [0, 0]
	_side_white = fen.split(" ")[1] == "w"
	_send("position fen " + fen)
	var go := "go movetime %d" % think_ms
	if not moves.is_empty():
		go += " searchmoves " + " ".join(PackedStringArray(moves))
	_send(go)

func _exit_tree() -> void:
	if _mode == "pipe":
		_send("quit")
		var io: FileAccess = _pipe["stdio"]
		io.close()
		if _thread and _thread.is_started():
			_thread.wait_to_finish()
