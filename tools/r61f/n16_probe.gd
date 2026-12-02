extends Node
## Run 61 F (N16, GG 1 Dec: "for some reason upgrading in tab doenst work"): a PERSON-PACED buy in Tab, in game, with real key and mouse events
## (Input.parse_input_event). Two ways in:
##   --mode=continue : the title, CONTINUE (Enter) on the save in this user folder (a COPY of GG's), then Tab;
##   --mode=jump     : JUMP TO <beat> (BEGIN's story, Tab owned) with the purse set to --purse=N, then Tab.
## Then: 1.5 s standing, Tab, 1 s looking, Enter on the node the book opened on, 0.7 s, E page by page to MOVE (0.5 s a press), Enter,
## E to OTHER, the mouse onto HEART and a click, Tab to close. Every step prints one "N16 {...}" JSON line (page, node, state, cost,
## purse, the weapon's tier, test mode, the answer) and saves a still (sRGB) in --out.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed res://tools/r61f/n16_probe.tscn -- --mode=continue --out=<abs dir>

var _out: String = ""
var _mode: String = "continue"
var _beat: String = "forest_calm"
var _purse: int = 31
var _f: int = 0
var _phase: StringName = &"boot"
var _wait: int = 0
var _release: Dictionary = {}
var _steps: Array[Dictionary] = []
var _e_presses: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--mode="):
			_mode = a.trim_prefix("--mode=")
		elif a.begins_with("--beat="):
			_beat = a.trim_prefix("--beat=")
		elif a.begins_with("--purse="):
			_purse = int(a.trim_prefix("--purse="))
		elif a.begins_with("--menu="):
			F2Tunables.set_value(&"r61_menu", a.trim_prefix("--menu=") == "on")  # UI > R61 MENU (the why line, the grey pages)
	DirAccess.make_dir_recursive_absolute(_out)
	for a: StringName in InputMap.get_actions():  # a real pad is plugged into this PC: its drift must not move the book's cursor (the walk does the same)
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
	var me: Node = self
	get_parent().remove_child.call_deferred(me)
	get_tree().root.add_child.call_deferred(me)


func _key(k: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _tap(k: Key) -> void:
	if k == KEY_NONE or _release.has(k):
		return
	_key(k, true)
	_release[k] = _f + 6


func _key_of(action: StringName) -> Key:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: InputEventKey = e as InputEventKey
			return k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
	return KEY_NONE


## A point of the 640 x 360 game in the WINDOW's pixels (the window may be scaled 2x-5x: the OS sends window pixels).
func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _mouse_move(p: Vector2) -> void:
	p = _win(p)
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	Input.parse_input_event(m)


func _click(p: Vector2, down: bool) -> void:
	p = _win(p)
	var b: InputEventMouseButton = InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.position = p
	b.global_position = p
	b.pressed = down
	Input.parse_input_event(b)


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(_out.path_join("%02d_%s.png" % [_steps.size(), name]))


func _hero() -> Node2D:
	return get_tree().get_first_node_in_group(&"hero") as Node2D


func _control() -> bool:
	var h: Node2D = _hero()
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _face() -> R38TreeFace:
	return get_tree().root.find_child("R38TreeFace", true, false) as R38TreeFace


func _screen() -> SkillTreeScreen:
	var f: R38TreeFace = _face()
	return f.screen if f != null else null


func _record(step: String, extra: Dictionary = {}) -> void:
	var f: R38TreeFace = _face()
	var d: Dictionary = {"step": step, "t_s": snappedf(float(_f) / 60.0, 0.01), "mode": _mode, "test_mode": Loadout.test_mode, "kit_active": Kit.active(),
		"kit_tab": Kit.has(&"tab"), "purse": Inventory.ichor(), "weapon": String(Loadout.weapon), "tier_in_play": WeaponTiers.tier_of(Loadout.weapon),
		"books_open": SkillTreeScreen.books_open, "menu_row": F2Tunables.get_b(&"r61_menu", false), "scene": get_tree().current_scene.scene_file_path if get_tree().current_scene != null else ""}
	if f != null and f.visible:
		d["page"] = String(f.page)
		d["node"] = String(f.ckey)
		if f.ckey != &"":
			d["state"] = String(R38Tree.state(f.ckey))
			d["cost"] = R38Tree.cost(f.ckey)
			d["needs"] = R38Tree.needs_text(f.ckey)
		d["last_result"] = String(f.last_result)
		d["why"] = f.why_text()
		var wk: StringName = StringName("%s.t2" % String(f.page)) if R38Tree.is_weapon(f.page) else &""
		if wk != &"":
			d["t2_state"] = String(R38Tree.state(wk))
	d["story_owned"] = SkillNodes.story_owned.keys().map(func(k: Variant) -> String: return String(k))
	d.merge(extra, true)
	_steps.append(d)
	print("N16 " + JSON.stringify(d))
	_shot(step)


func _process(_d: float) -> void:
	_f += 1
	for k: Variant in _release.keys():
		if _f >= int(_release[k]):
			_key(k as Key, false)
			_release.erase(k)
	if _f > 60 * 200:
		_finish("timeout in " + String(_phase))
		return
	if _wait > 0:
		_wait -= 1
		return
	var sc: Node = get_tree().current_scene
	match _phase:
		&"boot":
			if _f < 5:
				return
			if _mode == "continue":
				get_tree().change_scene_to_file(Showcase.TITLE_SCENE)
				_phase = &"title"
			else:
				JumpTo.go(get_tree(), _beat)
				_phase = &"to_control"
		&"title":
			var t: ShowcaseTitle = sc as ShowcaseTitle
			if t != null and t.card == &"title" and t.intro_done():
				var i: int = t.shown.find(ShowcaseTitle.CONTINUE)
				print("N16 title shown=%s continue_at=%d dim=%s" % [str(t.shown), i, str(t.r59_dim(i)) if i >= 0 else "-"])
				if i < 0 or t.r59_dim(i):
					_finish("no CONTINUE on the title")
					return
				t.entry = i
				_tap(KEY_ENTER)
				_phase = &"to_control"
		&"to_control":
			if _control():
				if _mode == "jump":
					Chain._set_purse(_purse)
				_phase = &"stand"
				_wait = 90  # a person stands 1.5 s
		&"stand":
			for n: Node in get_tree().get_nodes_in_group(&"enemies"):  # a calm look (a capture, not a play): the room's walkers are taken away
				n.queue_free()
			_record("before_tab")
			_tap(_key_of(&"skills"))
			_phase = &"tab_open"
			_wait = 60  # 1 s looking at the book
		&"tab_open":
			_record("tab_open")
			_tap(KEY_ENTER)
			_phase = &"after_enter"
			_wait = 42
		&"after_enter":
			_record("after_enter_first_node")
			_phase = &"to_move"
		&"to_move":
			var f: R38TreeFace = _face()
			if f == null or not f.visible:
				_finish("the book is not open")
				return
			if f.page == &"move" or _e_presses > 8:
				_record("move_page")
				_tap(KEY_ENTER)
				_phase = &"after_move_enter"
				_wait = 42
			else:
				_record("page_" + String(f.page), {"why": f.why_text(), "hand": String(_hero().get(&"combat").get(&"weapon")) if _hero() != null and _hero().get(&"combat") != null else ""})
				_tap(KEY_E)
				_e_presses += 1
				_wait = 30
		&"after_move_enter":
			_record("after_enter_move")
			_tap(KEY_E)
			_phase = &"other_page"
			_wait = 40
		&"other_page":
			var f2: R38TreeFace = _face()
			if f2 == null:
				_finish("no face")
				return
			var at: Vector2 = f2.node_screen(&"other.well")
			_mouse_move(at)
			_record("other_page_hover_well", {"mouse": [at.x, at.y], "window": [get_tree().root.size.x, get_tree().root.size.y], "mouse_in_game": [get_viewport().get_mouse_position().x, get_viewport().get_mouse_position().y]})
			_click(at, true)
			_phase = &"click_up"
			_wait = 6
		&"click_up":
			var f3: R38TreeFace = _face()
			_click(f3.node_screen(&"other.well") if f3 != null else Vector2.ZERO, false)
			_phase = &"after_click"
			_wait = 40
		&"after_click":
			_record("after_click_well")
			_tap(_key_of(&"skills"))
			_phase = &"closed"
			_wait = 40
		&"closed":
			_record("closed")
			_finish("done")


func _finish(why: String) -> void:
	print("N16 END %s" % why)
	var fa: FileAccess = FileAccess.open(_out.path_join("n16_steps.json"), FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify({"why": why, "steps": _steps}, " "))
		fa.close()
	set_process(false)
	get_tree().quit(0)
