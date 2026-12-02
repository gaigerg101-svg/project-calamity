extends Node
## Run 27 lane S: the spar's strip. Plays rooms/story/street.tscn windowed at 640x360 with a scripted player (walk, one blow, parry the gold
## a few ticks before her thrust lands, pick a class) and saves every 5th tick (12 fps) as NNNN.png + frames.json (per frame: the tick, the
## stage, the camera). Also prints the numbers: ticks per stage, worst frame time, his lowest HP.
##   python tools/godot_slot.py --timeout 290 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r27/s_spar_capture.tscn -- --out=<abs dir> [--pick=magic] [--every=5] [--max_f=3000] [--hurt=1]
## --hurt=1: never parries (she takes him to 1 HP: the spar_stop path).

const ROOM: String = "res://rooms/story/street.tscn"

var out: String = ""
var pick: String = "magic"
var every: int = 5
var max_f: int = 3000
var hurt: bool = false
var index: Array[Dictionary] = []
var room: StorySpar = null
var f: int = 0
var stage_ticks: Dictionary = {}
var worst_ms: float = 0.0
var hp_min: int = 99
var _last_us: int = 0
var _pressed: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	Chain.chain_path = "user://tests/r27_s_capture_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--pick="):
			pick = a.substr(7)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--max_f="):
			max_f = int(a.substr(8))
		elif a.begins_with("--hurt="):
			hurt = a.substr(7) == "1"
	if out == "":
		push_error("s_spar_capture: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Loadout.xp = 0  # the critic: LV 1 and an empty purse, as BEGIN starts
	Inventory.add_ichor(-Inventory.ichor())
	Story.active = true  # the BEGIN story: he walks in from the left end
	var ps: PackedScene = load(ROOM) as PackedScene  # loaded first (lane T preloads the scene and W's space at home tick 30): the timed part is ours
	load("res://rooms/story/spaces/street.tscn")
	load("res://game/npc/seren_spar.tscn")
	var warm: Node = (load("res://game/actors/hero.tscn") as PackedScene).instantiate()  # the title builds one hidden hero (lane T): so do we
	get_tree().root.add_child(warm)
	await get_tree().physics_frame
	warm.free()
	await get_tree().process_frame
	var t0: int = Time.get_ticks_usec()
	room = ps.instantiate() as StorySpar
	var t1: int = Time.get_ticks_usec()
	room.name = "World"
	get_tree().root.add_child(room)
	var t2: int = Time.get_ticks_usec()
	print("R27 S SPAR instantiate_ms=%.1f add_child(_ready)_ms=%.1f" % [float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0])
	get_tree().current_scene = room
	room.spar_done.connect(func(_k: StringName) -> void: pass)
	await get_tree().process_frame
	var first_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	_last_us = Time.get_ticks_usec()
	while f < max_f:
		await get_tree().physics_frame
		f += 1
		var now: int = Time.get_ticks_usec()
		if f > 5:
			worst_ms = maxf(worst_ms, float(now - _last_us) / 1000.0)
		_last_us = now
		stage_ticks[String(room.stage)] = int(stage_ticks.get(String(room.stage), 0)) + 1
		hp_min = mini(hp_min, room.hero.hp)
		if hurt or room.stage == &"pick":
			_play()
		else:
			room.bot_tick(self)  # the walkthrough's seam: the room plays its own lessons
		if f % every == 0:
			await _shot()
		if room._done_emitted and room.stage_f > 40:
			break
	for a: StringName in _pressed.keys():
		Input.action_release(a)
	room.bot_release()
	var fj: FileAccess = FileAccess.open(out.path_join("frames.json"), FileAccess.WRITE)
	if fj != null:
		fj.store_string(JSON.stringify({"frames": index}, " "))
		fj.close()
	Story.active = false
	print("R27 S SPAR first_frame_ms=%.1f parts=%s" % [first_ms, StorySpar.prof])
	print("R27 S SPAR stages=%s worst_ms=%.1f hp_min=%d lessons=%s stopped=%s pick=%s lines=%s ticks=%d" % [stage_ticks, worst_ms, hp_min, room.lessons_done, room.stopped, room.picked, room.lines_said, f])
	get_tree().quit(0)


func _hold(a: StringName, on: bool) -> void:
	if on and not _pressed.has(a):
		Input.action_press(a)
		_pressed[a] = true
	elif not on and _pressed.has(a):
		Input.action_release(a)
		_pressed.erase(a)


func _tap(a: StringName) -> void:
	Input.action_press(a)
	_pressed[a] = true


func _play() -> void:
	for a: StringName in [&"attack_a", &"parry", &"weapon_1", &"weapon_2", &"weapon_3"]:
		if _pressed.has(a):
			_hold(a, false)
	var h: Hero = room.hero
	var s: SerenSpar = room.seren
	var dx: float = s.global_position.x - h.global_position.x
	match room.stage:
		&"lesson":
			var id: String = room.LESSONS[room.lesson]
			if id == "drift":
				_hold(&"move_right", room.stage_f < 40)
			elif id == "attack":
				_hold(&"move_right", absf(dx) > 40.0)
				_hold(&"move_left", false)
				if absf(dx) <= 44.0 and room.stage_f % 20 == 0:
					_tap(&"attack_a")
			elif id == "parry":
				_hold(&"move_right", false)
				if absf(dx) < 50.0:
					_hold(&"move_left", true)
				else:
					_hold(&"move_left", false)
				if not hurt and s.state == &"tell" and s.state_f == maxi(int(s.atk.get("tell_f", 30)), 15) - 6:
					_tap(&"parry")
		&"pick":
			_hold(&"move_left", false)
			_hold(&"move_right", false)
			if room.stage_f == 100:
				var i: int = ClassPick.order().find(StringName(pick))
				_tap(StringName("weapon_%d" % (i + 1)))
		_:
			_hold(&"move_left", false)
			_hold(&"move_right", false)


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var name: String = "%04d.png" % index.size()
	img.save_png(out.path_join(name))
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var tl: Vector2 = ct.affine_inverse() * Vector2.ZERO
	index.append({"file": name, "tick": f, "stage": String(room.stage), "room": "street", "stop": "t%d" % f, "cam_left": roundi(tl.x), "cam_top": roundi(tl.y), "floor_y": int(room.floor_y)})
