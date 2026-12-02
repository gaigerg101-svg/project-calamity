extends Node
## Run 37 lane A item 7 (the frame-time number in every head): a Snow scene walked at run speed (the hero is placed 4 px a physics tick along the walk line, found by a ray; the Falls is
## climbed in 3 px steps), god mode; the wall clock between frames per sub-area (room.sub): p50 / p95 / p99 / max in ms, the lights touching the view, the flakes drawn. Windowed only (lights
## don't draw headless), vsync off, no other Godot running:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --disable-vsync --audio-driver Dummy res://tools/r37a/snow_perf.tscn -- --scene=trail --out=res://proofs/r37/a/perf
## Prints "R37A PERF" and writes <out>/perf_<scene>.json.

var scene: String = "trail"
var off: bool = false  ## --off=1: the four R37 A rows OFF (the cost of the look = this run minus that one)
var out_dir: String = "res://proofs/r37/a/perf"
var room: SnowRoom = null
var times: Array[float] = []
var subs: Array[String] = []
var last_us: int = 0
var lights_max: Dictionary = {}
var _tick: int = 0
var _y: float = 0.0
var _x: float = 0.0


func _ready() -> void:
	Loadout.persist = false
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--off="):
			off = a.substr(6) == "1"
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	SnowLook.register_f2()
	if off:
		for id: StringName in [&"r37a_snow_look", &"r37a_snowfall", &"r37a_snow_aurora", &"r37a_snow_light"]:
			F2Tunables.set_value(id, false)
	Kit.force_active = 1
	Kit.reset_story()
	room = (load("res://rooms/snow/%s.tscn" % scene) as PackedScene).instantiate() as SnowRoom
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await get_tree().physics_frame
	_x = 60.0
	_y = 300.0 if scene != "falls" else 300.0
	room.hero.global_position = Vector2(_x, _y)
	last_us = Time.get_ticks_usec()


func _floor_y(x: float, fallback: float) -> float:
	var space: PhysicsDirectSpaceState2D = room.get_world_2d().direct_space_state
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(x, fallback - 140.0), Vector2(x, fallback + 260.0), Actor.L_WORLD | Actor.L_ONEWAY)
	var r: Dictionary = space.intersect_ray(q)
	return float(r["position"].y) - 1.0 if not r.is_empty() else fallback


func _process(_d: float) -> void:
	if room == null or room.hero == null:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - last_us) / 1000.0
	last_us = now
	times.append(ms)
	var sub: String = room.sub if room.sub != "" else scene
	subs.append(sub)
	var sl: SnowLights = room.get_node_or_null(^"SnowLights") as SnowLights
	if sl != null:
		lights_max[sub] = maxi(int(lights_max.get(sub, 0)), sl.on_screen)
	var done: bool = (scene == "falls" and _y <= -1600.0) or (scene != "falls" and _x >= room.room_w - 80.0) or times.size() > 12000
	if done:
		_finish()


func _physics_process(_d: float) -> void:
	if room == null or room.hero == null:
		return
	_tick += 1
	var h: Hero = room.hero
	if scene == "falls":
		_y -= 3.0
		h.global_position = Vector2(300.0, _y)
	else:
		_x += 4.0
		h.global_position = Vector2(_x, _floor_y(_x, h.global_position.y))
	h.velocity = Vector2.ZERO


func _pct(a: Array[float], p: float) -> float:
	if a.is_empty():
		return 0.0
	var s: Array[float] = a.duplicate()
	s.sort()
	return s[clampi(int(float(s.size() - 1) * p), 0, s.size() - 1)]


func _finish() -> void:
	set_process(false)
	set_physics_process(false)
	var by: Dictionary = {}
	for i: int in times.size():
		if i < 40:
			continue  # the first frames build the room (the landing beat, never mid-run)
		var k: String = subs[i]
		if not by.has(k):
			by[k] = [] as Array[float]
		(by[k] as Array[float]).append(times[i])
	var per: Dictionary = {}
	var worst: float = 0.0
	for k: String in by.keys():
		var a: Array[float] = by[k] as Array[float]
		per[k] = {"p50": snappedf(_pct(a, 0.5), 0.01), "p95": snappedf(_pct(a, 0.95), 0.01), "p99": snappedf(_pct(a, 0.99), 0.01), "max": snappedf(_pct(a, 1.0), 0.01), "lights": int(lights_max.get(k, 0)), "n": a.size()}
		worst = maxf(worst, _pct(a, 1.0))
	var res: Dictionary = {"scene": scene, "look_off": off, "worst_frame_ms": snappedf(worst, 0.01), "subs": per}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(out_dir) + "/perf_%s%s.json" % [scene, "_off" if off else ""], FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print("R37A PERF ", JSON.stringify(res))
	get_tree().quit(0)
