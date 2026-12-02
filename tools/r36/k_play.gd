extends Node
## Run 36 lane K: the "play it" stage for the kit. A JUMP TO beat in the real game (every key owned), a named script through the same Input.action_press
## path as the keyboard, 1x crops around the hero (native pixels, the sheet tools scale them) + 640x360 stills, notes.txt. Windowed through godot_slot:
##   python tools/godot_slot.py --timeout 240 -- --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/r36/k_play.tscn -- --jump=forest_shrine --script=wings --out=<abs dir>
## scripts: wings (hold Jump through the flight into the glide, land; a crop every tick) | airdash (dash, wait, dash again in the air)
var out_dir: String = ""
var jump_id: String = "forest_shrine"
var script_name: String = "wings"
var crop_w: int = 200
var crop_h: int = 160
var hero: Hero = null
var notes: Array[String] = []
var shot_n: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	Story.headless_on = true
	Story.name_path = "user://tests/k_play.cfg"
	Chain.chain_path = "user://tests/k_play_chain.cfg"
	var off_rows: Array[String] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--jump="):
			jump_id = a.trim_prefix("--jump=")
		elif a.begins_with("--script="):
			script_name = a.trim_prefix("--script=")
		elif a.begins_with("--off="):  # --off=r36k_wings,r36k_air_dash: F2 rows set OFF
			off_rows.assign(a.trim_prefix("--off=").split(","))
	DirAccess.make_dir_recursive_absolute(out_dir + "/frames")
	await get_tree().process_frame
	Story.register_f2()
	for r: String in off_rows:
		F2Tunables.set_value(StringName(r), false)
	var holder: Node = Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	JumpTo.go(get_tree(), jump_id)
	await wait(240)
	hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if hero == null:
		print("K_PLAY no hero")
		get_tree().quit(1)
		return
	Chain.active = false  # every key and every gear piece is his
	match script_name:
		"wings":
			await _wings()
		"airdash":
			await _airdash()
		"tree":
			await _tree()
		"unlock":
			await _unlock()
		_:
			notes.append("unknown script " + script_name)
	var f: FileAccess = FileAccess.open(out_dir + "/notes.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("K_PLAY_DONE\n", "\n".join(notes))
	get_tree().quit()


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func press(action: StringName, ticks: int = 1) -> void:
	Input.action_press(action)
	await wait(ticks)
	Input.action_release(action)


func _img() -> Image:
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _img()
	img.save_png("%s/%02d_%s.png" % [out_dir, shot_n, label])
	shot_n += 1


## A native-pixel crop around his chest (the camera moves, so the window follows him): frames/<label>.png
func crop(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _img()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var c: Vector2 = hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)
	var sx: float = float(img.get_width()) / vp.x
	var x: int = clampi(roundi(c.x * sx) - crop_w / 2, 0, img.get_width() - crop_w)
	var y: int = clampi(roundi(c.y * sx) - crop_h / 2, 0, img.get_height() - crop_h)
	img.get_region(Rect2i(x, y, crop_w, crop_h)).save_png("%s/frames/%s.png" % [out_dir, label])


func _wings() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	await wait(20)
	await shot("standing_folded")
	Input.action_press(&"jump")
	await wait(2)
	var n: int = 0
	while n < 330:
		await wait(1)
		n += 1
		await crop("f%03d" % n)
		notes.append("f%03d state=%s flying=%s gliding=%s left=%.2f y=%.0f vy=%.0f" % [n, String(hero.state), str(hero.flying), str(hero.gliding), hero.flight_left, hero.global_position.y, hero.velocity.y])
		if n == 20 or n == 45 or n == 80 or n == 130:
			await shot("t%03d" % n)
			for d: Node in hero.find_children("*", "", true, false):
				if d is PaperDoll:
					notes.append("  doll " + str((d as PaperDoll).debug().get("layers", [])))
		if n > 150 and hero.is_on_floor():
			break
	Input.action_release(&"jump")
	await wait(10)
	await shot("landed")


## Dash, wait the breath, dash again without landing: the notes carry the charges and the tick of each dash.
func _airdash() -> void:
	hero.global_position += Vector2(0.0, -60.0)
	hero.velocity = Vector2.ZERO
	await wait(4)
	Input.action_press(&"move_right")
	await press(&"dash")
	notes.append("dash1 tick=%d state=%s charges=%d air_left=%d" % [hero.tick, String(hero.state), hero.dash_charges, hero.air_dashes_left])
	await shot("dash1")
	for i: int in 100:
		await wait(1)
		if i % 10 == 0:
			notes.append("  +%d state=%s charges=%d frac=%.2f onfloor=%s" % [i, String(hero.state), hero.dash_charges, hero.dash_recharge_frac(), str(hero.is_on_floor())])
	Input.action_release(&"move_right")


func _key(code: Key) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await wait(3)


## Opens the Tab like a player and walks the v2 tree: stills of the open screen, a fork node, a scroll down to the movement row, a wheel scroll.
func _tree() -> void:
	await wait(10)
	Input.action_press(&"skills")
	await wait(3)
	Input.action_release(&"skills")
	await wait(30)
	await shot("tab_open")
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await wait(6)
	await shot("cursor_right")
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await wait(20)
	await shot("down_one_row")
	for i: int in 4:
		await _key(KEY_DOWN)
	await wait(20)
	await shot("down_to_movement")
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await wait(40)
	await shot("movement_right")
	var wh: InputEventMouseButton = InputEventMouseButton.new()
	wh.button_index = MOUSE_BUTTON_WHEEL_UP
	wh.pressed = true
	wh.position = Vector2(200, 200)
	Input.parse_input_event(wh)
	await wait(10)
	await shot("wheel_up")
	await _key(KEY_TAB)
	await wait(10)


## The 0.9 s stop of a new power with its clip: stills at 6, 20, 34 and 50 ticks.
func _unlock() -> void:
	Kit.force_active = 1
	UnlockBeat.enabled = true
	await wait(6)
	notes.append("stop ticks " + str(UnlockBeat.start(&"dash")))
	for t: int in [6, 14, 14, 16]:
		await wait(t)
		await shot("stop_t%d" % shot_n)
