extends Node
## Run 18 lane C: the frame cost of every world touch (F2 WORLD), uncapped, at the game's 640x360:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r18/perf.tscn [-- --cp=1]
## Prints "R18C perf" lines: all on, all off, then each touch off alone (its cost = that minus all on).

const FINALE: String = "res://rooms/finale/finale.tscn"
const N: int = 300

var cps: Array[int] = [1, 2, 3]


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cp="):
			cps = [int(a.substr(5))]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	WorldTouches.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)  # the hero is not controlled: god mode keeps the fight from ending in a retry mid-measure
	for cp: int in cps:
		await _room(cp)
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _set_all(v: bool) -> void:
	for id: StringName in WorldTouches.TOUCHES:
		F2Tunables.set_value(StringName("r18c_" + String(id)), v)


## Real frame time: run with --disable-vsync --max-fps 0, so the wall clock between frames is the frame's whole cost (CPU and GPU).
func _measure() -> float:
	await _phys(30)
	var a: int = Time.get_ticks_usec()
	for i: int in N:
		await get_tree().process_frame
	return float(Time.get_ticks_usec() - a) / float(N) / 1000.0


func _room(cp: int) -> void:
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(60)
	# the live fight: Desire runs its brain and shoots (no pause); every touch on
	_set_all(true)
	var on_ms: float = await _measure()
	_set_all(false)
	var off_ms: float = await _measure()
	print("R18C perf cp%d real frame time, vsync off, Desire fighting: all touches on %.2f ms (%.0f fps), all off %.2f ms (%.0f fps); budget 16.7 ms" % [cp, on_ms, 1000.0 / on_ms, off_ms, 1000.0 / off_ms])
	_set_all(true)
	for id: StringName in WorldTouches.TOUCHES:
		F2Tunables.set_value(StringName("r18c_" + String(id)), false)
		var ms: float = await _measure()
		print("R18C perf cp%d without %s: %.3f ms (touch costs %+.3f ms)" % [cp, String(id), ms, on_ms - ms])
		F2Tunables.set_value(StringName("r18c_" + String(id)), true)
	Beats.clear()
	room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)
