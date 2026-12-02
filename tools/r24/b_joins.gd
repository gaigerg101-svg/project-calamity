extends Node
## Run 24 lane B (item 2): the joins probe. Every join of BEGIN's chain, run for real (windowed, real scene changes, no fixed fps):
##   opening>yard   the opening's end card stood, Chain.after_opening
##   <room>><next>  the room cleared (no enemies), the hero running right through its door at full speed
##   <last>>hall    the last room's door, the finale's entrance
## Per run it measures: the longest wall-clock frame from 0.5 s before the change to 2 s after (a black or frozen frame), the ticks until the
## hero moves in the new room (stuck: > 36 ticks with the run key held), his speed on the new room's first ticks (momentum), and whether a room
## card with the room's name stood. Prints JOIN_RUN {...} per run and JOIN_RESULT {...} at the end; tools/r24/b_joins.py runs it.
##   -- --join=all|<name> --runs=N

const GAP_LIMIT_MS: float = 600.0
const STUCK_LIMIT_F: int = 36
const PRE_F: int = 30
const POST_F: int = 120

var driver: bool = false
var joins: Array[String] = []
var runs: int = 1
var results: Array[Dictionary] = []

var _queue: Array[String] = []
var _cur: String = ""
var _phase: StringName = &""
var _f: int = 0
var _last_us: int = 0
var _frames_ms: Array[float] = []
var _change_at: int = -1
var _scene0: Node = null
var _moved_f: int = -1
var _x0: float = 0.0
var _v_first: float = 0.0
var _card: bool = false
var _card_name: String = ""
var _ink_us: int = 0  ## wall time the screen has been full ink, this stretch
var _ink_max_us: int = 0
var _ink_seen: bool = false
var strip_dir: String = ""  ## --strip=<abs dir>: a wall-clock strip of each join (12 fps: a frozen frame repeats), 0.5 s before to 2.5 s after
var _strip_t0: int = -1
var _strip_slot: int = -1
var _strip_last: Image = null
var _strip_n: int = 0


func _ready() -> void:
	if driver:
		_setup()
		return
	var d: Node = Node.new()
	d.set_script(load("res://tools/r24/b_joins.gd"))
	d.set(&"driver", true)
	d.name = "Joins"
	d.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(d)


func _setup() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	F2Tunables.set_value(CheatsPage.GOD, true)
	Chain.chain_path = "user://tests/r24_b_joins.cfg"
	var which: String = "all"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--join="):
			which = a.trim_prefix("--join=")
		elif a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
		elif a.begins_with("--strip="):
			strip_dir = a.trim_prefix("--strip=")
	joins = all_joins()
	if which != "all":
		joins = joins.filter(func(j: String) -> bool: return which.split(",").has(j))
	for j: String in joins:
		for r: int in runs:
			_queue.append(j)
	# the title's Preloader (the chain starts at the title: the finale, the opening and the arena pictures load while it shows)
	var host: Node = Node.new()
	host.name = "PreloadHost"
	add_child(host)
	Preloader.attach(host)
	_phase = &"preload"
	print("JOINS ", joins, " x", runs)


static func all_joins() -> Array[String]:
	Trials.active = true
	Trials.chain = true
	var ids: Array[String] = []
	for r: Variant in Trials.rooms():
		ids.append(String((r as Dictionary).get("id", "")))
	Trials.active = false
	Trials.chain = false
	var out: Array[String] = ["opening>" + ids[0]]
	for i: int in ids.size() - 1:
		out.append(ids[i] + ">" + ids[i + 1])
	out.append(ids[ids.size() - 1] + ">hall")
	return out


func _process(_d: float) -> void:
	var now: int = Time.get_ticks_usec()
	if strip_dir != "" and _phase == &"measure":
		_strip_tick(now)
	if _last_us > 0 and _phase == &"measure":
		_frames_ms.append(float(now - _last_us) / 1000.0)
		var full: bool = ChainVeil.current != null and is_instance_valid(ChainVeil.current) and ChainVeil.current.level >= 16
		if ChainVeil.up():
			_ink_seen = true
		_ink_us = _ink_us + (now - _last_us) if full else 0
		_ink_max_us = maxi(_ink_max_us, _ink_us)
	_last_us = now


func _physics_process(_d: float) -> void:
	_f += 1
	match _phase:
		&"preload":
			var p: Preloader = get_node_or_null(^"PreloadHost/Preloader") as Preloader
			if p == null or p.done or _f > 60 * 60:
				print("JOINS preload done in %d ticks" % _f)
				_next()
		&"setup":
			_tick_setup()
		&"measure":
			_tick_measure()


func _next() -> void:
	Input.action_release(&"move_right")
	if _queue.is_empty():
		_finish()
		return
	_cur = _queue.pop_front()
	_phase = &"setup"
	_f = 0
	_frames_ms.clear()
	_change_at = -1
	_moved_f = -1
	_card = false
	_card_name = ""
	_ink_us = 0
	_ink_max_us = 0
	_ink_seen = false
	_strip_t0 = -1
	_strip_slot = -1
	_strip_last = null
	var from: String = _cur.get_slice(">", 0)
	Chain.log.clear()
	Chain.leave()
	Chain._begin_common()
	Chain.chain_path = "user://tests/r24_b_joins.cfg"
	if from == "opening":
		Chain.where = &"opening"
		get_tree().change_scene_to_file.call_deferred(Showcase.SCENES[&"opening"])
	else:
		Chain.start_rooms(get_tree(), Chain.room_index_of(from, 0))


func _tick_setup() -> void:
	var scene: Node = get_tree().current_scene
	var from: String = _cur.get_slice(">", 0)
	if from == "opening":
		if scene is OpeningFall and _f == 74:
			ChainVeil.ensure(get_tree()).close()  # as OpeningMusic does 16 ticks before the end card's hold is up
		if scene is OpeningFall and _f >= 90:
			Input.action_press(&"move_right")  # he sets off as the Yard comes in (the opening's end card has him locked)
			_arm(scene)
			Chain.after_opening(get_tree())
		return
	var room: TrialsRoom = scene as TrialsRoom
	if room == null or _f < 20:
		return
	if _f == 20:
		room.wave = room.waves.size()  # cleared: the door opens
		for e: IchorEnemy in room.spawned:
			if is_instance_valid(e):
				e.queue_free()
		room.spawned.clear()
		room.hero.global_position.x = float(room.rd.get("exit_x", room.room_w - 44.0)) - 150.0
		room.hero.velocity = Vector2.ZERO
		return
	if room.exit_open and _f >= 26:
		Input.action_press(&"move_right")
		_arm(scene)


func _arm(scene: Node) -> void:
	_scene0 = scene
	_phase = &"measure"
	_f = 0
	_last_us = 0


func _tick_measure() -> void:
	var scene: Node = get_tree().current_scene
	if _change_at < 0:
		if scene != _scene0 and scene != null:
			_change_at = _f
			var h: Hero = _hero(scene)
			_x0 = h.global_position.x if h != null else 0.0
			_v_first = absf(h.velocity.x) if h != null else 0.0
		elif _f > 60 * 12:
			_record(false, "no scene change in 12 s")
			return
		elif _f > PRE_F and _frames_ms.size() > PRE_F:
			_frames_ms = _frames_ms.slice(_frames_ms.size() - PRE_F)  # keep only the last 0.5 s before the change
		return
	var k: int = _f - _change_at
	if k == 1 and scene is TrialsRoom and (Chain.log.is_empty() or Chain.log.back() != "room:" + Chain.room_id(Trials.room_index)):
		Trials.on_room_entered(scene)  # until lane C's TrialsRoom._ready makes this call itself
	var h2: Hero = _hero(scene)
	if h2 != null and k <= 3:
		_v_first = maxf(_v_first, absf(h2.velocity.x))
	if h2 != null and _moved_f < 0 and absf(h2.global_position.x - _x0) >= 8.0:
		_moved_f = k
	_scan_card(scene)
	if k >= POST_F:
		_record(true, "")


## One picture per 1/12 s of WALL time: a slot the game never drew (a frozen frame) repeats the last picture, so a freeze shows as a still run.
func _strip_tick(now: int) -> void:
	if _strip_t0 < 0:
		_strip_t0 = now  # from the moment he sets off for the door (about 0.6 s before the change)
	var slot: int = int((now - _strip_t0) / 83333)
	if slot >= 36:
		return
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (the walkthrough's _grab does the same)
	for s: int in range(_strip_slot + 1, slot + 1):
		var use: Image = img if s == slot or _strip_last == null else _strip_last
		DirAccess.make_dir_recursive_absolute(strip_dir)
		use.save_png("%s/%s_%02d%s.png" % [strip_dir, _cur.replace(">", "_to_"), s, "" if s == slot else "_held"])
		_strip_n += 1
	_strip_slot = slot
	_strip_last = img


func _scan_card(scene: Node) -> void:
	if _card:
		return
	var c: Node = scene.find_child("ChainRoomCard", true, false)
	if c != null and c is CanvasItem and (c as CanvasItem).is_visible_in_tree():
		_card = true
		_card_name = String(c.get(&"text")) if c.get(&"text") != null else ""


func _hero(scene: Node) -> Hero:
	if scene == null:
		return null
	var h: Node = scene.get_node_or_null(^"Hero")
	if h == null:
		h = scene.find_child("Hero", true, false)
	return h as Hero


func _record(changed: bool, why: String) -> void:
	var worst: float = 0.0
	for ms: float in _frames_ms:
		worst = maxf(worst, ms)
	var into_finale: bool = _cur.ends_with(">hall")
	var stuck: bool = not into_finale and (_moved_f < 0 or _moved_f > STUCK_LIMIT_F)
	var ok: bool = changed and worst <= GAP_LIMIT_MS and not stuck and _ink_max_us <= int(GAP_LIMIT_MS * 1000.0)
	var row: Dictionary = {"join": _cur, "ok": ok, "worst_frame_ms": snappedf(worst, 0.1), "moved_after_f": _moved_f, "speed_in": snappedf(_v_first, 0.1), "card": _card, "card_text": _card_name, "why": why, "veil": _ink_seen, "full_ink_ms": snappedf(float(_ink_max_us) / 1000.0, 0.1)}
	results.append(row)
	print("JOIN_RUN ", JSON.stringify(row))
	_next()


func _finish() -> void:
	var by: Dictionary = {}
	var fails: int = 0
	for r: Dictionary in results:
		var j: String = String(r["join"])
		if not by.has(j):
			by[j] = {"runs": 0, "fails": 0, "worst_ms": 0.0, "stuck": 0, "card": 0, "speed_in_min": 99999.0}
		var b: Dictionary = by[j]
		b["runs"] = int(b["runs"]) + 1
		b["worst_ms"] = maxf(float(b["worst_ms"]), float(r["worst_frame_ms"]))
		b["speed_in_min"] = minf(float(b["speed_in_min"]), float(r["speed_in"]))
		b["full_ink_ms"] = maxf(float(b.get("full_ink_ms", 0.0)), float(r["full_ink_ms"]))
		b["veil"] = bool(b.get("veil", false)) or bool(r["veil"])
		if bool(r["card"]):
			b["card"] = int(b["card"]) + 1
		if int(r["moved_after_f"]) < 0 or int(r["moved_after_f"]) > STUCK_LIMIT_F:
			b["stuck"] = int(b["stuck"]) + (0 if j.ends_with(">hall") else 1)
		if not bool(r["ok"]):
			b["fails"] = int(b["fails"]) + 1
			fails += 1
	print("JOIN_RESULT ", JSON.stringify({"joins": by, "runs": results.size(), "fails": fails}))
	Chain.leave()
	get_tree().quit(1 if fails > 0 else 0)
