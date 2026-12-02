extends Node
## Run 56 lane T (ANSWERS 6, the lead 16:15): the Forest's first meetings MEASURED, and the Forest's reader grids (the slow film runs past
## these spots). A deterministic probe, no bot: JUMP TO a Forest beat (data/test/jumps.json: forest_wake, forest_shrine, forest_bloom,
## forest_pit), then one of three scripted players, REAL damage (every hurt is counted, then his hp is put back: he never dies):
##   a = stands still and does nothing; b = steps back (45 ticks, away from the nearest enemy) after the first hurt, then stands;
##   c = presses the taught key: the wake: walks to the Mawroot and attacks every 18 ticks within 40 px; the shrine: walks to it and holds Q;
##       the Bloom: F when a gold seed is within 26 px; the pit: runs right and dashes 24 px before the lip.
## The subject: the wake starts when ForestLevel.wake_f >= 0 (he walks right until then); the others are on screen at the beat's start.
## From then: --ticks (600) ticks; a 1x still every 30 ticks into --out/<beat>_<player>/<tick>_forest_<beat>.png (tick 0 = the subject on
## screen; the lesson grids' input: tools/r56t/lesson_strips.py). --entry=1: the mean luminance of every frame of the beat's first 150 ticks
## (S5: the black frame at the Forest's entry; > 36 ticks under 8 is a defect).
## Prints "R56T PROBE {json}": hurts, the first tell tick, tells, the seeds' flights (ticks), the caps seen (tick, lesson, screen rect),
## the enemies on screen at each still, the first right press, the subject's state at the end.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60
##       res://tools/r56t/forest_probe.tscn -- --beat=forest_bloom --player=a --out=<abs dir> [--f2.r56_tutorial=on] [--entry=1] [--nocap=1]

const BEATS: Array[String] = ["forest_wake", "forest_shrine", "forest_bloom", "forest_pit"]

var beat: String = "forest_bloom"
var player: String = "a"
var ticks: int = 600
var out_dir: String = ""
var entry: bool = false
var nocap: bool = false
var take_dash: bool = false  ## F4 re-measured (18:40): from forest_climb, he stands on DASH_SPOT (the dash's own unlock queues its cap), then at the pit
var pins: Dictionary = {}
var level: ForestLevel = null
var hero: Hero = null
var t: int = -1  ## ticks since the subject came on screen (-1 = not yet)
var res: Dictionary = {}
var _hurt_f: int = -1
var _back_f: int = 0
var _seeds: Dictionary = {}  ## instance id -> spawn tick
var _pressed: Array[StringName] = []


var driver: bool = false  ## the launcher (the scene) makes a driver under the root: JUMP TO changes the scene, the driver outlives it


func _ready() -> void:
	if not driver:
		set_physics_process(false)
		var d: Node = Node.new()
		d.set_script(load("res://tools/r56t/forest_probe.gd"))
		d.set(&"driver", true)
		d.name = "R56TProbe"
		get_tree().root.add_child.call_deferred(d)
		return
	set_physics_process(false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beat="):
			beat = a.substr(7)
		elif a.begins_with("--player="):
			player = a.substr(9)
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--entry=1":
			entry = true
		elif a == "--nocap=1":
			nocap = true
		elif a == "--take_dash=1":
			take_dash = true
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] in ["true", "on", "1"]
	res = {"beat": beat, "player": player, "pins": pins.keys().map(func(k: Variant) -> String: return "%s=%s" % [k, pins[k]]),
		"hurts": 0, "first_tell": -1, "tells": 0, "seeds": [], "caps": {}, "on_screen": [], "first_press": -1, "entry_lum": [], "dark_ticks": 0}
	seed(1)
	await get_tree().process_frame
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	Events.hero_hurt.connect(func(_p: Vector2, _d: int) -> void:
		res["hurts"] = int(res["hurts"]) + 1
		if _hurt_f < 0:
			_hurt_f = t)
	if not JumpTo.go(get_tree(), beat):
		_end("FAIL: no beat " + beat)
		return
	var lum_f: int = 0
	for i: int in 900:  # the level, its hero, the beat's spot
		await get_tree().physics_frame
		if entry and lum_f < 150:
			_lum(lum_f)
			lum_f += 1
		var cs: Node = get_tree().current_scene
		level = cs.get(&"level") as ForestLevel if cs != null and &"level" in cs else null
		if level != null and level.hero != null and is_instance_valid(level.hero) and i > 60:
			break
	if level == null or level.hero == null:
		_end("FAIL: no ForestLevel")
		return
	hero = level.hero
	if take_dash:
		hero.global_position = ForestLevel.DASH_SPOT
		hero.velocity = Vector2.ZERO
		for i: int in 60:
			await get_tree().physics_frame
			if Kit.has(&"dash"):
				break
		res["dash_taken"] = Kit.has(&"dash")
		for i: int in 240:  # Desire's line after the dash: the cap waits for it
			await get_tree().physics_frame
		hero.global_position = Vector2(ForestLevel.PIT_X0 - 120.0, 300.0)
		hero.velocity = Vector2.ZERO
		for i: int in 20:
			await get_tree().physics_frame
	F2Tunables.set_value(CheatsPage.GOD, false)
	if not nocap:
		DirAccess.make_dir_recursive_absolute(_dir())
	set_physics_process(true)


func _dir() -> String:
	return out_dir.path_join("%s_%s" % [beat, player])


func _lum(f: int) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var small: Image = img.duplicate() as Image
	small.resize(32, 18, Image.INTERPOLATE_BILINEAR)
	var s: float = 0.0
	for y: int in 18:
		for x: int in 32:
			var c: Color = small.get_pixel(x, y)
			s += (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255.0
	var m: float = s / 576.0
	(res["entry_lum"] as Array).append(snappedf(m, 0.1))
	if m < 8.0 and f > 0:
		res["dark_ticks"] = int(res["dark_ticks"]) + 1


func _physics_process(_d: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if hero.hp < hero.max_hp:
		hero.hp = hero.max_hp  # real damage, counted; he never dies inside a probe
	if t < 0:
		var on: bool = level.wake_f >= 0 if beat == "forest_wake" else true
		if take_dash and player == "a" and hero.global_position.x < ForestLevel.PIT_X0 - 70.0:
			_hold(&"move_right", true)  # up to the pit's lip, where the DASH cap waits (at_dash_gap: within 90 px, facing it)
			return
		if not on:
			_hold(&"move_right", true)
			return
		_hold(&"move_right", false)
		t = 0
	_play()
	_watch()
	if t % 30 == 0:
		_still()
	t += 1
	if t > ticks:
		_end("")


func _hold(a: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(a):
		Input.action_press(a)
	elif not on and Input.is_action_pressed(a):
		Input.action_release(a)


func _tap(a: StringName) -> void:
	Input.action_press(a)
	if int(res["first_press"]) < 0:
		res["first_press"] = t
	_pressed.append(a)


func _release_taps() -> void:
	for a: StringName in _pressed:
		Input.action_release(a)
	_pressed.clear()


func _nearest_enemy() -> IchorEnemy:
	var best: IchorEnemy = null
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and is_instance_valid(e) and not e.dead and (best == null or absf(e.global_position.x - hero.global_position.x) < absf(best.global_position.x - hero.global_position.x)):
			best = e
	return best


func _play() -> void:
	_release_taps()
	var e: IchorEnemy = _nearest_enemy()
	match player:
		"b":
			if _hurt_f >= 0 and _back_f < 45:
				_back_f += 1
				var away: StringName = &"move_left" if e != null and e.global_position.x > hero.global_position.x else &"move_right"
				_hold(away, true)
			else:
				_hold(&"move_left", false)
				_hold(&"move_right", false)
		"c":
			match beat:
				"forest_wake":
					if e != null and level.wake_f > 200:  # after the camera has come home
						var dx: float = e.global_position.x - hero.global_position.x
						_hold(&"move_right", dx > 40.0)
						_hold(&"move_left", dx < -40.0)
						if absf(dx) <= 44.0 and t % 18 == 0:
							_tap(&"attack_a")
				"forest_shrine":
					var dx2: float = ForestLevel.SHRINE_X - hero.global_position.x
					_hold(&"move_right", dx2 > 30.0)
					_hold(&"interact", absf(dx2) < 80.0)
				"forest_bloom":
					for n: Node in _seed_nodes():
						var s: Node2D = n as Node2D
						if s != null and s.global_position.distance_to(hero.global_position + Vector2(0, -20)) < 26.0:
							_tap(&"parry")
							break
				"forest_pit":
					_hold(&"move_right", true)
					if hero.global_position.x > ForestLevel.PIT_X0 - 24.0 and hero.global_position.x < ForestLevel.PIT_X0 and hero.state != &"dash":
						_tap(&"dash")


func _seed_nodes() -> Array[Node]:
	var out: Array[Node] = []
	for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
		if n is GoldSeed and is_instance_valid(n):
			out.append(n)
	return out


func _watch() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and is_instance_valid(e) and e.state == &"tell" and e.state_f == 1:
			res["tells"] = int(res["tells"]) + 1
			if int(res["first_tell"]) < 0:
				res["first_tell"] = t
	if beat == "forest_bloom" and t % 2 == 0:
		var live: Dictionary = {}
		for s: Node in _seed_nodes():
			live[s.get_instance_id()] = true
			if not _seeds.has(s.get_instance_id()):
				_seeds[s.get_instance_id()] = t
		for id: int in _seeds.keys():
			if not live.has(id):
				(res["seeds"] as Array).append(t - int(_seeds[id]))
				_seeds.erase(id)
	if t % 10 == 0:
		for c: Node in get_tree().get_nodes_in_group(&"key_cap"):
			var k: OpeningKeyPrompt = c as OpeningKeyPrompt
			if k != null and k.is_visible_in_tree() and k.lesson_id != "":
				var caps: Dictionary = res["caps"] as Dictionary
				if not caps.has(k.lesson_id):
					caps[k.lesson_id] = {"first": t, "last": t, "n": 0, "at": [int(k.position.x), int(k.position.y)]}
				(caps[k.lesson_id] as Dictionary)["last"] = t
				(caps[k.lesson_id] as Dictionary)["n"] = int((caps[k.lesson_id] as Dictionary)["n"]) + 1


func _still() -> void:
	var seen: int = 0
	var cam: Camera2D = get_viewport().get_camera_2d()
	var cx: float = cam.get_screen_center_position().x if cam != null else hero.global_position.x
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and is_instance_valid(e) and not e.dead and absf(e.global_position.x - cx) < 320.0:
			seen += 1
	(res["on_screen"] as Array).append([t, seen])
	if nocap:
		return
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_dir().path_join("%06d_forest_%s.png" % [t, beat.trim_prefix("forest_")]))


func _end(why: String) -> void:
	set_physics_process(false)
	for a: StringName in [&"move_left", &"move_right", &"interact", &"attack_a", &"parry", &"dash"]:
		Input.action_release(a)
	res["why"] = why
	if level != null and is_instance_valid(level):
		res["log"] = level.log
	print("R56T PROBE " + JSON.stringify(res))
	get_tree().quit(1 if why != "" else 0)
