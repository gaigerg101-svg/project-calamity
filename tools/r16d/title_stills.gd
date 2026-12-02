extends Node
## Run 16 lane D: stills of the showcase's title card and controls card at 1x, and a check that "any key" leads into the opening fall. Windowed:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/title_stills.tscn
## Writes proofs/r16/d/title/<name>.png and result.json. This node stays under the root: the last key press really changes the scene.

const OUT: String = "res://proofs/r16/d/title/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _key() -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = KEY_SPACE
	e.keycode = KEY_SPACE
	e.pressed = true
	Input.parse_input_event(e)
	var up: InputEventKey = InputEventKey.new()
	up.physical_keycode = KEY_SPACE
	up.keycode = KEY_SPACE
	up.pressed = false
	Input.parse_input_event(up)


func _run() -> void:
	var tree: SceneTree = get_tree()
	if tree.current_scene == self:
		tree.current_scene = null
	var out: Dictionary = {}
	Showcase.title(tree)  # what Esc > CHEATS > SHOWCASE calls
	for i: int in 300:
		await tree.process_frame
		if tree.current_scene != null and tree.current_scene.scene_file_path == Showcase.TITLE_SCENE:
			break
	var t: ShowcaseTitle = tree.current_scene as ShowcaseTitle
	out["title_loaded"] = t != null
	if t == null:
		_done(out)
		return
	for f: int in range(5, 171, 5):  # session 4: the title's moment as a 12 fps strip (every 5th tick), from black to PRESS ANY KEY
		while t.card_f < f:
			await _ticks(1)
		await _shot("moment_%03d" % f)
	out["intro_done_at_170"] = t.intro_done()
	_key()  # any key (a real input event through the engine)
	await _ticks(3)
	out["card_after_key_1"] = String(t.card)
	for f2: int in [10, 40, 70]:
		while t.card_f < f2:
			await _ticks(1)
		await _shot("controls_%03d" % f2)
	out["chain_before_key_2"] = Showcase.active
	_key()
	for i2: int in 400:
		await tree.process_frame
		if tree.current_scene != null and tree.current_scene.scene_file_path == Showcase.SCENES[&"opening"]:
			break
	out["scene_after_key_2"] = tree.current_scene.scene_file_path if tree.current_scene != null else ""
	out["chain_active"] = Showcase.active
	out["chain_step"] = String(Showcase.current())
	await _ticks(40)
	await _shot("opening_after_keys")
	_done(out)


func _done(out: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "result.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("[r16d-title] %s" % out)
	get_tree().quit(0)


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
