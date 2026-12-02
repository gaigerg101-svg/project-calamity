extends Node
## Run 19 lane C: a capture-free frame-time pass per stage (the B1 numbers critic): vsync off, no fps cap, no stills; the wall clock between
## frames for SECONDS per stage; p50 / p95 / p99 and frames over 33 ms. God mode, Desire's brain on, DAMAGE x10.
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --disable-vsync --audio-driver Dummy res://tools/r19/stage_perf.tscn -- --set=a|b [--s=60]
##   set a: the Hall (cp1), the Cloister (cp2);  set b: the Fall (cp3), the freeze / ride, the choice / ending
##   set c (Run 21): the sky opening, the landing room (the scenes as GG enters them, the hero idle).  --out=<dir> (default proofs/r19/c)
## Prints "R19C stage" lines and writes proofs/r19/c/stage_perf_<set>.json.

const FINALE: String = "res://rooms/finale/finale.tscn"
var which: String = "a"
var seconds: float = 60.0
var results: Dictionary = {}
var out_dir: String = "res://proofs/r19/c"
var preload_first: bool = false  ## Run 21: --preload runs the title's Preloader to the end first (what a player arriving from the title has)


func _ready() -> void:
	Loadout.persist = false
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			which = a.substr(6)
		elif a.begins_with("--s="):
			seconds = float(a.substr(4))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--preload":
			preload_first = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	if preload_first:
		var pl: Preloader = Preloader.attach(self)
		var waited: int = 0
		while pl != null and not pl.done and waited < 60 * 90:
			await get_tree().process_frame
			waited += 1
		print("R19C preload done=%s after %d frames" % [str(pl != null and pl.done), waited])
	if which == "c":
		await _scene_stage("opening", "res://rooms/finale/opening.tscn")
		await _scene_stage("landing", "res://rooms/showcase/landing.tscn")
	elif which == "a":
		await _stage("hall", 1, "")
		await _stage("cloister", 2, "")
	else:
		await _stage("fall", 3, "")
		await _stage("freeze_ride", 3, "freeze")
		await _stage("choice_ending", 3, "choose")
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(out_dir.path_join("stage_perf_%s.json" % which)), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(results, " "))
		f.close()
	get_tree().quit(0)


## Run 21 lead: a plain scene (the opening, the landing room), the same wall-clock measure as _stage.
func _scene_stage(label: String, path: String) -> void:
	var room: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for i: int in 60:
		await get_tree().process_frame
	var xs: Array[float] = []
	var spikes: Array[String] = []
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	while Time.get_ticks_usec() - t0 < int(seconds * 1000000.0):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - last) / 1000.0
		xs.append(ms)
		if ms > 33.4 and spikes.size() < 24:
			var st: Variant = room.get(&"stage") if &"stage" in room else ""
			spikes.append("%.1f ms @%.2fs stage=%s" % [ms, float(now - t0) / 1000000.0, str(st)])
		last = now
	xs.sort()
	var n: int = xs.size()
	var over: int = 0
	for x: float in xs:
		if x > 33.4:
			over += 1
	var r: Dictionary = {"frames": n, "fps_mean": snappedf(float(n) / seconds, 0.1), "p50_ms": snappedf(xs[n / 2], 0.01), "p95_ms": snappedf(xs[int(n * 0.95)], 0.01),
		"p99_ms": snappedf(xs[int(n * 0.99)], 0.01), "max_ms": snappedf(xs[n - 1], 0.01), "over_33ms": over, "spikes": spikes}
	results[label] = r
	print("R19C stage %s: %s" % [label, JSON.stringify(r)])
	Beats.clear()
	room.get_parent().remove_child(room)
	room.queue_free()
	for i: int in 10:
		await get_tree().process_frame


func _stage(label: String, cp: int, then: String) -> void:
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for i: int in 60:
		await get_tree().process_frame
	if then == "freeze":
		room.call(&"_begin_freeze")
	elif then == "choose":
		room.call(&"_begin_freeze")
		for i: int in 30:
			await get_tree().process_frame
		room.call(&"_set_stage", &"choose")
	var xs: Array[float] = []
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	var spikes: Array[String] = []  ## each frame over 33 ms with the conductor's lines of that frame and the one before (lane B's finding)
	var log_n: int = Music.cond_log_total
	var prev_lines: Array[String] = []
	var starts: Array[String] = []  ## the frame after each conductor start / seam, with its time
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < seconds:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - last) / 1000.0
		xs.append(ms)
		last = now
		var lines: Array[String] = []
		var m: int = Music.cond_log_total
		if m != log_n:
			var sz: int = Music.cond_log.size()
			for k: int in range(maxi(0, sz - (m - log_n)), sz):
				lines.append(Music.cond_log[k])
			log_n = m
		for ln: String in prev_lines:
			if (ln.begins_with("start") or ln.begins_with("seam")) and starts.size() < 40:
				starts.append("%.1f ms: %s" % [ms, ln.substr(0, 60)])  # the frame after the conductor's start (the seek's cost lands here)
		if ms > 33.4 and spikes.size() < 24:
			spikes.append("%.1f ms @%.1fs: %s" % [ms, float(now - t0) / 1000000.0, " | ".join(prev_lines + lines)])
		prev_lines = lines
		if then == "choose" and room.stage == &"choose" and xs.size() == 120:
			room.call(&"_choose", &"killed")
	xs.sort()
	var n: int = xs.size()
	var over: int = 0
	for x: float in xs:
		if x > 33.4:
			over += 1
	var r: Dictionary = {"frames": n, "fps_mean": snappedf(float(n) / seconds, 0.1), "p50_ms": snappedf(xs[n / 2], 0.01), "p95_ms": snappedf(xs[int(n * 0.95)], 0.01),
		"p99_ms": snappedf(xs[int(n * 0.99)], 0.01), "max_ms": snappedf(xs[n - 1], 0.01), "over_33ms": over, "spikes": spikes, "conductor_starts": starts}
	results[label] = r
	print("R19C stage %s: %s" % [label, JSON.stringify(r)])
	Beats.clear()
	room.get_parent().remove_child(room)
	room.queue_free()
	for i: int in 10:
		await get_tree().process_frame
