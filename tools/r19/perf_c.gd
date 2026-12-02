extends Node
## Run 19 lane C: the CPU cost of lane C's Run 19 touches, per space (process + physics time per frame, mean and p95 over N frames):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r19/perf_c.tscn -- --cp=2
## All on, then each r19c switch off alone. Prints "R19C perf" lines.

const FINALE: String = "res://rooms/finale/finale.tscn"
const N: int = 240
const ROWS: Array[StringName] = [&"r19c_arcade_lanterns", &"r19c_broken_arcade", &"r19c_rain_danger", &"r19c_shot_pools", &"r19c_impact_dust",
	&"r19c_step_rubble", &"r19c_desire_rim", &"r19c_solid_shafts", &"r19c_fall_dawn_rise", &"r19c_god_lightning"]
var cp: int = 2


func _ready() -> void:
	Loadout.persist = false
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cp="):
			cp = int(a.substr(5))
	await get_tree().process_frame
	F2Tunables.set_value(CheatsPage.GOD, true)
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for i: int in 90:
		await get_tree().physics_frame
	for rep: int in 2:
		var on: Array = await _measure()
		for r: StringName in ROWS:
			F2Tunables.set_value(r, false)
		var off19: Array = await _measure()
		WorldTouches.register_f2()
		for id: StringName in WorldTouches.TOUCHES:
			F2Tunables.set_value(StringName("r18c_" + String(id)), false)
		var offall: Array = await _measure()
		F2Tunables.set_value(&"desire_ai", false)
		var noai: Array = await _measure()
		F2Tunables.set_value(&"desire_ai", true)
		for id: StringName in WorldTouches.TOUCHES:
			F2Tunables.set_value(StringName("r18c_" + String(id)), true)
		for r: StringName in ROWS:
			F2Tunables.set_value(r, true)
		print("R19C perf cp%d rep %d: all on %.2f/%.2f | r19c off %.2f/%.2f | every touch off %.2f/%.2f | + Desire's AI off %.2f/%.2f (mean/p95 ms)" % [cp, rep, on[0], on[1], off19[0], off19[1], offall[0], offall[1], noai[0], noai[1]])
	get_tree().quit(0)


func _measure() -> Array:
	var xs: Array[float] = []
	for i: int in N:
		await get_tree().process_frame
		xs.append((Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
	xs.sort()
	var s: float = 0.0
	for x: float in xs:
		s += x
	return [s / float(xs.size()), xs[int(float(xs.size()) * 0.95)]]
