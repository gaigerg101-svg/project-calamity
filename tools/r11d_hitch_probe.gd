extends Node
## Run 11 lane D: the frame pacing probe (Run 10: "a 20-55 ms hitch on the first run start"; Run 11 D9: ~30 ms frames every 2-3 frames
## while running). Real window, real renderer, no movie. Loads the movement lab with a tape: 90 ticks standing, a run, a skid, a run back,
## a jump, a dash. Per RENDERED frame: the real time since the last frame, the physics ticks it ran, Performance TIME_PROCESS,
## TIME_PHYSICS_PROCESS and the draw calls. Prints one HITCH summary per pass (and every frame over 20 ms with "-- rows").
##   python tools/godot_slot.py --timeout 240 -- --path . res://tools/r11d_hitch_probe.tscn -- [args]
## args (after "--"): two (a cold and a warm pass) | off=<f2 id>,<f2 id> (F2 rows set OFF, in memory) | no_trail (run afterimages, footfall
## dust off) | nohdr (viewport HDR 2D off) | novsync | rows | combat (the combat lab instead of the movement lab)

const TAPE: Dictionary = {"name": "r11d_hitch", "preset": "crisp", "length": 520, "spawn": [200, 448], "holds": {
	"move_right": [[90, 200], [330, 420]], "move_left": [[215, 320]], "jump": [[260, 274]], "dash": [[360, 363]]}}
const PASS_FRAMES: int = 560

var _lab: Node
var _pass: int = 0
var _passes: int = 1
var _frames: int = 0
var _last_us: int = 0
var _last_phys: int = 0
var _t0_phys: int = 0
var _rows: Array[String] = []
var _ms: Array[float] = []
var _ticks: Dictionary = {}
var _proc: float = 0.0
var _phys: float = 0.0
var _draws: float = 0.0
var _run_ms: Array[float] = []
var _start_worst: float = 0.0
var _loading: bool = false
var _label: String = "default"
var _show_rows: bool = false
var _room: String = "res://rooms/test/movement_lab.tscn"
## The script time of one physics tick and one process step, measured by two nodes that run first and last.
var _tick_us: Array[int] = []
var _idle_us: Array[int] = []


class Edge extends Node:
	var probe: Node
	var first: bool = true
	static var phys_t0: int = 0
	static var idle_t0: int = 0

	func _physics_process(_d: float) -> void:
		if first:
			phys_t0 = Time.get_ticks_usec()
		elif phys_t0 > 0:
			(probe.get(&"_tick_us") as Array).append(Time.get_ticks_usec() - phys_t0)

	func _process(_d: float) -> void:
		if first:
			idle_t0 = Time.get_ticks_usec()
		elif idle_t0 > 0:
			(probe.get(&"_idle_us") as Array).append(Time.get_ticks_usec() - idle_t0)


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	HeroHud.enabled = false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var tags: Array[String] = []
	for a: String in args:
		if a == "two":
			_passes = 2
		elif a == "rows":
			_show_rows = true
		elif a == "combat":
			_room = "res://rooms/combat/combat_lab.tscn"
			tags.append("combat lab")
		elif a == "no_trail":
			GameSettings.reset_store(ConfigStore.new("", false))
			GameSettings.set_value(&"fx_run_images", 0)
			GameSettings.set_value(&"fx_dust_run_every", 0)
			tags.append("no run afterimages / dust")
		elif a == "nohdr":
			get_viewport().use_hdr_2d = false
			tags.append("HDR 2D off")
		elif a == "novsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			tags.append("vsync off")
		elif a.begins_with("off="):
			for id: String in a.trim_prefix("off=").split(",", false):
				F2Tunables.set_value(StringName(id), false)
			tags.append(a)
	if not tags.is_empty():
		_label = ", ".join(tags)
	for first: bool in [true, false]:
		var e: Edge = Edge.new()
		e.probe = self
		e.first = first
		e.process_physics_priority = -1000000 if first else 1000000
		e.process_priority = -1000000 if first else 1000000
		get_tree().root.add_child.call_deferred(e)
	print("HITCH info: %s build, screen %.0f Hz, vsync %d, renderer %s, window %s, physics %d tps, max steps %d, jitter fix %.2f, interpolation %s, hdr_2d %s, %s" % [
		"DEBUG" if OS.is_debug_build() else "RELEASE", DisplayServer.screen_get_refresh_rate(), DisplayServer.window_get_vsync_mode(),
		RenderingServer.get_video_adapter_name(), str(DisplayServer.window_get_size()), Engine.physics_ticks_per_second,
		Engine.max_physics_steps_per_frame, Engine.physics_jitter_fix, str(get_tree().physics_interpolation), str(get_viewport().use_hdr_2d), _label])
	_start_pass()


func _start_pass() -> void:
	_loading = true
	if is_instance_valid(_lab):
		Bridge.stop()
		_lab.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Bridge.play(TAPE)
	_lab = (load(_room) as PackedScene).instantiate()
	add_child(_lab)
	_frames = 0
	_rows.clear()
	_ms.clear()
	_run_ms.clear()
	_ticks.clear()
	_proc = 0.0
	_phys = 0.0
	_draws = 0.0
	_start_worst = 0.0
	_last_us = Time.get_ticks_usec()
	_t0_phys = Engine.get_physics_frames()
	_last_phys = _t0_phys
	_tick_us.clear()
	_idle_us.clear()
	_loading = false


func _process(_delta: float) -> void:
	if _loading:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_us) / 1000.0
	var phys_now: int = Engine.get_physics_frames()
	var steps: int = phys_now - _last_phys
	_last_us = now
	_last_phys = phys_now
	_frames += 1
	var tick: int = phys_now - _t0_phys
	if _frames > 20:  # past the load frames
		_ms.append(ms)
		_ticks[steps] = int(_ticks.get(steps, 0)) + 1
		_proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var h: Hero = get_tree().get_first_node_in_group(&"hero") as Hero
		var st: String = String(h.state) if h != null else "-"
		if st == "run":
			_run_ms.append(ms)
		if ms > 20.0:
			_rows.append("tick %d frame %d: %.1f ms, %d physics steps (%s)" % [tick, _frames, ms, steps, st])
		if tick >= 88 and tick <= 130:
			_start_worst = maxf(_start_worst, ms)
	if _frames >= PASS_FRAMES:
		_report()
		_pass += 1
		if _pass >= _passes:
			get_tree().quit()
		else:
			_start_pass()


func _report() -> void:
	var n: int = maxi(1, _ms.size())
	var sum: float = 0.0
	var worst: float = 0.0
	var over20: int = 0
	for m: float in _ms:
		sum += m
		worst = maxf(worst, m)
		if m > 20.0:
			over20 += 1
	var run_over: int = 0
	for m2: float in _run_ms:
		if m2 > 20.0:
			run_over += 1
	print("HITCH pass %d [%s]: frames %d, mean %.2f ms, worst %.1f ms, over 20 ms %d (running: %d of %d), run start worst %.1f ms, physics steps per frame %s, mean process %.2f ms, mean physics %.2f ms, mean draw calls %.0f" % [
		_pass + 1, _label, _ms.size(), sum / float(n), worst, over20, run_over, _run_ms.size(), _start_worst, str(_ticks), _proc / float(n), _phys / float(n), _draws / float(n)])
	var slow: Array[String] = []
	for i: int in _tick_us.size():
		if _tick_us[i] > 8000:
			slow.append("%d:%.0f" % [i, float(_tick_us[i]) / 1000.0])
	print("HITCH   slow physics ticks (index:ms) " + " ".join(slow.slice(0, 60)))
	print("HITCH   body sheets read at load: %d in %.1f ms (HeroWarmup); sheets read in all: %d" % [HeroWarmup.prefetch_sheets, HeroWarmup.prefetch_ms, HeroWarmup.sheet_reads])
	var tk: Array[int] = _tick_us.duplicate()
	var idl: Array[int] = _idle_us.duplicate()
	tk.sort()
	idl.sort()
	if not tk.is_empty() and not idl.is_empty():
		var ts: int = 0
		for v: int in tk:
			ts += v
		var isum: int = 0
		for v2: int in idl:
			isum += v2
		print("HITCH   script time: physics tick mean %.2f ms, p95 %.2f ms, max %.2f ms; process step mean %.2f ms, p95 %.2f ms, max %.2f ms" % [
			float(ts) / float(tk.size()) / 1000.0, float(tk[int(tk.size() * 0.95)]) / 1000.0, float(tk[-1]) / 1000.0,
			float(isum) / float(idl.size()) / 1000.0, float(idl[int(idl.size() * 0.95)]) / 1000.0, float(idl[-1]) / 1000.0])
	if _show_rows:
		for r: String in _rows:
			print("HITCH   " + r)
