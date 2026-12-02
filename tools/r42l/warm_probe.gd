extends Node
## Run 42 lane L: what the Forest's one-time Hall warm costs, call by call (rooms/forest/forest.gd calls Chain.warm_finale_step() every WARM_HALL_F = 40 ticks while the hero walks the Forest).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r42l/warm_probe.tscn
var _i: int = 0
var _t: int = 0
var _worst: float = 0.0


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	await get_tree().process_frame


func _physics_process(_d: float) -> void:
	_t += 1
	if _t < 60 or _t % 40 != 0:
		return
	var t0: int = Time.get_ticks_usec()
	var more: bool = Chain.warm_finale_step()
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	_worst = maxf(_worst, ms)
	_i += 1
	if ms > 15.0 or not more:
		print("WARM call %d at tick %d: %.0f ms (more=%s)" % [_i, _t, ms, str(more)])
	if not more or _i > 120:
		print("WARM done calls=%d worst_ms=%.0f" % [_i, _worst])
		get_tree().quit(0)
