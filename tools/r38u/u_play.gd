extends Node
## Run 38 lane U: the "play it" stage for the tree and the wings. A JUMP TO beat in the real game, keys through the same input path as a player, 640x360 stills at 1x, notes.txt.
##   python tools/godot_slot.py --timeout 240 -- --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/r38u/u_play.tscn -- --jump=forest_shrine --script=tree --out=<abs dir>
## scripts: tree (every page, a buy, the OFF side) | tree_test (test mode: free) | wings (hold Jump through flight and glide, folded on the ground)
## --nostory=1 skips Story.register_f2() (GG's way in: the lab never registers the title's rows). --off=<row,row> sets F2 rows OFF, --on=<row> ON.
var out_dir: String = ""
var jump_id: String = "forest_shrine"
var script_name: String = "tree"
var no_story: bool = false
var hero: Hero = null
var notes: Array[String] = []
var shot_n: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	R38Nodes.save_path = "user://tests/r38_play_nodes.cfg"
	Story.headless_on = true
	Story.name_path = "user://tests/u_play.cfg"
	Chain.chain_path = "user://tests/u_play_chain.cfg"
	var off_rows: Array[String] = []
	var on_rows: Array[String] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--jump="):
			jump_id = a.trim_prefix("--jump=")
		elif a.begins_with("--script="):
			script_name = a.trim_prefix("--script=")
		elif a.begins_with("--nostory="):
			no_story = a.trim_prefix("--nostory=") == "1"
		elif a.begins_with("--off="):
			off_rows.assign(a.trim_prefix("--off=").split(","))
		elif a.begins_with("--on="):
			on_rows.assign(a.trim_prefix("--on=").split(","))
	DirAccess.make_dir_recursive_absolute(out_dir + "/frames")
	await get_tree().process_frame
	if not no_story:
		Story.register_f2()
	for r: String in off_rows:
		F2Tunables.set_value(StringName(r), false)
	for r2: String in on_rows:
		F2Tunables.set_value(StringName(r2), true)
	var holder: Node = Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	JumpTo.go(get_tree(), jump_id)
	await wait(240)
	hero = get_tree().get_first_node_in_group(&"hero") as Hero
	if hero == null:
		print("U_PLAY no hero")
		get_tree().quit(1)
		return
	Chain.active = false  # every key and every gear piece is his
	match script_name:
		"tree":
			await _tree(false)
		"tree_test":
			await _tree(true)
		"wings":
			await _wings()
		"clips":
			await _clips()
		"gear":
			await _gear()
		_:
			notes.append("unknown script " + script_name)
	var f: FileAccess = FileAccess.open(out_dir + "/notes.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("U_PLAY_DONE\n", "\n".join(notes))
	get_tree().quit()


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func press(action: StringName, ticks: int = 1) -> void:
	Input.action_press(action)
	await wait(ticks)
	Input.action_release(action)


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (hdr_2d)
	img.save_png("%s/%02d_%s.png" % [out_dir, shot_n, label])
	shot_n += 1


func _key(code: Key) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await wait(3)


func _tree(test: bool) -> void:
	Loadout.test_mode = test
	Loadout.ichor = 342 if test else 7
	await wait(10)
	Input.action_press(&"skills")
	await wait(3)
	Input.action_release(&"skills")
	await wait(40)
	notes.append("face=%s active=%s" % [str(_face_name()), str(R38Tree.active())])
	await shot("open")
	for p: int in 5:
		await _key(KEY_E)
		await wait(30)
		await shot("page_%d" % p)
	await _key(KEY_E)  # back on the sword
	await wait(10)
	await _key(KEY_RIGHT)
	await _key(KEY_RIGHT)
	await wait(20)
	await shot("sword_cursor")
	await _key(KEY_ENTER)
	await wait(20)
	notes.append("ichor after the buy: %d" % Inventory.ichor())
	await shot("after_buy")
	await _key(KEY_TAB)
	await wait(10)


func _face_name() -> String:
	for n: Node in get_tree().root.find_children("R38TreeFace", "", true, false):
		return n.name
	for n2: Node in get_tree().root.find_children("R3*TreeFace", "", true, false):
		return n2.name
	return "none"


func crop(label: String, w: int = 200, h: int = 160) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var c: Vector2 = hero.get_global_transform_with_canvas().origin + Vector2(0.0, -24.0)
	var sx: float = float(img.get_width()) / vp.x
	var x: int = clampi(roundi(c.x * sx) - w / 2, 0, img.get_width() - w)
	var y: int = clampi(roundi(c.y * sx) - h / 2, 0, img.get_height() - h)
	img.get_region(Rect2i(x, y, w, h)).save_png("%s/frames/%s.png" % [out_dir, label])


## Standing, running, a jump into flight and the glide, the landing: a crop each few ticks (frames/), notes with the pose name, the lowest wing pixel vs his feet.
func _wings() -> void:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	Inventory.equip(&"seraph_wings")
	await wait(30)
	await shot("standing_folded")
	for i: int in 3:
		await crop("a_stand%d" % i)
		await wait(2)
	Input.action_press(&"move_right")
	for i2: int in 8:
		await wait(5)
		await crop("b_run%d" % i2)
		notes.append(_wing_note("run"))
	Input.action_release(&"move_right")
	await wait(10)
	Input.action_press(&"jump")
	await wait(2)
	var n: int = 0
	while n < 330:
		await wait(1)
		n += 1
		if n % 4 == 0 and n < 140:
			await crop("c_air%03d" % n)
			notes.append(_wing_note("air%d" % n))
		if n == 20 or n == 45 or n == 80 or n == 130:
			await shot("t%03d" % n)
		if n > 150 and hero.is_on_floor():
			break
	Input.action_release(&"jump")
	for i3: int in 12:
		await wait(1)
		await crop("d_land%02d" % i3)
		notes.append(_wing_note("land%d" % i3))
	await wait(10)
	await shot("landed")


func _wing_note(tag: String) -> String:
	for d: Node in hero.find_children("*", "", true, false):
		if d is PaperDoll:
			for L: Dictionary in ((d as PaperDoll)._layers as Array):
				if L.has("pose"):
					var n: Sprite2D = L["node"] as Sprite2D
					var low: int = R38Wings.lowest_row(n.texture, L["cell"] as Vector2i, int(L["cell_i"]))
					return "%s variant=%s pose=%s cell=%d floor=%s lowest_wing_y=%.0f feet_y=%.0f" % [tag, str(L.get("variant", "")), str(L.get("pose_name", "")), int(L["cell_i"]), str(hero.is_on_floor()), n.global_position.y + float(low), hero.global_position.y]
	return tag + " no wing layer"


## Run 39 U: the five new REPLAY clips as the player sees them: the book open, each node selected, one still at 1x about 1 s into its loop (the clip plays on the wall clock).
func _clips() -> void:
	Loadout.test_mode = true
	Loadout.ichor = 342
	await wait(10)
	Input.action_press(&"skills")
	await wait(3)
	Input.action_release(&"skills")
	await wait(40)
	var face: R38TreeFace = null
	for n: Node in get_tree().root.find_children("R38TreeFace", "", true, false):
		face = n as R38TreeFace
	if face == null:
		notes.append("no R38TreeFace")
		return
	for id: String in ["ledge", "pull", "well", "magnet", "heart"]:
		var want: StringName = &""
		for k: StringName in R38Tree.all_keys():
			if String(R38Tree.id_of(k)) == id:
				want = k
		if want == &"":
			notes.append("no key for " + id)
			continue
		face.set_page(R38Tree.page_of(want))
		face._set_cursor(want)
		for i: int in 4:
			await wait(18)
			await shot("%s_%d" % [id, i])
		notes.append("%s selected: page=%s" % [id, str(R38Tree.page_of(want))])


## Run 39 U item 3: the GEAR page as a new player sees it (only the coat in the bag: one owned, six locked), a selected locked piece, and test mode (all owned).
func _gear() -> void:
	Loadout.test_mode = false
	Loadout.ichor = 12
	Inventory.reset_to_defaults()
	await wait(10)
	Input.action_press(&"skills")
	await wait(3)
	Input.action_release(&"skills")
	await wait(40)
	var face: R38TreeFace = null
	for n: Node in get_tree().root.find_children("R38TreeFace", "", true, false):
		face = n as R38TreeFace
	if face == null:
		notes.append("no R38TreeFace")
		return
	face.set_page(&"gear")
	await wait(20)
	await shot("gear_new_player")
	face._set_cursor(R38Tree.key_of(&"gear", &"wings"))
	await wait(70)
	await shot("gear_wings_locked")
	Inventory.give(&"seraph_wings")
	await wait(20)
	await shot("gear_wings_owned")
	Loadout.test_mode = true
	face._set_cursor(R38Tree.key_of(&"gear", &"anchor"))
	await wait(70)
	await shot("gear_all_owned")
	notes.append("gear page: %d keys" % R38Tree.keys(&"gear").size())
	await _key(KEY_TAB)
	await wait(10)
