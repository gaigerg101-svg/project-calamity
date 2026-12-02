extends Node
## Run 03 A2: frame pacing probe (windowed, real renderer, no movie). Plays a running/jumping/dashing tape in the movement lab and, per
## RENDERED frame, records the real time since the last frame and how many physics ticks ran in it (0 or 2 = a visible hitch on a 60 Hz
## screen). Two passes: physics interpolation off (the game's default), then on (F4). Prints PACING lines; nothing is saved.
## python tools/hero_art/r3a2_pacing.py

const TAPE: Dictionary = {"name": "r3_a2_pacing", "preset": "crisp", "length": 600, "spawn": [200, 448], "holds": {
	"move_right": [[5, 150], [330, 400], [470, 590]], "move_left": [[170, 300], [410, 460]], "jump": [[60, 74], [200, 214], [350, 364]],
	"dash": [[120, 123], [250, 253], [430, 433], [500, 503]]}}
const PASS_FRAMES: int = 700

var _lab: Node
var _pass: int = 0
var _frames: int = 0
var _last_us: int = 0
var _last_phys: int = 0
var _dts: Array[float] = []
var _ticks: Array[int] = []


func _ready() -> void:
	F2Tunables.persist = false
	HeroHud.enabled = false
	print("PACING info: screen %.0f Hz, vsync %d, renderer %s, window %s, fps cap %d, physics tps %d" % [DisplayServer.screen_get_refresh_rate(),
		DisplayServer.window_get_vsync_mode(), RenderingServer.get_video_adapter_name(), str(DisplayServer.window_get_size()), Engine.max_fps, Engine.physics_ticks_per_second])
	_start_pass()


func _start_pass() -> void:
	if is_instance_valid(_lab):
		_lab.queue_free()
		await get_tree().process_frame
	get_tree().physics_interpolation = _pass == 1
	Bridge.play(TAPE)
	_lab = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	add_child(_lab)
	_frames = 0
	_dts.clear()
	_ticks.clear()
	_last_us = Time.get_ticks_usec()
	_last_phys = Engine.get_physics_frames()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var phys: int = Engine.get_physics_frames()
	_frames += 1
	if _frames > 30:  # skip the load frames
		_dts.append(float(now - _last_us) / 1000.0)
		_ticks.append(phys - _last_phys)
	_last_us = now
	_last_phys = phys
	if _frames >= PASS_FRAMES:
		_report()
		_pass += 1
		if _pass >= 2:
			get_tree().quit()
		else:
			Bridge.stop()
			_start_pass()


func _report() -> void:
	var over17: int = 0
	var over20: int = 0
	var over25: int = 0
	var worst: float = 0.0
	var sum: float = 0.0
	var hist: Dictionary = {}
	for d: float in _dts:
		sum += d
		worst = maxf(worst, d)
		if d > 17.5:
			over17 += 1
		if d > 20.0:
			over20 += 1
		if d > 25.0:
			over25 += 1
	for t: int in _ticks:
		hist[t] = int(hist.get(t, 0)) + 1
	print("PACING pass %s (interpolation): frames %d, mean %.2f ms, worst %.1f ms, >17.5 ms %d, >20 ms %d, >25 ms %d, physics ticks per frame %s" % [
		"ON" if _pass == 1 else "OFF", _dts.size(), sum / maxf(float(_dts.size()), 1.0), worst, over17, over20, over25, str(hist)])
