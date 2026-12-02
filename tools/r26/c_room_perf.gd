extends Node
## Run 26 C: a copy of tools/r25/lead_room_perf.gd with --polish=0|1 (R26 ROOM POLISH). Run 25 (the lead): the frame-time gate for lane L's lights. A chain room (default the Chapel) with its biggest wave alive at once, the hero
## in the middle in god mode; the wall clock between frames for SECONDS, p50 / p95 / p99, frames over 33 ms, and the PointLight2Ds on screen.
## Windowed only (lights don't draw headless), no other Godot running:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --disable-vsync --audio-driver Dummy res://tools/r25/lead_room_perf.tscn -- --room=chapel --s=20 --out=res://proofs/r25/lead
## Prints "R25 PERF" and writes <out>/room_perf_<room>.json.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
var room_id: String = "chapel"
var seconds: float = 20.0
var out_dir: String = "res://proofs/r25/lead"
var tag: String = ""
var lights: String = ""


func _ready() -> void:
	Loadout.persist = false
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			room_id = a.substr(7)
		elif a.begins_with("--s="):
			seconds = float(a.substr(4))
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--polish="):
			F2Tunables.set_value(TrialsRoom.POLISH_ROW, a.substr(9) == "1")
		elif a.begins_with("--lights="):
			lights = a.substr(9)  # Run 26: "0" or "1" forces F2 LIGHT > R25 ROOM LIGHTS
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	if lights != "":
		RoomLights.register_f2()
		F2Tunables.set_value(RoomLights.ROW, lights == "1")
	Chain.chain_path = "user://tests/r25_perf_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.active = true
	Trials.chain = true
	var idx: int = -1
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == room_id:
			idx = k
	if idx < 0:
		push_error("R25 PERF no room " + room_id)
		get_tree().quit(1)
		return
	Trials.room_index = idx
	var room: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await get_tree().physics_frame
	var best: Dictionary = {}
	var best_n: int = -1
	for w: Variant in room.waves:
		var n: int = 0
		for r: Variant in ((w as Dictionary).get("spawn", []) as Array):
			n += RoomPerfCount.count(r as Array)
		if n > best_n:
			best_n = n
			best = w as Dictionary
	room.wave = room.waves.size()  # nothing else spawns
	var xs_mid: float = 0.0
	for r: Variant in (best.get("spawn", []) as Array):
		xs_mid += float((r as Array)[1])
	if best_n > 0:
		room.hero.global_position.x = clampf(xs_mid / float(maxi(1, (best.get("spawn", []) as Array).size())), 80.0, room.room_w - 80.0)
	room.spawn_wave(best)
	for i: int in 60:
		await get_tree().process_frame
	var xs: Array[float] = []
	var lights_max: int = 0
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	while Time.get_ticks_usec() - t0 < int(seconds * 1000000.0):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		xs.append(float(now - last) / 1000.0)
		last = now
		if xs.size() % 30 == 0:
			lights_max = maxi(lights_max, _lights_on_screen(room))
	xs.sort()
	var n2: int = xs.size()
	var over: int = 0
	for x: float in xs:
		if x > 33.4:
			over += 1
	var res: Dictionary = {"room": room_id, "tag": tag, "wave_size": best_n, "alive_end": room.alive(), "frames": n2, "fps_mean": snappedf(float(n2) / seconds, 0.1),
		"p50_ms": snappedf(xs[n2 / 2], 0.01), "p95_ms": snappedf(xs[int(n2 * 0.95)], 0.01), "p99_ms": snappedf(xs[int(n2 * 0.99)], 0.01),
		"max_ms": snappedf(xs[n2 - 1], 0.01), "over_33ms": over, "lights_on_screen_max": lights_max}
	print("R25 PERF %s" % JSON.stringify(res))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(out_dir.path_join("room_perf_%s%s.json" % [room_id, ("_" + tag) if tag != "" else ""])), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(res, " "))
		f.close()
	get_tree().quit(0)


func _lights_on_screen(room: Node2D) -> int:
	var view: Rect2 = room.get_viewport().get_canvas_transform().affine_inverse() * Rect2(Vector2.ZERO, Vector2(640, 360))
	var n: int = 0
	for l: Node in room.find_children("*", "PointLight2D", true, false):
		var pl: PointLight2D = l as PointLight2D
		if pl.is_visible_in_tree() and pl.enabled and view.grow(64.0).has_point(pl.global_position):
			n += 1
	return n


class RoomPerfCount:
	static func count(r: Array) -> int:
		return TrialsRoom.SWARM_SIZE if String(r[0]) == "mote_swarm" else 1
