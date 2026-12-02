class_name WastelandBot
extends Node
## Run 41 B: a COPY of SnowBot (game/world/snow/snow_bot.gd, Run 41 P0 4 human style included: the SAME four rules so the numbers compare) for the Wasteland, plus the `ride` op (the updraft).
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

var room: WastelandRoom = null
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
# Run 44 D: the first-timer noise (--noise=<seed>; -1 = off: the bot exactly as before) and the per-room table (rooms44.json rows).
# The model (the brief's design_method D, E's tools/r37/e_pairs.gd numbers): a 22-34 tick reaction to a vent's breath the first time a step is met (8-16 after),
# a jump / dash / throw timing error of +-3-6 ticks on 35 % of first-seen steps (+-2-3 on 12 % of retries), one hesitation in three first-seen steps.
var noise_seed: int = -1
var route_key: String = "route"  ## Run 44 D: "route_b" walks the layout's second route (wl_probe --route=b)
var rooms: Array = []  ## [{id, x0, x1, ...}] from rooms44.json: failed attempts, walk-back and time are counted per room
var room_stats: Dictionary = {}  ## id -> {fails, deaths, falls, steps, assists, walkback (ticks), ticks}
var noise_log: Array[String] = []
var deaths: int = 0
var _rng: RandomNumberGenerator = null
var _noise_key: int = -1
var _seen_steps: Dictionary[int, bool] = {}
var _err_f: int = 0  ## this attempt's timing error in ticks (< 0 early, > 0 late)
var _hes_f: int = 0  ## hesitation ticks still to stand at the lip
var _late_f: int = -1  ## a late press counting down (-1 = none)
var _react_f: int = 0  ## ticks from the breath's first sign to the jump
var _cue_f: int = 0
var _dj_late: int = -1
var _dash_late: int = -1
var _hook_late: int = -1
var _deaths_at: Dictionary = {}  ## step -> deaths there (a death loop ends in an assist after three)
var _hold_f: int = 0  ## route_b: ticks hung still at the last ring
var _runup: bool = false  ## this attempt's run-up is taken (a standing start backs off first)
var _att: int = 0  ## attempts at this step (every miss: a fall, a failed step, a failed ride): the noise key


func _ready() -> void:
	for a: StringName in ACTIONS:  # Run 45 lead: Input is global; no key a previous scene's bot left held rides into this room
		Input.action_release(a)
	if noise_seed >= 0:
		_rng = RandomNumberGenerator.new()
		_rng.seed = noise_seed * 7919 + 17
	Events.hero_died.connect(_on_died)
	Events.hero_respawned.connect(_on_respawned)
	if room != null:
		route = room.rd.get(route_key, room.rd.get("route", [])) as Array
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
	if Events.hero_died.is_connected(_on_died):
		Events.hero_died.disconnect(_on_died)
	if Events.hero_respawned.is_connected(_on_respawned):
		Events.hero_respawned.disconnect(_on_respawned)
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
	var cost: int = 60 + int(from.distance_to(to) / 210.0 * 60.0)
	if noise_seed >= 0:  # Run 44 D: the climb counts (a plank stair: ~80 px/s up), the walk at run speed
		cost = 60 + int(absf(from.x - to.x) / 210.0 * 60.0 + maxf(0.0, from.y - to.y) / 80.0 * 60.0)
	_owe(cost)
	_room_add(to.x, "walkback", cost)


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
	_room_add(p.x, "ticks", 1)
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
	if (style == &"person" or style == &"human") and room.gust >= 0.6 and _lee_wait(h, p):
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
		fail_log.append("pit without a plank in reach at (%d,%d), step %d" % [int(p.x), int(p.y), ri])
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


## An enemy within 90 px on either side at his height (the ride fights what stands beside it).
func _foe_near(p: Vector2) -> Node2D:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var n: Node2D = e as Node2D
		if n != null and absf(n.global_position.x - p.x) < 90.0 and absf(n.global_position.y - p.y) < 50.0:
			return n
	return null


func _foe_ahead(p: Vector2) -> Node2D:
	for e: Node in get_tree().get_nodes_in_group(&"enemies"):
		var n: Node2D = e as Node2D
		if n != null and n.global_position.x > p.x - 10.0 and n.global_position.x - p.x < 70.0 and absf(n.global_position.y - p.y) < 50.0:
			return n
	return null


## Stuck on a wall he cannot see the top of: a double jump, then a dash, then back off (counted).
func _unstick_check(h: Hero, p: Vector2) -> void:
	if _ride_wait_f > 0:  # reading a vent's breath is standing on purpose
		_ride_wait_f -= 1
		_stuck_f = 0
		return
	# R54 begin
	if R54Scope.fixes() and h.input.is_locked():  # Run 54 Q (C2, B's finding): an authored lock (the Eye's approach holds him 530 ticks) is not a stuck step
		_stuck_f = 0
		return
	# R54 end
	if absf(p.x - _last_x) < 1.0 and h.is_on_floor():
		_stuck_f += 1
	else:
		_stuck_f = 0
		_last_x = p.x
	if _stuck_f > 90:
		_stuck_f = 0
		assists += 1
		fail_log.append("unstick: standing 1.5 s at (%d,%d), step %d" % [int(p.x), int(p.y), ri])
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
	_ride_phase = 0
	_ride_sub = 0
	_ride_vent = null
	_att = 0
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
	# R63W begin: a sealed arena's fight never times the step out (the arena opens at its end or at its 120 s cap)
	if R63Gauntlet.holds(p.x):
		_op_f = mini(_op_f, 600)
	# R63W end
	if _op_f > 900:
		_assist(h, st)
		return true
	if h.is_on_floor() and st.has("ty") and op != "drop" and op != "shaft" and op != "goto" and op != "ride" and p.y > maxf(float(st["ty"]), _last_ok.y) + 170.0 and allow_teleport and _op_f > 10:  # Run 40 B: below the step's START too (a hook 400 px UP from its floor read as a fall at once)
		# fallen far below the step (a pit): a person climbs the stair; the walk back is not measured, the fall is counted
		falls += 1
		_room_fail(_last_ok.x, "falls")
		fail_log.append("pit ri=%d %s hero=(%d,%d)" % [ri, op, int(p.x), int(p.y)])
		if _rng != null:  # Run 44 D noise: a fall is a new attempt (a new roll), and the same step failed five times is an assist, as in _fail
			_att += 1
			_fails_at[ri] = int(_fails_at.get(ri, 0)) + 1
			if int(_fails_at[ri]) >= 5:
				_walk_back(p, _last_ok)
				_assist(h, st)
				return true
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
			if _op_f > 300 and _op_f % 60 < 24 and _foe_ahead(p) != null and h.is_on_floor():
				_hold(&"jump", true)  # a body that will not move (a Warden): over it
				_jump_f = 26
				_hold(&"move_right", true)
				return true
			# R63W begin: inside a sealed arena (WORLD > R63 WASTELAND) he fights on: its walls open at its end or its 120 s cap; never an assist through a wall
			if R63Gauntlet.holds(p.x):
				var gf: Node2D = R63Gauntlet.nearest_foe(p)  # the arena's own foes, wherever they stand (a grenadier lobs from the far wall)
				var gdx: float = gf.global_position.x - p.x if gf != null else 0.0
				_hold(&"move_right", gf != null and gdx > 30.0)
				_hold(&"move_left", gf != null and gdx < -30.0)
				_hold(&"attack_a", gf != null and absf(gdx) < 60.0 and (_t % 14) < 7)
				waiting = true  # a fight (or the breather before the next wave) is progress for the walk's stuck check
				_still_f = 0
				return true
			# R63W end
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
				if room.gust >= 0.6 and _lee_wait(h, p):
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
		"ride":
			return _tick_ride(h, p, st)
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
			var late_now: bool = false
			if _late_f > 0:  # Run 44 D noise: a late press counts on even when he ran off the lip (the coyote time may still take it)
				_late_f -= 1
				_hold(&"move_right", dir > 0)
				_hold(&"move_left", dir < 0)
				if _late_f > 0:
					return true
				late_now = true
			if not on_floor and not late_now:
				return true
			_roll_noise()
			if past > 36.0 and not late_now:
				_hold(&"move_right", dir < 0)
				_hold(&"move_left", dir > 0)
				return true
			if _hes_f > 0 and past > -60.0 and not late_now:  # Run 44 D noise: he stops short of the lip and looks (one first-seen step in three); at the lip he steps back for a run-up first
				var back: bool = past > -50.0
				_hold(&"move_right", back and dir < 0)
				_hold(&"move_left", back and dir > 0)
				if not back:
					_hes_f -= 1
				waiting = true
				return true
			if _rng != null and not late_now and not _runup and absf(h.velocity.x) < 60.0 and past > -45.0:  # Run 44 D: standing at the lip (a look, a breath): a person steps back for a run-up
				_hold(&"move_right", dir < 0)
				_hold(&"move_left", dir > 0)
				waiting = true
				return true
			if past <= -55.0 or absf(h.velocity.x) >= 60.0:
				_runup = true
			_hold(&"move_right", dir > 0)
			_hold(&"move_left", dir < 0)
			var early_px: float = float(maxi(0, -_err_f)) * absf(h.velocity.x) / 60.0
			var trig: bool = past >= -early_px or (past > -14.0 - early_px and absf(h.velocity.x) > 150.0)
			if trig and _err_f > 0 and _late_f < 0 and not late_now:
				_late_f = _err_f  # late: keep running this many ticks, then press
				return true
			if late_now or trig:
				_late_f = -1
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
				# R62B begin
				elif _r62b_sling_now(h, st, dir):  # Run 62 B: the last ring of a long crossing: jump in the pull's last 40 px (the slingshot along the pull), as a person does
					h.grapple.aim_point = null
					_hold(&"jump", true)
					_phase = 2
					_air_f = 0
					_was_air = true
					r62b_slings += 1
				# R62B end
				elif h.grapple.phase == Grapple.PHASE_HOLD and int(st.get("hang", 0)) > 0 and _hold_f < int(st.get("hang", 0)):  # Run 44 D route_b: hang still first (the swing dies), then jump UP
					_hold_f += 1
					_hold(&"move_right", false)
					_hold(&"move_left", false)
				elif h.grapple.phase == Grapple.PHASE_HOLD and _shifted(true, 2):  # Run 44 D noise: the let-go late by this attempt's error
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
			if int(st.get("dj", 0)) == 1 and not _used_dj and _was_air and _shifted(_air_f > 12 and h.velocity.y > -40.0 - _early_v(), 0):
				if _keys.has(&"jump"):
					_hold(&"jump", false)
				else:
					_hold(&"jump", true)
					_used_dj = true
			if int(st.get("dash", 0)) == 1 and not _used_dash and _used_dj and _shifted(_air_f > 24 and h.velocity.y > -10.0 - _early_v(), 1):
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
			if _air_f > (24 if int(st.get("hang", 0)) > 0 else 2):  # Run 44 D route_b: the jump UP off a still hang is held (a tap is a hop)
				_hold(&"jump", false)
			if on_floor and _air_f > 4:
				_land(h, p, st)
			elif _air_f > 200:
				_fail(h, st)
			return true
	return true


# R62B begin
var r62b_slings: int = 0  ## tests / walks: last-ring jumps made in the pull (the slingshot), not from the hold


## Run 62 B (the walk at x0.85 air acceleration: w3 ri=38, 5 pit falls then an ASSIST every walk): the bot jumped off the LAST ring of the chain from
## the HOLD. A jump within 10 ticks of arriving is the slingshot along the pull's last direction (Grapple._sling_ready); at x0.85 the swing between
## rings arrives from lower, the last tick of the pull points straight UP, and the slingshot went up (vx 68 px/s) instead of on (797 px/s at x1.0):
## 80 px of a 280 px crossing (tools/r62b/op_probe.gd, proofs/r62/b/probe/w3_red.txt vs w3_x100.txt). A person jumps as the rope brings him in:
## on the last ring of a crossing whose far side is more than 150 px past it, the bot jumps while still in the pull, within 40 px of the ring and
## still moving its way. No game code: the same rope, the same slingshot rule.
func _r62b_sling_now(h: Hero, st: Dictionary, dir: int) -> bool:
	if h.grapple.phase != Grapple.PHASE_PULL or int(st.get("hang", 0)) > 0:
		return false
	var more: Array = st.get("more", []) as Array
	if _chain_i < more.size():
		return false  # a ring of the chain still to throw from the hold
	var ring_x: float = float((more.back() as Array)[0]) if not more.is_empty() else float(st["rx"])
	if (float(st["tx"]) - ring_x) * float(dir) < 150.0:
		return false
	return h.grapple.anchor.distance_to(h.grapple.pull_point()) <= 40.0 and h.grapple.pull_dir.x * float(dir) > 0.3
# R62B end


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
	_att += 1
	falls += 1
	_room_fail(_last_ok.x, "steps")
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
	_room_add(h.global_position.x, "assists", 1)
	_owe(600)  # Run 41 human: a person would try until it works; 10 s, counted
	if allow_teleport:
		teleports += 1
		var at: Vector2 = Vector2(float(st.get("tx", st.get("x", h.global_position.x) as float)), float(st.get("ty", h.global_position.y)))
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


# ------------------------------------------------------------------ the updraft (Run 41 B)
var _ride_phase: int = 0
var _ride_wait_f: int = 0
var _ride_sub: int = 0
var _ride_f: int = 0
var _ride_vent: HotVent = null
var _ride_seen: Dictionary[int, bool] = {}


## The vent whose column holds world x (x0..x1) of the step, the nearest to its foot.
func _vent_for(st: Dictionary) -> HotVent:
	if _ride_vent != null and is_instance_valid(_ride_vent):
		return _ride_vent  # the one chosen at the foot (two vents may stand in one column of x: the shaft's ledge vent over the basin's)
	var best: HotVent = null
	var bd: float = 1.0e9
	var hy: float = room.hero.global_position.y
	for n: Node in room.get_tree().get_nodes_in_group(&"hot_vent"):
		var v: HotVent = n as HotVent
		if v == null:
			continue
		var cx: float = v.global_position.x + v.column.size.x * 0.5
		var d: float = absf(cx - float(st["x"])) + absf((v.global_position.y + v.column.size.y) - hy) * 0.2
		if absf(cx - float(st["x"])) < 40.0 and d < bd:
			bd = d
			best = v
	if best != null:
		_ride_vent = best
	return best


## `ride` {x (the column's centre), ytop (the column's top y the ride has to pass), tx, ty (the landing)}: walk into the column, wait for the blow when it breathes (the tell shows 30 frames
## before), jump and hold Jump while the heat carries him, steer to the landing once he is above ytop, let go over it. Three tries, then an ASSIST (the teleport, counted).
func _tick_ride(h: Hero, p: Vector2, st: Dictionary) -> bool:
	var v: HotVent = _vent_for(st)
	if _op_f % 50 == 0 and _op_f >= 50:
		fail_log.append("ride debug op_f=%d vent=%s phase=%d sub=%d tries=%d hero=(%d,%d) floor=%s keys=%s state=%s v=(%d,%d) lift=%s vstate=%d foes=%d" % [_op_f, str(v != null), _ride_phase, _ride_sub, _tries, int(p.x), int(p.y), str(h.is_on_floor()), str(_keys.keys()), String(h.state), int(h.velocity.x), int(h.velocity.y), str(v.lifting) if v != null else "-", v.state() if v != null else -1, get_tree().get_nodes_in_group(&"enemies").size()])
	var cx: float = float(st["x"])
	var tx: float = float(st["tx"])
	var ty: float = float(st["ty"])
	var ytop: float = float(st.get("ytop", ty - 40.0))
	if v == null:
		if _op_f > 120:  # the vent's chunk has not streamed in: walk toward it
			_hold(&"move_right", p.x < cx)
			_hold(&"move_left", p.x > cx)
		return true
	var first: int = ri
	if not _ride_seen.has(first):
		_ride_seen[first] = true
		_owe(42)  # human: a breath before a first-seen vent
	var air: bool = not h.is_on_floor()
	var dx: float = cx - p.x
	var foe: Node2D = _foe_near(p)
	if foe != null and not air and _ride_sub == 0 and (_ride_phase == 0 or h.is_on_floor()):  # a soldier at his side while he stands on the floor: a person fights it (the 1d Trooper stood in his way for 2 s)
		_hold(&"move_right", foe.global_position.x > p.x + 20.0)
		_hold(&"move_left", foe.global_position.x < p.x - 20.0)
		_hold(&"attack_a", (_t % 14) < 7)
		_hold(&"jump", false)
		waiting = true
		_still_f = 0
		return true
	_hold(&"attack_a", false)
	if _ride_phase == 0:  # to the column's foot
		_hold(&"jump", false)
		if absf(dx) > 10.0 or air:
			_hold(&"move_right", dx > 6.0)
			_hold(&"move_left", dx < -6.0)
			if absf(dx) > 10.0 and h.is_on_floor() and _wall_height(p) > 0.0 and absf(dx) > 30.0:
				_hold(&"jump", true)
				_jump_f = 22
			return true
		_hold(&"move_right", false)
		_hold(&"move_left", false)
		_roll_noise()
		if _rng != null and (_hes_f > 0 or (v.period > 0 and _cue_f < _react_f)):  # Run 44 D noise: a look at the foot, then the jump a reaction after the breath's first sign
			if _hes_f > 0:
				_hes_f -= 1
			elif v.state() != HotVent.DORMANT:
				_cue_f += 1
			else:
				_cue_f = 0
			waiting = true
			_ride_wait_f = 3
			_still_f = 0
			_op_f = maxi(0, _op_f - 1)
			return true
		if _rng == null and v.period > 0 and v.frames_to_blow() > 8:
			waiting = true  # reading the breath
			_ride_wait_f = 3
			_still_f = 0
			_op_f = maxi(0, _op_f - 1)
			return true
		_hold(&"jump", true)
		_ride_phase = 1
		_ride_f = 0
		return true
	# rising: hold Jump; inside the column keep to its middle until above ytop, then (a) let go and drop on the landing, (b) throw at the ring (`rx`, `ry`), (c) dash and double jump to the next column (`dash`)
	var top_y: float = v.global_position.y
	var above: bool = p.y < maxf(ytop, top_y + 14.0)  # at the column's top (it cannot carry him past it)
	var in_col: bool = v.in_column(p - v.global_position)
	if h.is_on_floor() and absf(p.x - tx) <= 130.0 and _op_f % 20 == 0:
		fail_log.append("ride near target op_f=%d hero=(%.1f,%.1f) tx=%.0f ty=%.0f phase=%d sub=%d" % [_op_f, p.x, p.y, tx, ty, _ride_phase, _ride_sub])
	var dirr: float = 1.0 if tx >= cx else -1.0
	var along: float = (p.x - tx) * dirr  # past the landing point = further along the catwalk: fine (up to 260 px); short of it by 70 px at most
	if h.is_on_floor() and along >= -70.0 and along <= 260.0 and absf(p.y - ty) <= (40.0 if _rng != null else 16.0):  # Run 44 D: with noise a landing on a block at the lip (crater 2's sandbags) counts
		_last_ok = p
		_ride_phase = 0
		_ride_sub = 0
		_hold(&"jump", false)
		_hold(&"dash", false)
		_next()
		return true
	_ride_f += 1
	if _op_f == 300 or _op_f == 600:
		fail_log.append("ride slow op_f=%d hero=(%d,%d) v=(%d,%d) floor=%s sub=%d phase=%d above=%s in_col=%s lifting=%s vstate=%d hero_state=%s wall=%s ceil=%s jumpheld=%s floor_below=%s coll=%d grapple=%s pos=%s hitstop=%d phys=%s locked=%s inputjump=%s sampler=%s gliding=%s relics=%s" % [_op_f, int(p.x), int(p.y), int(h.velocity.x), int(h.velocity.y), str(h.is_on_floor()), _ride_sub, _ride_phase, str(above), str(in_col), str(v.lifting), v.state(), String(h.state), str(h.is_on_wall()), str(h.is_on_ceiling()), str(_keys.has(&"jump")), str(_floor_y(p.x, p.y - 4.0, 80.0)), h.get_slide_collision_count(), String(h.grapple.phase), str(h.global_position), h.hitstop_f, str(h.is_physics_processing()), str(h.input.is_locked()), str(Input.is_action_pressed(&"jump")), str(h.input.held(&"jump")), str(h.gliding), str(h.relics.ids_on())])
	if _ride_sub == 0 and h.is_on_floor() and _ride_f > 24:  # the jump did not catch the heat (it was not blowing yet): let go, back to the foot, once more
		_hold(&"jump", false)
		_ride_phase = 0
		_ride_f = 0
		_tries += 1
		if _rng != null:  # Run 44 D: a missed breath is a failed attempt (it costs the next breath) and a new roll
			_att += 1
			_room_fail(_last_ok.x, "steps")
		if _tries >= 4:
			_assist(h, st)
		return true
	if _ride_sub == 0:
		var steer: float = (tx - p.x) if above else (cx - p.x)
		if st.has("rx") and above:
			steer = float(st["rx"]) - p.x if absf(float(st["rx"]) - p.x) > 30.0 else 0.0
		_hold(&"move_right", steer > 6.0)
		_hold(&"move_left", steer < -6.0)
		var aligned: bool = absf(p.x - tx) < 40.0
		var drop_now: bool = (above and (not in_col or aligned)) or (aligned and p.y < ty - 1.0 and p.y > ty - 60.0)  # over the landing and a little above its height: let go, fall on it (the pipe 15 px under the column's top made him hover on the edge of `above`)
		_hold(&"jump", not drop_now or st.has("rx") or int(st.get("dash", 0)) == 1)
		if above and st.has("rx") and Vector2(float(st["rx"]), float(st["ry"])).distance_to(p) <= 232.0:
			h.grapple.aim_point = Vector2(float(st["rx"]), float(st["ry"]))
			_hold(&"jump", false)  # the jump key must be UP so the let-go is a fresh press
			_hold(&"grapple", true)
			hooks += 1
			_ride_sub = 1
			_air_f = 0
		elif (above or _err_f < 0) and int(st.get("dash", 0)) == 1 and _shifted(p.y < top_y + 8.0 + float(st.get("dash_dy", 0.0)) + float(maxi(0, -_err_f)) * 3.5, 1):
			_hold(&"move_right", tx > p.x)
			_hold(&"move_left", tx < p.x)
			_hold(&"dash", true)
			_ride_sub = 3
			_air_f = 0
	elif _ride_sub == 1:  # the hook: throw, hold, let go toward the landing
		_air_f += 1
		if _air_f == 3:
			_hold(&"grapple", false)
		if _air_f % 10 == 0:
			fail_log.append("hook air_f=%d phase=%s hero=(%d,%d) v=(%d,%d)" % [_air_f, String(h.grapple.phase), int(h.global_position.x), int(h.global_position.y), int(h.velocity.x), int(h.velocity.y)])
		if h.grapple.phase == Grapple.PHASE_HOLD and int(st.get("hang", 0)) > 0 and _hold_f < int(st.get("hang", 0)):  # Run 44 D route_b: hang still first, then jump UP
			_hold_f += 1
			_hold(&"move_right", false)
			_hold(&"move_left", false)
			_hold(&"jump", false)
		elif h.grapple.phase == Grapple.PHASE_HOLD:
			h.grapple.aim_point = null
			_hold(&"jump", true)
			_ride_sub = 2
			_air_f = 0
		elif _air_f > 150:
			h.grapple.aim_point = null
			_hold(&"grapple", false)
			_ride_fail(h, st)
	elif _ride_sub == 2:  # after the let-go: the air toward the landing (a double jump on the way, then a dash when the landing is far)
		_air_f += 1
		var dx2: float = tx - p.x
		_hold(&"move_right", dx2 > 4.0)
		_hold(&"move_left", dx2 < -4.0)
		if _air_f % 6 == 0:
			_trace += " (%d,%d,%d v%d,%d)" % [_air_f, int(p.x), int(p.y), int(h.velocity.x), int(h.velocity.y)]
		if int(st.get("hang", 0)) > 0:  # route_b: the held jump up off a still hang, nothing else
			_hold(&"jump", _air_f < 24)
			if h.is_on_floor() and _air_f > 4:
				_ride_fail(h, st)
			elif _air_f > 240:
				_ride_fail(h, st)
			return true
		if _air_f > 2 and not _used_dj and _air_f < 6:
			_hold(&"jump", false)
		if _air_f >= 6 and not _used_dj and h.velocity.y > -30.0 and not h.is_on_floor():
			if _keys.has(&"jump"):
				_hold(&"jump", false)
			else:
				_hold(&"jump", true)
				_used_dj = true
		elif _used_dj and _air_f > 10 and not _used_dash and absf(dx2) > 90.0:
			_hold(&"dash", true)
			_used_dash = true
		elif _used_dash and _keys.has(&"dash") and _air_f > 14:
			_hold(&"dash", false)
		if _air_f > 14:
			_hold(&"jump", false)
		if h.is_on_floor() and _air_f > 4:
			_ride_fail(h, st)
		elif _air_f > 240:
			_ride_fail(h, st)
	elif _ride_sub == 3:  # the dash across, then a double jump on the way down, steering to the next column's pillar
		_air_f += 1
		if _air_f % 6 == 0:
			_trace += " (%d,%d,%d v%d,%d)" % [_air_f, int(p.x), int(p.y), int(h.velocity.x), int(h.velocity.y)]
		var dx3: float = tx - p.x
		_hold(&"move_right", dx3 > 4.0)
		_hold(&"move_left", dx3 < -4.0)
		if _air_f >= 3:
			_hold(&"dash", false)
		# the order that reaches furthest (measured, wl_reach.gd): the dash first, the double jump 12 frames on
		var dj_at: int = 12 + (_err_f if _rng != null else 0)  # Run 44 D noise: the second press early or late by this attempt's error
		if _air_f == dj_at:
			_hold(&"jump", false)
		elif _air_f == dj_at + 1:
			_hold(&"jump", true)
			_used_dj = true
		elif _air_f > dj_at + 8:
			_hold(&"jump", false)
		if h.is_on_floor() and _air_f > 4:
			_ride_fail(h, st)
		elif _air_f > 240:
			_ride_fail(h, st)
	return true


## A ride that ended on the floor away from its landing (or ran out of time): back to the start of the step (a person walks back; the human style pays for it), three tries, then an ASSIST.
func _ride_fail(h: Hero, st: Dictionary) -> void:
	fail_log.append("ride fail try %d sub=%d hero=(%d,%d) v=(%d,%d) grapple=%s state=%s air_f=%d trace%s" % [_tries + 1, _ride_sub, int(h.global_position.x), int(h.global_position.y), int(h.velocity.x), int(h.velocity.y), String(h.grapple.phase), String(h.state), _air_f, _trace])
	_trace = ""
	_ride_sub = 0
	_ride_phase = 0
	_tries += 1
	_att += 1
	_room_fail(_last_ok.x, "steps")
	_used_dj = false
	_hold(&"jump", false)
	_hold(&"dash", false)
	_hold(&"grapple", false)
	if _tries >= 3:
		_assist(h, st)
	else:
		fails_note(h)


func fails_note(h: Hero) -> void:
	_walk_back(h.global_position, _last_ok)


# ------------------------------------------------------------------ Run 44 D: the first-timer noise and the per-room table
## A new attempt at a step (a new step, or a retry after a miss): roll its reaction, its timing error and whether he hesitates.
func _roll_noise() -> void:
	var key: int = ri * 1000 + _att
	if key == _noise_key:
		return
	_noise_key = key
	_err_f = 0
	_hes_f = 0
	_late_f = -1
	_cue_f = 0
	_dj_late = -1
	_dash_late = -1
	_hook_late = -1
	_hold_f = 0
	_runup = false
	_react_f = 0
	if _rng == null:
		return
	var first: bool = not _seen_steps.has(ri)
	_seen_steps[ri] = true
	_react_f = _rng.randi_range(22, 34) if first else _rng.randi_range(8, 16)
	if _rng.randf() < (0.35 if first else 0.12):
		var mag: int = _rng.randi_range(3, 6) if first else _rng.randi_range(2, 3)
		_err_f = mag if _rng.randf() < 0.5 else -mag
	if first and _rng.randf() < 1.0 / 3.0:
		_hes_f = _rng.randi_range(18, 40)
	if _err_f != 0 or _hes_f > 0:
		noise_log.append("step %d try %d: err %d hes %d react %d" % [ri, _tries, _err_f, _hes_f, _react_f])


## How much looser an EARLY press's velocity trigger is (px/s; gravity takes ~16 px/s a tick).
func _early_v() -> float:
	return float(maxi(0, -_err_f)) * 16.0 if _rng != null else 0.0


## A timed press shifted LATE by this attempt's error: true `_err_f` ticks after `cond` first holds, and from then on (slot 0 = the double jump, 1 = the dash).
func _shifted(cond: bool, slot: int) -> bool:
	if _rng == null or _err_f <= 0:
		return cond
	var c: int = _dj_late if slot == 0 else (_dash_late if slot == 1 else _hook_late)
	if c == 0:
		return true
	if c < 0:
		if not cond:
			return false
		c = _err_f
	c -= 1
	if slot == 0:
		_dj_late = c
	elif slot == 1:
		_dash_late = c
	else:
		_hook_late = c
	return c == 0


func room_id_at(x: float) -> String:
	for rv: Variant in rooms:
		var r: Dictionary = rv as Dictionary
		if x >= float(r.get("x0", 0.0)) and x < float(r.get("x1", 0.0)):
			return String(r.get("id", ""))
	return ""


func _room_add(x: float, key: String, n: int) -> void:
	var id: String = room_id_at(x)
	if id == "":
		return
	if not room_stats.has(id):
		room_stats[id] = {"fails": 0, "deaths": 0, "falls": 0, "steps": 0, "assists": 0, "walkback": 0, "ticks": 0}
	var s: Dictionary = room_stats[id] as Dictionary
	s[key] = int(s.get(key, 0)) + n


## A failed attempt in the room at x (kind: deaths | falls | steps).
func _room_fail(x: float, kind: String) -> void:
	_room_add(x, "fails", 1)
	_room_add(x, kind, 1)


func _on_died(pos: Vector2) -> void:
	deaths += 1
	_room_fail(pos.x, "deaths")
	var cp: Vector2 = room.cp_pos if room != null and room.cp_pos != Vector2.INF else pos
	_room_add(pos.x, "walkback", 60 + int(absf(pos.x - cp.x) / 210.0 * 60.0))  # the table's estimate (the bot really walks it back after the respawn)
	fail_log.append("DEATH at (%d,%d) step %d, back to the checkpoint (%d,%d)" % [int(pos.x), int(pos.y), ri, int(cp.x), int(cp.y)])


## The game put him back at the checkpoint: carry on from the first step still ahead of him.
func _on_respawned(pos: Vector2) -> void:
	if route.is_empty():
		return
	var died_at: int = ri
	for i: int in route.size():
		var rs: Dictionary = route[i] as Dictionary
		if float(rs.get("x", 1.0e9)) >= pos.x - 30.0:
			ri = i
			break
	_deaths_at[died_at] = int(_deaths_at.get(died_at, 0)) + 1
	if int(_deaths_at[died_at]) >= 3 and died_at < route.size():  # the same step killed him three times: a person would find another way (counted as an ASSIST, the step's target)
		ri = died_at
		fail_log.append("three deaths at step %d: assist past it" % died_at)
		_assist(room.hero, route[died_at] as Dictionary)
		_last_ok = room.hero.global_position
		return
	_op_f = 0
	_phase = 0
	_tries = 0
	_air_f = 0
	_ride_phase = 0
	_ride_sub = 0
	_ride_vent = null
	_hook_f = 0
	_last_ok = pos
	for a: StringName in ACTIONS:
		_hold(a, false)
	if room != null and room.hero != null:
		room.hero.grapple.aim_point = null
