class_name SnowBot
extends Node
## Run 37 W: the bot that walks a Snow piece through the input seam (Input.action_press, hero.grapple.aim_point): the length proof's player.
##   person  a careful player: stops a beat at each new beat to look, fights what stands in his way, waits out a gust in the lee when one is near
##   human   (Run 41 P0 4, the length measure) person + a first-time player's pace: looks 1.5 s at every new SCREEN in x OR y (640x360 cells, so a climb counts),
##           waits a breath (0.7 s) before every first-seen jump or hook, and after a fall or a miss pays the walk back to where he last stood (run speed)
##           plus 1 s to read it again; an assist costs 10 s (a person would try until it works). The time is counted as standing still, never skipped.
##   dash    runs everything: never stops, never fights unless an enemy blocks the way, dashes and double jumps at once (the floor under a fast run)
## It knows what a player sees (the floor ahead, a wall ahead, a ring on screen), never the data's route. Pits: it climbs the plank stairs out.
## A coverage bot (docs/goal22 lesson 3): when it cannot out-play something it logs an ASSIST instead of cheating. `report()` is the table row.

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"grapple"]
const MASK_FLOOR: int = Actor.L_WORLD | Actor.L_ONEWAY

var room: SnowRoom = null
var style: StringName = &"person"
var done: bool = false
var falls: int = 0
var hooks: int = 0
var assists: int = 0
var beat_ticks: Dictionary[String, int] = {}  ## sub-area -> ticks spent in it
var first_tick: Dictionary[String, int] = {}  ## sub-area -> the tick he first stood in it
var last_tick: Dictionary[String, int] = {}

var route: Array = []  ## the layout's own route (rd["route"]): [{op: walk|jump|hook|drop|wait ...}]
var ri: int = 0
var teleports: int = 0  ## assists: the bot could not do a step and was put on its target (counted, never hidden)
var allow_teleport: bool = true
var waiting: bool = false  ## true while he stands on purpose (a gust window, a look, the shrine): the walkthrough's stuck check lets it be
var _fight_f: int = 0
var gust_wait_ticks: int = 0  ## ticks he stood waiting for a clear window before a crossing
var fail_log: Array[String] = []  ## every failed try and every assist: step, op, where he was
var step_ticks: Array[int] = []  ## ticks each finished step took (the length table's detail)
var _op_f: int = 0
var _phase: int = 0
var _tries: int = 0
var _air_f: int = 0
var _used_dj: bool = false
var _used_dash: bool = false
var _was_air: bool = false
var _chain_i: int = 0
var _fails_at: Dictionary = {}
var _still_f: int = 0
var _still_at: Vector2 = Vector2.ZERO
var _trace: String = ""
var _shaft_side: int = 0
var _shaft_tick: int = 0
var _last_ok: Vector2 = Vector2.ZERO
var _keys: Dictionary[StringName, bool] = {}
var _t: int = 0
var _jump_f: int = 0
var _dash_f: int = 0
var _look_f: int = 0
var _beat_seen: String = ""
var _hook_f: int = 0
var _hook_ring: Node2D = null
var _pit_i: int = -1
var _stuck_f: int = 0
var _last_x: float = 0.0
var human_wait_ticks: int = 0  ## Run 41: ticks the human style stood to look, breathe or walk back (in the total, reported apart)
var _hw: int = 0  ## human style: ticks still to stand
var _hw_pending: int = 0  ## human style: a wait owed while airborne, paid on the next floor
var _screens: Dictionary[Vector2i, bool] = {}
var _gaps_seen: Dictionary[int, bool] = {}


func _ready() -> void:
	for a: StringName in ACTIONS:  # Run 45 lead: Input is global; a key the last scene's bot left held (the arena's to-and-fro walk) must not ride into this room (left + right = a frozen Rib Gate)
		Input.action_release(a)
	if room != null:
		route = room.rd.get("route", []) as Array
		_last_ok = room.hero.global_position if room.hero != null else Vector2.ZERO
		if room.hero != null:  # started part-way (JUMP TO): the first step that is still ahead of him
			var hx: float = room.hero.global_position.x
			var hy: float = room.hero.global_position.y
			var vertical: bool = room.rd.has("stages")
			for i: int in route.size():
				var rs: Dictionary = route[i] as Dictionary
				if float(rs.get("x", 1.0e9)) >= hx - 30.0 and (not vertical or float(rs.get("ty", rs.get("ytop", -1.0e9))) <= hy + 10.0):
					ri = i
					break


func _exit_tree() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if room != null and room.hero != null:
		room.hero.grapple.aim_point = null


func report() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for s: String in beat_ticks.keys():
		parts.append("%s=%.0fs" % [s, float(beat_ticks[s]) / 60.0])
	return "style=%s total=%.0fs falls=%d hooks=%d assists=%d teleports=%d gust_wait=%.0fs human_wait=%.0fs route=%d/%d %s" % [style, float(_t) / 60.0, falls, hooks, assists, teleports, float(gust_wait_ticks) / 60.0, float(human_wait_ticks) / 60.0, ri, route.size(), " ".join(parts)]


## Run 41 human style: owe `ticks` of standing (paid on the floor).
func _owe(ticks: int) -> void:
	if style == &"human":
		_hw_pending += ticks


## Run 41 human style: a teleport back after a fall/miss = the walk a person makes back (run speed 210 px/s) + 1 s to read the step again.
func _walk_back(from: Vector2, to: Vector2) -> void:
	_owe(60 + int(from.distance_to(to) / 210.0 * 60.0))


## Run 41 human style: true while he stands (a new screen, a first-seen gap, a walk back owed).
func _human_tick(h: Hero, p: Vector2) -> bool:
	if style != &"human" or not h.is_on_floor():
		return false
	var cell: Vector2i = Vector2i(floori(p.x / 640.0), floori(p.y / 360.0))
	if not _screens.has(cell):
		_screens[cell] = true
		_hw_pending += 90
	if ri < route.size() and not _gaps_seen.has(ri):
		var op: String = String((route[ri] as Dictionary).get("op", ""))
		if op == "jump" or op == "hook":
			_gaps_seen[ri] = true
			_hw_pending += 40
	if _hw <= 0 and _hw_pending > 0:
		_hw = _hw_pending
		_hw_pending = 0
	if _hw <= 0:
		return false
	_hw -= 1
	human_wait_ticks += 1
	waiting = true
	for a: StringName in ACTIONS:
		_hold(a, false)
	return true


func _hold(a: StringName, on: bool) -> void:
	if on and not _keys.has(a):
		Input.action_press(a)
		_keys[a] = true
	elif not on and _keys.has(a):
		Input.action_release(a)
		_keys.erase(a)


func _ray(from: Vector2, to: Vector2, mask: int) -> Dictionary:
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, to, mask)
	return room.get_world_2d().direct_space_state.intersect_ray(q)


## The y of the first floor under (x, from_y) within `depth` px, INF when none.
func _floor_y(x: float, from_y: float, depth: float) -> float:
	var r: Dictionary = _ray(Vector2(x, from_y), Vector2(x, from_y + depth), MASK_FLOOR)
	return float((r["position"] as Vector2).y) if not r.is_empty() else INF


func _physics_process(_d: float) -> void:
	if room == null or room.hero == null or done:
		return
	var h: Hero = room.hero
	_t += 1
	waiting = false
	var p: Vector2 = h.global_position
	var sub: String = room.sub
	if sub != "":
		beat_ticks[sub] = int(beat_ticks.get(sub, 0)) + 1
		if not first_tick.has(sub):
			first_tick[sub] = _t
		last_tick[sub] = _t
	if room.left:  # the piece handed the route on (SnowRoom.exit_reached)
		done = true
		for a: StringName in ACTIONS:
			_hold(a, false)
		return
	if h.state == &"hurt" or h.state == &"stagger" or h.death_hold:
		for a: StringName in ACTIONS:
			_hold(a, false)
		return
	if _human_tick(h, p):
		return
	if _jump_f > 0:
		_jump_f -= 1
		if _jump_f == 0:
			_hold(&"jump", false)
	if _dash_f > 0:
		_dash_f -= 1
		if _dash_f == 0:
			_hold(&"dash", false)
	if route.is_empty():
		if _look_f > 0:  # a careful player stops to look at a new beat
			_look_f -= 1
			_hold(&"move_right", false)
			return
		if style == &"person" or style == &"human":
			var b: String = _beat_id(p.x)
			if b != _beat_seen:
				_beat_seen = b
				_look_f = 50
	if not route.is_empty():
		if _tick_route(h, p):
			_watchdog(h, p)
			return
		if ri >= route.size():
			done = true
			return
	if _tick_grapple(h, p):
		return
	if _tick_pit(h, p):
		return
	# a gust: the person steps back into the lee and waits for it to pass
	if (style == &"person" or style == &"human") and room.gust >= SnowRoom.WHITEOUT_AT and _lee_wait(h, p):
		return
	_run(h, p)


func _beat_id(x: float) -> String:
	for bv: Variant in (room.rd.get("beats", []) as Array):
		var b: Dictionary = bv as Dictionary
		if x >= float(b.get("x0", 0.0)) and x < float(b.get("x1", 0.0)):
			return String(b.get("id", ""))
	return ""


## In a gust, walk to the nearest lee within 160 px behind (left of) him and wait there; true while doing so.
func _lee_wait(h: Hero, p: Vector2) -> bool:
	if room._sheltered():
		_hold(&"move_right", false)
		_hold(&"move_left", false)
		return true
	var best: float = INF
	for sv: Variant in (room.rd.get("shelters", []) as Array):
		var s: Array = sv as Array
		var cx: float = float(s[0]) + float(s[2]) * 0.5
		if absf(cx - p.x) < absf(best - p.x) and absf(cx - p.x) <= 260.0 and absf(float(s[1]) - p.y) <= 120.0:
			if _ray(p + Vector2(0.0, -16.0), Vector2(cx, p.y - 16.0), Actor.L_WORLD).is_empty():  # a cairn between him and the lee: not a way in
				best = cx
	if best == INF:
		return false
	_hold(&"move_right", best > p.x + 4.0)
	_hold(&"move_left", best < p.x - 4.0)
	return true


func _run(h: Hero, p: Vector2) -> void:
	for a: StringName in [&"move_left", &"attack_a"]:
		_hold(a, false)
	_hold(&"move_right", true)
	if not h.is_on_floor():
		# in the air: a second jump when the target is higher than we are going, the dash for width
		if style == &"dash" and _dash_f == 0 and h.air_dashes_left > 0 and h.velocity.y > -60.0 and _jump_f == 0:
			_hold(&"dash", true)
			_dash_f = 3
		return
	# an enemy in the way
	var foe: Node2D = _foe_ahead(p)
	if foe != null:
		if style == &"person" or style == &"human" or absf(foe.global_position.x - p.x) < 40.0:
			_hold(&"move_right", style == &"dash")
			_hold(&"attack_a", (_t % 14) < 7)
			waiting = true  # a fight is progress for the walkthrough's stuck check
			_fight_f += 1
			return
	_unstick_check(h, p)
	# a wall ahead
	var hit_h: float = _wall_height(p)
	if hit_h > 0.0:
		_hold(&"jump", true)
		_jump_f = 22
		if hit_h > 70.0:
			_jump_f = 40
		return
	# a gap ahead (with a route the layout's own jump and hook steps do this)
	if route.is_empty() and _floor_y(p.x + 12.0, p.y - 12.0, 46.0) == INF:
		var w: float = _gap_width(p)
		if w > 230.0 or w < 0.0:
			if _try_hook(h, p):
				return
		_hold(&"jump", true)
		_jump_f = 30
		if w > 120.0 and _dash_f == 0:
			_hold(&"dash", true)
			_dash_f = 3


## The height of a solid block just ahead (0 = clear): scans a ray at heights from the knee to 190 px.
func _wall_height(p: Vector2) -> float:
	var any: bool = not _ray(Vector2(p.x, p.y - 16.0), Vector2(p.x + 26.0, p.y - 16.0), Actor.L_WORLD).is_empty()
	if not any:
		return 0.0
	var hgt: float = 16.0
	while hgt < 200.0:
		hgt += 12.0
		if _ray(Vector2(p.x, p.y - hgt), Vector2(p.x + 26.0, p.y - hgt), Actor.L_WORLD).is_empty():
			return hgt
	return 200.0


## How far the next floor is across a gap (px, from the lip), -1 when no floor within 320 px.
func _gap_width(p: Vector2) -> float:
	var off: float = 24.0
	while off <= 320.0:
		var fy: float = _floor_y(p.x + off, p.y - 150.0, 230.0)
		if fy != INF and fy <= p.y + 60.0 and fy >= p.y - 140.0:
			return off
		off += 8.0
	return -1.0


## A ring in front and above within the hook's range: aim, throw, and on the pull's arrival release toward the far side.
func _try_hook(h: Hero, p: Vector2) -> bool:
	if not Kit.has(&"grapple") or _hook_f > 0:
		return false
	var best: Node2D = null
	for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
		var r: Node2D = n as Node2D
		if r == null or not r.visible:
			continue
		var d: Vector2 = r.global_position - (p + Vector2(0.0, -30.0))
		if d.x > 20.0 and d.length() <= 280.0 and (best == null or r.global_position.x > best.global_position.x - 40.0 and d.length() < (best.global_position - p).length()):
			best = r
	if best == null:
		return false
	_hook_ring = best
	_hook_f = 90
	h.grapple.aim_point = best.global_position
	_hold(&"grapple", true)
	hooks += 1
	return true


func _tick_grapple(h: Hero, p: Vector2) -> bool:
	if _hook_f > 0:
		_hook_f -= 1
		if _hook_f == 80:
			_hold(&"grapple", false)
	if h.state == &"grapple" or h.grapple.phase != Grapple.PHASE_NONE:
		_hold(&"move_right", true)
		if h.grapple.phase == Grapple.PHASE_HOLD:
			h.grapple.aim_point = null
			_hold(&"jump", true)
			_jump_f = 10
			_hook_f = 0
		return true
	if _hook_f > 0 and h.is_on_floor():
		_hook_f = 0
		h.grapple.aim_point = null
	return false


## Fallen into a pit (the data's [x0, x1, floor, lip]): climb the plank stairs on its wall, plank by plank, to the lip.
func _tick_pit(h: Hero, p: Vector2) -> bool:
	var pits: Array = room.rd.get("pits", []) as Array
	var inside: int = -1
	for i: int in pits.size():
		var pt: Array = pits[i] as Array
		var lip: float = float(pt[3]) if pt.size() > 3 else p.y - 999.0
		if p.x > float(pt[0]) - 6.0 and p.x < float(pt[1]) + 6.0 and p.y > lip + 70.0 and h.is_on_floor():
			inside = i
			break
	if inside < 0:
		_pit_i = -1
		return false
	if _pit_i != inside:
		_pit_i = inside
		falls += 1
	var best: Array = []
	for pv: Variant in (room.rd.get("plats", []) as Array):
		var pl: Array = pv as Array
		var px: float = float(pl[0])
		var py: float = float(pl[1])
		if px >= float((pits[inside] as Array)[0]) - 8.0 and px <= float((pits[inside] as Array)[1]) and py < p.y - 10.0 and py > p.y - 150.0:
			if best.is_empty() or py > float(best[1]):
				best = pl
	if best.is_empty():
		assists += 1  # no way out the bot can see: counted, and the probe's god mode lets him be put back
		return false
	var tx: float = float(best[0]) + float(best[2]) * 0.5
	var dx: float = tx - p.x
	_hold(&"move_right", dx > 6.0)
	_hold(&"move_left", dx < -6.0)
	if absf(dx) < 40.0 and h.is_on_floor():
		_hold(&"jump", true)
		_jump_f = 36
	elif not h.is_on_floor() and h.air_jumps_left > 0 and h.velocity.y > -30.0 and p.y > float(best[1]) + 10.0:
		if _keys.has(&"jump"):
			_hold(&"jump", false)  # released this tick, pressed again the next: a second jump
			_jump_f = 0
		else:
			_hold(&"jump", true)
			_jump_f = 12
	return true


func _foe_ahead(p: Vector2) -> Node2D:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var n: Node2D = e as Node2D
		if n != null and n.global_position.x > p.x - 10.0 and n.global_position.x - p.x < 70.0 and absf(n.global_position.y - p.y) < 50.0:
			return n
	return null


## Stuck on a wall he cannot see the top of: a double jump, then a dash, then back off (counted).
func _unstick_check(h: Hero, p: Vector2) -> void:
	if absf(p.x - _last_x) < 1.0 and h.is_on_floor():
		_stuck_f += 1
	else:
		_stuck_f = 0
		_last_x = p.x
	if _stuck_f > 90:
		_stuck_f = 0
		assists += 1
		_hold(&"jump", true)
		_jump_f = 50


# ------------------------------------------------------------------ the route
## The watchdog: standing still for 2 s without meaning to (not waiting for a gust, not fighting, not at the shrine) is a step the bot cannot do: an ASSIST puts him on the step's
## target (logged, counted). Two seconds, so the walkthrough's own 3 s stuck check never has to fail a walk for it.
func _watchdog(h: Hero, p: Vector2) -> void:
	if waiting or not h.is_on_floor() or h.state == &"grapple" or h.grapple.phase != Grapple.PHASE_NONE:
		_still_f = 0
		_still_at = p
		return
	if p.distance_to(_still_at) > 6.0:
		_still_f = 0
		_still_at = p
		return
	_still_f += 1
	if _still_f >= 120 and ri < route.size():
		_still_f = 0
		fail_log.append("watchdog: still for 2 s at (%d,%d) on step %d" % [int(p.x), int(p.y), ri])
		_assist(h, route[ri] as Dictionary)


func _next() -> void:
	step_ticks.append(_op_f)
	ri += 1
	_op_f = 0
	_phase = 0
	_tries = 0
	_air_f = 0
	_used_dj = false
	_used_dash = false
	_chain_i = 0
	_shaft_side = 0
	for a: StringName in [&"jump", &"dash", &"grapple"]:
		_hold(a, false)
	room.hero.grapple.aim_point = null


func _tick_route(h: Hero, p: Vector2) -> bool:
	if ri >= route.size():
		return false
	var st: Dictionary = route[ri] as Dictionary
	_op_f += 1
	var op: String = String(st.get("op", ""))
	if op != "walk":
		_jump_f = 0  # a reactive jump's countdown must never release the key of a route jump halfway (it made every second plank a short hop)
	if _op_f > 900:
		_assist(h, st)
		return true
	if h.is_on_floor() and st.has("ty") and op != "drop" and op != "shaft" and op != "goto" and p.y > maxf(float(st["ty"]), _last_ok.y) + 170.0 and allow_teleport and _op_f > 10:  # Run 40 B: below the step's START too (a hook 400 px UP from its floor read as a fall at once)
		# fallen far below the step (a pit): a person climbs the stair; the walk back is not measured, the fall is counted
		falls += 1
		fail_log.append("pit ri=%d %s hero=(%d,%d)" % [ri, op, int(p.x), int(p.y)])
		_walk_back(p, _last_ok)
		h.global_position = _last_ok
		h.velocity = Vector2.ZERO
		_phase = 0
		_air_f = 0
		for a: StringName in [&"jump", &"dash", &"grapple"]:
			_hold(a, false)
		return true
	match op:
		"walk":
			if p.x >= float(st["x"]) - 4.0:
				_next()
				return true
			# R62B begin
			if R62B_WALK_PIT_CLIMB and h.is_on_floor() and _tick_pit(h, p):
				return true  # Run 62 B (NOT WALKED yet: r62next_b): fallen into a pit during a walk step (the bow walk's ridge ri=34 at (3947, 284) in the pit 3650-4010): climb its plank stairs as the no-route walk does, instead of a 2 s watchdog ASSIST
			# R62B end
			if _op_f > 300 and _op_f % 60 < 24 and _foe_ahead(p) != null and h.is_on_floor():
				_hold(&"jump", true)  # a body that will not move (a Warden): over it
				_jump_f = 26
				_hold(&"move_right", true)
				return true
			if _op_f > 720 and _foe_ahead(p) != null:
				fail_log.append("blocked by an enemy it cannot out-play (a Warden's slab?) at (%d,%d): assist" % [int(p.x), int(p.y)])
				_assist(h, st)
				return true
			if (style == &"person" or style == &"human") and h.is_on_floor():
				var b: String = _beat_id(p.x)
				if b != _beat_seen:
					_beat_seen = b
					_look_f = 50  # a careful player stops a beat at each new room to look
				if _look_f > 0:
					_look_f -= 1
					_hold(&"move_right", false)
					_hold(&"move_left", false)
					waiting = true
					return true
				if room.gust >= SnowRoom.WHITEOUT_AT and _lee_wait(h, p):
					waiting = true
					return true
			_run(h, p)
			return true
		"wait":
			waiting = true
			for a: StringName in [&"move_left", &"move_right"]:
				_hold(a, false)
			if _op_f >= int(st.get("ticks", 30)):
				_next()
			return true
		"drop":
			if st.has("tx"):  # a drop onto a ledge below: walk off toward it, steer in the air, land within its width
				var dtx: float = float(st["tx"])
				var ddir: int = 1 if dtx >= float(st["x"]) else -1
				var air: bool = not h.is_on_floor()
				var steer: float = dtx - p.x
				_hold(&"move_right", (steer > 4.0) if air else (ddir > 0))
				_hold(&"move_left", (steer < -4.0) if air else (ddir < 0))
				if h.is_on_floor() and absf(p.y - float(st["ty"])) <= 14.0 and absf(p.x - dtx) <= 110.0:
					_last_ok = p
					_next()
				elif h.is_on_floor() and _op_f > 20 and p.y > float(st["ty"]) + 40.0:
					_fail(h, st)
				return true
			_hold(&"move_left", false)
			_hold(&"move_right", true)
			if h.is_on_floor() and p.y >= float(st["ty"]) - 12.0 and p.x >= float(st["x"]) - 30.0:
				_last_ok = p
				_next()
			elif h.is_on_floor() and _op_f > 20 and p.y > float(st["ty"]) + 60.0:
				_assist(h, st)
			return true
		"goto":  # walk either way to x (on the ground)
			var dxg: float = float(st["x"]) - p.x
			if absf(dxg) <= 8.0 and h.is_on_floor():
				_next()
				return true
			_hold(&"move_right", dxg > 6.0)
			_hold(&"move_left", dxg < -6.0)
			if h.is_on_floor() and _wall_height(p) > 0.0 and dxg > 0.0:
				_hold(&"jump", true)
				_jump_f = 22
			return true
		"shaft":
			return _tick_shaft(h, p, st)
		"jump", "hook":
			return _tick_jump(h, p, st, op == "hook")
	_next()
	return true


## A jump from `x` to (tx, ty): run at it from the side it goes toward, press at the lip, hold, a second jump and a dash when the step says so, steer, land.
## A hook step throws at the ring, rides the pull and lets go toward the far side. A step it cannot do three times is an ASSIST (teleport onto the target).
func _tick_jump(h: Hero, p: Vector2, st: Dictionary, hook: bool) -> bool:
	# a crossing (a wide jump or a hook) is not attempted in a gust or with the flag taut: he waits in the lee for the clear window (the gust is the time floor)
	if _phase == 0 and h.is_on_floor() and (hook or int(st.get("crossing", 0)) == 1 or absf(float(st["tx"]) - float(st["x"])) >= 100.0) and (room.gust > 0.05 or room.gust_warn > 0.0):
		gust_wait_ticks += 1
		waiting = true
		_op_f = maxi(0, _op_f - 1)  # standing for the clear window is not a stuck step
		if _lee_wait(h, p):  # into the lee of a cairn (standing in the open, the gust walks him back a thousand pixels)
			return true
		var back: float = float(st["x"]) - 70.0 - p.x  # no lee near: hold his ground against the wind (never closer than 70 px to the lip)
		_hold(&"move_right", back > 6.0 and room.gust > 0.3)
		_hold(&"move_left", false)
		return true
	var lx: float = float(st["x"])
	var tx: float = float(st["tx"])
	var ty: float = float(st["ty"])
	var dir: int = 1 if tx >= lx else -1
	if hook and not Kit.has(&"grapple"):
		hook = false
	var on_floor: bool = h.is_on_floor()
	match _phase:
		0:  # the approach: a run-up toward the lip, never past it
			var past: float = (p.x - lx) * float(dir)
			if not on_floor:
				return true
			# R54 begin
			if past > 36.0 and not _r54_walled_back(h, p, st, dir):
				_hold(&"move_right", dir < 0)
				_hold(&"move_left", dir > 0)
				return true
			if past <= 36.0:
				_r54_back_f = 0
			# R54 end
			_hold(&"move_right", dir > 0)
			_hold(&"move_left", dir < 0)
			if past >= 0.0 or (past > -14.0 and absf(h.velocity.x) > 150.0):
				_phase = 1
				_air_f = 0
				_trace = " start(%d,%d v%d)" % [int(p.x), int(p.y), int(h.velocity.x)]
				_used_dj = false
				_used_dash = false
				_was_air = false
				if hook:
					h.grapple.aim_point = Vector2(float(st["rx"]), float(st["ry"]))
					_hold(&"grapple", true)
					hooks += 1
				else:
					_hold(&"jump", true)
			return true
		1:
			_air_f += 1
			if _air_f % 4 == 1:
				_trace += " (%d,%d,%d)" % [_air_f, int(p.x), int(p.y)]
			if hook:
				_hold(&"move_right", dir > 0)
				_hold(&"move_left", dir < 0)
				if _air_f == 3:
					_hold(&"grapple", false)
				if h.grapple.phase == Grapple.PHASE_HOLD and _chain_i < (st.get("more", []) as Array).size():
					var nxt: Array = (st.get("more", []) as Array)[_chain_i] as Array  # the next ring of the chain: throw again from the hold
					_chain_i += 1
					h.grapple.aim_point = Vector2(float(nxt[0]), float(nxt[1]))
					_hold(&"grapple", true)
					_air_f = 0
					hooks += 1
				elif h.grapple.phase == Grapple.PHASE_HOLD:
					h.grapple.aim_point = null
					_hold(&"jump", true)
					_phase = 2
					_air_f = 0
					_was_air = true
				elif _air_f > 150:
					_fail(h, st)
				return true
			if not on_floor:
				_was_air = true
			var dx: float = tx - p.x
			_hold(&"move_right", dx > 4.0)
			_hold(&"move_left", dx < -4.0)
			if _air_f > 6 and _air_f < 30:
				_hold(&"jump", true)
			elif _air_f >= 30 and not _used_dj:
				_hold(&"jump", false)
			if int(st.get("dj", 0)) == 1 and not _used_dj and _was_air and _air_f > 12 and h.velocity.y > -40.0:
				if _keys.has(&"jump"):
					_hold(&"jump", false)
				else:
					_hold(&"jump", true)
					_used_dj = true
			if int(st.get("dash", 0)) == 1 and not _used_dash and _used_dj and _air_f > 24 and h.velocity.y > -10.0:
				_hold(&"dash", true)
				_used_dash = true
			elif _used_dash and _keys.has(&"dash") and _air_f > 30:
				_hold(&"dash", false)
			if _was_air and on_floor and _air_f > 4:
				_land(h, p, st)
			elif _air_f > 200:
				_fail(h, st)
			return true
		_:  # after a hook let go: the air toward the far side
			_air_f += 1
			var dx2: float = tx - p.x
			_hold(&"move_right", dx2 > 4.0)
			_hold(&"move_left", dx2 < -4.0)
			if _air_f > 2:
				_hold(&"jump", false)
			if on_floor and _air_f > 4:
				_land(h, p, st)
			elif _air_f > 200:
				_fail(h, st)
			return true
	return true


# R54 begin
## Run 54 lane M (the lead, 18:14: Build 1's BEGIN walk "stuck for 3 s at (9532, -40)"): once the hook really works (C1), a real swing can land him
## PAST the next jump's lip, on the far side of the rock it climbs (ri=112 lands at 9532, the jump ri=114 starts at 9456 behind the hump's steep
## face): walking back into that face never ends. With R54 FIXES ON: past the lip, held back for 10 ticks and still not moving back (a wall, a face too
## steep), and the step's target within 160 px and not below him: the jump goes from where he stands (phase 1 steers to the target), as a person does.
var _r54_back_f: int = 0


func _r54_walled_back(h: Hero, p: Vector2, st: Dictionary, dir: int) -> bool:
	if not R54Scope.fixes():
		return false
	_r54_back_f += 1
	if _r54_back_f < 10 or absf(h.velocity.x) >= 90.0 or not h.is_on_floor():
		return false
	if absf(float(st["tx"]) - p.x) > 160.0 or float(st["ty"]) > p.y + 8.0:
		return false
	_r54_back_f = 0
	r54_jumps_from_here += 1
	fail_log.append("r54 jump from here ri=%d hero=(%d,%d) (walled off behind the lip at %s, %d px past)" % [ri, int(p.x), int(p.y), str(st.get("x", "")), int((p.x - float(st["x"])) * float(dir))])
	return true


var r54_jumps_from_here: int = 0  ## tests / walks: jumps the bot started from where he stood (R54 FIXES)
# R54 end


func _land(h: Hero, p: Vector2, st: Dictionary) -> void:
	var tx: float = float(st["tx"])
	var ty: float = float(st["ty"])
	var dirl: float = 1.0 if tx >= float(st.get("x", tx)) else -1.0
	var beyond: bool = String(st.get("op", "")) == "hook" and (p.x - tx) * dirl > 0.0 and (p.x - tx) * dirl < 420.0 and p.y <= ty + 24.0 and p.y >= ty - 100.0  # past it on this level or on a cairn: fine
	if (absf(p.x - tx) <= 70.0 and absf(p.y - ty) <= 24.0) or beyond:
		_last_ok = p
		_next()
	else:
		_fail(h, st)


## It missed (or fell): up to three more tries from the last good spot; then an assist.
func _fail(h: Hero, st: Dictionary) -> void:
	fail_log.append("fail ri=%d %s from x=%s to (%s,%s) hero=(%d,%d) try %d grapple=%s state=%s air_f=%d trace%s" % [ri, String(st.get("op", "")), str(st.get("x", "")), str(st.get("tx", "")), str(st.get("ty", "")),
		int(h.global_position.x), int(h.global_position.y), _tries + 1, String(h.grapple.phase), String(h.state), _air_f, _trace])
	_trace = ""
	_tries += 1
	falls += 1
	_fails_at[ri] = int(_fails_at.get(ri, 0)) + 1
	if int(_fails_at[ri]) >= 5:
		_tries = 3  # the same step failed five times (resyncs reset the count): an assist, not an endless loop
	for a: StringName in [&"jump", &"dash", &"grapple"]:
		_hold(a, false)
	h.grapple.aim_point = null
	_phase = 0
	_air_f = 0
	if _tries >= 3:
		_assist(h, st)
	elif room.hero.global_position.y > float(st.get("ty", 0.0)) + 60.0 and allow_teleport:
		_walk_back(h.global_position, _last_ok)
		h.global_position = _last_ok  # a person would climb out of the pit: the walk back is not measured, the fall is counted
		h.velocity = Vector2.ZERO
	else:
		_resync(h)


## He is somewhere other than where the step starts (a plank down, the floor): carry on from the last step that lands where he stands.
func _resync(h: Hero) -> void:
	var p: Vector2 = h.global_position
	var j: int = ri - 1
	while j >= maxi(0, ri - 12):
		var rs: Dictionary = route[j] as Dictionary
		var op: String = String(rs.get("op", ""))
		if (op == "jump" or op == "hook" or op == "drop") and absf(float(rs.get("ty", 1.0e9)) - p.y) <= 24.0 and absf(float(rs.get("tx", rs.get("x", 1.0e9))) - p.x) <= 170.0:
			ri = j + 1
			_op_f = 0
			_phase = 0
			return
		j -= 1
	ri = maxi(ri - 1, 0)  # no step lands here: the one before (a walk, usually)
	_phase = 0


func _assist(h: Hero, st: Dictionary) -> void:
	fail_log.append("ASSIST ri=%d %s hero=(%d,%d) step=%s trace%s" % [ri, String(st.get("op", "")), int(h.global_position.x), int(h.global_position.y), str(st), _trace])
	_trace = ""
	assists += 1
	_owe(600)  # Run 41 human: a person would try until it works; 10 s, counted
	if allow_teleport:
		teleports += 1
		var at: Vector2 = Vector2(float(st.get("tx", st.get("x", h.global_position.x) as float)), float(st.get("ty", h.global_position.y)))
		# R63K begin
		if not st.has("ty"):
			at = _r63k_landing(h, at)  # Run 63 K (the lead's walk 1): a step with no "ty" kept his own y: from the ridge's ledge (3870, 286) that put him INSIDE chunk 6's block at (4076, 264): stuck 900 ticks
		# R63K end
		h.global_position = at
		h.velocity = Vector2.ZERO
	_next()


## A wall-jump shaft: {x: the shaft's centre, ytop: the y to climb above, tx/ty: where he stands after}. On the floor he kicks at a wall; on a wall he jumps off it toward the
## other (a pulse: the key is released a tick between presses); above `ytop` he walks out toward tx.
func _tick_shaft(h: Hero, p: Vector2, st: Dictionary) -> bool:
	var cx: float = float(st["x"])
	var ytop: float = float(st["ytop"])
	var tx: float = float(st["tx"])
	var ty: float = float(st["ty"])
	var on_floor: bool = h.is_on_floor()
	if _phase == 0:
		var d0: float = cx - p.x
		if on_floor and absf(d0) <= 10.0:
			_phase = 1
			_shaft_side = 1
			_shaft_tick = 0
			return true
		_hold(&"move_right", d0 > 6.0)
		_hold(&"move_left", d0 < -6.0)
		if on_floor and absf(d0) > 90.0 and _wall_height(p) > 0.0:
			_hold(&"jump", true)
			_jump_f = 20
		return true
	_shaft_tick += 1
	if _shaft_tick % 6 == 0 and _shaft_tick < 400:
		_trace += " (%d,%d,%d,%s,%s)" % [_shaft_tick, int(p.x), int(p.y), String(h.move_state), "J" if _keys.has(&"jump") else "-"]
	if p.y <= ytop + 6.0:  # out of the top: walk onto the target
		_hold(&"jump", false)
		var dx: float = tx - p.x
		_hold(&"move_right", dx > 5.0)
		_hold(&"move_left", dx < -5.0)
		if on_floor and absf(p.y - ty) <= 24.0 and absf(dx) <= 60.0:
			_last_ok = p
			_next()
		elif on_floor and p.y > ytop + 30.0 and _shaft_tick > 30:
			_phase = 1  # slid back down onto a shelf: climb again
		return true
	var ms: StringName = h.move_state
	var on_wall: bool = ms == &"wall_slide" or ms == &"wall_cling"
	if on_wall:
		var side: int = h._wall_side
		if side != 0:
			_shaft_side = -side  # the next wall is the other one
			if _keys.has(&"jump"):
				_hold(&"jump", false)  # the press must be a fresh one: release this tick, still pressing INTO the wall so he stays on it
				_hold(&"move_right", side > 0)
				_hold(&"move_left", side < 0)
			else:
				_hold(&"jump", true)  # kick off, steering away toward the other wall
				_hold(&"move_right", side < 0)
				_hold(&"move_left", side > 0)
	else:
		_hold(&"move_right", _shaft_side > 0)
		_hold(&"move_left", _shaft_side < 0)
		if on_floor:
			if _keys.has(&"jump"):
				_hold(&"jump", false)
			else:
				_hold(&"jump", true)
		elif _keys.has(&"jump") and h.velocity.y < 0.0:
			pass  # the kick is a variable-height jump: held to its apex (an early release cut it to 20 px and the climb crawled)
		else:
			_hold(&"jump", false)
	if _shaft_tick > 900:
		_assist(h, st)
	return true


# R62B begin
const R62B_WALK_PIT_CLIMB: bool = true  ## Run 62 B (r62next_b, not walked tonight): a walk step climbs out of a pit it fell into
# R62B end


# R63K begin
## Run 63 K (the lead's walk 1: snow:ridge:s5 stuck 900 ticks at (4076, 264) with R63 COMBAT ON; a probe read him falling at 503 px/s, not moving,
## pressed against chunk 6's block from inside (a contact normal (0, 1) at y 252): the ri=34 walk step's ASSIST had teleported him to (x 4076, his own y 286)
## from the ledge where a foe that now lives longer had stopped him; OFF the same ASSIST fired from the pit floor (y 319) and landed in the pit):
## an assist with no "ty" lands on the first floor under the target x, searched from 200 px above his y down 600 px (world layer), 1 px above it; none = as before.
func _r63k_landing(h: Hero, at: Vector2) -> Vector2:
	var space: PhysicsDirectSpaceState2D = h.get_world_2d().direct_space_state
	var from: Vector2 = Vector2(at.x, at.y - 200.0)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, Vector2(at.x, at.y + 400.0), Actor.L_WORLD)
	q.exclude = [h.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return at
	return Vector2(at.x, float((hit["position"] as Vector2).y) - 1.0)
# R63K end