extends Node
## Run 37 W: a direct launch of a Snow piece (never the whole game): the room, a bot that walks it (SnowBot), stills, a log line. The probe the
## length table and the person-pace looks use.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://rooms/snow/_build/snow_probe.tscn -- \
##     --out=<abs dir> --scene=res://rooms/snow/trail.tscn --secs=60 --every=240 --x=200 --y=320 --god=1 --style=person|dash|none --at=x:y,x:y
## Prints "SNOW PROBE ..." lines. --at puts him at each spot in turn (settle 60 ticks, one still each) instead of walking.

var out: String = ""
var scene_path: String = "res://rooms/snow/trail.tscn"
var every: int = 0
var secs: float = 60.0
var god: bool = true
var start: Vector2 = Vector2.INF
var style: String = "person"
var spots: Array[Vector2] = []
var kit: String = "grapple"
var reach: bool = false
var r38: bool = false  ## --r38=1: F2 WORLD > R38 SNOW WHOLE on
var life: bool = false  ## --life=1 (Run 41 A): F2 WORLD > R37 SNOW LIFE on (moths, crows, footprints)
var gust_clear: float = -1.0  ## --gust=<s>: every gust zone's clear window (to meet the gust at a chosen spot)
var _t: int = 0
var _n: int = 0
var _room: SnowRoom = null
var _bot: SnowBot = null
var _spot_i: int = 0
var _spot_f: int = 0
var _deaths: int = 0
var _last_hp: int = -1
var _max_x: float = 0.0
var _log_cp: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--god="):
			god = a.substr(6) == "1"
		elif a.begins_with("--x="):
			start.x = float(a.substr(4))
		elif a.begins_with("--y="):
			start.y = float(a.substr(4))
		elif a.begins_with("--style="):
			style = a.substr(8)
		elif a.begins_with("--gust="):
			gust_clear = float(a.substr(7))
		elif a == "--r38=1":
			r38 = true
		elif a == "--life=1":
			life = true
		elif a == "--noenemies":
			SnowRoom.spawn_on = false
		elif a == "--reach=1":
			reach = true
		elif a.begins_with("--kit="):
			kit = a.substr(6)
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	if r38:
		if not F2Tunables.has(SnowRoom.WHOLE_ROW):
			SnowRoom.register_f2()
		F2Tunables.set_value(SnowRoom.WHOLE_ROW, true)
	if life:
		SnowLife.register_f2()
		F2Tunables.set_value(SnowLife.ROW, true)
	CombatConfig.section("r35m")["double_tap_ticks"] = 2  # the bot turns and presses a direction again within a few ticks: that is a double tap = a dash (it made planks into short hops)
	Kit.force_active = 1
	Kit.reset_story()
	for k: String in kit.split(",", false):
		Kit.unlock(StringName(k))
	SnowRoom.scene_handler = func(p: String) -> void: print("SNOW PROBE LEFT ", p)
	if start != Vector2.INF:
		SnowRoom.entry = start
	if gust_clear >= 0.0:
		var dj: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(scene_path.replace("res://rooms/snow/", "res://data/snow/").replace(".tscn", ".json"))) as Dictionary
		for z: Variant in (dj.get("gusts", []) as Array):
			(z as Dictionary)["clear_s"] = gust_clear
		if start != Vector2.INF:
			dj["start_x"] = start.x
			dj["start_y"] = start.y
		SnowRoom.data_override = dj
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as SnowRoom
	if reach:
		await _reach_run()
		return
	if style != "none" and spots.is_empty():
		_bot = SnowBot.new()
		_bot.name = "SnowBot"
		_bot.room = _room
		_bot.style = StringName(style)
		add_child(_bot)


func _physics_process(_d: float) -> void:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		return
	_t += 1
	var h: Hero = _room.hero
	if god:
		h.invulnerable = true
	if _last_hp > 0 and h.hp <= 0:
		_deaths += 1
	_last_hp = h.hp
	_max_x = maxf(_max_x, h.global_position.x)
	if not spots.is_empty():
		_stills(h)
		return
	if every > 0 and _t % every == 0:
		_shot("t%05d" % _t)
	if float(_t) / 60.0 >= secs or (_bot != null and _bot.done):
		_finish(h)


func _stills(h: Hero) -> void:
	if _spot_i >= spots.size():
		get_tree().quit(0)
		return
	_spot_f += 1
	h.global_position = spots[_spot_i]
	h.velocity = Vector2.ZERO
	if _spot_f == 1:  # the screens and the camera there at once (a person arrives by walking: this is the still, not the walk)
		_room.stream.warm(spots[_spot_i].x)
		_room.stream.step(spots[_spot_i].x)
		_room.cam.reset()
	if _spot_f == 70:
		_shot("at_%d_%d" % [int(spots[_spot_i].x), int(spots[_spot_i].y)])
	elif _spot_f > 74:
		_spot_f = 0
		_spot_i += 1


func _finish(h: Hero) -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("SNOW PROBE t=%.1fs x=%d y=%d max_x=%d deaths=%d stills=%d hp=%d/%d sub=%s cps=%s pushed=%d drift=%d" % [float(_t) / 60.0, int(h.global_position.x), int(h.global_position.y),
		int(_max_x), _deaths, _n, h.hp, h.max_hp, _room.sub, ",".join(_room.cps_taken), _room.pushed_px, _room.drifts_total])
	if _bot != null:
		lines.append("SNOW BOT %s" % _bot.report())
		for fl: String in _bot.fail_log:
			lines.append("  " + fl)
	for l: String in lines:
		print(l)
	if out != "":
		var fa: FileAccess = FileAccess.open(out.path_join("probe.txt"), FileAccess.WRITE)
		fa.store_string("\n".join(lines) + "\n")
		fa.close()
	get_tree().quit(0)


func _shot(tag: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
	_n += 1


## --reach=1: how far and how high he gets (the numbers the layout's jumps are drawn to): a running jump alone, with a double jump, with a dash, with both.
func _reach_run() -> void:
	var h: Hero = _room.hero
	h.invulnerable = true
	for mode: String in ["jump", "jump+dj", "jump+dash", "jump+dj+dash", "jump_short"]:
		h.global_position = Vector2(60.0, 320.0)
		h.velocity = Vector2.ZERO
		for i: int in 40:
			await get_tree().physics_frame
		Input.action_press(&"move_right")
		for i: int in 45:
			await get_tree().physics_frame
		var x0: float = h.global_position.x
		var apex: float = 320.0
		Input.action_press(&"jump")
		var f: int = 0
		var left_floor: bool = false
		var did_dj: bool = false
		var did_dash: bool = false
		while f < 200:
			await get_tree().physics_frame
			f += 1
			apex = minf(apex, h.global_position.y)
			if not h.is_on_floor():
				left_floor = true
			if mode == "jump_short" and f == 6:
				Input.action_release(&"jump")
			if mode.contains("dj") and not did_dj and left_floor and h.velocity.y > 0.0 and f > 10:
				Input.action_release(&"jump")
				await get_tree().physics_frame
				Input.action_press(&"jump")
				did_dj = true
			if mode.contains("dash") and not did_dash and left_floor and f > (22 if mode.contains("dj") else 14) and h.velocity.y > -20.0:
				Input.action_press(&"dash")
				await get_tree().physics_frame
				Input.action_release(&"dash")
				did_dash = true
			if left_floor and h.is_on_floor():
				break
		Input.action_release(&"jump")
		Input.action_release(&"move_right")
		print("SNOW REACH %s: dx=%d apex=%d (rise %d) airtime=%d ticks" % [mode, int(h.global_position.x - x0), int(apex), int(320.0 - apex), f])
		for i: int in 30:
			await get_tree().physics_frame
	# the hook: from the first notch's lip at the ring over it
	h.global_position = Vector2(7254.0, -40.0)
	h.velocity = Vector2.ZERO
	_room.cam.reset()
	for i: int in 40:
		await get_tree().physics_frame
	h.grapple.aim_point = Vector2(7415.0, -110.0)
	Input.action_press(&"grapple")
	var released: bool = false
	for f2: int in 200:
		await get_tree().physics_frame
		if f2 == 3:
			Input.action_release(&"grapple")
		if f2 % 5 == 0 or h.grapple.phase == Grapple.PHASE_HOLD:
			print("SNOW HOOK f=%d phase=%s state=%s pos=(%d,%d) v=(%d,%d)" % [f2, String(h.grapple.phase), String(h.state), int(h.global_position.x), int(h.global_position.y), int(h.velocity.x), int(h.velocity.y)])
		if h.grapple.phase == Grapple.PHASE_HOLD and not released:
			released = true
			h.grapple.aim_point = null
			Input.action_press(&"jump")
			Input.action_press(&"move_right")
		if released and f2 > 0 and h.is_on_floor():
			break
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	get_tree().quit(0)
