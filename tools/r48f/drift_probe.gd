extends Node
## Run 48 lane F (reserve, Run 47 NEXT 5): THE FREE-FPS DRIFT. Two runs of the same finale code differ without --fixed-fps 60. This logs, per physics
## tick of a seeded Cloister / Fall run (hero invulnerable, standing), Desire's rounded position, drawing, state, the hazards alive (DesireHazards.GROUP)
## and every hazard's free tick, and the idle (render) frames seen; two runs are diffed by tools/r48f/drift_diff.py: the first tick they part and what
## parted first names the idle-time reader.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --audio-driver Dummy res://tools/r48f/drift_probe.tscn -- --cp=2 --ticks=1800 --out=user://tests/r48_drift_a.jsonl
## (a scene, not a -s main loop: a -s script compiles the game's classes before the autoloads exist)

var _room: FinaleRoom = null
var _out: FileAccess = null
var _t: int = 0
var _ticks: int = 1800
var _idle: int = 0
var _prev_hz: Dictionary = {}  ## instance id -> the tick that hazard was first seen


func _ready() -> void:
	process_physics_priority = 1000  # after everything else each tick
	var cp: int = 2
	var out_path: String = "user://tests/r48_drift.jsonl"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cp="):
			cp = int(a.trim_prefix("--cp="))
		elif a.begins_with("--ticks="):
			_ticks = int(a.trim_prefix("--ticks="))
		elif a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	_out = FileAccess.open(out_path, FileAccess.WRITE)
	seed(23)
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child.call_deferred(_room)


func _process(_d: float) -> void:
	_idle += 1


func _physics_process(_d: float) -> void:
	if not is_instance_valid(_room) or not _room.is_inside_tree() or not is_instance_valid(_room.desire):
		return
	if _t == 0:
		_room.hero.invulnerable = true
	_t += 1
	var d: DesireFinale = _room.desire
	var now: Dictionary = {}
	var born: int = 0
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		var id: int = n.get_instance_id()
		now[id] = int(_prev_hz.get(id, _t))
		if not _prev_hz.has(id):
			born += 1
	var freed: Array[int] = []  ## the lifetime (ticks) of every hazard gone this tick
	for k2: Variant in _prev_hz.keys():
		if not now.has(k2):
			freed.append(_t - int(_prev_hz[k2]))
	_prev_hz = now
	_out.store_line(JSON.stringify({"t": _t, "idle": _idle, "x": roundi(d.global_position.x), "y": roundi(d.global_position.y), "i": d.visual.drawing,
		"a": String(d.visual.anim), "s": String(d.state), "st": String(d.stage), "hz": now.size(),
		"born": born, "fr": freed, "hp": d.health.hp}))
	if _t >= _ticks:
		_out.close()
		get_tree().quit(0)
