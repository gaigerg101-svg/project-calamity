extends Node
## Run 36 lane L (item 7 / the frame-time number in every head): the Forest or the Deep walked at run speed (the hero is moved 4 px a physics tick along the walk
## line, god mode), the wall clock between frames per 320 px segment: p50 / p95 / max in ms and the lights touching the view. Windowed only (lights
## don't draw headless), vsync off, no other Godot running:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --disable-vsync --audio-driver Dummy res://tools/r36/l_perf.tscn -- --area=deep --dark=1 --out=res://proofs/r36/l/perf
## Prints "R36 PERF" lines and writes <out>/perf_<area>_dark<0|1>.json.

var area: String = "deep"
var dark: bool = true
var out_dir: String = "res://proofs/r36/l/perf"
var room: ForestRoom = null
var times: Array[float] = []
var seg_of: Array[int] = []
var last_us: int = 0
var _on_screen: Dictionary[int, int] = {}


func _ready() -> void:
	Loadout.persist = false
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--area="):
			area = a.substr(7)
		elif a.begins_with("--dark="):
			dark = a.substr(7) == "1"
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	CheatsPage.register_f2()
	ForestRoom.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(DarkGlow.ROW, dark)
	Kit.force_active = 1
	Kit.reset_story()
	var path: String = DeepForest.SCENE if area == "deep" else "res://rooms/forest/forest.tscn"
	room = (load(path) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await get_tree().physics_frame
	room.hero.global_position = Vector2(40.0, 300.0)
	last_us = Time.get_ticks_usec()


func _process(_d: float) -> void:
	if room == null or room.hero == null:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - last_us) / 1000.0
	last_us = now
	var x: float = room.hero.global_position.x
	var seg: int = int(x / 320.0)
	times.append(ms)
	seg_of.append(seg)
	var dg: DarkGlow = room.get_node_or_null(^"DarkGlow") as DarkGlow
	if dg != null:
		_on_screen[seg] = maxi(int(_on_screen.get(seg, 0)), dg.on_screen)
	if x >= room.room_w - 60.0 or times.size() > 9000:
		_finish()


func _physics_process(_d: float) -> void:
	if room == null or room.hero == null:
		return
	var h: Hero = room.hero
	h.global_position = Vector2(h.global_position.x + 4.0, minf(h.global_position.y, 316.0))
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
	var per: Dictionary = {}
	var by: Dictionary = {}
	for i: int in times.size():
		if i < 30:
			continue  # the first frames build the room (the landing beat, never mid-run)
		var k: int = seg_of[i]
		if not by.has(k):
			by[k] = [] as Array[float]
		(by[k] as Array[float]).append(times[i])
	var worst: float = 0.0
	for k: int in by.keys():
		var a: Array[float] = by[k] as Array[float]
		per[str(k * 320)] = {"p50": snappedf(_pct(a, 0.5), 0.01), "p95": snappedf(_pct(a, 0.95), 0.01), "max": snappedf(_pct(a, 1.0), 0.01), "lights": int(_on_screen.get(k, 0)), "n": a.size()}
		worst = maxf(worst, _pct(a, 0.95))
	var all: Array[float] = times.slice(30)
	var res: Dictionary = {"area": area, "dark": dark, "p50": snappedf(_pct(all, 0.5), 0.01), "p95": snappedf(_pct(all, 0.95), 0.01), "p99": snappedf(_pct(all, 0.99), 0.01), "max": snappedf(_pct(all, 1.0), 0.01), "worst_segment_p95": snappedf(worst, 0.01), "segments": per}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(out_dir) + "/perf_%s_dark%d.json" % [area, 1 if dark else 0], FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	print("R36 PERF ", JSON.stringify(res))
	get_tree().quit(0)
