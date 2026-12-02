extends Node
## Run 19 lane B: where the drawn ride / Bottom / endings spend a long frame (the lead: freeze/ride 13 and choice/ending 12 frames over
## 33 ms, max 130-139 ms in lane C's capture-free stage_perf). Starts the Fall (cp3) like stage_perf, waits `--warm` frames (the shots
## prepare during the Fall), begins the freeze (the drawn ride follows), chooses `--result` at the prompts, and prints every frame over
## 25 ms with what was on screen (stage, each CinemaShot's id / shot / tick).
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --disable-vsync --audio-driver Dummy res://tools/r19b/shot_perf.tscn -- [--result=killed] [--warm=240]

const FINALE: String = "res://rooms/finale/finale.tscn"
var result: StringName = &"killed"
var warm: int = 240
var _off: Array[StringName] = []


func _ready() -> void:
	Loadout.persist = false
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--result="):
			result = StringName(a.substr(9))
		elif a.begins_with("--off="):
			_off.append(StringName(a.substr(6)))
		elif a.begins_with("--warm="):
			warm = int(a.substr(7))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	for r: StringName in _off:
		F2Tunables.set_value(r, false)
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	EndingShot.auto_choice = result
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for i: int in warm:
		await get_tree().process_frame
	print("R19B shot_perf: prepared ride %s ending %s drop %s" % [is_instance_valid(RideShot._prepared), is_instance_valid(EndingShot._prepared), is_instance_valid(DropShot._prepared)])
	var u0: int = Time.get_ticks_usec()
	room.call(&"_begin_freeze")
	print("R19B shot_perf: _begin_freeze %.1f ms" % (float(Time.get_ticks_usec() - u0) / 1000.0))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var last: int = Time.get_ticks_usec()
	var long: int = 0
	var logged: int = Music.cond_log.size()
	for f: int in 4200:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = float(now - last) / 1000.0
		last = now
		var newlog: Array[String] = []
		while logged < Music.cond_log.size():
			newlog.append(String(Music.cond_log[logged]))
			logged += 1
		if Music.cond_log.size() >= 400:
			logged = Music.cond_log.size()
		if not newlog.is_empty():
			print("R19B shot_perf: frame %d music: %s" % [f, " / ".join(newlog)])
		if ms > 25.0:
			long += 1
			var on: Array[String] = []
			for n: Node in get_tree().root.get_children():
				if n is CinemaShot:
					var c: CinemaShot = n as CinemaShot
					on.append("%s shot %d t %d%s" % [c.id, c.shot, c.t, " held" if c.held else ""])
			var vp: RID = get_viewport().get_viewport_rid()
			print("R19B shot_perf: frame %d %.1f ms (process %.1f physics %.1f render cpu %.1f gpu %.1f) stage %s | %s" % [f, ms,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp), room.stage, ", ".join(on)])
		if room.stage == &"over":
			break
	print("R19B shot_perf: long frames %d" % long)
	get_tree().quit(0)
