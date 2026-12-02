extends GdUnitTestSuite
## Run 15 lane D: the opening's length with a simple bot, and idle: every stage change with its tick, the total in seconds. A tool, not a gate
## suite (it lives in tools/, it runs about a minute at 4x): ... GdUnitCmdTool.gd -a res://tools/r15d/measure_opening.gd

var room: OpeningFall = null
var f: int = 0
var last_stage: StringName = &""
var idle: bool = false
var novice: bool = false  ## a first-time player, roughly: does nothing for the first NOVICE_WAIT_F ticks of every try (reads the prompt, works it out), then plays
const NOVICE_WAIT_F: int = 120
var marks: Array[String] = []


func _run(as_idle: bool, as_novice: bool = false) -> void:
	idle = as_idle
	novice = as_novice
	f = 0
	last_stage = &""
	marks.clear()
	Engine.time_scale = 4.0  # a measuring tool only: 4 game ticks per real tick
	room = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate() as OpeningFall
	room.name = "World"
	get_tree().root.add_child(room)
	while not _step():
		await get_tree().physics_frame
	Engine.time_scale = 1.0
	for a: StringName in [&"move_left", &"move_right", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"grapple"]:
		Input.action_release(a)
	get_tree().root.remove_child(room)
	room.queue_free()


func test_measure_bot() -> void:
	await _run(false)


func test_measure_novice() -> void:
	await _run(false, true)


func test_measure_idle() -> void:
	await _run(true)


func _step() -> bool:
	f += 1
	var stage_now: StringName = room.stage
	var lid: String = ""
	if room.lesson >= 0 and room.lesson < (room.data.get("lessons", []) as Array).size():
		lid = String(room._lesson()["id"])
	if stage_now != last_stage:
		marks.append("%5d  %5.1fs  %s %s" % [f, float(f) / 60.0, stage_now, lid if stage_now == &"lesson" else ""])
		last_stage = stage_now
	if not idle:
		_bot(lid)
	if stage_now == &"over" or f > 12000:
		for m: String in marks:
			print(m)
		print("TOTAL %d ticks = %.1f s (to the end card)%s" % [f, float(f) / 60.0, " IDLE" if idle else (" NOVICE" if novice else " BOT")])
		return true
	return false


func _tap(a: StringName, on: bool) -> void:
	if on:
		Input.action_press(a)
	else:
		Input.action_release(a)


func _bot(lid: String) -> void:
	for a: StringName in [&"move_left", &"move_right", &"move_down", &"jump", &"dash", &"attack_a", &"parry", &"grapple"]:
		Input.action_release(a)
	if room.stage != &"lesson" or (novice and room.stage_f < NOVICE_WAIT_F):
		return
	var h: Hero = room.hero
	var l: Dictionary = room._lesson()
	var goal_x: float = h.global_position.x
	match lid:
		"drift", "dash":
			goal_x = float(l.get("gap_x", 320))
			if lid == "dash" and absf(goal_x - h.global_position.x) > 60.0 and room.stage_f % 30 == 5:
				_tap(&"dash", true)
		"flare":
			if is_instance_valid(room._target):
				goal_x = room._target.global_position.x + 48.0
				if room._target.top_y() < h.global_position.y + 10.0 and room.stage_f % 12 == 0:
					_tap(&"jump", true)
		"attack":
			if is_instance_valid(room._target):
				goal_x = room._target.global_position.x + 90.0
			if room.stage_f % 10 == 0:
				_tap(&"attack_a", true)
		"parry":
			var t: IchorEnemy = room._thrall
			if is_instance_valid(t):
				goal_x = t.global_position.x - 30.0
				if t.state == &"tell" and t.state_f == int(t.atk.get("tell_f", 26)) - 4:
					_tap(&"parry", true)
		"drop":
			if is_instance_valid(room._target):
				goal_x = room._target.global_position.x + 150.0
				if h.is_on_floor() and h._floor_collider == room._target and room.stage_f % 40 > 30:
					_tap(&"move_down", true)
		"duel":
			var near: IchorEnemy = null
			for t: IchorEnemy in room._duel:
				if is_instance_valid(t) and not t.dead and (near == null or absf(t.global_position.x - h.global_position.x) < absf(near.global_position.x - h.global_position.x)):
					near = t
			if near != null:
				goal_x = near.global_position.x - 30.0 * signf(near.global_position.x - h.global_position.x)
				if near.state == &"tell" and near.state_f == int(near.atk.get("tell_f", 26)) - 4:
					_tap(&"parry", true)
				elif near.state == &"stagger" and room.stage_f % 8 == 0:
					_tap(&"attack_a", true)
		"grapple":
			if room.stage_f % 20 == 0:
				_tap(&"grapple", true)
	if goal_x > h.global_position.x + 6.0:
		_tap(&"move_right", true)
	elif goal_x < h.global_position.x - 6.0:
		_tap(&"move_left", true)


# ------------------------------------------------------------------ the landing room (rooms/showcase/landing.tscn) with the same kind of bot
func test_measure_landing() -> void:
	Engine.time_scale = 4.0
	var r: Node2D = (load("res://rooms/showcase/landing.tscn") as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	var h: Hero = r.get("hero") as Hero
	var n: int = 0
	var out: String = "timeout"
	while n < 9000:
		await get_tree().physics_frame
		n += 1
		for a: StringName in [&"move_left", &"move_right", &"jump", &"attack_a", &"parry"]:
			Input.action_release(a)
		if bool(r.get("exit_open")) and h.global_position.x >= 1230.0:
			out = "out"
			break
		var near: IchorEnemy = null
		for e: IchorEnemy in (r.get("spawned") as Array[IchorEnemy]):
			if is_instance_valid(e) and not e.dead and (near == null or absf(e.global_position.x - h.global_position.x) < absf(near.global_position.x - h.global_position.x)):
				near = e
		var goal: float = 1260.0
		if near != null and absf(near.global_position.x - h.global_position.x) < 140.0:
			var d: float = near.global_position.x - h.global_position.x
			goal = near.global_position.x - signf(d) * 28.0
			if near.state == &"tell" and near.state_f == int(near.atk.get("tell_f", 26)) - 4:
				Input.action_press(&"parry")
			elif absf(d) < 44.0 and n % 9 == 0:
				Input.action_press(&"attack_a")
		if goal > h.global_position.x + 6.0:
			Input.action_press(&"move_right")
		elif goal < h.global_position.x - 6.0:
			Input.action_press(&"move_left")
		if h.global_position.x > 584.0 and h.global_position.x < 600.0 and h.is_on_floor():
			Input.action_press(&"jump")  # the gap
	Engine.time_scale = 1.0
	for a: StringName in [&"move_left", &"move_right", &"jump", &"attack_a", &"parry"]:
		Input.action_release(a)
	print("LANDING %s after %d ticks = %.1f s (BOT), hp %d, killed %d" % [out, n, float(n) / 60.0, h.hp, (r.get("spawned") as Array).size()])
	r.set_physics_process(false)
	get_tree().root.remove_child(r)
	r.queue_free()
