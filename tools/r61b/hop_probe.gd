extends Node
## Run 61 lane B, N24 (GG 1 Dec: "slow down charaters air acceleration just a bit so its easier to do small platforming jumps"): THE HOP PROBE.
## 20 small hops from a standstill at a ledge onto a 32 px block across a short gap (24-72 px, level or 16 px up), by a PERSON: jump and right
## pressed together, right let go once his feet pass the block's near edge + a reaction of 5-12 ticks (seeded, the same 20 for every run).
## Landed = on the block; OVER = past its far edge; SHORT = into the gap before it. Run with FEEL > R61 FEEL OFF and ON, same seeds.
##   python tools/r61b/hop_probe.py [--preset=crisp|momentum|classic] [--feel=0|1] [--n=20] [--seed=1]
## Prints "R61B HOP <i> {...}" per hop and "R61B HOPS {...}".

const FLOOR_Y: float = 448.0
var BLOCK_W: float = 32.0  ## --block=<px>

var preset: String = "crisp"
var noise_max: int = 3  ## --noise=<ticks>: the person's timing error on the tap, +- this many ticks
var gap_lo: int = 2
var gap_hi: int = 5
var mode: String = "nudge"  ## --mode=nudge (a straight jump and a short tap: the small hop) | run (a run-up hop, let go past the near edge)
var feel: bool = false
var n: int = 20
var seed0: int = 1
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var pads_dropped: int = 0
var rows: Array[Dictionary] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--preset="):
			preset = a.substr(9)
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--block="):
			BLOCK_W = float(a.substr(8))
		elif a.begins_with("--noise="):
			noise_max = int(a.substr(8))
		elif a.begins_with("--gaps="):  # --gaps=lo,hi in 8 px steps (default 2,5: 16-40 px)
			var gs: PackedStringArray = a.substr(7).split(",")
			gap_lo = int(gs[0])
			gap_hi = int(gs[1]) if gs.size() > 1 else gap_lo
		elif a.begins_with("--feel="):
			feel = a.substr(7) == "1"
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
				pads_dropped += 1
	HeroHud.enabled = false
	Engine.max_fps = 0
	await get_tree().process_frame
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_FEEL, feel)
	rng.seed = seed0
	var plan: Array[Dictionary] = []
	for i: int in n:
		if mode == "nudge":
			plan.append({"gap": float(rng.randi_range(gap_lo, gap_hi) * 8), "up": 0.0, "noise": rng.randi_range(-noise_max, noise_max)})
		else:
			plan.append({"gap": float(rng.randi_range(3, 9) * 8), "up": 16.0 * float(rng.randi_range(0, 1)), "react": rng.randi_range(5, 12)})
	print("R61B HOP START mode=%s preset=%s feel=%s air_mult=%.2f n=%d seed=%d pads_dropped=%d" % [mode, preset, feel, R61BFeel.air_accel_mult(), n, seed0, pads_dropped])
	var on: int = 0
	var over: int = 0
	var short: int = 0
	for i: int in n:
		var r: Dictionary = {}
		if mode == "nudge":
			r = await _nudge_hop(plan[i])
		else:
			r = await _hop(plan[i])
		r["i"] = i + 1
		rows.append(r)
		print("R61B HOP %d %s" % [i + 1, JSON.stringify(r)])
		match String(r["result"]):
			"on":
				on += 1
			"over":
				over += 1
			_:
				short += 1
	print("R61B HOPS %s" % JSON.stringify({"mode": mode, "preset": preset, "feel": feel, "air_mult": R61BFeel.air_accel_mult(), "n": n, "on": on, "over": over, "short": short, "seed": seed0}))
	get_tree().quit(0)


var _best_tap: Dictionary = {}  ## "gap|up" -> the tap length (ticks) that lands nearest the block's middle on THIS build's physics (the person knows the feel)


## THE NUDGE (GG's small platforming jump): he stands at the ledge, jumps straight up, and from the jump's 4th tick taps RIGHT for T ticks to drift
## onto a 32 px block 8-40 px away. T = the best tap for this build (searched, 1-30 ticks) + the person's timing error (-3..+3 ticks, seeded):
## the same error moves him less when the air acceleration is lower. Landed / OVER / SHORT as for the run-up hop.
func _nudge_hop(p: Dictionary) -> Dictionary:
	var key: String = "%d|%d" % [int(p["gap"]), int(p["up"])]
	if not _best_tap.has(key):
		var best: int = 1
		var best_d: float = INF
		for tap: int in range(1, 25):
			var trial: Dictionary = await _nudge_once(p, tap)
			if String(trial["result"]) != "on":
				if String(trial["result"]) == "over":
					break
				continue
			var mid: float = float(p["gap"]) + BLOCK_W * 0.5
			var dd: float = absf(float(trial["land_x"]) - mid)
			if dd < best_d:
				best_d = dd
				best = tap
		_best_tap[key] = best
	var t: int = maxi(0, int(_best_tap[key]) + int(p["noise"]))
	var r: Dictionary = await _nudge_once(p, t)
	r["best_tap"] = _best_tap[key]
	r["noise"] = int(p["noise"])
	return r


func _nudge_once(p: Dictionary, tap: int) -> Dictionary:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(-10.0, FLOOR_Y), preset, false)
	var world: Node = hero.get_parent()
	for c: Node in world.get_children():
		if c is StaticBody2D:
			c.free()
	MoveKit.box(world, Rect2(-600.0, FLOOR_Y, 600.0, 64.0))
	var gap: float = float(p["gap"])
	var up: float = float(p["up"])
	var top: float = FLOOR_Y - up
	MoveKit.box(world, Rect2(gap, top, BLOCK_W, 16.0))
	MoveKit.box(world, Rect2(-600.0, FLOOR_Y + 200.0, 2000.0, 64.0))
	hero.facing = 1
	for _k: int in 12:
		await get_tree().physics_frame
	Input.action_press(&"jump")
	var t: int = 0
	var left_ground: bool = false
	var result: String = "short"
	var land_x: float = hero.global_position.x
	while t < 200:
		await get_tree().physics_frame
		t += 1
		if t == 14:
			Input.action_release(&"jump")
		if t == 4 and tap > 0:
			Input.action_press(&"move_right")
		if t == 4 + tap:
			Input.action_release(&"move_right")
		if not hero.is_on_floor():
			left_ground = true
		if left_ground and hero.is_on_floor():
			land_x = hero.global_position.x
			if absf(hero.global_position.y - top) < 4.0 and land_x >= gap - 6.0 and land_x <= gap + BLOCK_W + 6.0:
				result = "on"
			elif land_x > gap + BLOCK_W * 0.5:
				result = "over"
			else:
				result = "short"
			break
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	MoveKit.drop(hero)
	await get_tree().process_frame
	return {"gap": gap, "up": up, "tap": tap, "result": result, "land_x": snappedf(land_x, 0.1)}


## One hop in a fresh little world: the ledge ends at x 0, the block at [gap, gap + 32], a catch floor 200 px below.
func _hop(p: Dictionary) -> Dictionary:
	var hero: Hero = MoveKit.arena(get_tree(), Vector2(-14.0, FLOOR_Y), preset, false)
	var world: Node = hero.get_parent()
	for c: Node in world.get_children():  # the arena's flat floor goes: this hop builds its own
		if c is StaticBody2D:
			c.free()
	MoveKit.box(world, Rect2(-600.0, FLOOR_Y, 600.0, 64.0))
	var gap: float = float(p["gap"])
	var up: float = float(p["up"])
	var top: float = FLOOR_Y - up
	MoveKit.box(world, Rect2(gap, top, BLOCK_W, 16.0))
	MoveKit.box(world, Rect2(-600.0, FLOOR_Y + 200.0, 2000.0, 64.0))
	hero.facing = 1
	for _k: int in 20:
		await get_tree().physics_frame
	Input.action_press(&"jump")
	Input.action_press(&"move_right")
	var t: int = 0
	var let_go_at: int = -1
	var left_ground: bool = false
	var result: String = ""
	var land_x: float = 0.0
	var vx_at_let_go: float = 0.0
	while t < 240:
		await get_tree().physics_frame
		t += 1
		if t == 10:
			Input.action_release(&"jump")  # a short hop
		if not hero.is_on_floor():
			left_ground = true
		if let_go_at < 0 and hero.global_position.x >= gap:
			let_go_at = t + int(p["react"])
		if let_go_at >= 0 and t == let_go_at:
			Input.action_release(&"move_right")
			vx_at_let_go = hero.velocity.x
		if left_ground and hero.is_on_floor():
			land_x = hero.global_position.x
			if absf(hero.global_position.y - top) < 4.0 and land_x >= gap - 6.0 and land_x <= gap + BLOCK_W + 6.0:
				result = "on"
			elif land_x > gap + BLOCK_W * 0.5:
				result = "over"
			else:
				result = "short"
			break
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	if result == "":
		result = "short"
	MoveKit.drop(hero)
	await get_tree().process_frame
	return {"gap": gap, "up": up, "react": int(p["react"]), "result": result, "land_x": snappedf(land_x, 0.1), "let_go_t": let_go_at, "vx_let_go": snappedf(vx_at_let_go, 0.1)}
