extends Node
## Run 28 F (the lead: the Forest card -> Yard frame, 588-648 ms on the R28 route vs 192 ms on the Run 27 route): times the Yard's first
## frames from a cold start, after optional warms, one variant a process:
##   --warm=none | lights | enemies | rewards | all
##   python tools/godot_slot.py --timeout 90 -- --path . --windowed --fixed-fps 60 res://tools/r28/f_yard_probe.tscn -- --warm=lights

var warm: String = "none"
var _last_us: int = 0
var _f: int = -1
var _max: float = 0.0
var _first: float = 0.0
var _scene: Node = null


var driver: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not driver:  # the launcher: the driver is a sibling of the scenes (the Yard's change frees the current scene)
		var d: Node = Node.new()
		d.set_script(load("res://tools/r28/f_yard_probe.gd"))
		d.set(&"driver", true)
		get_tree().root.add_child.call_deferred(d)
		set_process(false)
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--warm="):
			warm = a.substr(7)
	F2Tunables.persist = false
	Loadout.persist = false
	await get_tree().process_frame
	var t0: int = Time.get_ticks_msec()
	if warm in ["lights", "all"]:
		while RoomLights.warm_step(self):
			await get_tree().process_frame
	if warm in ["enemies", "all"]:
		while Chain.warm_step(0):
			pass
	if warm in ["rewards", "all"]:
		while Chain.prebake_rewards_step():
			pass
	print("R28F YARD warm=%s took %d ms" % [warm, Time.get_ticks_msec() - t0])
	for i: int in 10:
		await get_tree().process_frame
	Chain.active = true
	Chain.where = &"forest"
	_scene = get_tree().current_scene
	_last_us = Time.get_ticks_usec()
	_f = 0
	Chain.start_rooms(get_tree(), 0)


func _process(_d: float) -> void:
	if _f < 0:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_us) / 1000.0
	_last_us = now
	_f += 1
	if get_tree().current_scene != _scene and _first == 0.0:
		_first = ms
	_max = maxf(_max, ms)
	if _f == 90:
		print("R28F YARD warm=%s first_frame=%.1f max_90=%.1f" % [warm, _first, _max])
		get_tree().quit(0)
