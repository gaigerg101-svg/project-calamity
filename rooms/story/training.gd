extends StorySpar
## Run 30 lane S, beat 4 (docs/goal30/BEATS.md, GG note 2: "the tutorial with Seren happens in its own place"): Hale's old practice yard at
## the town's edge, by the river. Seren teaches in a natural order, each lesson set up with a reason (her line), tried with no danger, on a
## thing of the yard: MOVE (walk to the stile), JUMP (over the stile and up onto the hay), COMBO (punch, punch, kick on Father's post), AIR
## KICK (the hanging sack, from the air); then once under light pressure: a short spar with her (her red dodge tell, never gold; she never
## takes him under 1 HP). Then ink into the evening. Lane A's space (rooms/story/spaces/training.tscn: Door, HeroSpot, SerenSpot,
## StileSpot, StepSpot, PostSpot, SackSpot, Solids) when it is there; a grey stand-in of the same layout until then (built below).
## Only the starting kit is his here (Kit): no dash, no parry, no glow.

const TRAINING_SPACE: String = "res://rooms/story/spaces/training.tscn"
const STEPS: Array[String] = ["move", "jump", "combo", "air_attack", "spar"]
## lesson -> [Seren's line, where she waits (marker, dx from it), the key cap id ("" = none)]
const PLAN: Dictionary = {
	"move": ["train_move", ["StileSpot", 46.0], "move"],
	"jump": ["train_jump", ["StepSpot", 74.0], "jump"],
	"combo": ["train_post", ["PostSpot", 62.0], "combo"],
	"air_attack": ["train_sack", ["SackSpot", 64.0], "air_attack"],
	"spar": ["spar_start", ["SackSpot", 90.0], ""],
}
const POST_PX: float = 40.0  ## his feet this close to the post (and facing it): a blow counts on it
const SACK_PX: float = 36.0
const SPAR_HITS: int = 3  ## blows landed on her to end the spar
const SPAR_MAX_F: int = 1200
const LESSON_MAX_F: int = 1500  ## never blocks: a lesson not done by then is shown long enough
const END_HOLD_F: int = 40

var step: int = -1  ## index into _steps (-1: the walk in and her greeting)
var _steps: Array[String] = STEPS
var course: bool = false  ## Run 31 S: lane A's seven-step course (training31: StepA marker present)
var steps_done: Array[String] = []
var post_hits: int = 0
var sack_hits: int = 0
var tstage: StringName = &"intro"  ## intro, to_station, line, try, done_line, end
var tf: int = 0
var stand_in_space: bool = false
var _busy_was: bool = false
var _spar_hits0: int = 0
var _end_f: int = 0
var _post_x: float = 640.0
var _sack: Vector2 = Vector2(765.0, 262.0)
var _stile: Vector2 = Vector2(388.0, 298.0)
var _step_spot: Vector2 = Vector2(510.0, 288.0)
var _post_kick_f: int = 0
var _sack_kick_f: int = 0
var _post_node: Node2D = null
var _sack_node: Node2D = null


func _ready() -> void:
	if keys != null and not keys.is_inside_tree():
		keys.free()  # the base's default prompt (never added): freed, not orphaned
	keys = StoryKeyPrompt.new()
	super()
	walk_in = false  # he enters by the gate on his own feet (below), never the street's scripted run
	_post_x = _marker_x(&"PostSpot", _post_x)
	_sack = _marker_v(&"SackSpot", _sack)
	_stile = _marker_v(&"StileSpot", _stile)
	_step_spot = _marker_v(&"StepSpot", _step_spot)
	var door: float = _marker_x(&"Door", 60.0)
	hero.global_position = Vector2(door + 12.0, floor_y)
	hero.facing = 1
	cam.reset()
	seren.global_position = Vector2(_marker_x(&"SerenSpot", 300.0), floor_y)
	seren.guide_to(seren.global_position.x)
	_add_targets()
	_course_setup()
	if Story.scale28():
		ContactShadow.attach(hero, 16)
		ContactShadow.attach(seren, 16)
	if StoryInk.up():  # Run 30 (the lead: a black wedge over the yard's first frame): opens from the middle of the frame, short
		StoryInk.focus_open = Vector2(320.0, 220.0)
	hero.input.set_lock(INPUT_LOCK, false)
	# R56 begin
	R56Places.apply(self, "training")  # Run 56 lead: the ONE first-minutes hook (lane B's bands, lane T's lessons, lane A's motion), after the space, the hero and the people are built; rows OFF = nothing is added
	# R56 end
	# R57S begin
	if r57_spar_jump():
		_r57_start_at_spar_end()  # Run 57 S: JUMP TO > THE SPAR (R57 NO FALL): the yard opened at the spar's end, the waking one press away
	# R57S end


## No ring here: the yard is open from the gate to the river (lane A's walls hold him).
func _build_ring() -> void:
	_ring_built = true


func _prepare_seren(s: Node) -> void:
	if &"r28" in s:
		s.set(&"r28", true)  # lane F's R28 Seren: a red dodge tell, never gold, no guard


func _marker_v(n: StringName, fallback: Vector2) -> Vector2:
	if space != null:
		var m: Node2D = space.find_child(String(n), true, false) as Node2D
		if m != null:
			return m.global_position
	return fallback


# ------------------------------------------------------------------ Run 31 S: the seven-step course (GG note 4; lane A's training31)
## (a) the crates (a low step), (b) the ditch (a gap), (c) the hay wall (a held jump), (d) the pit with the swinging straw dummy (timed),
## (e) the combo on the post, (f) the air kick on the sack, (g) the spar. Seren gives each a reason; a fall returns him a few steps back
## (RetryB / RetryD), never to the yard's gate. She crosses the ditch and the pit with a hop, never parked at a pit's edge.
const STEPS31: Array[String] = ["step", "gap", "ledge", "swing", "combo", "air_attack", "spar"]
const PLAN31: Dictionary = {
	"step": ["train_step", ["StepA", 60.0], "jump"],
	"gap": ["train_gap", ["StepB", 120.0], ""],
	"ledge": ["train_ledge", ["StepC", -96.0], "hold_jump"],
	"swing": ["train_swing", ["StepD", 74.0], ""],
	"combo": ["train_post", ["PostSpot", 62.0], "combo"],
	"air_attack": ["train_sack", ["SackSpot", 64.0], "air_attack"],
	"spar": ["spar_start", ["SackSpot", 90.0], ""],
}
const COURSE_AT: Dictionary = {"step": "StepA", "ledge": "StepC", "swing": "StepD"}
var _stop_x: float = NAN  ## Run 32 S: where Seren stands while she says spar_stop
const FALLS: Array[String] = ["train_fall_1", "train_fall_2", "train_fall_3"]
const HOP_F: int = 34  ## ticks of Seren's hop over a pit or up the hay
const SWING_T_F: int = 150  ## the dummy's swing period (2.5 s)
const SWING_MAX: float = 0.62  ## rad: the dummy's widest swing (about 40 px each side)
const ROPE_PX: float = 76.0  ## pivot to the dummy body's centre (A: top 50 px under the pivot, 53 tall)
const FALL_PX: float = 40.0  ## under the floor this far: he fell in a pit

var falls: int = 0
var _gaps: Array[Vector2] = []
var _hop_f: int = -1
var _hop_from: Vector2 = Vector2.ZERO
var _hop_to: Vector2 = Vector2.ZERO
var _seren_plan: Array = []  ## [["walk", x] | ["hop", Vector2]] still to do
var _dummy: Node2D = null
var _dummy_rest: Vector2 = Vector2.ZERO
const DUMMY_BODY: Vector2 = Vector2(34.0, 53.0)  ## A's straw dummy (r31a): its body, centred ROPE_PX under the pivot at rest
var _pivot: Vector2 = Vector2.INF
var _rope: _Rope = null
var swing_f: int = 0
var knocks: int = 0


func _plan() -> Dictionary:
	return PLAN31 if course else PLAN


func _course_setup() -> void:
	if space == null or space.find_child("StepA", true, false) == null:
		return
	course = true
	_steps = STEPS31
	var g: Variant = space.get(&"floor_gaps")
	if g is Array:
		for v: Variant in g as Array:
			if v is Vector2:
				_gaps.append(v as Vector2)
	_pivot = _marker_v(&"DummyPivot", Vector2.INF)
	_dummy = space.find_child("Dummy", true, false) as Node2D
	if _dummy != null:
		_dummy_rest = _dummy.position  # A's drawing hangs at rest here (its body's centre ROPE_PX under the pivot): the swing moves it by an offset
	if _pivot != Vector2.INF:
		_rope = _Rope.new()
		_rope.name = "DummyRope"
		add_child(_rope)
		move_child(_rope, hero.get_index())


func _gap_end(i: int) -> float:
	return _gaps[i].y if i < _gaps.size() else -INF


func _segment(x: float) -> int:
	var n: int = 0
	for g: Vector2 in _gaps:
		if x >= g.x:
			n += 1
	return n


## Seren to `x`, hopping the pits in between (up the hay, over the pit to the landing) instead of walking into them.
func _seren_to(x: float) -> void:
	if not course or _gaps.is_empty():
		seren.guide_to(x)
		return
	_seren_plan.clear()
	var sx: float = seren.global_position.x
	for ob: Array in _obstacles():
		var left: float = float(ob[0])
		if left < sx - 4.0 or left > x:
			continue
		_seren_plan.append(["walk", left - 10.0])
		for h: Variant in ob[1] as Array:
			_seren_plan.append(["hop", h as Vector2])
	_seren_plan.append(["walk", x])
	_seren_next()


## What stands in Seren's way, left to right: [left edge x, the hops over it]. The crates, the ditch, the hay wall + the pit, the cart.
func _obstacles() -> Array:
	var out: Array = []
	var a: Vector2 = _marker_v(&"StepA", Vector2.INF)
	if a != Vector2.INF:
		out.append([a.x - 34.0, [a, Vector2(a.x + 44.0, floor_y)]])
	if not _gaps.is_empty():
		out.append([_gaps[0].x, [Vector2(_gaps[0].y + 14.0, floor_y)]])
	var c: Vector2 = _marker_v(&"StepC", Vector2.INF)
	var d: Vector2 = _marker_v(&"StepD", Vector2.INF)
	if c != Vector2.INF and d != Vector2.INF:
		out.append([c.x - 58.0, [c, d, Vector2(d.x + 66.0, floor_y)]])
	var f: Vector2 = _marker_v(&"StepF", Vector2.INF)
	if f != Vector2.INF:
		out.append([f.x - 40.0, [f, Vector2(f.x + 50.0, floor_y)]])
	return out


func _seren_next() -> void:
	if _seren_plan.is_empty():
		return
	var p: Array = _seren_plan.pop_front() as Array
	if String(p[0]) == "walk":
		seren.guide_to(float(p[1]))
		return
	_hop_from = seren.global_position
	_hop_to = p[1] as Vector2
	_hop_f = 0
	seren.set_physics_process(false)
	seren.velocity = Vector2.ZERO


func _course_tick() -> void:
	# Seren's plan: walk legs end when she arrives; a hop is drawn here, whole pixels
	if _hop_f >= 0:
		_hop_f += 1
		var t: float = clampf(float(_hop_f) / float(HOP_F), 0.0, 1.0)
		var h: float = 26.0 + maxf(0.0, _hop_from.y - _hop_to.y)
		var p: Vector2 = _hop_from.lerp(_hop_to, t) + Vector2(0.0, -sin(PI * t) * h)
		seren.global_position = p.round()
		if &"facing" in seren:
			seren.set(&"facing", 1 if _hop_to.x >= _hop_from.x else -1)
		if t >= 1.0:
			_hop_f = -1
			seren.set_physics_process(true)
			_seren_next()
	elif not _seren_plan.is_empty() and seren.guide_arrived():
		_seren_next()
	# the dummy swings over the pit (position only: the drawing never rotates)
	swing_f += 1
	if _pivot != Vector2.INF:
		var a: float = dummy_angle()
		var at: Vector2 = _pivot + Vector2(sin(a), cos(a)) * ROPE_PX
		if _dummy != null:
			_dummy.position = (_dummy_rest + (at - (_pivot + Vector2(0.0, ROPE_PX)))).round()
		if _rope != null:
			_rope.a = _pivot
			_rope.b = at.round() + Vector2(0.0, -DUMMY_BODY.y * 0.5)
			_rope.queue_redraw()
		_dummy_hit(at)
	# a fall: back a few steps, Seren has a word
	if hero.global_position.y > floor_y + FALL_PX:
		_retry()


## Run 31 S (GG note 2: the text sits with its speaker): she speaks only when she stands inside the screen (not at its edge).
func on_screen(n: Node2D) -> bool:
	var sx: float = n.get_global_transform_with_canvas().origin.x
	return sx >= 64.0 and sx <= 540.0  # (the last eye pass: at 592 her words still hugged the right edge)


## The dummy's swing now (rad, 0 = hanging straight down; + = to the right).
func dummy_angle() -> float:
	return SWING_MAX * sin(TAU * float(swing_f) / float(SWING_T_F))


func _dummy_hit(at: Vector2) -> void:
	if hero.is_on_floor():
		return
	var body: Rect2 = Rect2(hero.global_position + Vector2(-8.0, -44.0), Vector2(16.0, 44.0))
	var d: Rect2 = Rect2(at - DUMMY_BODY * 0.5, DUMMY_BODY)
	if body.intersects(d) and absf(hero.velocity.x) > 10.0:
		var v: float = cos(TAU * float(swing_f) / float(SWING_T_F))  # the swing's direction
		hero.velocity = Vector2((-1.0 if v < 0.0 else 1.0) * 60.0 - signf(hero.velocity.x) * 120.0, 40.0)
		knocks += 1


func _retry_spot() -> Vector2:
	var x: float = hero.global_position.x
	if _gaps.size() > 1 and x >= _gaps[1].x - 4.0:
		return _marker_v(&"RetryD", Vector2(_gaps[1].x - 26.0, floor_y - 64.0))
	return _marker_v(&"RetryB", Vector2(_gaps[0].x - 30.0 if not _gaps.is_empty() else 80.0, floor_y))


func _retry() -> void:
	falls += 1
	hero.global_position = _retry_spot()
	hero.velocity = Vector2.ZERO
	if not _line_busy() and seren != null:
		_say(FALLS[(falls - 1) % FALLS.size()], seren)


## The walk's bot on the course steps (the old steps fall through to the Run 30 bot). True when handled.
func _bot_course() -> bool:
	if hero != null and tstage == &"to_station" and step >= 1 and not on_screen(seren):
		var gx: float = _gap_end(_segment(hero.global_position.x)) if _segment(hero.global_position.x) < _gaps.size() else INF
		var want: float = minf(seren.global_position.x - 90.0, (_gaps[_segment(hero.global_position.x)].x - 20.0) if gx != INF else INF)
		_bot_hold(&"move_right", want > hero.global_position.x + 4.0)
		_bot_hold(&"move_left", false)
		return true
	if hero == null or tstage != &"try" or step < 0 or step >= _steps.size():
		return false
	var id: String = _steps[step]
	if not (id in ["step", "gap", "ledge", "swing"]):
		return false
	var hx: float = hero.global_position.x
	var target: float = hx
	var floor_ok: bool = hero.is_on_floor()
	match id:
		"step":
			var a: Vector2 = _marker_v(&"StepA", Vector2(324, 296))
			target = a.x
			if floor_ok and hx < a.x - 20.0 and hx > a.x - 70.0 and hero.global_position.y > a.y + 4.0:
				_bot_jump()
		"gap":
			target = _gap_end(0) + 40.0
			if floor_ok and hx > _gaps[0].x - 26.0 and hx < _gaps[0].x:
				_bot_jump()
		"ledge":
			var c: Vector2 = _marker_v(&"StepC", Vector2(668, 256))
			target = c.x
			if floor_ok and hx < c.x - 40.0 and hx > c.x - 100.0 and hero.global_position.y > c.y + 4.0:
				_bot_jump()
		"swing":
			var d: Vector2 = _marker_v(&"StepD", Vector2(860, 288))
			var c2: Vector2 = _marker_v(&"StepC", Vector2(668, 256))
			target = d.x
			var going: bool = cos(TAU * float(swing_f) / float(SWING_T_F)) > 0.0 and dummy_angle() > 0.15  # swinging away, right side
			if hero.global_position.y <= c2.y + 2.0 and hx < _gaps[1].x - 50.0 and not going and floor_ok:
				target = c2.x - 40.0  # wait on the hay for the dummy to swing away
			if floor_ok and hx > _gaps[1].x - 18.0 and hx < _gaps[1].x:
				_bot_jump()
	var dx: float = target - hx
	_bot_hold(&"move_right", dx > 4.0)
	_bot_hold(&"move_left", dx < -4.0)
	if absf(dx) > 4.0 and floor_ok and hero.is_on_wall():
		_bot_jump()
	return true


class _Rope extends Node2D:
	var a: Vector2 = Vector2.ZERO
	var b: Vector2 = Vector2.ZERO

	func _draw() -> void:  # whole pixels, solid (no dotted light): one 1x1 rect a step along the rope
		var n: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for i: int in n + 1:
			var p: Vector2 = a.lerp(b, float(i) / float(maxi(n, 1))).round() - global_position
			draw_rect(Rect2(p, Vector2.ONE), Color("5c4840"))


# ------------------------------------------------------------------ the place (lane A's, or the grey stand-in)
## Run 31 S: lane A's course (training31) when its row is ON, else Run 30's yard.
static func training_space() -> String:
	return StoryScene.SPACES % Story.place_id("training")


func _build_space() -> void:
	floor_y = 320.0
	room_w = 960.0
	if ResourceLoader.exists(TRAINING_SPACE):
		space = (load(training_space()) as PackedScene).instantiate() as Node2D
		if space != null:
			space.name = "Space"
			add_child(space)
			move_child(space, 0)
			var rw: Variant = space.get(&"room_w")
			room_w = float(rw) if rw != null else float(space.get_meta(&"room_w", room_w))
			var fy: Node2D = space.get_node_or_null(^"FloorY") as Node2D
			floor_y = fy.position.y if fy != null else float(space.get_meta(&"floor_y", floor_y))
			if not _space_has_floor():
				_block(Rect2(-160.0, floor_y, room_w + 320.0, 400.0))
				_block(Rect2(-32.0, 0.0, 32.0, 360.0))
				_block(Rect2(room_w, 0.0, 32.0, 360.0))
			return
	stand_in_space = true
	_build_stand_in()


## Lane A's StorySpace adds its floor and walls; a bare scene (an older space) gets ours.
func _space_has_floor() -> bool:
	return space.has_method(&"spot") or space.get(&"space_id") != null


## The grey stand-in: the same layout as lane A's blockout (floor 320, 960 wide; the stile at 388, the hay step 470-550, the post at 640,
## the sack at 765), flat colours, so the lessons play before the painting lands.
func _build_stand_in() -> void:
	var bg: CanvasLayer = CanvasLayer.new()
	bg.name = "Sky"
	bg.layer = -100
	var sky: ColorRect = ColorRect.new()
	sky.color = Color("3a3550")
	sky.size = Vector2(640, 360)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(sky)
	add_child(bg)
	space = Node2D.new()
	space.name = "Space"
	add_child(space)
	move_child(space, 0)
	_rect(Rect2(0.0, floor_y, room_w, 360.0 - floor_y), Color("1f1a2b"), -5)
	_rect(Rect2(0.0, floor_y - 30.0, room_w, 4.0), Color("2b2438"), -6)  # the back fence's rail
	_rect(Rect2(0.0, floor_y - 12.0, room_w, 12.0), Color("283547"), -7)  # the river behind it
	for p: Array in [["Door", Vector2(60, 320)], ["HeroSpot", Vector2(84, 320)], ["SerenSpot", Vector2(300, 320)], ["StileSpot", Vector2(388, 298)],
			["StepSpot", Vector2(510, 288)], ["PostSpot", Vector2(640, 320)], ["SackSpot", Vector2(765, 262)], ["RiverSpot", Vector2(920, 320)]]:
		var m: Marker2D = Marker2D.new()
		m.name = String(p[0])
		m.position = p[1] as Vector2
		space.add_child(m)
	_rect(Rect2(372.0, 298.0, 33.0, 22.0), Color("5a5266"), -3)  # the stile
	_block(Rect2(372.0, 298.0, 33.0, 22.0))
	_rect(Rect2(470.0, 288.0, 81.0, 32.0), Color("6a5f45"), -3)  # the hay step
	_block(Rect2(470.0, 288.0, 81.0, 32.0))
	_block(Rect2(-160.0, floor_y, room_w + 320.0, 400.0))
	_block(Rect2(-32.0, 0.0, 32.0, 360.0))
	_block(Rect2(room_w, 0.0, 32.0, 360.0))


func _rect(r: Rect2, c: Color, z: int) -> void:
	var cr: ColorRect = ColorRect.new()
	cr.position = r.position
	cr.size = r.size
	cr.color = c
	cr.z_index = z
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.add_child(cr)


## The post and the sack react when struck (a whole-pixel knock, no flash); in the stand-in they are also drawn.
func _add_targets() -> void:
	_post_node = _Target.new()
	_post_node.name = "PostTarget"
	(_post_node as _Target).size = Vector2(8.0, 56.0)
	(_post_node as _Target).drawn = stand_in_space
	add_child(_post_node)
	move_child(_post_node, hero.get_index())
	_post_node.global_position = Vector2(_post_x, floor_y)
	_sack_node = _Target.new()
	_sack_node.name = "SackTarget"
	(_sack_node as _Target).size = Vector2(14.0, 22.0)
	(_sack_node as _Target).drawn = stand_in_space
	(_sack_node as _Target).rope = true
	add_child(_sack_node)
	move_child(_sack_node, hero.get_index())
	_sack_node.global_position = Vector2(_sack.x, _sack.y + 11.0)


class _Target extends Node2D:
	var size: Vector2 = Vector2(8, 56)
	var drawn: bool = true
	var rope: bool = false
	var knock_f: int = 0

	func knock() -> void:
		knock_f = 10

	func _physics_process(_d: float) -> void:
		if knock_f > 0:
			knock_f -= 1
			position.x = roundf(position.x)
			queue_redraw()

	func _draw() -> void:
		if not drawn:
			return
		var dx: float = 1.0 if knock_f > 5 else (-1.0 if knock_f > 0 else 0.0)
		if rope:
			draw_rect(Rect2(-1.0 + dx, -size.y - 24.0, 1.0, 24.0), Color("8c7a5c"))
		draw_rect(Rect2(-size.x * 0.5 + dx, -size.y, size.x, size.y), Color("7a5a3a"))
		draw_rect(Rect2(-size.x * 0.5 + dx, -size.y, size.x, 2.0), Color("9a7a52"))


# ------------------------------------------------------------------ the flow
func _physics_process(_delta: float) -> void:
	tf += 1
	_keep_eye_dark()
	_hide_hud()
	# R56T begin
	if get_node_or_null(^"R56Yard") != null:
		return  # Run 56 T (WORLD > R56 TUTORIAL): the lesson screens' controller (game/world/r56/r56_yard.gd) runs the yard; rows OFF = no such node
	# R56T end
	_count_blows()
	if course:
		_course_tick()
	match tstage:
		&"intro":
			if tf == 30:
				_say("town_seren_wait", seren)  # she waited at the gate (the town ended with her walking out ahead)
			elif tf > 30 and not _line_busy() and tf >= 90:
				_say("train_1", seren)
				_go(&"intro_line")
		&"intro_line":
			if not _line_busy():
				_next_step()
		&"to_station":
			if (seren.guide_arrived() and _hop_f < 0 and _seren_plan.is_empty() and (not course or on_screen(seren))) or tf > (1200 if course else 420):
				_say(String((_plan()[_steps[step]] as Array)[0]), seren)
				_go(&"line")
		&"line":
			if not _line_busy() or tf > 300:
				_start_try()
		&"try":
			_try_tick()
		&"done_line":
			if not _line_busy() and tf >= 30:
				_next_step()
		&"stop":
			if not is_nan(_stop_x) and StoryLines.speaking(seren):
				seren.velocity.x = 0.0
				seren.global_position.x = _stop_x
			if not _line_busy() and tf >= 60:
				# R57S begin
				if R57Scope.no_fall():
					r57_wake()  # Run 57 S (STORY > R57 NO FALL): Desire wakes here, at the spar's end, and the class is picked beside him
					_go(&"r57_wake")
					return
				# R57S end
				_go(&"end")
		# R57S begin
		&"r57_wake":
			if r57_waking_tick():
				_go(&"end")
		# R57S end
		&"end":
			_tick_end()


func _go(s: StringName) -> void:
	tstage = s
	tf = 0


func _next_step() -> void:
	step += 1
	if step >= _steps.size():
		_go(&"end")
		return
	var p: Array = _plan()[_steps[step]] as Array
	var at: Array = p[1] as Array
	var mx: float = _marker_x(StringName(String(at[0])), 0.0)
	_seren_to(clampf(mx + float(at[1]), 20.0, room_w - 20.0))
	_go(&"to_station")


func _start_try() -> void:
	var id: String = _steps[step]
	var cap: String = String((_plan()[id] as Array)[2])
	# R60O begin
	if id == "spar" and cap == "" and R60Scope.opening():
		cap = "attack"  # the readers: the spar had no prompt ("is this a fight or a talk?"): the ATTACK caps as it starts
		R60Chevron.show_over(hero, 3600)  # and which figure is him: until his first blow (tutorial58 hides it)
		var cam: Camera2D = get_viewport().get_camera_2d()
		keys.plant_at = Vector2(roundf(cam.get_screen_center_position().x) if cam != null else hero.global_position.x, floor_y)  # b1: over the ring's middle
	# R60O end
	if cap != "":
		keys.show_lesson(cap)
	if id == "spar":
		_spar_hits0 = seren.hits_taken_r28 + seren.hits_taken + seren.blocked_hits
		seren.mode = &"spar"
		seren.cooldown_f = 60
	_go(&"try")


func _try_tick() -> void:
	var id: String = _steps[step]
	if lesson_ok(id) or tf >= (SPAR_MAX_F if id == "spar" else LESSON_MAX_F):
		_step_done(id)
		return
	if id == "spar" and hero.hp <= 1:
		_step_done(id)


## A lesson's success, judged on the yard itself (tests call it).
func lesson_ok(id: String) -> bool:
	match id:
		"step", "ledge", "swing":
			var m: Vector2 = _marker_v(StringName(COURSE_AT[id]), Vector2.INF)
			return m != Vector2.INF and hero.is_on_floor() and hero.global_position.y <= m.y + 2.0 and absf(hero.global_position.x - m.x) <= 40.0
		"gap":
			return hero.is_on_floor() and hero.global_position.y <= floor_y + 1.0 and hero.global_position.x >= _gap_end(0) + 12.0
		"move":
			return hero.global_position.x >= _stile.x - 30.0
		"jump":
			return hero.is_on_floor() and hero.global_position.y <= _step_spot.y + 2.0 and absf(hero.global_position.x - _step_spot.x) <= 44.0
		"combo":
			return post_hits >= 3
		"air_attack":
			return sack_hits >= 1
		"spar":
			return seren.hits_taken_r28 + seren.hits_taken + seren.blocked_hits - _spar_hits0 >= SPAR_HITS
	return false


func _step_done(id: String) -> void:
	steps_done.append(id)
	keys.clear()
	match id:
		"combo":
			_say("train_post_done", seren)
		"air_attack":
			_say("mono_training", hero)
		"spar":
			if seren.mode != &"stop":
				seren.stop_spar()
			seren.face_hero()
			seren.pose(&"offer_hand")
			_say("spar_stop", seren)
			_stop_x = seren.global_position.x  # Run 32 S: she stands while she says it (the walk watcher saw her slide off)
			hero.input.set_lock(INPUT_LOCK, true)
			hero.input.scene_move_x = 0.0
			_go(&"stop")
			return
	_go(&"done_line")


## A blow starts (HeroCombat goes busy) near the post or under the sack: the target counts it and knocks.
func _count_blows() -> void:
	if hero == null or hero.combat == null:
		return
	var busy: bool = hero.combat.is_busy()
	var started: bool = busy and not _busy_was
	_busy_was = busy
	if not started:
		return
	var hx: float = hero.global_position.x
	var facing_post: bool = signf(_post_x - hx) == float(hero.facing) or absf(_post_x - hx) < 6.0
	if hero.is_on_floor() and absf(hx - _post_x) <= POST_PX and facing_post:
		post_hits += 1
		if _post_node != null:
			(_post_node as _Target).knock()
	elif not hero.is_on_floor() and absf(hx - _sack.x) <= SACK_PX and hero.global_position.y <= floor_y - 12.0:
		sack_hits += 1
		if _sack_node != null:
			(_sack_node as _Target).knock()


func _tick_end() -> void:
	_end_f += 1
	if not StoryLines.typed() and _end_f < 600:
		return
	if _end_f < END_HOLD_F or _done_emitted:
		return
	_done_emitted = true
	var tree: SceneTree = get_tree()
	StoryInk.focus_close = (hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)).round()
	StoryInk.close(tree, 48, func() -> void: Story.next(tree, &"training"), 40)


# R57S begin
# ------------------------------------------------------------------ Run 57 S: Desire wakes at the spar's end (STORY > R57 NO FALL)
## GG 29 Nov: "remove the fall during the tutorial where the person is caught by desire" (his partner: "The tutorial is a spar with Seren.
## Desire's power awakens, the player chooses its class/form"). Run 27's spar awakening (StorySpar: the opening_awaken beat's hush, ignite and
## release, the eye lit, the three selves beside him) is re-wired here, not redrawn; the pick is the story's (Story.pick: awake, the weapon,
## Loadout). Its lines are awakening29's own, reused as placeholders (the partner rewrites them: docs/goal57/LINES_FOR_PARTNER.md). Called
## only while R57Scope.no_fall() acts: by this yard's "stop" stage, and by the R56 Mill Yard's spar_stop (game/world/r56/r56_yard.gd).
const R57_HUSH_LINE: String = "awaken_hush"
const R57_AFTER_LINES: Array[String] = ["awaken_mana", "awaken_after"]
const R57_BOT_PICK_F: int = 60  ## the walk's bot picks this long after Desire's question is typed (the captures show the beat)
var r57_waking: bool = false
var r57_woke: bool = false  ## the waking is over (the pick made, its lines said)
var _r57_hush_said: bool = false
var _r57_pick_said: bool = false
var _r57_after: Array[String] = []
var _r57_after_on: bool = false


## Starts the waking (the beat; its marks hush / ignite / release, then the pick opens beside him). Once.
func r57_wake() -> void:
	if r57_waking:
		return
	r57_waking = true
	Story.log.append("r57_wake")
	hero.velocity = Vector2.ZERO
	_awaken()


## One tick of the waking (the caller's _physics_process); true once it is over.
func r57_waking_tick() -> bool:
	if not r57_waking:
		return false
	if r57_woke:
		return true
	stage_f += 1
	_keep_eye_dark()
	var r57_press: bool = Input.is_action_just_pressed(&"attack_a") or Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"interact")
	_r57_calm_before = _r57_calm_f
	_r57_calm_f = 0 if r57_press else _r57_calm_f + 1
	match stage:
		&"awaken":
			if not _r57_hush_said and awaken_marks.has(&"hush"):
				_r57_hush_said = true
				_say(R57_HUSH_LINE, hero)
			_tick_awaken()
			# R61O begin: NEXT 3 (the waking held him 18-25 s; Q skipped its lines, nothing skipped the beat): the talk key HELD 0.6 s skips the beat
			if R61Scope.yard():
				_r61_skip_beat_tick()
			# R61O end
		&"pick":
			if not _r57_placed and pick_view != null:
				_r57_placed = true
				r57_place_selves()  # the lead's look (00:35): no self stands on a prop (the cart's wheel)
			_r57_pick_tick()
		&"after":
			var pk: Dictionary = data.get("pick", {}) as Dictionary
			if stage_f == int(pk.get("leave_at_f", 24)) and pick_view != null:
				pick_view.leave()  # the chosen self holds a beat, then all three sink back
				# R60O begin
				if r60_wow != null and is_instance_valid(r60_wow):
					r60_wow.leave()  # Desire's drawing dithers out, the light comes back up
				# R60O end
			if stage_f >= int(pk.get("after_f", 46)):
				# R60O begin
				if R60Scope.opening() and not _r57_after_on:
					_r57_after_on = true  # the lead's ruling 3 (00:53): he is his own again the moment the pick has sunk back; the two lines after it
					_r57_after = R57_AFTER_LINES.duplicate()  # are said as he walks on (r60_after_tick, one after the other), never held over a frozen frame
					r60_after_tick()
					r57_woke = true
					if not Kit.has(&"glow"):
						Kit.unlock(&"glow")
					return true
				# R60O end
				if not _r57_after_on:
					_r57_after_on = true
					_r57_after = R57_AFTER_LINES.duplicate()
				if not _line_busy():
					if _r57_after.is_empty():
						r57_woke = true
						if not Kit.has(&"glow"):
							Kit.unlock(&"glow")  # the ignite's glow (Story.awaken_mark does it when the story's watcher is hooked)
						return true  # (his input stays locked: the default yard inks out; the R56 yard frees it for the weir)
					_say(_r57_after.pop_front(), hero)
	return false


# R60O begin
## Run 60 O: the waking's last lines, said one after the other while he already walks (the class rooms' tick calls it).
func r60_after_tick() -> void:
	if not _r57_after.is_empty() and not _line_busy():
		_say(_r57_after.pop_front(), hero)
# R60O end


## The pick (Run 27's _tick_pick; Desire's question waits for its first line to be read, the bot for the question).
func _r57_pick_tick() -> void:
	var p: Dictionary = data.get("pick", {}) as Dictionary
	if not _r57_pick_said and stage_f >= int(p.get("open_f", 30)):
		_r57_pick_said = true
		_say("awaken_pick", hero)  # StoryLines queues it after awaken_1 (one line at a time, never cut before it is read)
		_r57_pick_f = stage_f
	if stage_f < int(p.get("min_f", 40)) or pick_view == null:
		return
	var want: StringName = bot_class()
	if want != &"":
		if not _r57_pick_said or _line_busy() or stage_f < _r57_pick_f + R57_BOT_PICK_F:
			return
		if not ClassPick.has_class(want):
			want = &"sword"
		# R63W begin: C3: the bot takes its own class first, then the other two in key order, a beat apart
		if R63Weapons.on() and R63Weapons.taken_n() > 0:
			if stage_f < _r63_last_take_f + R63_BOT_TAKE_GAP_F:
				return
			for k: StringName in R63Weapons.CLASSES:
				if not R63Weapons.taken(k):
					want = k
					break
		# R63W end
	elif Bridge.playing and Bridge.tape.has("class_pick"):
		want = StringName(String(Bridge.tape["class_pick"]))
	elif stage_f >= int(p.get("max_f", 1800)) and not Bridge.playing:
		want = pick_view.chosen()  # never blocks: the one under the cursor
	else:
		if _r57_calm_f == 0 and _r57_calm_before < R57_CALM_F:
			return  # a press inside a mash (the spar's blows carried on): never a pick by accident; a calm press takes it (Block C, S-07)
		want = pick_view.read_input()
	if want != &"" and ClassPick.has_class(want):
		choose(want)


var _r57_pick_f: int = 0
# R63W begin
const R63_BOT_TAKE_GAP_F: int = 24  ## the walk's takes, a beat apart (a person reads the next self)
var _r63_last_take_f: int = -1000
# R63W end
static var _r57_spar_jumps_seen: int = 0  ## JumpTo.log's size when THE SPAR was last taken (one jump = one start at the spar's end)


## JUMP TO > THE SPAR just happened (the last jump, not yet used by a yard), with R57 NO FALL acting and the default yard (not the Mill Yard).
func r57_spar_jump() -> bool:
	if not R57Scope.no_fall() or JumpTo.last != "spar" or JumpTo.log.size() == _r57_spar_jumps_seen or get_node_or_null(^"R56Yard") != null:
		return false
	_r57_spar_jumps_seen = JumpTo.log.size()
	return true


## The yard at the spar's end: Seren at her spar spot, him a step from her, the lessons skipped; her spar_stop line, then the waking.
func _r57_start_at_spar_end() -> void:
	var at: Array = (_plan()["spar"] as Array)[1] as Array
	var sx: float = clampf(_marker_x(StringName(String(at[0])), seren.global_position.x) + float(at[1]), 80.0, room_w - 40.0)
	seren.global_position = Vector2(sx, floor_y)
	seren.guide_to(sx)
	hero.global_position = Vector2(sx - 56.0, floor_y)
	hero.facing = 1
	cam.reset()
	step = _steps.find("spar")
	for i: int in step:
		steps_done.append(_steps[i])
	Story.log.append("r57_spar_jump")
	_step_done.call_deferred("spar")
const R57_CALM_F: int = 30  ## a person's attack / jump / interact takes a self only after this many ticks with none of them pressed
var _r57_calm_f: int = 0  ## ticks since the last attack / jump / interact press during the waking
var _r57_calm_before: int = 0  ## the same, before this tick's press
var _r57_placed: bool = false
const R57_SELF_HALF: float = 24.0  ## half a self's width with its word under it ("1 SWORD" ~42 px)
const R57_PROP_PAD: float = 6.0


## The yard's props as world x spans to keep the three selves off (the contact shadows' widths, the sack's frame, the post), plus him and Seren.
func r57_prop_spans() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if space != null:
		for n: Node in space.get_children():
			if n is Node2D and String(n.name).begins_with("R32Shadow_") and n.get(&"width") != null:
				var w: float = float(n.get(&"width")) * 0.5
				out.append(Vector2((n as Node2D).global_position.x - w, (n as Node2D).global_position.x + w))
		for k: Node in space.find_children("Kit_*", "Sprite2D", true, false):  # the R56 Mill Yard's kit pieces standing on the floor (R56Kit)
			var r: Rect2 = (k as Sprite2D).get_rect()
			var g: Rect2 = Rect2((k as Sprite2D).global_position + r.position, r.size)
			if absf(g.end.y - floor_y) <= 12.0:
				out.append(Vector2(g.position.x, g.end.x))
	for m: StringName in [&"SackSpot", &"PostSpot"]:
		var v: Vector2 = _marker_v(m, Vector2.INF)
		if v != Vector2.INF:
			out.append(Vector2(v.x - (40.0 if m == &"SackSpot" else 10.0), v.x + (40.0 if m == &"SackSpot" else 10.0)))
	for b: Node2D in [hero, seren]:
		if b != null:
			out.append(Vector2(b.global_position.x - 20.0, b.global_position.x + 20.0))
	return out


## Where the three selves stand: on his walk line, inside the screen, none on a prop; first behind him (away from Seren), else past her.
func r57_place_selves() -> void:
	if pick_view == null or hero == null:
		return
	var spans: Array[Vector2] = r57_prop_spans()
	var left: float = -get_viewport().get_canvas_transform().origin.x
	var lo: float = maxf(left + R57_SELF_HALF, pick_view.min_x)
	var hi: float = minf(left + 640.0 - R57_SELF_HALF, pick_view.max_x)
	var back: float = -1.0 if seren == null or seren.global_position.x >= hero.global_position.x else 1.0
	for side: float in [back, -back]:
		var from: float = hero.global_position.x if side == back or seren == null else seren.global_position.x
		var got: Array[float] = []
		var x: float = from + side * ClassPickView.BEHIND_PX
		while got.size() < 3 and x >= lo and x <= hi:
			var clear: bool = true
			for sp: Vector2 in spans:
				if x + R57_SELF_HALF + R57_PROP_PAD > sp.x and x - R57_SELF_HALF - R57_PROP_PAD < sp.y:
					clear = false
					break
			if clear and (got.is_empty() or absf(x - got.back()) >= ClassPickView.MIN_SPACING):
				got.append(roundf(x))
				x += side * ClassPickView.SPACING
			else:
				x += side * 2.0
		if got.size() == 3:
			got.sort()
			pick_view.centres = got
			pick_view.queue_redraw()
			return
	# no clear ground for three on screen: Run 27's own places stand (the selves may stand over a prop)


## The spar's pick is the story's own pick while the fall is gone (awake, the weapon in his kit, Loadout); OFF: Run 27's choose exactly.
func choose(key: StringName) -> void:
	# R63W begin: C3 (SKILLS > R63 THREE WEAPONS, lane K's R63Weapons): the pick does not end on the first self: he takes each of the three (1 / 2 / 3
	# or a click on a self); each taken self goes into his hand and leaves the row; the stage goes on as today once all three are his
	if R63Weapons.on() and picked == &"":
		if not R63Weapons.taken(key):
			R63Weapons.take(key)  # the first take is the story's pick (lane K)
			R60Sfx.play(StringName("class_pick_%s" % String(key)))
			_r63_last_take_f = stage_f
			if pick_view != null:
				pick_view.r63_taken.append(key)
				pick_view.r63_next_cursor()
		if not R63Weapons.all_taken():
			return
		key = R63Weapons.taken_keys[0] if not R63Weapons.taken_keys.is_empty() else key  # the stage closes on his first weapon, as a single pick did
	# R63W end
	var was: StringName = picked
	super(key)
	if R57Scope.no_fall() and was == &"" and picked != &"":
		Story.pick(picked)


# R57S end
# ------------------------------------------------------------------ the walkthrough's seam: the lessons the way a player does them
var _bot_jump_f: int = 0  ## ticks the bot still holds Jump (a tap is a short hop: the stile needs a held jump)


func _bot_jump() -> void:
	if _bot_jump_f <= 0 and hero.is_on_floor():
		_bot_jump_f = 14


func bot_tick(_bot: Node = null) -> void:
	# R56T begin
	var y56: Node = get_node_or_null(^"R56Yard")
	if y56 != null:
		y56.call(&"bot_tick")  # Run 56 T: the lesson screens' own bot (game/world/r56/r56_yard.gd)
		return
	if R56Lessons.novice and R56Novice.hold(self):
		return  # Run 56 T: the novice walk on today's yard (the baseline row of ANSWERS 7b): it waits for each cap
	# R56T end
	_bot_hold(&"attack_a", false)
	if _bot_jump_f > 0:
		_bot_jump_f -= 1
	_bot_hold(&"jump", _bot_jump_f > 0)
	if course and _bot_course():
		return
	if hero == null or tstage != &"try" or step < 0 or step >= _steps.size():
		_bot_hold(&"move_left", false)
		_bot_hold(&"move_right", false)
		return
	var hx: float = hero.global_position.x
	var target: float = hx
	match _steps[step]:
		"move":
			target = _stile.x - 20.0
		"jump":
			target = _step_spot.x
			if hero.is_on_floor() and hx > _stile.x - 60.0 and hx < _step_spot.x - 10.0 and tf % 20 == 0:
				_bot_jump()
		"combo":
			target = _post_x - 24.0
			if absf(hx - target) <= 6.0 and tf % 16 == 0:
				_bot_hold(&"attack_a", true)
		"air_attack":
			target = _sack.x
			if absf(hx - target) <= 10.0:
				if hero.is_on_floor() and tf % 30 == 0:
					_bot_jump()
				elif not hero.is_on_floor() and hero.velocity.y > -60.0 and tf % 4 == 0:
					_bot_hold(&"attack_a", true)
		"spar":
			target = seren.global_position.x - 30.0
			if absf(seren.global_position.x - hx) <= 40.0 and tf % 14 == 0:
				_bot_hold(&"attack_a", true)
	var dx: float = target - hx
	if hero.facing != (1 if _post_x >= hx else -1) and _steps[step] == "combo" and absf(dx) <= 6.0:
		_bot_hold(&"move_right", true)  # one tick to face the post
		_bot_hold(&"move_left", false)
		return
	_bot_hold(&"move_right", dx > 4.0)
	_bot_hold(&"move_left", dx < -4.0)
	if absf(dx) > 4.0 and hero.is_on_floor() and hero.is_on_wall():
		_bot_jump()  # the stile or the hay in his way: over it, as a player does


# R61O begin
## NEXT 3 (STORY > R61 YARD ON): the waking's beat (the hush, the ignite, the release: ~3 s) skips on the talk key (or Esc) HELD 0.6 s, the
## scenes' own hold (SkipHold: its mark shows "HOLD" bottom right while the beat may be skipped); a key held from before never counts. A
## skipped beat lands in its last state (every mark, then the pick opens) exactly as Beats' own skip does. Story.log "r61o_beat_skipped".
var _r61_hold: int = 0
var _r61_armed: bool = false


func _r61_skip_beat_tick() -> void:
	if stage != &"awaken" or stage_f < 10:
		return
	SkipHold.offer()
	var down: bool = SkipHold.keys_down()
	_r61_armed = _r61_armed or not down
	_r61_hold = SkipHold.advance(_r61_hold, down and _r61_armed)
	if not SkipHold.done(_r61_hold):
		return
	_r61_hold = 0
	Story.log.append("r61o_beat_skipped")
	if _beat_live:
		Beats.skip()  # the beat lands (_on_beat_finished: every mark, then the pick)
	if stage == &"awaken":
		for m: Array in AWAKEN_MARKS:
			_mark(m[1] as StringName)
		_open_pick()
# R61O end
