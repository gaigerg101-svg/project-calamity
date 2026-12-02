class_name R56Yard
extends Node2D
## Run 56 lane T (row r56_tutorial): the yard as lesson screens (docs/goal56/LESSONS.md), on the space rooms/story/spaces/training56.tscn
## (tools/r56t/make_training56.py writes it). R56Lessons.apply adds this node to the yard (rooms/story/training.gd) when its space is
## training56; the yard's own flow then yields to it (training.gd's two `# R56T` hunks: its tick and its bot). The yard's room still owns
## the place, the hero, Seren, the camera, the lines (_say / _line_busy) and the ink out (_tick_end).
## Per lesson (the space's `Lessons` markers: x0, x1, seren_x, cap, plant, line, gate, kind, need):
##   Seren waits at its start; her line is said while he walks the rest toward her (it ends before the cap shows: R56Lesson hides a cap
##   under words); the cap stands at the lesson's thing; the move done `need` times opens the gate (the thing of the yard reacts); she
##   leaves for the next start on his FIRST success (a jog, hops over the pieces); while he is in a lesson's screen the camera frames it.
## The safe return: a fall in a channel or a pit is wet (mud and a hand of water) and puts him back on the near bank, RETURN_F ticks after he
## drops under the floor's line (<= 60), no line, no restart. The spar (Y8) is the first USE; the walk out ends at the weir with his one line.
## v2 (RESEARCH2 3, the lead 17:00): three acts (the jump developed; the attack; the two together), the obstacle is the gate in the jump
## lessons, the TARGET is the gate in the attack lessons (RottenBarrier, PlankBarrier, the WolfSack's Latch), a late cap for a repeat of an
## input he has (R56Lesson.late), Seren goes first (her hop / jog across the lesson while her line is said, then she waits beyond), free things
## to strike after ATTACK (Free_*: no gate, no count; piece_struck for lane A's reactions), no recap in the yard.
signal piece_struck(piece: String, count: int)  ## lane A's reactions (game/world/r56/r56_anim.gd)
signal gate_opened(gate: String)

const SEREN_JOG: float = 200.0
const KIT_SCRIPT: String = "res://game/world/r56/r56_kit.gd"  ## lane P's play-layer kit: a child "Kit56" of the space (sprites only)
static var DEBUG: bool = OS.get_environment("R56T_DEBUG") == "1"  ## a probe prints the yard every 2 s
const HOP_F: int = 24
const SWING_T_F: int = 150  ## the dummies' swing (Run 31's)
const SWING_MAX: float = 0.62
const DWELL_F: int = 12  ## the bag holds at the far end this long (lane A, 18:05)
const ROPE_PX: float = 76.0  ## the pivot to the bag's centre
const KNOT_PX: float = 65.0  ## the pivot to the knot (the Bag node's origin; lane A's bag hangs from it). 65, not 50: a 70 px jump has a fair window (18:12)
const DUMMY_BODY: Vector2 = Vector2(34.0, 53.0)
const FALL_PX: float = 40.0
const RETURN_F: int = 24  ## ticks after the fall is seen (he is 40 px under the floor) before he stands on his last safe spot
const STRING_F: int = 40  ## a combo string: blows this close
const POST_PX: float = 40.0
const BARRIER_PX: float = 46.0
const SACK_PX: float = 36.0
const FREE_PX: float = 30.0
const SPAR_HITS: int = 3
const SPAR_MAX_F: int = 1200
const LIP_SAFE_PX: float = 26.0  ## a floor spot this close to a pit's lip is not a "safe spot"
const TARGET_OF: Dictionary = {"attack": "RottenBarrier", "combo": "PlankBarrier", "air_attack": "WolfSack"}
const FREE: Array[String] = ["Free_straw", "Free_plank"]

var room: StorySpar = null
var hero: Hero = null
var seren: SerenSpar = null
var space: Node2D = null
var floor_y: float = 320.0
var plan: Array[Dictionary] = []
var lessons: Array[R56Lesson] = []
var cur: int = -1  ## the lesson he is on (an index into plan; -1 = the greeting)
var stage: StringName = &"intro"
var f: int = 0
var said: Array[String] = []
var log: Array[String] = []  ## tests: "line:<id>", "gate:<G>", "fall", "return", "spar", "show:<lesson>", "end", "pass:<lesson>"
var times: Dictionary = {}  ## lesson -> {"in": tick he entered its screen, "cap": first cap tick, "out": tick he passed it}
var falls: int = 0
var knocks: int = 0
var gates: Dictionary = {}  ## name -> StaticBody2D
var opened: Array[String] = []
var solids: Array[Rect2] = []  ## the pieces' tops (crates, hay), world px
var gaps: Array[Vector2] = []
var dummies: Array[Node2D] = []  ## the swing rigs (SwingRig1 / 2): the pivot; their child Bag moves by the swing
var struck: Dictionary = {}  ## piece -> blows that landed on it
var shown: Array[String] = []  ## lessons whose SHOW Seren has done
var swing_f: int = 0
var layer: CanvasLayer = null
var last_safe: Vector2 = Vector2.INF
var _fall_f: int = -1
var _takeoff: Vector2 = Vector2.INF
var _was_floor: bool = true
var _knocked: bool = false
var _move_was: int = -1
var _string: int = 0
var _string_last: int = -1000
var _spar_hits0: int = 0
var _spar_f: int = 0
var _spar_last_hits: int = 0
var _spar_idle: int = 0
var _spar_cap: R56Lesson = null
var _frame: Node2D = null
var _seren_plan: Array = []
var _hop_f: int = -1
var _hop_from: Vector2 = Vector2.ZERO
var _hop_to: Vector2 = Vector2.ZERO
var _hop_h: float = 26.0
var _end_lock: bool = false


func _ready() -> void:
	hero = room.hero
	seren = room.seren
	space = room.space
	floor_y = room.floor_y
	layer = CanvasLayer.new()
	layer.name = "R56Caps"
	layer.layer = 50
	add_child(layer)
	_frame = Node2D.new()
	_frame.name = "R56Frame"
	add_child(_frame)
	var lm: Node = space.get_node_or_null(^"Lessons")
	if lm != null:
		for m: Node in lm.get_children():
			var d: Dictionary = {"id": String(m.name)}
			for k: String in ["x0", "x1", "seren_x", "wait_x", "cap", "plant", "line", "gate", "kind", "need", "late"]:
				d[k] = m.get_meta(StringName(k))
			plan.append(d)
			var l: R56Lesson = R56Lesson.new(String(d["id"]), String(d["cap"]), d["plant"] as Vector2, int(d["need"]))
			l.late = bool(d["late"])
			lessons.append(l)
	_spar_cap = R56Lesson.new("Y8_attack", "attack", Vector2.INF, 1)  # the spar's start: the ATTACK plate for his first blow only (a recall), back after 8 s idle
	for n: Node in space.get_children():
		if n is StaticBody2D and n.has_meta(&"lesson"):
			gates[String(n.name)] = n
	var sol: Node = space.get_node_or_null(^"Solids")
	if sol != null:
		for c: Node in sol.get_children():
			var cs: CollisionShape2D = c as CollisionShape2D
			if cs != null and cs.shape is RectangleShape2D:
				var sz: Vector2 = (cs.shape as RectangleShape2D).size
				solids.append(Rect2(cs.position - sz * 0.5, sz))
	var g: Variant = space.get(&"floor_gaps")
	if g is Array:
		for v: Variant in g as Array:
			gaps.append(v as Vector2)
	for n2: String in ["SwingRig1", "SwingRig2"]:
		var dm: Node2D = space.get_node_or_null(NodePath(n2)) as Node2D
		if dm != null:
			dummies.append(dm)
	if ResourceLoader.exists(KIT_SCRIPT) and space.get_node_or_null(^"Kit56") == null:  # lane P's play-layer kit (R56Kit), when it is on this branch
		var kit: Node2D = Node2D.new()
		kit.set_script(load(KIT_SCRIPT))
		kit.name = "Kit56"
		space.add_child(kit)
	var painted: Dictionary = space.get(&"layers") as Dictionary if space.get(&"layers") is Dictionary else {}
	var kit56: Node = space.get_node_or_null(^"Kit56")
	if kit56 != null and kit56.get_child_count() > 0:  # lane P's ground kit laid its ground (it covers the floor, the channels and the weir): the floor greys go
		var bo2: Node = space.get_node_or_null(^"Blockout")
		if bo2 != null:
			for c: Node in bo2.get_children():
				if c is CanvasItem and (String(c.name).begins_with("Floor") or String(c.name).begins_with("Water") or String(c.name) == "WeirWater"):
					(c as CanvasItem).visible = false
	if painted.has(&"far") or painted.has(&"sky"):  # lane B's bands are in: the grey sky goes
		var sky0: CanvasItem = space.get_node_or_null(^"Blockout/BlockoutSky/Sky") as CanvasItem
		if sky0 != null:
			sky0.visible = false
	if painted.has(&"play"):  # lane B's painted play layer is in: the grey blockout goes (the gates stay until lane A's drawings)
		var bo: Node = space.get_node_or_null(^"Blockout")
		if bo != null:
			(bo as CanvasItem).visible = false
			var sky: CanvasLayer = bo.get_node_or_null(^"BlockoutSky") as CanvasLayer
			if sky != null:
				sky.visible = false
	if &"guide_speed" in seren:
		seren.guide_speed = SEREN_JOG
	last_safe = hero.global_position
	z_index = 1


# ------------------------------------------------------------------ the tick (training.gd's _physics_process yields to this one)
func _physics_process(_d: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	f += 1
	if DEBUG and f % 120 == 0:
		print("R56T YARD f=%d stage=%s cur=%d x=%.0f y=%.0f face=%d busy=%s struck=%s ok=%s seren=%.0f plan=%d hop=%d" % [f, stage, cur, hero.global_position.x,
			hero.global_position.y, hero.facing, hero.combat.is_busy() if hero.combat != null else false, struck, [lessons[cur].successes if cur >= 0 and cur < lessons.size() else -1],
			seren.global_position.x, _seren_plan.size(), _hop_f])
	_seren_tick()
	_dummies_tick()
	_safe_tick()
	_detect()
	match stage:
		&"intro":
			if f == 30:
				_line("town_seren_wait", seren)
			elif f > 30 and f >= 90 and not room._line_busy():
				_line("train_1", seren)
				stage = &"lessons"
				cur = 0
				_seren_to(float(plan[0]["seren_x"]))
		&"lessons":
			_lessons_tick()
		&"spar":
			_spar_tick()
		&"spar_stop":
			if not room._line_busy():
				# R57S begin
				if R57Scope.no_fall() and room.has_method(&"r57_wake"):
					room.call(&"r57_wake")  # Run 57 S (STORY > R57 NO FALL): Desire wakes at the spar's end, the class pick beside him; then the weir
					log.append("r57_wake")
					stage = &"r57_wake"
					return
				# R57S end
				hero.input.set_lock(StorySpar.INPUT_LOCK, false)
				stage = &"weir"
				_seren_to(float(plan[cur]["seren_x"]))
		# R57S begin
		&"r57_wake":
			if bool(room.call(&"r57_waking_tick")):
				hero.input.set_lock(StorySpar.INPUT_LOCK, false)
				stage = &"weir"
				_seren_to(float(plan[cur]["seren_x"]))
		# R57S end
		&"weir":
			_weir_tick()
		&"end":
			room.call(&"_tick_end")
	queue_redraw()


func _in(d: Dictionary) -> bool:
	var x: float = hero.global_position.x
	return x >= float(d["x0"]) - 8.0 and x <= float(d["x1"])


func _lessons_tick() -> void:
	var d: Dictionary = plan[cur]
	var l: R56Lesson = lessons[cur]
	var kind: String = String(d["kind"])
	if kind == "spar":
		stage = &"spar"
		return
	var inz: bool = _in(d)
	if inz and not times.has(l.id):
		times[l.id] = {"in": f}
	var line: String = String(d["line"])
	if not shown.has(l.id) and hero.global_position.x > float(d["x1"]):
		shown.append(l.id)  # he ran past it: a skilled player is never held for a line or a show
		if line != "":
			said.append(line)
	elif not shown.has(l.id) and _seren_ready() and not room._line_busy() and hero.global_position.x >= float(d["x0"]) - 560.0:
		shown.append(l.id)  # Seren goes first (RESEARCH2 3.4): her line, and she crosses the lesson's screen to wait beyond it
		log.append("show:" + l.id)
		if line != "":
			_line(line, seren)
		_seren_to(float(d["wait_x"]))
	l.tick(layer, hero, room._line_busy(), inz)
	if DEBUG and f % 15 == 0 and inz:
		print("R56T CAP f=%d %s cap=%s vis=%s cov=%s pos=%s line=%s succ=%d hx=%.0f" % [f, l.id, l.cap != null and is_instance_valid(l.cap),
			l.cap.visible if l.cap != null and is_instance_valid(l.cap) else false, l.cap._covered if l.cap != null and is_instance_valid(l.cap) else false,
			l.cap.position if l.cap != null and is_instance_valid(l.cap) else Vector2.ZERO, room._line_busy(), l.successes, hero.global_position.x])
	if l.first_cap_tick >= 0 and times.has(l.id) and not (times[l.id] as Dictionary).has("cap"):
		(times[l.id] as Dictionary)["cap"] = f
	if kind == "wait_go" and l.cap != null and is_instance_valid(l.cap):
		var safe: bool = _swing_safe(_next_dummy())
		l.cap.dim = not safe
		l.cap.set_word("JUMP" if safe else "WAIT", safe)  # by state, never "WAIT, GO" (round 2); WAIT alone with no key, SPACE only with JUMP (round 3)
		l.cap.queue_redraw()
	_frame_cam(d if inz else {})
	var gate: String = String(d["gate"])
	if l.learnt() and gate != "" and not opened.has(gate):
		_open(gate)
		if kind == "combo":
			_line("train_post_done", seren)
	if (gate == "" or opened.has(gate)) and hero.global_position.x > float(d["x1"]) + 4.0:
		l.pass_on()
		if times.has(l.id):
			(times[l.id] as Dictionary)["out"] = f
		log.append("pass:" + l.id)
		cur += 1
		_frame_cam({})
		if cur < plan.size() and (l.successes < 1 or _seren_plan.is_empty() and seren.guide_arrived() and seren.global_position.x < float(plan[cur]["seren_x"]) - 8.0):
			_seren_to(float(plan[cur]["seren_x"]))  # he went on before she left (a skilled player): she goes now


## A success of `kind` where he is: it counts for the lesson whose screen he is in (the recap's own pieces after the spar).
func _hit(kind: String) -> void:
	if stage != &"lessons" or cur < 0 or cur >= plan.size():
		return
	var d: Dictionary = plan[cur]
	if String(d["kind"]) != kind or not _in(d):
		return
	var l: R56Lesson = lessons[cur]
	var first: bool = l.successes == 0
	l.success()
	log.append("ok:%s:%d" % [l.id, l.successes])
	if first and cur + 1 < plan.size() and shown.has(l.id):
		_seren_to(float(plan[cur + 1]["seren_x"]))  # she goes on at his first success: she stands at the next start as he arrives


func _miss() -> void:
	if stage == &"lessons" and cur >= 0 and cur < lessons.size():
		lessons[cur].fail()


# ------------------------------------------------------------------ what he did (crossings, blows)
## A jump lesson's success = he got past one of its obstacles (a crate, a channel, a bale, a pit under a rig) on his own feet: each counts
## once, the first time he stands on the floor past its far edge. He cannot pass one without the move (a crate and a bale block the walk;
## a channel or a pit puts him back on the near bank), so passing IS the move done (the 17:40 walk: a hop clears a 30 px crate, so a landing
## ON it was never a fair count). A pit under a rig counts only if no bag knocked him on the way.
func _detect() -> void:
	var on: bool = hero.is_on_floor()
	var p: Vector2 = hero.global_position
	if _was_floor and not on:
		_takeoff = p
		_knocked = false
	_was_floor = on
	if on and absf(p.y - floor_y) <= 2.0:
		for r: Rect2 in solids:
			_passed_one("s%d" % int(r.position.x), r.end.x, "hold_jump" if r.size.y >= 60.0 else "jump_up", p)
		for i: int in gaps.size():
			var pit: bool = i == 2 or i == 3  # the two pits under the rigs (make_training56.py GAPS order)
			if pit and _knocked:
				continue
			_passed_one("g%d" % i, gaps[i].y, "wait_go" if pit else "jump_gap", p)
	if hero.combat == null:
		return
	var mt: int = hero.combat.move_start_tick  # every blow of a string starts a move (is_busy stays true across a string)
	if mt == _move_was or mt < 0:
		return
	_move_was = mt
	_blow(p, on)


var _passed: Array[String] = []


func _passed_one(key: String, right: float, kind: String, p: Vector2) -> void:
	if _passed.has(key) or p.x < right + 4.0 or p.x > right + 240.0:
		return
	_passed.append(key)
	_hit(kind)


func _blow(p: Vector2, on: bool) -> void:
	var face: float = float(hero.facing)
	var rb: Node2D = space.get_node_or_null(^"RottenBarrier") as Node2D
	if rb != null and on and not opened.has("RottenBarrier") and _facing_near(p, rb.global_position.x, BARRIER_PX, face):
		_strike("RottenBarrier")
		_hit("attack")
		return
	var pb: Node2D = space.get_node_or_null(^"PlankBarrier") as Node2D
	if pb != null and not opened.has("PlankBarrier") and _facing_near(p, pb.global_position.x, BARRIER_PX, face):
		_strike("FatherPost")  # every blow of the string answers on father's post (lane A: it knocks 2 px, the planks rattle)
		if f - _string_last > STRING_F:
			_string = 0
		_string += 1
		_string_last = f
		if _string >= 3:  # "two punches and a kick": a whole string knocks planks loose
			_string = 0
			_strike("PlankBarrier")
			_hit("combo")
		return
	var ws: Node2D = space.get_node_or_null(^"WolfSack") as Node2D
	if ws != null and not on and absf(p.x - ws.global_position.x) <= SACK_PX and p.y <= floor_y - 12.0:
		_strike("WolfSack")  # lane A swings the wolf (a damped pendulum on piece_struck)
		_hit("air_attack")
		return
	for fn: String in FREE:
		var fr: Node2D = space.get_node_or_null(NodePath(fn)) as Node2D
		if fr != null and _facing_near(p, fr.global_position.x, FREE_PX, face) and absf(p.y - fr.global_position.y) < 70.0:
			_strike(fn)  # no gate, no count: it answers him (RESEARCH2 3.5)
			_wobble[fn] = 10
			return
	if stage == &"lessons" and cur >= 0 and cur < plan.size() and _in(plan[cur]) and String(plan[cur]["kind"]) == "air_attack" and on:
		_miss()  # a blow on the floor under the sack: not the lesson's move


var _wobble: Dictionary = {}  ## a free thing's knock (ticks left)


func _facing_near(p: Vector2, x: float, px: float, face: float) -> bool:
	return absf(p.x - x) <= px and (signf(x - p.x) == face or absf(x - p.x) < 6.0)


func _strike(piece: String) -> void:
	struck[piece] = int(struck.get(piece, 0)) + 1
	R56Lessons.note("struck", piece)
	piece_struck.emit(piece, int(struck[piece]))


# ------------------------------------------------------------------ the gates
func _open(gname: String) -> void:
	if opened.has(gname):
		return
	opened.append(gname)
	log.append("gate:" + gname)
	R56Lessons.note("gate", gname)
	var g: StaticBody2D = gates.get(gname) as StaticBody2D
	if g == null:
		return
	var box: CollisionShape2D = g.get_node_or_null(^"Box") as CollisionShape2D
	if box != null:
		box.set_deferred(&"disabled", true)
	for c: Node in g.get_children():  # the grey stand-in: the shut drawing and its ring go, the broken one lies flat (lane A's drawings: gate_opened)
		if c is CanvasItem and (String(c.name) == "Grey" or String(c.name).begins_with("Ring")):
			(c as CanvasItem).visible = false
	var open: CanvasItem = g.get_node_or_null(^"GreyOpen") as CanvasItem
	if open != null:
		open.visible = true
	gate_opened.emit(gname)


# ------------------------------------------------------------------ the spar (the first USE) and the recap
func _spar_tick() -> void:
	var d: Dictionary = plan[cur]
	var inz: bool = _in(d)
	if inz and not times.has("Y8"):
		times["Y8"] = {"in": f}
	_frame_cam({})  # the spar is not framed: the camera follows him (framed, he fought at the screen's edge and his blows faced the mouse, away from her: 18:28)
	if seren.mode != &"spar":
		var sx: float = float(d["seren_x"])
		if _hop_f < 0 and _seren_plan.is_empty() and seren.guide_arrived() and absf(seren.global_position.x - sx) > 8.0:
			_seren_to(sx)  # she goes to the ring whatever happened before (lane A's walk, 18:10: she stayed at the gantry and he walked back to her)
		if not said.has("spar_start"):
			if _seren_ready() and not room._line_busy() and hero.global_position.x >= float(d["x0"]) - 400.0:
				_line("spar_start", seren)
			return
		if room._line_busy() or not inz:
			return
		_spar_hits0 = _spar_hits()
		_spar_last_hits = 0
		_spar_cap.plant = Vector2(seren.global_position.x - 44.0, floor_y - 30.0)
		seren.mode = &"spar"
		seren.cooldown_f = 60
		_spar_f = 0
		log.append("spar")
		return
	_spar_f += 1
	if DEBUG and _spar_f % 30 == 0:
		print("R56T SPAR f=%d hx=%.0f sx=%.0f face=%d sstate=%s smode=%s hits=%d busy=%s" % [_spar_f, hero.global_position.x, seren.global_position.x, hero.facing,
			seren.state, seren.mode, _spar_hits() - _spar_hits0, hero.combat.is_busy() if hero.combat != null else false])
	var hits: int = _spar_hits() - _spar_hits0
	if hits != _spar_last_hits:
		_spar_last_hits = hits
		_spar_idle = 0
		if _spar_cap.successes == 0:
			_spar_cap.success()  # his first blow lands: the recall plate sinks
		_spar_cap.progress()
	_spar_cap.tick(layer, hero, room._line_busy(), inz)
	if hits >= SPAR_HITS or _spar_f >= SPAR_MAX_F or hero.hp <= 1:
		_spar_cap.pass_on()
		seren.stop_spar()
		seren.face_hero()
		seren.pose(&"offer_hand")
		_line("spar_stop", seren)
		(times["Y8"] as Dictionary)["out"] = f
		hero.input.set_lock(StorySpar.INPUT_LOCK, true)
		hero.input.scene_move_x = 0.0
		stage = &"spar_stop"
		cur = plan.size() - 1  # the weir's marker (YW)
		_frame_cam({})


func _spar_hits() -> int:
	return seren.hits_taken_r28 + seren.hits_taken + seren.blocked_hits


## The walk out: short, to the weir and the open water (the dead god's head across it); his one line there, then the ink (R13: end strong).
func _weir_tick() -> void:
	if not times.has("YW") and _in(plan[cur]):
		times["YW"] = {"in": f}
	var weir: float = _marker_x(&"RiverSpot")
	if not said.has("mono_training") and hero.global_position.x >= weir - 40.0:
		hero.input.set_lock(StorySpar.INPUT_LOCK, true)
		hero.input.scene_move_x = 0.0
		_line("mono_training", hero)
		return
	if said.has("mono_training") and not room._line_busy():
		if times.has("YW"):
			(times["YW"] as Dictionary)["out"] = f
		log.append("end")
		stage = &"end"


# ------------------------------------------------------------------ the camera: a lesson is one screen
func _frame_cam(d: Dictionary) -> void:
	var cam: PixelCamera = room.cam
	if cam == null:
		return
	if d.is_empty():
		if cam.focus == _frame:
			cam.focus = null
		return
	_frame.global_position = Vector2((float(d["x0"]) + float(d["x1"])) * 0.5, 180.0)
	if cam.focus != _frame:
		cam.focus = _frame
		cam.focus_weight = 1.0
		cam.focus_row = &"r56t_lesson_frame"  # never registered: the weight above is the one read


# ------------------------------------------------------------------ the safe return
func _safe_tick() -> void:
	var p: Vector2 = hero.global_position
	if hero.is_on_floor() and absf(p.y - floor_y) <= 2.0:
		var near_lip: bool = false
		for gp: Vector2 in gaps:
			if p.x > gp.x - LIP_SAFE_PX and p.x < gp.y + LIP_SAFE_PX:
				near_lip = true
		if not near_lip:
			last_safe = p
	if _fall_f < 0 and p.y > floor_y + FALL_PX:
		_fall_f = 0
		falls += 1
		log.append("fall")
		_miss()
	if _fall_f >= 0:
		_fall_f += 1
		if _fall_f >= RETURN_F:
			hero.global_position = last_safe
			hero.velocity = Vector2.ZERO
			_fall_f = -1
			log.append("return")


# ------------------------------------------------------------------ the dummies (Run 31's swing, two over two pits, opposite phases)
func _dummies_tick() -> void:
	swing_f += 1
	for dm: Node2D in dummies:
		var a: float = _angle(dm)
		var at: Vector2 = dm.global_position + Vector2(sin(a), cos(a)) * ROPE_PX
		var bag: Node2D = dm.get_node_or_null(^"Bag") as Node2D
		if bag != null:
			bag.position = (Vector2(sin(a), cos(a)) * KNOT_PX).round()  # the knot at the rope's end (position only: lane A leans its drawing by baked tilts)
		if not hero.is_on_floor():
			var hb: Rect2 = Rect2(hero.global_position + Vector2(-8.0, -44.0), Vector2(16.0, 44.0))
			var bs: Vector2 = dm.get_meta(&"bag", DUMMY_BODY) as Vector2  # lane A's bag, hanging from the knot
			var db: Rect2 = Rect2(dm.global_position + Vector2(sin(a), cos(a)) * (KNOT_PX + bs.y * 0.5) - bs * 0.5, bs)
			if hb.intersects(db) and absf(hero.velocity.x) > 10.0 and not _knocked:
				var v: float = cos(TAU * (float(swing_f) / float(SWING_T_F) + float(dm.get_meta(&"phase", 0.0))))
				hero.velocity = Vector2((-1.0 if v < 0.0 else 1.0) * 60.0 - signf(hero.velocity.x) * 120.0, 40.0)
				_knocked = true
				knocks += 1
				log.append("knock")
				_miss()


## Lane A: the rig's swing now (rad, 0 = hanging straight down, + = to the right) and its safe moment.
func angle_of(rig: Node2D) -> float:
	return _angle(rig)


func swing_safe(rig: Node2D) -> bool:
	return _swing_safe(rig)


## The pendulum with a DWELL_F hold at the far end (+SWING_MAX: away from him), so the bag waits there a beat (lane A, 18:05: it widens the
## safe window from about 30 to 42 ticks; lane A's drawing leans its +30 deg tilt for the hold).
func _angle(dm: Node2D) -> float:
	var full: int = SWING_T_F + DWELL_F
	var u: int = posmod(swing_f + int(float(dm.get_meta(&"phase", 0.0)) * float(full)), full)
	if u < SWING_T_F / 4:
		return SWING_MAX * sin(TAU * float(u) / float(SWING_T_F))
	if u < SWING_T_F / 4 + DWELL_F:
		return SWING_MAX
	return SWING_MAX * sin(TAU * float(u - DWELL_F) / float(SWING_T_F))


## +1 swinging toward the far side, -1 back toward him, 0 held at the far end.
func _swing_dir(dm: Node2D) -> int:
	var full: int = SWING_T_F + DWELL_F
	var u: int = posmod(swing_f + int(float(dm.get_meta(&"phase", 0.0)) * float(full)), full)
	if u < SWING_T_F / 4:
		return 1
	if u < SWING_T_F / 4 + DWELL_F:
		return 0
	return 1 if cos(TAU * float(u - DWELL_F) / float(SWING_T_F)) > 0.0 else -1


## The dummy over the next pit ahead of him.
func _next_dummy() -> Node2D:
	for dm: Node2D in dummies:
		if dm.global_position.x > hero.global_position.x - 20.0:
			return dm
	return null


## The safe moment: the dummy swinging away from him (to the right) and past the middle (Run 31's bot rule).
func _swing_safe(dm: Node2D) -> bool:
	if dm == null:
		return true
	var a: float = _angle(dm)
	# the bag on its way BACK while still on the far side: a simulated jump from the near lip (a 70 px jump: the bot's 14-tick hold) clears it for
	# any start in this window (33 of the 162 ticks with the 65 px knot; 48 with an 80 px jump; tools/r56t notes, 18:12)
	return _swing_dir(dm) < 0 and a > 0.16


func _draw() -> void:  # the dummies' ropes: whole pixels, solid (Run 31's rope)
	for dm: Node2D in dummies:
		if dm.has_node(^"R56Rope"):
			continue  # lane A draws this rig's rope
		var a: float = _angle(dm)
		var b: Vector2 = (dm.global_position + Vector2(sin(a), cos(a)) * KNOT_PX).round()
		var s: Vector2 = dm.global_position
		var n: int = int(maxf(absf(b.x - s.x), absf(b.y - s.y)))
		for i: int in n + 1:
			draw_rect(Rect2(s.lerp(b, float(i) / float(maxi(n, 1))).round() - global_position, Vector2.ONE), Color("5c4840"))
	for fn: String in _wobble.keys():
		var fr: Node2D = space.get_node_or_null(NodePath(fn)) as Node2D
		var w: int = int(_wobble[fn]) - 1
		_wobble[fn] = maxi(w, 0)
		var grey: Control = fr.get_node_or_null(^"Grey") as Control if fr != null else null
		if grey != null:
			grey.position.x = -grey.size.x * 0.5 + (1.0 if w > 5 else (-1.0 if w > 0 else 0.0))


# ------------------------------------------------------------------ Seren: to the next start, hopping the pieces and the shut gates
func _seren_ready() -> bool:
	if _hop_f >= 0 or not _seren_plan.is_empty() or not seren.guide_arrived():
		return false
	var sx: float = seren.get_global_transform_with_canvas().origin.x
	return sx >= 40.0 and sx <= 600.0


func _seren_to(x: float) -> void:
	_seren_plan.clear()
	var sx: float = seren.global_position.x
	var obs: Array = []  ## [left, right, top y]
	for r: Rect2 in solids:
		obs.append([r.position.x, r.end.x, r.position.y])
	for gp: Vector2 in gaps:
		obs.append([gp.x, gp.y, floor_y])
	for gn: String in gates.keys():
		if opened.has(gn):
			continue
		var g: StaticBody2D = gates[gn] as StaticBody2D
		var sz: Vector2 = g.get_meta(&"size", Vector2(12.0, 120.0)) as Vector2
		obs.append([g.global_position.x - sz.x * 0.5, g.global_position.x + sz.x * 0.5, floor_y - sz.y])
	obs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for o: Array in obs:
		if float(o[0]) < sx - 4.0 or float(o[1]) > x:
			continue
		_seren_plan.append(["walk", float(o[0]) - 12.0])
		_seren_plan.append(["hop", Vector2(float(o[1]) + 12.0, floor_y), floor_y - float(o[2]) + 22.0])
	_seren_plan.append(["walk", x])
	_seren_next()


func _seren_next() -> void:
	if _seren_plan.is_empty():
		return
	var p: Array = _seren_plan.pop_front() as Array
	if String(p[0]) == "walk":
		seren.guide_to(float(p[1]))
		return
	_hop_from = seren.global_position
	_hop_to = p[1] as Vector2
	_hop_h = float(p[2])
	_hop_f = 0
	seren.set_physics_process(false)
	seren.velocity = Vector2.ZERO


func _seren_tick() -> void:
	if seren == null:
		return
	if _hop_f >= 0:
		_hop_f += 1
		var t: float = clampf(float(_hop_f) / float(HOP_F), 0.0, 1.0)
		seren.global_position = (_hop_from.lerp(_hop_to, t) + Vector2(0.0, -sin(PI * t) * _hop_h)).round()
		seren.facing = 1 if _hop_to.x >= _hop_from.x else -1
		if t >= 1.0:
			_hop_f = -1
			seren.set_physics_process(true)
			_seren_next()
	elif not _seren_plan.is_empty() and seren.guide_arrived():
		_seren_next()


# ------------------------------------------------------------------ helpers
func _line(id: String, who: Node2D) -> void:
	if said.has(id):
		return
	said.append(id)
	log.append("line:" + id)
	room._say(id, who)


func _marker_x(n: StringName) -> float:
	var m: Node2D = space.get_node_or_null(NodePath(String(n))) as Node2D
	return m.global_position.x if m != null else INF


func _marker_v(n: StringName) -> Vector2:
	var m: Node2D = space.get_node_or_null(NodePath(String(n))) as Node2D
	return m.global_position if m != null else Vector2.INF


## Seconds per lesson (the expert check: ANSWERS 7c), from his entering its screen to his passing it.
func seconds() -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in times.keys():
		var t: Dictionary = times[k] as Dictionary
		if t.has("in") and t.has("out"):
			out[k] = snappedf(float(int(t["out"]) - int(t["in"])) / 60.0, 0.1)
	return out


# ------------------------------------------------------------------ the walk's bot (training.gd's bot_tick hands over to this one)
var _jump_hold: int = 0
var _bot_f: int = 0


var _cur_l: R56Lesson = null  ## the lesson the bot is on (the novice's gate reads its cap)
var _last_act: int = -1000
const NOVICE_CAP_F: int = 60  ## ANSWERS 7b: a cap stood this long before the novice presses its key
const NOVICE_WAIT_F: int = 21  ## ... and this long between two actions


func bot_tick() -> void:
	_bot_f += 1
	if R56Lessons.novice and R56Lessons.whitelist.is_empty():  # a walk that starts in the yard: home's MOVE and JUMP are his already
		R56Lessons.whitelist.append_array([&"move_left", &"move_right", &"jump"])
		R56Lessons.note("seeded", "home")
	_cur_l = lessons[cur] if stage == &"lessons" and cur >= 0 and cur < lessons.size() else (_spar_cap if stage == &"spar" else null)
	room._bot_hold(&"attack_a", false)
	if _jump_hold > 0:
		_jump_hold -= 1
	room._bot_hold(&"jump", _jump_hold > 0)
	if stage == &"end" or stage == &"intro" or stage == &"spar_stop" or hero.input.is_locked():
		_walk(0.0)
		return
	var hx: float = hero.global_position.x
	var on: bool = hero.is_on_floor()
	var want: float = hx + 200.0  # on, to the right
	var reads: bool = Story.bot_reads_all
	if reads and room._line_busy():
		want = hx  # a reader-paced bot stands while words are up
	match stage:
		&"lessons":
			var d: Dictionary = plan[cur]
			var l: R56Lesson = lessons[cur]
			var kind: String = String(d["kind"])
			var gate: String = String(d["gate"])
			if reads and not _in(d) and hx > float(d["x0"]) - 120.0 and String(d["line"]) != "" and not said.has(String(d["line"])):
				want = hx  # a reader waits for her line before the lesson's screen
			elif _in(d) or hx > float(d["x0"]) - 60.0:
				want = _bot_lesson(kind, d, l, hx, on, gate)
		&"spar":
			var sxp: float = seren.global_position.x
			want = sxp - 30.0 if seren.mode == &"spar" else maxf(hx, float(plan[cur]["x0"]) + 60.0)  # into the ring, never back
			var toward: int = 1 if sxp >= hx else -1
			if seren.mode == &"spar" and absf(sxp - hx) <= 40.0 and hero.facing != toward:
				want = hx + 5.0 * float(toward)  # one tick toward her to face her (18:30: he hit the air behind him for 20 s)
			elif seren.mode == &"spar" and absf(sxp - hx) <= 40.0 and _bot_f % 14 == 0:
				_attack()
			elif seren.mode != &"spar" and room._line_busy():
				want = hx
		&"weir":
			want = _marker_x(&"RiverSpot")
	_walk(want - hx)
	if absf(want - hx) > 4.0 and on and hero.is_on_wall():
		_jump(16)


func _bot_lesson(kind: String, d: Dictionary, l: R56Lesson, hx: float, on: bool, gate: String) -> float:
	var done: bool = l.learnt() or opened.has(gate)
	match kind:
		"jump_up", "hold_jump":
			for r: Rect2 in solids:
				if r.position.x > hx - 10.0 and r.position.x < float(d["x1"]):
					if on and r.position.x - hx < (60.0 if kind == "hold_jump" else 40.0) and r.position.x - hx > 8.0 and hero.global_position.y > r.position.y + 4.0:
						_jump(16 if kind == "hold_jump" else 8)
					return r.end.x + 40.0
			return hx + 200.0
		"jump_gap", "wait_go":
			for i: int in gaps.size():
				var gp: Vector2 = gaps[i]
				if gp.y > hx and gp.x < float(d["x1"]):
					if kind == "wait_go" and on and hx < gp.x - 2.0 and gp.x - hx < 60.0:
						var dm: Node2D = _next_dummy()
						if not _swing_safe(dm):
							return gp.x - 12.0  # wait at the lip for the swing
					if on and gp.x - hx < 22.0 and gp.x - hx > 2.0:
						_jump(14)
					return gp.y + 40.0
			return hx + 200.0
		"attack", "combo":
			var tg: Node2D = space.get_node_or_null(NodePath(String(TARGET_OF[kind]))) as Node2D
			if done or tg == null:
				return hx + 200.0
			var at: float = tg.global_position.x - 22.0
			if hx >= at - 8.0:  # there: never walk back (a turn faces him away from it)
				if hero.facing != 1:
					return hx + 5.0  # one tick of Right to face it
				if _bot_f % (16 if kind == "attack" else 12) == 0:
					_attack(kind == "combo" and l.successes + int(_string > 0) > 0)
				return hx
			return at
		"air_attack":
			var sack: float = _marker_x(&"SackSpot")
			if done:
				return hx + 200.0
			if absf(hx - sack) <= 10.0:
				if on and _bot_f % 30 == 0:
					_jump(16)
				elif not on and hero.velocity.y > -60.0 and _bot_f % 4 == 0:
					_attack(true)  # the air blow is the second half of one action (jump, then attack)
			return sack
	return hx + 200.0


func _jump(n: int) -> void:
	if _jump_hold > 0 or not hero.is_on_floor() or not _allows(&"jump"):
		return
	if n >= 16 and R56Lessons.novice and not R56Lessons.whitelist.has(&"jump_hold"):
		n = 8  # the novice holds the jump only once the HOLD JUMP cap has stood
	_jump_hold = n
	_last_act = _bot_f


func _attack(chained: bool = false) -> void:
	if not chained and not _allows(&"attack_a"):
		return
	if chained and R56Lessons.novice and not R56Lessons.whitelist.has(&"attack_a"):
		return
	room._bot_hold(&"attack_a", true)
	if not chained:
		_last_act = _bot_f


## The novice walk (ANSWERS 7b): only a key whose cap has stood NOVICE_CAP_F ticks (the whitelist), the lesson's own cap up that long before
## its first try (a late cap: it waits for it), NOVICE_WAIT_F ticks between two actions. Any other bot: always.
func _allows(a: StringName) -> bool:
	if not R56Lessons.novice:
		return true
	if not R56Lessons.whitelist.has(a):
		return false
	if _cur_l != null and not _cur_l.quiet and _cur_l.successes == 0 and _cur_l.cap_id != "" and _cur_l.cap_f < NOVICE_CAP_F:
		return false
	return _bot_f - _last_act >= NOVICE_WAIT_F


func _walk(dx: float) -> void:
	if R56Lessons.novice and not R56Lessons.whitelist.has(&"move_right"):
		dx = 0.0
	room._bot_hold(&"move_right", dx > 4.0)
	room._bot_hold(&"move_left", dx < -4.0)
