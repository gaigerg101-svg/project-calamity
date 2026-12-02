extends Node
## Run 28 W: the join proof's strip (LANE_RULES "the loop" 5): rooms/forest/join_village.tscn, art ON, the room's bot runs right from the
## Forest's last screens into the greybox Village; a still every 5 physics ticks (12 fps) from ~2.5 s before the threshold wall to the
## Village's lanterns, each frame's wall time logged. Writes <out>/f_NNN.png + strip.json; prints "R28W STRIP n worst=..".
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/w_join_strip.tscn -- --out=<abs dir>

const SCENE: String = "res://rooms/forest/join_village.tscn"
var scene_path: String = SCENE
const FROM_LEFT: float = 3480.0  ## the camera's left when the strip starts (the wall starts at 3950: ~2.3 s at run speed)
const TO_X: float = 6000.0  # into the Village far enough to see its painted roofs and mast

var out: String = ""
var r: ForestRoom = null
var n: int = 0
var f: int = 0
var times: Array[float] = []
var last_us: int = 0
var shooting: bool = false
var done: bool = false
var grades: Array[String] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestChunk.spawn_on = false  # a join proof: the space alone (an enemy's key-cap lesson sat over the strip)
	ForestRoom.register_f2()
	F2Tunables.set_value(ForestRoom.ART_ROW, true)
	r = (load(scene_path) as PackedScene).instantiate() as ForestRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.hero.invulnerable = true
	last_us = Time.get_ticks_usec()


func _process(_d: float) -> void:
	if r == null or done:
		return
	var now: int = Time.get_ticks_usec()
	if shooting:
		times.append(float(now - last_us) / 1000.0)
	last_us = now


func _physics_process(_d: float) -> void:
	if r == null or done:
		return
	f += 1
	r.bot_tick()
	var left: float = r.cam.get_screen_center_position().x - 320.0
	if not shooting and left >= FROM_LEFT:
		shooting = true
	if shooting and f % 5 == 0:
		_shot()
	if r.hero.global_position.x >= TO_X or f > 60 * 40:
		_finish()


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out.path_join("f_%03d.png" % n))
	grades.append("%d x=%d grade=%s" % [n, int(r.hero.global_position.x), str(r.grade_now)])
	n += 1


func _finish() -> void:
	done = true
	var s: Array[float] = times.duplicate()
	s.sort()
	var worst: float = s[s.size() - 1] if s.size() > 0 else 0.0
	var fa: FileAccess = FileAccess.open(out.path_join("strip.json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify({"frames": n, "worst_ms": worst, "p95_ms": s[int(float(s.size()) * 0.95)] if s.size() > 0 else 0.0,
		"stream_log": r.stream.log, "grades": grades}, " "))
	fa.close()
	print("R28W STRIP %d worst=%.1f stream=%s" % [n, worst, str(r.stream.log)])
	get_tree().quit(0)
