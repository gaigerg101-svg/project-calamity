extends GdUnitTestSuite
## Run 51 lane Q: the per-tick audit's rules (docs/goal51/AUDIT.md), in the gate from now on. In the real den (rooms/snow/boss49/arena49.tscn) with the
## R50 rows ON (as shipped) and F2 SNOW BOSS > R51 FIXES ON, every move of his table is forced and run tick by tick (his own _tick, no frames awaited):
##   1. THE FLOOR: no drawn pixel of the leopard under the footing he stands on (in the air: the den floor), in any state; and HIS HURTBOX ON HIS
##      DRAWING (its centre inside the drawn box, 8 px of slack: the hero hits what he sees);
##   2. THE MARKS: every tell that draws a crimson mark draws it (some of it) inside the hero's view (640 x 360 on the hero) on at least 3 of 4 of its
##      marked ticks (the view's own edge mark counts: it is drawn when he tells from outside);
##   3. THE LIMITS: no brain state runs longer than its own limit (position: position_max_f + the capped bound's landing; tell: the move's own tell (+ the
##      dive's capped climb, by design) + its lock; strike / recover: 240 / 120 ticks), and no drawing is held over 12 ticks while he moves (position, strike) or > 40 anywhere in a move.
## A fault the audit found whose owner has not fixed it yet is listed in KNOWN with its owner: remove the line when it is fixed (the test then holds it).

const SCENE: String = "res://rooms/snow/boss49/arena49.tscn"
const HOLD_MOVING: int = 12
const HOLD_ANY: int = 40
const STRIKE_MAX: int = 240
const RECOVER_MAX: int = 120
## KNOWN lines fixed behind R51 TRANSITIONS: skipped only while that row is OFF (once it ships ON, the test holds them)
const KNOWN_UNTIL_TRANSITIONS: Array[String] = ["hold_moving|wall_swipe", "hold_any|ice_lances", "hold_moving|ice_lances"]
## rule|move -> owner and why (docs/goal51/AUDIT.md)
const KNOWN: Dictionary = {
	"hold_any|chain_dive": "R (AUDIT 2): Run 45's leap:4 held 58 ticks on the climb, leap_red:9 28 ticks in the dive (R's rig flight clip, held back)",
	"hold_moving|chain_dive": "R (AUDIT 2)",
	"hold_any|ice_lances": "R (AUDIT 7): roar:50 held 31 ticks in the strike (loop_frame on the roar's peak, R's head 2)",
	"hold_moving|ice_lances": "R (AUDIT 7)",
	"marks|tumble_roll": "T (AUDIT 11): the roll's end streak is off the view on every marked tick (weight 0 in the den: never picked)",
	"hold_moving|wall_swipe": "R (AUDIT 17b): the slide draws rake1 at a fixed slide_k (0.6): rake1:35 held 18 ticks while he skids along the floor (R head 2's slide loop, with R51 TRANSITIONS ON)",
}

var _room: Arena46 = null
var _bridge_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing
	Bridge.playing = false
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(F2Tunables.R49_DEN, true)
	F2Tunables.set_value(F2Tunables.R49_RIG_ANIM, true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R50_NEW_ATTACKS, true)
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Arena46.fresh_visit()
	Arena46.log.clear()
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	R51QFixes.clear_cache()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	HeroHud.enabled = true
	GameState.reset()
	Arena46.fresh_visit()
	Bridge.playing = _bridge_was
	RimefangR46._den_active = false
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	R51QFixes.clear_cache()
	F2Tunables.end_test()


func _open() -> RimefangR46:
	_room = (load(SCENE) as PackedScene).instantiate() as Arena46
	_room.name = "Arena49R51Q"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	for _i: int in 4:
		await get_tree().physics_frame
	var b: RimefangR46 = _room.get(&"boss") as RimefangR46
	return b


## Puts him standing on his spawn in PLAN, the hero 420 px away on the main floor.
func _reset(b: RimefangR46) -> void:
	b._clear_hazards()
	b.end_move()
	b.cur = {}
	b.mv.clear()
	b.settle_on(b.geo.spawn)
	if b.state != &"fight":
		b._brain_start()
	b.fsm.change_state(&"plan")
	_room.hero.global_position = b.geo.spawn + Vector2(-420.0, 0.0)
	_room.hero.velocity = Vector2.ZERO


func _view() -> Rect2:
	return Rect2(_room.hero.global_position + Vector2(-320.0, -204.0), Vector2(640.0, 360.0))


## Runs one forced move to its end (PLAN again) or `n` ticks; returns the faults found: [rule, detail].
func _run(b: RimefangR46, id: StringName, n: int) -> Array:
	var faults: Array = []
	_reset(b)
	b.begin_move(id)
	b.fsm.change_state(&"position")
	var st_run: int = 0
	var st_prev: String = ""
	var dr_run: int = 0
	var dr_prev: String = ""
	var marked: int = 0
	var marked_in: int = 0
	var pmax: int = int(RimefangR46.r46_data().get("position_max_f", 60))
	for t: int in n:
		b.tick += 1
		b._tick()
		var bs: String = String(b.brain_state())
		if bs == "plan" and t > 2:
			break
		# 1. the floor
		var ref: float = R51QFixes.floor_ref(b)
		var low: float = R51QFixes.drawn_bottom(b.body)
		if not is_nan(ref) and not is_nan(low) and low > ref + 1.0:
			faults.append(["floor", "%s t%d %s:%d lowest row %.0f under %.0f" % [bs, t, b._cur_clip, b._cur_frame, low, ref]])
		# 1b. his hurtbox on his drawing (the hero hits what he sees): its centre inside the drawn box (8 px of slack)
		var dbox: Rect2 = _drawn_box(b.body)
		if dbox.has_area() and b.hurtbox != null and b.hurtbox.enabled:
			var hc: Vector2 = b.global_position + b.hurtbox.rect.get_center()
			# (the body is placed at the end of _tick: global_position is this tick's)
			var hrect: Rect2 = Rect2(b.global_position + b.hurtbox.rect.position, b.hurtbox.rect.size)
			if not is_nan(ref) and hrect.end.y > ref + 1.0:
				faults.append(["hurt", "%s t%d %s:%d hurtbox %s under the floor %.0f" % [bs, t, b._cur_clip, b._cur_frame, str(hrect), ref]])
			if not dbox.grow(8.0).has_point(hc):
				faults.append(["hurt", "%s t%d %s:%d hurtbox centre %s off the drawing %s" % [bs, t, b._cur_clip, b._cur_frame, str(hc.round()), str(dbox)]])
		# 2. the marks of a tell
		if bs == "tell" and (b._rects.size() + b._patches.size() + b._lines.size()) > 0:
			marked += 1
			if _marks_in_view(b):
				marked_in += 1
		# 3. the limits: the state's run, the drawing's hold
		st_run = st_run + 1 if bs == st_prev else 1
		st_prev = bs
		# T (AUDIT 18, by design): the dive's tell is its hang (tell_f) + the capped climb before it (climb_f, set when the tell begins)
		var tell_f: int = int(b.cur.get("tell_f", 60)) + int(b.cur.get("climb_f", 0))
		var lim: int = {"position": pmax + 70, "tell": tell_f + 24, "strike": STRIKE_MAX, "recover": RECOVER_MAX}.get(bs, 100000) as int
		if st_run == lim + 1:
			faults.append(["state", "%s ran past its limit %d" % [bs, lim]])
		var dr: String = "%s:%d:%s" % [b._cur_clip, b._cur_frame, str(b.body.region_rect)]
		dr_run = dr_run + 1 if dr == dr_prev else 1
		dr_prev = dr
		if dr_run == HOLD_MOVING + 1 and bs in ["position", "strike"]:
			faults.append(["hold_moving", "%s held %s > %d ticks in %s" % [String(id), dr, HOLD_MOVING, bs]])
		if dr_run == HOLD_ANY + 1:
			faults.append(["hold_any", "%s held %s > %d ticks in %s" % [String(id), dr, HOLD_ANY, bs]])
	if marked > 0 and marked_in * 4 < marked * 3:
		faults.append(["marks", "%s: %d of %d marked tell ticks had a mark in the hero's view" % [String(id), marked_in, marked]])
	return faults


var _boxes: Dictionary = {}  ## "<rid>|<region>|<flip>" -> Rect2i: the drawn box inside the region (test-only reads)


## The drawn (opaque) box of the body's drawing in world px; Rect2() when nothing is drawn.
func _drawn_box(spr: Sprite2D) -> Rect2:
	if spr == null or spr.texture == null or not spr.is_visible_in_tree():
		return Rect2()
	var reg: Rect2i = Rect2i(spr.region_rect) if spr.region_enabled else Rect2i(Vector2i.ZERO, Vector2i(spr.texture.get_size()))
	var key: String = "%d|%s|%s" % [spr.texture.get_rid().get_id(), str(reg), str(spr.flip_h)]
	if not _boxes.has(key):
		var img: Image = spr.texture.get_image()
		var used: Rect2i = img.get_region(reg).get_used_rect() if img != null else Rect2i()
		if spr.flip_h and used.size.x > 0:
			used.position.x = reg.size.x - used.position.x - used.size.x
		_boxes[key] = used
	var u: Rect2i = _boxes[key] as Rect2i
	if u.size.x <= 0:
		return Rect2()
	var tl: Vector2 = spr.global_position + spr.offset - (Vector2(reg.size) * 0.5 if spr.centered else Vector2.ZERO)
	return Rect2(tl + Vector2(u.position), Vector2(u.size))


func _marks_in_view(b: RimefangR46) -> bool:
	var v: Rect2 = _view().grow(2.0)
	for d: Dictionary in b._rects:
		if v.intersects(d.get("r", Rect2()) as Rect2):
			return true
	for d: Dictionary in b._patches:
		if v.intersects(d.get("r", Rect2()) as Rect2):
			return true
	for d: Dictionary in b._lines:
		var a: Vector2 = d.get("a", Vector2.ZERO) as Vector2
		var c: Vector2 = d.get("b", Vector2.ZERO) as Vector2
		if v.intersects(Rect2(a, Vector2.ZERO).expand(c).grow(1.0)):
			return true
	return false


func test_every_move_keeps_the_floor_the_marks_and_the_limits() -> void:
	var b: RimefangR46 = await _open()
	assert_object(b).override_failure_message("no boss in the den").is_not_null()
	var report: Array[String] = []
	var ids: Array = (b.sel.moves as Dictionary).keys()
	ids.sort()
	assert_int(ids.size()).is_greater(8)
	for k: Variant in ids:
		var id: StringName = StringName(String(k))
		for f: Variant in _run(b, id, 600):
			var rule: String = String((f as Array)[0])
			var kk: String = rule + "|" + String(id)
			if KNOWN.has(kk) and not (KNOWN_UNTIL_TRANSITIONS.has(kk) and F2Tunables.get_b(F2Tunables.R51_TRANSITIONS, F2Tunables.R51_TRANSITIONS_DEFAULT)):
				continue
			report.append("%s %s: %s" % [rule, String(id), String((f as Array)[1])])
	assert_int(report.size()).override_failure_message("rule faults:\n" + "\n".join(report.slice(0, 20))).is_equal(0)


## The states his moves never reach (the stagger, a phase break, the plea, the kill), each begun with him standing in PLAN, run tick by tick:
## the floor rule every tick; no drawing held > HOLD_ANY ticks while he is still alive (the dead corpse's last drawing dissolves: it may hold);
## the stagger never past its own open_f, the break never past ~7 s.
func _run_state(b: RimefangR46, st: String, n: int) -> Array:
	var faults: Array = []
	_reset(b)
	match st:
		"stagger":
			b.fsm.change_state(&"open")
		"break":
			var ph: Array = RimefangR46.r46_data().get("phases", []) as Array
			var from: float = float((ph[b.phase] as Dictionary).get("from", 0.5)) if b.phase < ph.size() else 0.5
			b.health.hp = clampi(int(float(b.health.max_hp) * from) - 1, 1, b.health.max_hp)
			b.fsm.change_state(&"break")
		"plea", "kill":
			b.health.hp = maxi(1, int(b.data().get("plea_hp", 1)))
			b._end_brain()
			b._begin_plea()
	var dr_run: int = 0
	var dr_prev: String = ""
	var st_run: int = 0
	var open_f: int = int((RimefangR46.r46_data()["ride"] as Dictionary).get("open_f", 90))
	for t: int in n:
		if st == "kill" and t == 90 and b.state == &"plea":
			b._begin_kill()
		b.tick += 1
		b._tick()
		var bs: String = String(b.brain_state())
		var ref: float = R51QFixes.floor_ref(b)
		var low: float = R51QFixes.drawn_bottom(b.body)
		if not is_nan(ref) and not is_nan(low) and low > ref + 1.0:
			faults.append(["floor", "%s %s t%d %s:%d lowest row %.0f under %.0f" % [st, bs, t, b._cur_clip, b._cur_frame, low, ref]])
		var dr: String = "%s:%d:%s" % [b._cur_clip, b._cur_frame, str(b.body.region_rect)]
		dr_run = dr_run + 1 if dr == dr_prev else 1
		dr_prev = dr
		if dr_run == HOLD_ANY + 1 and not (b.state in [&"kill", &"done"]):
			faults.append(["hold_any", "%s held %s > %d ticks in %s" % [st, dr, HOLD_ANY, bs]])
		st_run = st_run + 1 if bs == st or (st == "stagger" and bs == "open") or (st == "break" and bs == "break") else 0
		if st == "stagger" and bs == "open" and st_run == open_f + 3:
			faults.append(["state", "the stagger ran past open_f %d" % open_f])
		if st == "break" and bs == "break" and st_run == 421:
			faults.append(["state", "the break ran past 420 ticks"])
		if st in ["stagger", "break"] and bs == "plan" and t > 5:
			break
	return faults


func test_every_state_keeps_the_floor_and_the_limits() -> void:
	var b: RimefangR46 = await _open()
	var report: Array[String] = []
	for st: String in ["stagger", "break", "plea", "kill"]:
		for f: Variant in _run_state(b, st, 480):
			var rule: String = String((f as Array)[0])
			if KNOWN.has(rule + "|" + st):
				continue
			report.append("%s %s: %s" % [rule, st, String((f as Array)[1])])
		if st == "break":
			b.phase = 1  # (the break moved him on a phase: the next state starts from P1 again)
	assert_int(report.size()).override_failure_message("state rule faults:
" + "
".join(report.slice(0, 20))).is_equal(0)


## The wall swipe in the real den with the hero by the west wall (the only way it plays): from 300 px off, from x 640 with the stale spot Run 50 kept
## (clamped onto the footing he stood on when POSITION began: it "arrived" there and clung 496 px away in one tick, AUDIT 17), and from the den's far end
## (it gives up at once): no tick moves him more than a bound's cap.
func test_the_wall_swipe_in_the_den_never_teleports() -> void:
	var b: RimefangR46 = await _open()
	var report: Array[String] = []
	for start_x: float in [420.0, 640.0, 1100.0]:
		_reset(b)
		b.settle_on(Vector2(start_x, b.geo.spawn.y))
		_room.hero.global_position = Vector2(120.0, b.geo.spawn.y)
		var cam: Camera2D = _room.get(&"cam") as Camera2D
		if cam != null:
			cam.global_position = Vector2(320.0, b.geo.spawn.y - 140.0)  # the hero's view (the swipe needs its wall on his screen)
		b.begin_move(&"wall_swipe")
		b.fsm.change_state(&"position")
		if start_x == 640.0:
			b.cur["spot_x"] = 640.0  # the audit's case: a spot clamped onto the footing he stood on when POSITION began (mid-bound): Run 50 "arrived" here
		var prev: Vector2 = b._pos
		var clung: bool = false
		for t: int in 400:
			b.tick += 1
			b._tick()
			_room.hero.global_position = Vector2(120.0, b.geo.spawn.y)
			var dx: float = absf(b._pos.x - prev.x)
			if dx > 48.0:
				report.append("from x %.0f: t%d he moved %.0f px in one tick (%s)" % [start_x, t, dx, String(b.brain_state())])
			prev = b._pos
			clung = clung or b.on_wall
			if String(b.brain_state()) == "plan" and t > 2:
				break
		if start_x > 1000.0 and clung:
			report.append("from x %.0f: he clung to a wall ~1000 px away" % start_x)
	assert_int(report.size()).override_failure_message("
".join(report)).is_equal(0)


func test_off_the_dive_still_sinks_under_the_floor() -> void:
	# the rule test can see the fault: OFF (Run 50) the dive's drawing goes under the floor
	F2Tunables.set_value(F2Tunables.R51_FIXES, false)
	var b: RimefangR46 = await _open()
	var floor_faults: int = 0
	for f: Variant in _run(b, &"chain_dive", 600):
		if String((f as Array)[0]) == "floor":
			floor_faults += 1
	assert_int(floor_faults).override_failure_message("OFF should show Run 50's dive under the floor").is_greater(0)
