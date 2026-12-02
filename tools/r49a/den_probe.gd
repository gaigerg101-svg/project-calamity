extends Node
## Run 49 lane A: a capture-free probe of the DEN's movement (Run 22 lesson 3: no pictures first). Headless, hero invulnerable, the den entered through JUMP TO snow_boss49 (the game's own seam).
##   mode=wall   the wall zigzag: from the floor of the west shaft (wall_l face to pillar_w's west face) up to the pillar's top by wall kicks only (jump + the direction of the other
##               wall); prints each kick's t, y and the hops' mean height; success = he stands higher than the pillar top (y < top + 4).
##   mode=cross  the hook crossing: phase forced to 2 (every ring of the span live), he is put on the west pillar's top (as the zigzag leaves him) and tools/r46r/climb_bot.gd
##               (loaded by path, Run 23 lesson 4) hooks route "9" of arena49.json ring to ring; success = every hook latched (climber.step > hooks), no floor touched,
##               no assist; prints each latch's t and the longest hop.
##   mode=both   wall, then cross from where the wall left him (the whole den's west half: floor -> pillar -> hooks).
##   --p3=1      (cross / both) the crossing in phase 3: the gate, the crown AND the cage already fallen, so J and K swing (the hook must follow a moving ring)
##   mode=death  a death in phase 3 (the gate, the crown and the cage fallen, he has reached segment 3): the room reloads at phase 3 (Arena46's reload: resume_phase, the entrance's 1 s re-entry), the
##               hero stands on the open floor at the checkpoint, the collapses are done (no second fall), the swing runs, the boss stands: success = all of it within 300 ticks of the death.
##   mode=exit   the way out: phase 3 done, the fight over (exit_open), he starts on the east floor and the climber's route "4" hooks n -> o -> q -> u1 -> ring X, then jumps up through the
##               roof's crack: success = exit_taken (y < -48) with no assist.
##   python tools/godot_slot.py --timeout 240 -- --headless --path . res://tools/r49a/den_probe.tscn -- [--mode=wall|cross|both] [--max=2400]
## Output to a file when long (the suites' rule): the summary is the line starting DEN PROBE.

var mode: String = "both"
var p3: bool = false
var east: bool = false  ## --side=e: the zigzag in the EAST shaft (pillar_e's east face to the east wall)
var _death_t: int = -1
var _old_room: Node = null
var beat: String = "snow_boss49"  ## --beat=snow_boss46 times the shaft for comparison (wall/cross modes are the den's)
var max_t: int = 2400
var _room: Arena46 = null
var _t: int = 0
var _stage: String = "wall"
var _kicks: Array[Vector2] = []
var _kick_t: Array[int] = []
var _last_kicks: int = 0
var _dir: int = -1
var _press: int = 0
var _jump_held: int = 0
var _climber: Node = null
var _latches: Array[String] = []
var _last_step: int = 0
var _floor_touch: int = 0
var _done: bool = false
var _top_y: float = 560.0
var _wall_t0: int = 0
var _cross_t0: int = 0
var _fell: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
		elif a == "--p3=1":
			p3 = true
		elif a == "--side=e":
			east = true
		elif a.begins_with("--beat="):
			beat = a.substr(7)
		elif a.begins_with("--max="):
			max_t = int(a.substr(6))
	_stage = "cross" if mode == "cross" else ("exit" if mode == "exit" else ("death" if mode == "death" else "wall"))
	await get_tree().process_frame
	HeroHud.card_seen = true
	Arena46.fresh_visit()
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	var t0: int = Time.get_ticks_msec()
	JumpTo.go(get_tree(), beat)
	for _i: int in 10:
		await get_tree().process_frame
		if get_tree().current_scene is Arena46:
			break
	_room = get_tree().current_scene as Arena46
	print("probe: %s was ready %d ms after JumpTo.go (kit bake + art + boss)" % [beat, Time.get_ticks_msec() - t0])
	if _room == null:
		print("DEN PROBE: FAIL the den did not load")
		get_tree().quit(1)
		return
	SkillTree.unlock_relic(&"line")
	_room.hero.relics.set_on(&"line", true)
	_room.hero.invulnerable = true
	var pw: Array = ((_room.d.get("solids", {}) as Dictionary).get("pillar_w", [144, 560, 64, 520]) as Array)
	_top_y = float(pw[1])
	print("probe: den %s rect %s gap %s grapple %s" % [str(_room is Arena49), str(_room.rect), str(_room.d.get("gap_px")), str(_room.hero.grapple.enabled())])
	Events.hero_hazard.connect(func(_p: Vector2, _d: int) -> void:
		_fell += 1
		print("t=%d FALL (hazard) at %s" % [_t, str(_room.hero.global_position)]))
	if _stage == "wall":
		var wl: Array = ((_room.d.get("solids", {}) as Dictionary).get("wall_l", [-32, -200, 64, 1400]) as Array)
		var px: float = float(wl[0]) + float(wl[2]) + float(_room.d.get("gap_px", 112)) * 0.5  # the middle of the west shaft: the zigzag starts there (the den's start is on the open floor now)
		if east:
			var pe: Array = ((_room.d.get("solids", {}) as Dictionary).get("pillar_e", [1712, 560, 64, 520]) as Array)
			px = float(pe[0]) + float(pe[2]) + float(_room.d.get("gap_px", 112)) * 0.5
			_room.set_phase(2)
			_room._break("gate", true)
		_room.hero.global_position = Vector2(px, 998.0)
		_room.hero.velocity = Vector2.ZERO
	if _stage == "death":
		_room.set_phase(3)
		for cid0: String in ["gate", "crown", "cage"]:
			_room._break(cid0, true)
		_room.reached = 3
		_room.hero.global_position = Vector2(300.0, 998.0)
		_death_t = _t
		Events.hero_died.emit(_room.hero.global_position)
	if _stage == "exit":
		_room.set_phase(3)
		for cid: String in ["gate", "crown"]:
			_room._break(cid, true)
		_room.reached = 3
		_room.call(&"_open_exit")
		_room.hero.global_position = Vector2(1530.0, 998.0)
		_room.hero.velocity = Vector2.ZERO
		_climber = (load("res://tools/r46r/climb_bot.gd") as GDScript).new() as Node
		_climber.name = "ClimbBot"
		add_child(_climber)
		_climber.call(&"setup", _room, _room.hero)
		_climber.call(&"begin", 4)
		_cross_t0 = _t
	elif _stage == "cross":
		_room.set_phase(2)
		var tx: float = float(pw[0]) + float(pw[2]) * 0.5
		_room.hero.global_position = Vector2(tx, _top_y - 2.0)
		_room.hero.velocity = Vector2.ZERO
		_begin_cross()


func _begin_cross() -> void:
	_stage = "cross"
	_cross_t0 = _t
	_room.set_phase(3 if p3 else 2)
	_room._break("gate", true)  # phase 2's opening collapse done (the ice gate gone): the hook's shape-cast would hit the gate otherwise
	if p3:
		_room._break("crown", true)
		_room._break("cage", true)  # the swing runs: J and K move 90-140 px each way
	_climber = (load("res://tools/r46r/climb_bot.gd") as GDScript).new() as Node
	_climber.name = "ClimbBot"
	add_child(_climber)
	_climber.call(&"setup", _room, _room.hero)
	_climber.call(&"begin", 10 if p3 else 9)  # route 10 = the static centre (h -> d -> e -> j): a bot throws at a swinging ring's present place and misses a moving ring; a person leads it
	print("t=%d cross begins at %s" % [_t, str(_room.hero.global_position)])


func _physics_process(_d: float) -> void:
	if _stage == "death" and _death_t >= 0 and not _done:
		_t += 1
		_death_tick()  # the old room is freed by the reload: this must run without it
		if _t - _death_t > 400 and not _done:
			print("DEN PROBE: FAIL (death) no reload within 400 ticks")
			_done = true
			get_tree().quit(1)
		return
	if _room == null or not is_instance_valid(_room) or _done:
		return
	_t += 1
	_room.hero.invulnerable = true
	if _room.entrance_on:
		return
	if _t == 1 or _wall_t0 == 0:
		_wall_t0 = _t
	if _stage == "wall":
		_wall_tick()
	elif _stage == "cross":
		_cross_tick()
	elif _stage == "exit":
		_exit_tick_probe()
	elif _stage == "death":
		_death_tick()
	if _t >= max_t:
		_finish("timeout")


func _wall_tick() -> void:
	var h: Hero = _room.hero
	var held: Array[StringName] = [&"move_left", &"move_right", &"jump"]
	var kicks: int = h.wall_jumps_total
	if kicks != _last_kicks:
		_last_kicks = kicks
		_kicks.append(h.global_position)
		_kick_t.append(_t)
		_dir = -_dir  # the next wall is on the other side
		print("t=%d kick %d at y=%d x=%d" % [_t, kicks, int(h.global_position.y), int(h.global_position.x)])
	# the floor start: the first jump goes up toward the wall he will kick off (left)
	if h.global_position.y < _top_y + 2.0 and not h.is_on_floor() and h.velocity.y > 0.0 and _kicks.size() >= 3:
		# above the pillar's top and falling: toward the pillar (right) so he lands on it
		Input.action_release(&"move_left")
		Input.action_press(&"move_right")
		Input.action_release(&"jump")
		if h.global_position.x > float(((_room.d.get("solids", {}) as Dictionary).get("pillar_w", [144, 560, 64, 520]) as Array)[0]) + 4.0 and h.is_on_floor():
			_stage = "cross" if mode == "both" else "done"
		return
	Input.action_release(&"move_left" if _dir > 0 else &"move_right")
	Input.action_press(&"move_right" if _dir > 0 else &"move_left")
	# jump is HELD through the arc (a released jump cuts the rise: the wall jump is variable height); at the wall he lets go for one tick and presses again (a fresh press kicks)
	var near: bool = h._wall_at(_dir)
	var since: int = _t - (_kick_t[_kick_t.size() - 1] if not _kick_t.is_empty() else 0)
	if _jump_held > 0:
		_jump_held -= 1
		Input.action_release(&"jump")
	elif h.is_on_floor() or (near and since > 6):
		_jump_held = 1  # one tick up, then the press below fires next tick
		Input.action_release(&"jump")
		_press = 1
	elif _press > 0:
		_press = 0
	else:
		Input.action_press(&"jump")
	if _press == 1 and _jump_held == 0:
		Input.action_press(&"jump")
		_press = 0
	if h.is_on_floor() and _kicks.size() >= 3 and h.global_position.y < _top_y + 4.0:
		# standing on the pillar's top (or its ledge above): the wall part is done
		_after_wall()


func _after_wall() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump"]:
		Input.action_release(a)
	var h: Hero = _room.hero
	var hops: Array[String] = []
	for i: int in range(1, _kicks.size()):
		hops.append("%d ticks %d px" % [_kick_t[i] - _kick_t[i - 1], int(_kicks[i - 1].y - _kicks[i].y)])
	print("WALL: %d kicks in %d ticks, hops [%s], now at %s" % [_kicks.size(), _t - _wall_t0, ", ".join(hops), str(h.global_position)])
	if mode == "both":
		_begin_cross()
	else:
		_finish("wall done")


func _cross_tick() -> void:
	var h: Hero = _room.hero
	_climber.call(&"tick")
	var step: int = int(_climber.get(&"step"))
	if step != _last_step:
		_last_step = step
		_latches.append("%d@%d" % [step, _t - _cross_t0])
		print("t=%d climber step %d, hero %s, grapple %s" % [_t, step, str(h.global_position), String(h.grapple.phase)])
	if h.is_on_floor() and h.global_position.y > 900.0:
		_floor_touch += 1
	var hooks: int = ((((_room.d.get("climb", {}) as Dictionary).get("10" if p3 else "9", {}) as Dictionary).get("hooks", []) as Array).size())
	if step > hooks:
		_finish("crossed")


func _death_tick() -> void:
	# the room's own death reload (110 ticks after the death) replaces the scene: watch the NEW current scene
	var cur: Node = get_tree().current_scene
	if _old_room == null:
		_old_room = _room
	if cur != null and (not is_instance_valid(_old_room) or cur != _old_room) and cur is Arena49:
		var r: Arena49 = cur as Arena49
		if r.hero == null or r.boss == null:
			return
		var ok: bool = r.phase == 3 and r.broken.has("gate") and r.broken.has("crown") and r.broken.has("cage") and r.swinging and r.hero.global_position.x > 250.0 and r.hero.global_position.y > 900.0
		print("DEN PROBE: %s (death) reload after %d ticks: phase %d, broken %s, swinging %s, hero %s, boss %s, entrance_on %s" % ["OK" if ok else "FAIL", _t - _death_t, r.phase, str(r.broken.keys()), str(r.swinging), str(r.hero.global_position), str(is_instance_valid(r.boss)), str(r.entrance_on)])
		get_tree().quit(0 if ok else 1)
		_done = true


func _exit_tick_probe() -> void:
	var h: Hero = _room.hero
	_climber.call(&"tick")
	var step: int = int(_climber.get(&"step"))
	if step != _last_step:
		_last_step = step
		_latches.append("%d@%d" % [step, _t - _cross_t0])
		print("t=%d exit climber step %d, hero %s, grapple %s" % [_t, step, str(h.global_position), String(h.grapple.phase)])
	if _room.exit_taken:
		_finish("exit")


func _finish(why: String) -> void:
	if _done:
		return
	_done = true
	for a: StringName in [&"move_left", &"move_right", &"jump", &"grapple", &"dash", &"attack_a"]:
		Input.action_release(a)
	var h: Hero = _room.hero
	var assists: int = int(_climber.get(&"assists")) if _climber != null else -1
	var clog: Array = (_climber.get(&"log") as Array) if _climber != null else []
	var ok: bool = why == "wall done" or (why == "crossed" and assists == 0 and _floor_touch == 0) or (why == "exit" and assists == 0)
	print("DEN PROBE: %s (%s) mode %s: ticks %d, kicks %d, hooks latched %s, assists %d, floor touches %d, falls %d, hero at %s, climber log %s" % ["OK" if ok else "FAIL", why, mode, _t, _kicks.size(), str(_latches), assists, _floor_touch, _fell, str(h.global_position), str(clog)])
	get_tree().quit(0 if ok else 1)
