extends Node
## Run 28 W: the Forest walked by its own bot seam (ForestRoom.bot_tick: run, climb screen 3, over the giant, on to the far edge), windowed,
## god mode, every frame's wall time logged. Prints "R28W PROBE ..." and writes <out>/probe.json: reached the edge?, seconds, stuck spans
## (> 3 s without 8 px of progress), worst frame, frames > 50 ms, the worst frame near each chunk change, the first frames.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r28/w_forest_probe.tscn -- --out=<abs dir>

const SCENE: String = "res://rooms/forest/forest.tscn"
const MAX_F: int = 60 * 70

var out: String = ""
var r: ForestRoom = null
var frames: Array[float] = []
var cur: Array[int] = []
var last_us: int = 0
var f: int = 0
var best_x: float = -1.0e9
var best_f: int = 0
var stuck: Array[String] = []
var done: bool = false
var t0_us: int = 0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	ForestRoom.register_f2()
	F2Tunables.set_value(ForestRoom.ART_ROW, not OS.get_cmdline_user_args().has("--greybox"))
	ForestChunk.spawn_on = not OS.get_cmdline_user_args().has("--noenemies")
	if not OS.get_cmdline_user_args().has("--cold"):
		ForestRoute.warm()  # as lane O's awakening does when it starts
		for i: int in 180:
			await get_tree().process_frame
		ForestRoute._collect()
	t0_us = Time.get_ticks_usec()
	var ps: PackedScene = load(SCENE) as PackedScene
	print("R28W LOADED %.0f" % (float(Time.get_ticks_usec() - t0_us) / 1000.0))
	r = ps.instantiate() as ForestRoom
	print("R28W INSTANCED %.0f" % (float(Time.get_ticks_usec() - t0_us) / 1000.0))
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.hero.invulnerable = true
	frames.append(float(Time.get_ticks_usec() - t0_us) / 1000.0)  # the scene's setup (frame 0)
	print("R28W SETUP ", r.setup_marks)
	cur.append(0)
	last_us = Time.get_ticks_usec()


func _process(_d: float) -> void:
	if r == null or done:
		return
	var now: int = Time.get_ticks_usec()
	frames.append(float(now - last_us) / 1000.0)
	last_us = now
	cur.append(r.stream.current)


func _physics_process(_d: float) -> void:
	if r == null or done:
		return
	f += 1
	r.bot_tick()
	var x: float = r.hero.global_position.x
	if x > best_x + 8.0:
		best_x = x
		best_f = f
	elif f - best_f > 180 and stuck.size() < 20 and (stuck.is_empty() or not stuck[stuck.size() - 1].begins_with("f%d" % best_f)):
		stuck.append("f%d stuck at %s" % [best_f, str(r.hero.global_position.round())])
		best_f = f
	if r.left or f >= MAX_F:
		_finish()


func _finish() -> void:
	done = true
	var play: Array[float] = frames.slice(4)
	var s: Array[float] = play.duplicate()
	s.sort()
	var worst: float = s[s.size() - 1] if s.size() > 0 else 0.0
	var p95: float = s[int(float(s.size()) * 0.95)] if s.size() > 0 else 0.0
	var over: int = 0
	for v: float in play:
		if v > 50.0:
			over += 1
	var joins: Array[String] = []
	for j: int in range(1, cur.size()):
		if cur[j] != cur[j - 1]:
			var wj: float = 0.0
			for q: int in range(maxi(4, j - 3), mini(frames.size(), j + 4)):
				wj = maxf(wj, frames[q])
			joins.append("s%d->s%d %.1f ms" % [cur[j - 1], cur[j], wj])
	var worst_at: Array[String] = []
	for j: int in range(4, frames.size()):
		if frames[j] > 40.0:
			worst_at.append("frame %d (s%d) %.0f ms" % [j, cur[j], frames[j]])
	var res: Dictionary = {"worst_at": worst_at, "reached": r.left, "seconds": snappedf(float(f) / 60.0, 0.1), "x": r.hero.global_position.x, "room_w": r.room_w,
		"setup_ms": frames[0], "first_frames_ms": frames.slice(1, 4), "p95_ms": p95, "worst_ms": worst, "over_50": over, "joins": joins,
		"stuck": stuck, "stream_log": r.stream.log, "stalls": r.stream.stalls}
	var fa: FileAccess = FileAccess.open(out.path_join("probe.json"), FileAccess.WRITE)
	fa.store_string(JSON.stringify(res, " "))
	fa.close()
	print("R28W PROBE reached=%s seconds=%.1f x=%d setup=%.0f first=%s p95=%.2f worst=%.1f over50=%d stalls=%d stuck=%d joins=%s worst_at=%s" % [str(r.left), float(f) / 60.0,
		int(r.hero.global_position.x), frames[0], str(frames.slice(1, 4)), p95, worst, over, r.stream.stalls, stuck.size(), str(joins), str(worst_at.slice(0, 6))])
	get_tree().quit(0)
