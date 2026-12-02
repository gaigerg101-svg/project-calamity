extends Node
## Run 25 lane L: a still set of the Trials rooms, every room in several light variants, in ONE windowed Godot run (lights don't draw headless).
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r25/l_stills.tscn -- --plan=<json> --out=<dir>
## plan: {"shots": [{"room": "chapel", "x": 440, "spawn": "ichor_thrall:60,bloat_hound:-80", "open": true}],
##        "variants": [{"name": "r24", "on": false}, {"name": "A", "override": {"ambient": "#c4bcd4"}, "f2": {"r25_room_props": false}}]}
## Writes <out>/<room>_<x>_<variant>.png (sRGB, 640x360). Never touches GG's saves (godot_slot gives it its own user://).

const ROOM: String = "res://rooms/trials/trials_room.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var plan_path: String = ""
	var out: String = "user://l_stills"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--plan="):
			plan_path = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(plan_path)) as Dictionary
	Trials.active = true
	Trials.chain = true
	Chain.chain_path = "user://tests/l_stills_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	RoomLights.register_f2()
	await get_tree().process_frame
	for shot: Variant in (plan.get("shots", []) as Array):
		var sd: Dictionary = shot as Dictionary
		for v: Variant in (plan.get("variants", []) as Array):
			var vd: Dictionary = v as Dictionary
			await _one(sd, vd, out)
	print("R25L STILLS DONE ", out)
	get_tree().quit()


func _one(sd: Dictionary, vd: Dictionary, out: String) -> void:
	var id: String = String(sd.get("room", "chapel"))
	var idx: int = 0
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			idx = k
	Trials.room_index = idx
	F2Tunables.set_value(RoomLights.ROW, bool(vd.get("on", true)))
	F2Tunables.set_value(RoomLights.NORMALS_ROW, false)  # each variant starts from the defaults; its own "f2" rows below
	for fk: Variant in (vd.get("f2", {}) as Dictionary).keys():
		F2Tunables.set_value(StringName(String(fk)), (vd["f2"] as Dictionary)[fk])
	RoomLights.override = (vd.get("override", {}) as Dictionary).duplicate(true)
	RoomLights._data = {}
	var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	r.name = "World"
	r.set(&"wave", 99)
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	await _phys(2)
	var hx: float = float(sd.get("x", 320))
	r.hero.global_position = Vector2(hx, float(sd.get("y", 320)))
	r.hero.invulnerable = true
	r.cam.reset()
	var spawn: String = String(sd.get("spawn", ""))
	if spawn != "":
		for tok: String in spawn.split(",", false):
			var p: PackedStringArray = tok.split(":", false)
			if p.size() == 2:
				r.spawn(StringName(p[0]), hx + float(p[1]))
	if bool(sd.get("open", false)):
		r.exit_open = true
	await _phys(int(sd.get("wait", 40)))
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var file: String = "%s/%s_%d_%s.png" % [out, id, int(hx), String(vd.get("name", "v"))]
	img.save_png(file)
	print("R25L STILL ", file)
	get_tree().root.remove_child(r)
	r.queue_free()
	await _phys(2)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
