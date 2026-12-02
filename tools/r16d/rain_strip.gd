extends Node
## Run 16 lane D: the rain, BEFORE (F2 FALL > RAIN LAYERS off: the old uniform lines) and AFTER, as 12 fps strips (every 5th tick). Windowed:
##   python tools/godot_slot.py --timeout 400 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/rain_strip.tscn
## Part 1, the opening fall (the rain rises past him): he falls, drifts right, then left: the streaks must bend with him.
## Part 2, the Cloister (finale checkpoint 2, the rain falls): slant, depth, splashes on the walkway.
## Writes proofs/r16/d/rain/<part>_<before|after>_<tick>.png and index.json; tools/r16d/grid_sheet.py builds the sheets.

const OUT: String = "res://proofs/r16/d/rain/"

var _index: Array = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for mode: String in ["before", "after"]:
		await _fall(mode)
		await _cloister(mode)
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "index.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_index, " "))
	f.close()
	get_tree().quit(0)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _rows(mode: String) -> void:
	FallRain.register_f2()
	F2Tunables.set_value(FallRain.ROW, mode == "after")


func _fall(mode: String) -> void:
	Beats.reset_for_test()
	_rows(mode)
	F2Tunables.set_value(OpeningFall.AWAKEN_ROW, false)  # straight into the fall: this strip is about the rain
	var room: OpeningFall = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate() as OpeningFall
	room.name = "World"
	add_child(room)
	for t: int in range(1, 151):
		await get_tree().physics_frame
		if t == 95:
			Input.action_press(&"move_right")
		if t == 115:
			Input.action_release(&"move_right")
			Input.action_press(&"move_left")
		if t == 135:
			Input.action_release(&"move_left")
		if t >= 75 and t % 5 == 0:
			await _save("fall_%s_%03d" % [mode, t], room.sky)
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")
	remove_child(room)
	room.queue_free()
	await _ticks(2)


func _cloister(mode: String) -> void:
	Beats.reset_for_test()
	_rows(mode)
	FinaleRoom.start_checkpoint = 2
	FinaleRoom.skip_beats = true
	var room: Node = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate()
	room.name = "World"
	add_child(room)
	await _ticks(150)
	for i: int in 10:
		await _ticks(5)
		await _save("cloister_%s_%03d" % [mode, 150 + i * 5], room.get("sky") as FallSky)
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	remove_child(room)
	room.queue_free()
	await _ticks(2)


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(file: String, sky: FallSky) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
	var r: FallRain = sky.rainfx if sky != null else null
	_index.append({"file": file + ".png", "ground": sky.ground_mode if sky != null else false, "drawn": r.drawn if r != null else -1,
		"lean_fast": r.lean_fast if r != null else 0.0, "lean_slow": r.lean_slow if r != null else 0.0, "stretch": r.stretch if r != null else 0.0,
		"splashes": r.splashes.size() if r != null else 0, "splashed": r.splashed if r != null else 0, "fps": Engine.get_frames_per_second()})
	print("[r16d-rain] %s" % file)
