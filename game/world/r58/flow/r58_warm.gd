class_name R58Warm
extends RefCounted
## Run 58 lane F (item 1, a pure fix: no row; docs/goal58/FLOW.md): the NEXT place loads while the hero is still in this one.
## A cut into a room costs its whole _ready in one frame (200-300 ms measured by tools/r58f/start_probe.py --split=1). Part of it was every
## band, prop, light and enemy file the room's own code loads by path: the old room's copies die with it just before the new _ready runs,
## so the new room read them again inside the cut's frame (held through the cut, the trail's _ready fell 228 -> 166 ms, place44's 275 -> 220).
## data/flow/r58f_warm.json (tools/r58f/warm_lists.py: each place of BEGIN's route visited, every file resource its tree uses) says what each
## scene uses and which scene comes next. DELAY_S after a scene becomes current, the next scene's files are asked of the loader on worker
## threads (load_threaded_request: the loader holds each one until it is taken), so the next _ready finds them in the cache; when the next
## scene is current the held ones are taken and let go (the room keeps what it uses). Nothing is waited on (a file still loading is left to
## finish on its thread), nothing is drawn, no node is made. Headless: nothing is asked (the dummy renderer races threaded textures).

const DATA: String = "res://data/flow/r58f_warm.json"
const DELAY_S: float = 1.5  ## after the room's own first frames
const MAX_ASK: int = 400
const PER_FRAME: int = 12  ## asks a frame (~0.2 ms each)
const CARD_FILES: int = 20  ## a scene with fewer files than this is a card: no wait before the next place is asked
const CODE_WARMS: Dictionary = {"res://rooms/boss/wasteland_r57.tscn": "res://game/bosses/wasteland/r57/art/r57_rig_player.gd"}  ## lane B's R57RigPlayer.warm() (the rig JSON parsed + its sheets, 74 ms of the arena's _ready): called when it exists

static var on: bool = true  ## tests and probes may turn it off
static var log: Array[String] = []  ## tests: "ask <scene> <n>", "take <n>"
static var _data: Dictionary = {}
static var _asked: Array[String] = []
static var _queue: Array[String] = []  ## paths waiting for their frame (PER_FRAME a frame)
static var _gen: int = 0
static var _watching: bool = false
static var _fx_warm: bool = false
const FIRST_HIT_FX: Array[StringName] = [&"hit_impact", &"hit_impact_steel", &"hit_spark", &"hit_slash"]


## Beats (an autoload) calls this once at start: every scene change from then on.
static func watch(tree: SceneTree) -> void:
	if tree == null or _watching:
		return
	_watching = true
	tree.scene_changed.connect(func() -> void: on_scene(tree))


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = v as Dictionary if v is Dictionary else {"scenes": {}, "next": {}}
	return _data


## The scene after `scene_path` on BEGIN's route ("" for none).
static func next_of(scene_path: String) -> String:
	var n: Array = (data().get("next", {}) as Dictionary).get(scene_path, []) as Array
	return String(n[0]) if not n.is_empty() else ""


## Every scene the route may take after `scene_path` (a row such as R58 TUTORIAL swaps the next scene).
static func nexts_of(scene_path: String) -> Array[String]:
	var out: Array[String] = []
	for v: Variant in ((data().get("next", {}) as Dictionary).get(scene_path, []) as Array):
		out.append(String(v))
	return out


static func files_of(scene_path: String) -> Array[String]:
	var out: Array[String] = []
	for p: Variant in ((data().get("scenes", {}) as Dictionary).get(scene_path, []) as Array):
		out.append(String(p))
	for p: Variant in ((data().get("extra", {}) as Dictionary).get(scene_path, []) as Array):  # a row's own files (its owner asked): asked only if they exist
		out.append(String(p))
	return out


static func on_scene(tree: SceneTree) -> void:
	_take()
	_queue.clear()
	_gen += 1
	if not on or tree == null or tree.current_scene == null or DisplayServer.get_name() == "headless":
		return
	if not _fx_warm:
		_fx_warm = true
		for id: StringName in FIRST_HIT_FX:  # lane B's finding (a JUMP TO's first blow: 96 ms): the hit effects' frames loaded into FxSpawner's own cache once, at the first scene (the title)
			FxSpawner._frames_for(id, FxSpawner.fx_entry(id))
	var nexts: Array[String] = nexts_of(tree.current_scene.scene_file_path)
	if nexts.is_empty():
		return
	var gen: int = _gen
	var delay: float = DELAY_S if files_of(tree.current_scene.scene_file_path).size() >= CARD_FILES else 0.05  # a card (a few files) loads nothing of its own: its next place is asked at once (the story card read the road at its tick 20: 141 ms)
	tree.create_timer(delay, false).timeout.connect(func() -> void:
		if gen == _gen:
			for nxt: String in nexts:
				ask(nxt))  # one per row variant (the yard or the new tutorial after the town): the one the route takes is in the cache


## Ask the loader for `scene_path` and every file its tree uses, on worker threads; files already in the cache are skipped. The asks
## themselves cost the main thread (~0.2 ms a file: 280 files were a 65 ms frame), so they go out PER_FRAME a frame from a queue.
static func ask(scene_path: String) -> void:
	var want: Array[String] = [scene_path]
	want.append_array(files_of(scene_path))
	for p: String in want:
		if not _queue.has(p) and not _asked.has(p):
			_queue.append(p)
	log.append("ask %s %d" % [scene_path.get_file(), want.size()])
	var code: String = String(CODE_WARMS.get(scene_path, ""))  # a place whose own code builds data (not a file): its owner's static warm(), by path
	if code != "" and ResourceLoader.exists(code):
		var sc: Script = load(code) as Script
		if sc != null and sc.has_method(&"warm"):
			WorkerThreadPool.add_task(func() -> void: sc.call(&"warm"))  # a JSON parse and sheet loads: off the main thread (never a mid-room hitch)
			log.append("warm %s" % code.get_file())
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_pump):
		tree.process_frame.connect(_pump)


## One frame's share of the queue (PER_FRAME paths); disconnects itself when the queue is empty.
static func _pump() -> void:
	var n: int = 0
	while n < PER_FRAME and not _queue.is_empty():
		var p: String = _queue.pop_front()
		n += 1
		if _asked.size() >= MAX_ASK or ResourceLoader.has_cached(p) or not ResourceLoader.exists(p):
			continue
		if ResourceLoader.load_threaded_request(p, "", true) == OK:
			_asked.append(p)
	if _queue.is_empty():
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree != null and tree.process_frame.is_connected(_pump):
			tree.process_frame.disconnect(_pump)


## The scene changed: take what finished (the loader lets go of it; the new room holds what it uses); what is still loading stays asked.
static func _take() -> void:
	var keep: Array[String] = []
	var taken: int = 0
	for p: String in _asked:
		var st: int = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(p)
			taken += 1
		elif st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			keep.append(p)
	_asked = keep
	if taken > 0:
		log.append("take %d" % taken)


static func reset_for_test() -> void:
	_queue.clear()
	_gen += 1
	_take()
	_asked.clear()
	log.clear()
	_data = {}
