extends Node2D
## Run 28 W spike (throwaway, not game code): can 6 connected screens stream with no frame over the limit?
## A camera runs right across the 6 greybox chunks at the hero's run speed (data/tuning/hero.tres run_speed_px_s),
## climbs the tall screen 3, reaches the far end, then runs all the way back (the back-track re-streams freed chunks).
## Mode from env W_SPIKE_MODE: "all" = every chunk loaded and instanced before the first frame;
## "stream" = ResourceLoader.load_threaded_request one screen ahead (either way), instanced when loaded, freed 2 behind.
## Every frame's wall time is logged; the summary JSON goes to proofs/r28/w/spike/<mode>_<n>.json.
## Run: CALAMITY_RUN_DIR=r28 W_SPIKE_MODE=stream python tools/godot_slot.py --timeout 120 -- --path . res://tools/r28/w_stream_spike.tscn

var CHUNK_FMT: String = "res://tools/r28/w_stream_spike/chunk_%d.tscn"  ## "_baked" chunks when W_SPIKE_BAKED=1
const SCREENS: int = 6
const OUT_DIR: String = "res://proofs/r28/w/spike"
const IDLE_S: float = 1.0

var mode: String = "stream"
var run_speed: float = 208.0
var cam: Camera2D = null
var chunks: Dictionary[int, Node2D] = {}
var requested: Dictionary[int, bool] = {}
var frames: Array[float] = []          ## ms per frame
var frame_cur: Array[int] = []         ## the camera's screen per frame
var events: Array[String] = []
var stalls: int = 0                    ## frames where the camera's own screen was not instanced yet
var t_start_us: int = 0
var last_us: int = 0
var setup_ms: float = 0.0
var elapsed: float = 0.0
var phase: int = 0                     ## 0 idle, 1 run right, 2 idle, 3 run left, 4 idle, 5 done
var phase_t: float = 0.0
var peak: Dictionary[String, float] = {"static_mb": 0.0, "tex_mb": 0.0, "vid_mb": 0.0, "nodes": 0.0}
var join_frames: Array[float] = []     ## the worst frame within +-3 frames of a screen change


func _ready() -> void:
	var t0: int = Time.get_ticks_usec()
	mode = OS.get_environment("W_SPIKE_MODE") if OS.get_environment("W_SPIKE_MODE") != "" else "stream"
	if OS.get_environment("W_SPIKE_BAKED") == "1":
		CHUNK_FMT = "res://tools/r28/w_stream_spike/chunk_%d_baked.tscn"
		mode += "_baked"
	var tun: Resource = load("res://data/tuning/hero.tres")
	if tun != null and tun.get("run_speed_px_s") != null:
		run_speed = float(tun.get("run_speed_px_s"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var cm: CanvasModulate = CanvasModulate.new()
	cm.color = Color(0.62, 0.6, 0.7)
	add_child(cm)
	cam = Camera2D.new()
	cam.position = Vector2(320.0, 180.0)
	add_child(cam)
	cam.make_current()
	if mode.begins_with("all"):
		for i: int in SCREENS:
			_instance(i, load(CHUNK_FMT % i) as PackedScene)
	else:
		for i: int in [0, 1]:
			_instance(i, load(CHUNK_FMT % i) as PackedScene)
	setup_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	events.append("setup %.1f ms mode=%s run_speed=%.1f" % [setup_ms, mode, run_speed])
	t_start_us = Time.get_ticks_usec()
	last_us = t_start_us


func _instance(i: int, ps: PackedScene) -> void:
	var t0: int = Time.get_ticks_usec()
	var n: Node2D = ps.instantiate() as Node2D
	add_child(n)
	chunks[i] = n
	events.append("f%d instance %d %.1f ms (ready %.1f)" % [frames.size(), i, float(Time.get_ticks_usec() - t0) / 1000.0, float(n.get("ready_ms"))])


func _cam_y(x: float) -> float:
	# screen 3 (x 1920..2560) goes up: climb over x 1980..2200 to y -300 (screen centre 180 -> -120), hold, drop by 2560
	if x < 1980.0:
		return 180.0
	if x < 2200.0:
		return lerpf(180.0, -120.0, (x - 1980.0) / 220.0)
	if x < 2400.0:
		return -120.0
	if x < 2560.0:
		return lerpf(-120.0, 180.0, (x - 2400.0) / 160.0)
	return 180.0


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - last_us) / 1000.0
	last_us = now
	frames.append(ms)
	phase_t += delta
	var x: float = cam.position.x
	match phase:
		0, 2, 4:
			if phase_t >= IDLE_S:
				phase += 1
				phase_t = 0.0
		1:
			x += run_speed * delta
			if x >= 3520.0:
				x = 3520.0
				phase = 2
				phase_t = 0.0
		3:
			x -= run_speed * delta
			if x <= 320.0:
				x = 320.0
				phase = 4
				phase_t = 0.0
		5:
			_finish()
			return
	cam.position = Vector2(x, _cam_y(x))
	var cur: int = clampi(int(floor(x / 640.0)), 0, SCREENS - 1)
	if frame_cur.size() > 0 and frame_cur[frame_cur.size() - 1] != cur:
		events.append("f%d join -> %d" % [frames.size(), cur])
	frame_cur.append(cur)
	if mode.begins_with("stream"):
		_stream(cur, x)
	for k: int in chunks:
		chunks[k].call(&"parallax", x)
	if frames.size() % 30 == 0:
		_sample_mem()


func _stream(cur: int, x: float) -> void:
	# the screen we are in and the one on each side (one ahead either way) are wanted; more than 2 away is freed
	var local: float = x - float(cur) * 640.0
	var want: Array[int] = [cur]
	if cur + 1 < SCREENS:
		want.append(cur + 1)
	if cur - 1 >= 0:
		want.append(cur - 1)
	for i: int in want:
		if chunks.has(i):
			continue
		var path: String = CHUNK_FMT % i
		if not requested.has(i):
			ResourceLoader.load_threaded_request(path, "PackedScene", true)
			requested[i] = true
			events.append("f%d request %d (local x %.0f)" % [frames.size(), i, local])
		var st: int = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_instance(i, ResourceLoader.load_threaded_get(path) as PackedScene)
			requested.erase(i)
		elif i == cur:
			stalls += 1
	var gone: Array[int] = []
	for k: int in chunks:
		if absi(k - cur) > 2:
			gone.append(k)
	for k: int in gone:
		chunks[k].queue_free()
		chunks.erase(k)
		events.append("f%d free %d" % [frames.size(), k])


func _sample_mem() -> void:
	peak["static_mb"] = maxf(peak["static_mb"], Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	peak["tex_mb"] = maxf(peak["tex_mb"], Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
	peak["vid_mb"] = maxf(peak["vid_mb"], Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	peak["nodes"] = maxf(peak["nodes"], Performance.get_monitor(Performance.OBJECT_NODE_COUNT))


func _finish() -> void:
	phase = 6
	set_process(false)
	_sample_mem()
	# frame 0 is the first frame (it carries the scene's setup); in-play = every frame after the first 3
	var play: Array[float] = frames.slice(3)
	var sorted: Array[float] = play.duplicate()
	sorted.sort()
	var p95: float = sorted[int(float(sorted.size()) * 0.95)] if sorted.size() > 0 else 0.0
	var p50: float = sorted[int(float(sorted.size()) * 0.5)] if sorted.size() > 0 else 0.0
	var worst: float = sorted[sorted.size() - 1] if sorted.size() > 0 else 0.0
	var over50: int = 0
	for f: float in play:
		if f > 50.0:
			over50 += 1
	# the worst frame near each join (+-3 frames of a screen change)
	var join_worst: float = 0.0
	for j: int in range(1, frame_cur.size()):
		if frame_cur[j] != frame_cur[j - 1]:
			for q: int in range(maxi(3, j - 3), mini(frames.size(), j + 4)):
				join_worst = maxf(join_worst, frames[q])
	var worst_idx: int = 3 + play.find(worst) if play.size() > 0 else -1
	var out: Dictionary = {
		"mode": mode, "run_speed": run_speed, "frames": frames.size(), "setup_ms": setup_ms,
		"first_frames_ms": frames.slice(0, 3), "p50_ms": p50, "p95_ms": p95, "worst_ms": worst,
		"worst_frame_index": worst_idx, "over_50ms": over50, "join_worst_ms": join_worst, "stalls": stalls,
		"peak": peak, "events": events,
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var n: int = 0
	while FileAccess.file_exists("%s/%s_%d.json" % [OUT_DIR, mode, n]):
		n += 1
	var path: String = "%s/%s_%d.json" % [OUT_DIR, mode, n]
	var fa: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	fa.store_string(JSON.stringify(out, "  "))
	fa.close()
	print("W_SPIKE %s setup=%.1f first=%s p50=%.2f p95=%.2f worst=%.2f over50=%d join_worst=%.2f stalls=%d peak=%s -> %s" % [
		mode, setup_ms, str(frames.slice(0, 3)), p50, p95, worst, over50, join_worst, stalls, str(peak), path])
	get_tree().quit(0)
