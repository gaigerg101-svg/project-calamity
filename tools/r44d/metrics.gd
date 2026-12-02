extends Node
## Run 44 D: the two reach numbers the table was missing (docs/goal44/METRICS.md): the ground dash + jumps, and the grapple's release from the hang. A flat arena (MoveKit,
## the story's kit: weapon, parry, dash, double jump, grapple; the hero's default preset), inputs through Input (the same seam the bots use). Prints "R44 METRIC <mode>: ..." lines:
## reach = how far across (px from the takeoff) his feet are still at or above a ledge `h` px up (h < 0 = below), apex = the highest he got (px above the takeoff).
##   python tools/godot_slot.py --timeout 200 -- --headless --fixed-fps 60 --path . --audio-driver Dummy res://tools/r44d/metrics.tscn

const HEIGHTS: Array[float] = [0.0, 40.0, 66.0, 80.0, 125.0]
const RING_DROPS: Array[float] = [40.0, 58.0, 80.0, 160.0]  ## grapple: ledge tops this far BELOW the ring (the long swing's catwalk is 58 px under its ring)
var _h: Hero = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in "weapon,parry,dash,double_jump,grapple".split(",", false):
		Kit.unlock(StringName(k))
	# Run 44 D (02:45): measured IN the place (place41, enemies off), never the flat test arena: the arena's hero (preset crisp) flew 25 % further than the Wasteland's
	# (the route bot's running jump returned to its takeoff height at 170 px, the arena said 215). Ground modes: the 1d plateau (y 260, x 1860-2360), takeoff at x 1950.
	WastelandChunk.spawn_on = false
	WastelandRoom.entry = Vector2(8100.0, 170.0)
	WastelandRoom.scene_handler = func(_p: String) -> void: pass
	var sc: Node = (load("res://rooms/wasteland/place41.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	_h = _room.hero
	_h.invulnerable = true
	Chain.grant(&"grapple")
	await _settle(60)
	if _h.relics.is_built(&"line"):
		_h.relics.set_on(&"line", true)  # the hook (the place's live default leaves it off in a probe)
	await _settle(2)
	print("R44 METRIC run speed %.0f px/s, preset %s (in place41)" % [_h.run_speed(), _h.preset_id])
	_floor_y = 260.0
	for mode: String in ["stand", "run", "run+dj", "run+dash", "run+dj+dash", "gdash", "gdash+jump", "gdash+jump+dj", "gdash+jump+dj+dash"]:
		await _ground(mode)
	for sx: float in [8240.0, 8200.0, 8160.0, 8120.0, 8080.0, 8040.0]:
		await _range_at(sx)
	for mode: String in ["hang", "hang+dj", "hang+dj+dash", "hang+dash+dj"]:
		await _hang_at(mode)
	for late: int in [0, 3, 6, 10, 20]:
		for dj: bool in [false, true]:
			await _fling(late, dj)
	get_tree().quit(0)


## The long swing's let-go: from the hang at ring A throw at ring B (220 px on), and let go `late` ticks after the pull arrives (0 = the tick it arrives: the fling keeps the pull's speed).
func _fling(late: int, dj: bool) -> void:
	await _place_reset(8200.0)
	if not await _throw_a():
		print("R44 METRIC fling: never reached A")
		return
	await _settle(10)
	var b: Vector2 = Vector2(8641.0, 112.0)
	_h.grapple.aim_point = b
	Input.action_press(&"grapple")
	var f: int = 0
	while f < 120 and not (_h.grapple.phase == Grapple.PHASE_HOLD and _h.global_position.x > RING_A.x + 110.0):
		await get_tree().physics_frame
		f += 1
		if f == 3:
			Input.action_release(&"grapple")
	await _settle(late)
	_h.grapple.aim_point = null
	var x0: float = b.x
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var pts: Array[Vector2] = []
	var air_f: int = 0
	var dj_done: bool = false
	while air_f < 300:
		await get_tree().physics_frame
		air_f += 1
		pts.append(_h.global_position)
		if air_f == 3:
			Input.action_release(&"jump")
		if dj and not dj_done and air_f > 8 and _h.velocity.y > -40.0:
			Input.action_press(&"jump")
			dj_done = true
		if dj_done and air_f > 40:
			Input.action_release(&"jump")
		if _h.global_position.y > 460.0 or (_h.is_on_floor() and air_f > 4):
			break
	_release_all()
	var parts: PackedStringArray = PackedStringArray()
	for dd: float in RING_DROPS:
		var far: float = -1.0
		for p: Vector2 in pts:
			if p.y <= b.y + dd:
				far = maxf(far, p.x - x0)
		parts.append("ring+%d=%d" % [int(dd), int(far)])
	print("R44 METRIC fling from ring B, let-go %d t after arrival%s: reach past the ring %s" % [late, " + dj" if dj else "", " ".join(parts)])


var _room: WastelandRoom = null
var _floor_y: float = MoveKit.FLOOR_Y
const GX: float = 1950.0  ## the ground modes' takeoff x (place41's 1d plateau)
const RING_A: Vector2 = Vector2(8421.0, 112.0)


func _place_reset(x: float) -> void:
	_release_all()
	_h.grapple.cancel(&"lost")
	await _settle(2)
	_h.global_position = Vector2(x, 170.0)
	_h.velocity = Vector2.ZERO
	_h.refresh_air_dash()
	await _settle(40)


func _throw_a() -> bool:
	_h.grapple.aim_point = RING_A
	Input.action_press(&"grapple")
	var f: int = 0
	while f < 120 and _h.grapple.phase != Grapple.PHASE_HOLD:
		await get_tree().physics_frame
		f += 1
		if f == 3:
			Input.action_release(&"grapple")
		if f < 40 and OS.get_cmdline_user_args().has("--debug"):
			print("R44 DBG f=%d phase=%s throws=%d state=%s kit=%s line=%s prog=%s en=%s" % [f, String(_h.grapple.phase), _h.grapple.throws, String(_h.state), str(Kit.has(&"grapple")), str(_h.relics.has(&"line")), str(Progression.unlocked(&"grapple")), str(_h.grapple.enabled())])
	return _h.grapple.phase == Grapple.PHASE_HOLD


func _range_at(sx: float) -> void:
	await _place_reset(sx)
	var chest: Vector2 = _h.global_position + Grapple.PULL_OFFSET
	var ok: bool = await _throw_a()
	print("R44 METRIC hook range: standing %d px from the ring (chest to ring %d px, %d across, %d up) -> %s" % [int(RING_A.x - sx), int(chest.distance_to(RING_A)), int(RING_A.x - chest.x), int(chest.y - RING_A.y), "LATCH" if ok else "no latch"])
	_release_all()
	_h.grapple.cancel(&"lost")
	await _settle(4)


func _hang_at(mode: String) -> void:
	await _place_reset(8200.0)
	if not await _throw_a():
		print("R44 METRIC %s: never reached the hang" % mode)
		return
	await _settle(20)
	_h.grapple.aim_point = null
	var x0: float = _h.global_position.x
	var hang_y: float = _h.global_position.y
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var pts: Array[Vector2] = []
	var air_f: int = 0
	var dj_done: bool = false
	while air_f < 300:
		await get_tree().physics_frame
		air_f += 1
		pts.append(_h.global_position)
		if air_f == 3 and mode != "hang":
			Input.action_release(&"jump")
		if air_f == 30 and not dj_done:
			Input.action_release(&"jump")
		if (mode == "hang+dj" or mode == "hang+dj+dash") and not dj_done and air_f > 8 and _h.velocity.y > -40.0:
			Input.action_press(&"jump")
			dj_done = true
		if mode == "hang+dj+dash" and dj_done and air_f > 22 and _h.velocity.y > -10.0 and not Input.is_action_pressed(&"dash"):
			Input.action_press(&"dash")
		if mode == "hang+dash+dj":
			if air_f == 6:
				Input.action_press(&"dash")
			elif air_f == 9:
				Input.action_release(&"dash")
			elif air_f == 18:
				Input.action_press(&"jump")
				dj_done = true
		if _h.global_position.y > 460.0 or (_h.is_on_floor() and air_f > 4):
			break
	_release_all()
	var parts: PackedStringArray = PackedStringArray()
	var apex: float = 0.0
	for p: Vector2 in pts:
		apex = maxf(apex, hang_y - p.y)
	for dd: float in RING_DROPS:
		var top: float = RING_A.y + dd
		var far: float = -1.0
		for p: Vector2 in pts:
			if p.y <= top:
				far = maxf(far, p.x - x0)
		parts.append("ring+%d=%d" % [int(dd), int(far)])
	print("R44 METRIC %s (ring A of the long swing): hang feet %d px under the ring, rise above the hang %d, reach past the hang %s" % [mode, int(hang_y - RING_A.y), int(apex), " ".join(parts)])


func _settle(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _release_all() -> void:
	for a: StringName in [&"move_right", &"move_left", &"jump", &"dash", &"grapple"]:
		Input.action_release(a)
	_h.grapple.aim_point = null


## Put him back at x, standing, the dash refreshed.
func _reset(x: float) -> void:
	_release_all()
	_h.grapple.cancel(&"lost")
	await _settle(2)
	_h.global_position = Vector2(x, _floor_y)
	_h.velocity = Vector2.ZERO
	_h.refresh_air_dash()
	await _settle(30)


func _report(mode: String, x0: float, y0: float, pts: Array[Vector2], extra: String = "") -> void:
	var apex: float = 0.0
	var parts: PackedStringArray = PackedStringArray()
	for p: Vector2 in pts:
		apex = maxf(apex, y0 - p.y)
	for hh: float in HEIGHTS:
		var far: float = -1.0
		for p: Vector2 in pts:
			if y0 - p.y >= hh:
				far = maxf(far, p.x - x0)
		parts.append("h%d=%d" % [int(hh), int(far)])
	print("R44 METRIC %s: apex %d, reach %s%s" % [mode, int(apex), " ".join(parts), extra])


## A ground mode: a 70-tick run-up (none for "stand") to x 0, then the presses; the trajectory until he is on the floor again.
func _ground(mode: String) -> void:
	var run: bool = mode != "stand"
	await _reset(GX - 80.0 if run else GX)
	if run:
		Input.action_press(&"move_right")
		while _h.global_position.x < GX:
			await get_tree().physics_frame
	var x0: float = _h.global_position.x
	var y0: float = _h.global_position.y
	var pts: Array[Vector2] = []
	var f: int = 0
	var gd: bool = mode.begins_with("gdash")
	var jumped: bool = not gd
	var dj_done: bool = false
	var dash_done: bool = false
	var dash_end_f: int = -1
	Input.action_press(&"move_right")
	if gd:
		Input.action_press(&"dash")
	else:
		Input.action_press(&"jump")
	var air_f: int = 0
	var dj_f: int = -1
	var left_floor: bool = false
	while f < 300:
		await get_tree().physics_frame
		f += 1
		var p: Vector2 = _h.global_position
		pts.append(p)
		if gd and not jumped:
			if f == 3:
				Input.action_release(&"dash")
			if f > 3 and _h.state != &"dash" and dash_end_f < 0:
				dash_end_f = f
			if not mode.contains("jump"):
				if dash_end_f > 0 and f > dash_end_f + 20:
					break
				continue
			if _h.state != &"dash" and f > 3:  # the jump the tick the dash ends (the earliest press that is not a dash cancel)
				Input.action_press(&"jump")
				jumped = true
				air_f = 0
			continue
		if not _h.is_on_floor():
			left_floor = true
			air_f += 1
		if air_f == 30 and not dj_done:
			Input.action_release(&"jump")
		var want_dj: bool = mode.contains("dj")
		var want_dash: bool = mode.ends_with("dash") and (mode.contains("run+") or mode.count("dash") == 2)
		if want_dj and not dj_done and left_floor and air_f > 12 and _h.velocity.y > -40.0:
			if Input.is_action_pressed(&"jump"):
				Input.action_release(&"jump")
			else:
				Input.action_press(&"jump")
				dj_done = true
				dj_f = air_f
		if dj_done and air_f == dj_f + 30:
			Input.action_release(&"jump")
		if want_dash and not dash_done and (dj_done or not want_dj) and air_f > (24 if want_dj else 14) and _h.velocity.y > -10.0:
			Input.action_press(&"dash")
			dash_done = true
		elif dash_done and air_f > 34:
			Input.action_release(&"dash")
		if left_floor and _h.is_on_floor() and air_f > 4:
			break
	_release_all()
	var ex: String = ""
	if gd:
		ex = ", the dash alone %d px in %d ticks" % [int(pts[maxi(0, dash_end_f - 1)].x - x0) if dash_end_f > 0 else -1, dash_end_f]
	_report(mode, x0, y0, pts, ex)


func _ring(at: Vector2) -> WlRing:
	var r: WlRing = WlRing.new()
	r.position = at
	_h.get_parent().add_child(r)
	return r


## Does a throw from standing latch a ring at offset d (px from his feet)?
func _range(d: Vector2) -> void:
	await _reset(0.0)
	var r: WlRing = _ring(Vector2(d.x, MoveKit.FLOOR_Y + d.y))
	await _settle(2)
	_h.grapple.aim_point = r.global_position
	Input.action_press(&"grapple")
	var held: bool = false
	for i: int in 120:
		await get_tree().physics_frame
		if i == 3:
			Input.action_release(&"grapple")
		if _h.grapple.phase == Grapple.PHASE_HOLD:
			held = true
			break
	print("R44 METRIC hook range: ring at +%d,%d (%d px from the chest) -> %s" % [int(d.x), int(d.y), int(Vector2(d.x, d.y + 30.0).length()), "LATCH, hang" if held else "no latch (phase %s)" % String(_h.grapple.phase)])
	_release_all()
	r.queue_free()
	await _settle(2)


## From the hang at a ring 200 px up: let go with Jump (holding right), then the mode's presses; reach measured against ledges under the ring.
func _hang(mode: String) -> void:
	await _reset(0.0)
	var ring_at: Vector2 = Vector2(150.0, MoveKit.FLOOR_Y - 220.0)
	var r: WlRing = _ring(ring_at)
	await _settle(2)
	_h.grapple.aim_point = ring_at
	Input.action_press(&"grapple")
	var f: int = 0
	while f < 120 and _h.grapple.phase != Grapple.PHASE_HOLD:
		await get_tree().physics_frame
		f += 1
		if f == 3:
			Input.action_release(&"grapple")
	if _h.grapple.phase != Grapple.PHASE_HOLD:
		print("R44 METRIC %s: never reached the hang" % mode)
		r.queue_free()
		return
	await _settle(20)  # hanging still (a person reads the next ring)
	_h.grapple.aim_point = null
	var x0: float = _h.global_position.x
	var hang_y: float = _h.global_position.y
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var pts: Array[Vector2] = []
	var air_f: int = 0
	var dj_done: bool = false
	var dash_done: bool = false
	while air_f < 300:
		await get_tree().physics_frame
		air_f += 1
		pts.append(_h.global_position)
		if air_f == 3 and mode != "hang":
			Input.action_release(&"jump")
		if air_f == 30:
			Input.action_release(&"jump")
		if mode == "hang+dj" or mode == "hang+dj+dash":
			if not dj_done and air_f > 8 and _h.velocity.y > -40.0:
				Input.action_press(&"jump")
				dj_done = true
		if mode == "hang+dj+dash" and dj_done and not dash_done and air_f > 22 and _h.velocity.y > -10.0:
			Input.action_press(&"dash")
			dash_done = true
		if mode == "hang+dash+dj":
			if air_f == 6:
				Input.action_press(&"dash")
				dash_done = true
			elif air_f == 9:
				Input.action_release(&"dash")
			elif air_f == 18:
				Input.action_press(&"jump")
				dj_done = true
		if _h.is_on_floor() and air_f > 4:
			break
	_release_all()
	var parts: PackedStringArray = PackedStringArray()
	var apex: float = 0.0
	for p: Vector2 in pts:
		apex = maxf(apex, hang_y - p.y)
	for dd: float in RING_DROPS:
		var top: float = ring_at.y + dd  # a ledge top dd px under the ring
		var far: float = -1.0
		for p: Vector2 in pts:
			if p.y <= top:
				far = maxf(far, p.x - x0)
		parts.append("ring+%d=%d" % [int(dd), int(far)])
	print("R44 METRIC %s: hang feet %d px under the ring, rise above the hang %d, reach past the hang %s" % [mode, int(hang_y - ring_at.y), int(apex), " ".join(parts)])
	r.queue_free()
	await _settle(2)


## The chain the long swing asks: from the hang at ring A, throw at ring B; the furthest B that still latches from the hang.
func _rehook() -> void:
	for dx: float in [200.0, 240.0, 280.0, 320.0]:
		await _reset(0.0)
		var a_at: Vector2 = Vector2(150.0, MoveKit.FLOOR_Y - 220.0)
		var a: WlRing = _ring(a_at)
		var b: WlRing = _ring(a_at + Vector2(dx, 0.0))
		await _settle(2)
		_h.grapple.aim_point = a_at
		Input.action_press(&"grapple")
		var f: int = 0
		while f < 120 and _h.grapple.phase != Grapple.PHASE_HOLD:
			await get_tree().physics_frame
			f += 1
			if f == 3:
				Input.action_release(&"grapple")
		await _settle(10)
		_h.grapple.aim_point = b.global_position
		Input.action_press(&"grapple")
		var ok: bool = false
		f = 0
		while f < 120:
			await get_tree().physics_frame
			f += 1
			if f == 3:
				Input.action_release(&"grapple")
			if _h.grapple.phase == Grapple.PHASE_HOLD and _h.global_position.x > a_at.x + dx * 0.5:
				ok = true
				break
		print("R44 METRIC rehook from the hang: ring B %d px along -> %s" % [int(dx), "LATCH" if ok else "no"])
		_release_all()
		a.queue_free()
		b.queue_free()
		await _settle(2)
