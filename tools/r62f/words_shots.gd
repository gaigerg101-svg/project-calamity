extends Node
## Run 62 F (D5, STORY > R62 CONCISE): the screens a player reads, IN GAME at 1x, the ROW set with --row=on|off (never a private pin), real key
## events through Input.parse_input_event. A copy of tools/r61f/menu_shots.gd (Run 61 F) with the R62 CONCISE row. Stills (sRGB) in --out:
##   title, esc_<beat>, tab_*, look_<beat> (the first HUD of the session: the KEYS card; then Tab), skip / main asks; --plan=a,b,c picks the steps.
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r62f/words_shots.tscn -- --out=<abs dir> --row=on

var _out: String = ""
var _row: bool = true
var _f: int = 0
var _wait: int = 0
var _release: Dictionary = {}
var _plan: Array[String] = ["look:home", "title", "esc:t59_03", "esc:forest_calm", "esc:sapheart", "tab:forest_calm"]
var _step: int = -1
var _phase: int = 0
var _beat: String = ""
var _test_was: bool = false
var _pg: int = 0
var _map_row: bool = false  ## --map=on: STORY > R62 MAP ON too (Esc > MAP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--row="):
			_row = a.trim_prefix("--row=") == "on"
		elif a.begins_with("--map="):
			_map_row = a.trim_prefix("--map=") == "on"
		elif a.begins_with("--plan="):
			_plan.assign(a.trim_prefix("--plan=").split(","))
	DirAccess.make_dir_recursive_absolute(_out)
	for a2: StringName in InputMap.get_actions():  # the plugged-in pad's drift must not move a menu
		for e: InputEvent in InputMap.action_get_events(a2):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a2, e)
	F2Tunables.set_value(R62Scope.ROW_CONCISE, _row)
	F2Tunables.set_value(R62Scope.ROW_MAP, _map_row)
	_test_was = Loadout.test_mode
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


func _shot(name: String) -> void:
	RenderingServer.force_draw()
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	var p: String = _out.path_join("%s_%s.png" % [name, "on" if _row else "off"])
	img.save_png(p)
	print("R62F_SHOT %s" % p)


func _menu_open() -> PauseMenu:
	for n: Node in get_tree().root.find_children("*", "PauseMenu", true, false):
		var m: PauseMenu = n as PauseMenu
		if m != null and m.is_open:
			return m
	return null


func _control() -> bool:
	var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
	var sc: Node = get_tree().current_scene
	if h == null or sc == null or sc is ShowcaseTitle or not h.is_visible_in_tree():
		return false
	var inp: Variant = h.get(&"input")
	return inp is InputSampler and (inp as InputSampler).enabled


func _next() -> void:
	_step += 1
	_phase = 0
	if _step >= _plan.size():
		Loadout.test_mode = _test_was
		print("R62F_SHOTS END")
		get_tree().quit(0)
		return
	var what: String = _plan[_step]
	_beat = what.get_slice(":", 1)
	if not what.begins_with("look"):
		Loadout.test_mode = false
	if what == "title" or what == "cont":
		get_tree().change_scene_to_file(Showcase.TITLE_SCENE)
	else:
		JumpTo.go(get_tree(), _beat)


func _process(_d: float) -> void:
	_f += 1
	for k: Variant in _release.keys():
		if _f >= int(_release[k]):
			_key(k as Key, false)
			_release.erase(k)
	if _f > 60 * 260:
		print("R62F_SHOTS TIMEOUT at %s" % (_plan[_step] if _step >= 0 and _step < _plan.size() else "-"))
		get_tree().quit(1)
		return
	if _wait > 0:
		_wait -= 1
		return
	if _step < 0:
		if _f > 5:
			_next()
		return
	var what: String = _plan[_step].get_slice(":", 0)
	match what:
		"title":
			_title()
		"esc":
			_esc()
		"tab":
			_tab()
		"look":
			_look()
		"skip":
			_skip()
		"main":
			_main_ask()
		"quit":
			_quit()
		"chain":
			_chain()
		"cont":
			_cont()
		"escmap":
			_esc_map()


func _title() -> void:
	var t: ShowcaseTitle = get_tree().current_scene as ShowcaseTitle
	if t == null or t.card != &"title" or not t.intro_done():
		return
	match _phase:
		0:
			_wait = 30
			_phase = 1
		1:
			_shot("title_toggle_off")
			var i: int = -1
			for j: int in t.shown.size():
				if R61Menu.is_toggle(t.shown[j]):
					i = j
			print("R62F title shown=%s" % str(t.shown))
			if i < 0:
				_next()
				return
			t.entry = i
			_tap(KEY_ENTER)
			_wait = 30
			_phase = 2
		2:
			print("R62F title after toggle shown=%s test_mode=%s" % [str(t.shown), str(Loadout.test_mode)])
			_shot("title_toggle_on")
			_tap(KEY_ENTER)  # the cursor stays on the toggle: OFF again
			_wait = 30
			_phase = 3
		3:
			print("R62F title after second press test_mode=%s" % str(Loadout.test_mode))
			_next()


func _esc() -> void:
	match _phase:
		0:
			if _control():
				for n: Node in get_tree().get_nodes_in_group(&"enemies"):
					n.queue_free()
				_wait = 60
				_phase = 1
		1:
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 2
		2:
			var m: PauseMenu = _menu_open()
			print("R62F esc %s test_mode=%s rows=%s" % [_beat, str(Loadout.test_mode), str(m.rows().map(func(r: Dictionary) -> String: return String(r["label"]))) if m != null else "NO MENU"])
			_shot("esc_%s_test%s" % [_beat, "1" if Loadout.test_mode else "0"])
			_tap(_key_of(&"pause"))  # Esc again: resume
			_wait = 30
			_phase = 3 if not Loadout.test_mode else 4
		3:
			Loadout.test_mode = true  # the main menu's toggle ON (as if pressed there)
			_phase = 1
		4:
			Loadout.test_mode = false
			_next()


func _tab() -> void:
	match _phase:
		0:
			if _control():
				for n: Node in get_tree().get_nodes_in_group(&"enemies"):
					n.queue_free()
				Chain._set_purse(0)
				_wait = 60
				_phase = 1
		1:
			_tap(_key_of(&"skills"))
			_wait = 50
			_phase = 2
		2:
			_shot("tab_empty_purse")
			var f: R38TreeFace = get_tree().root.find_child("R38TreeFace", true, false) as R38TreeFace
			print("R62F tab page=%s node=%s why=%s" % [String(f.page) if f != null else "-", String(f.ckey) if f != null else "-", f.why_text() if f != null else "-"])
			_tap(KEY_ENTER)  # a press that does nothing lights the line
			_wait = 20
			_phase = 3
		3:
			_shot("tab_after_press")
			Chain._set_purse(30)  # polish: what he can buy now pulses (and the count by the purse)
			_wait = 8
			_phase = 30
		30:
			_shot("tab_can_buy")
			_wait = 7
			_phase = 31
		31:
			_shot("tab_can_buy_b")  # the ring's next step
			_pg = 0
			_phase = 4
		4:
			var pages: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]
			var f2: R38TreeFace = get_tree().root.find_child("R38TreeFace", true, false) as R38TreeFace
			if _pg >= pages.size() or f2 == null:
				_tap(_key_of(&"skills"))
				_wait = 20
				_phase = 6
				return
			f2.set_page(pages[_pg])  # as a click on its side tab does
			_wait = 12
			_phase = 5
		5:
			var f3: R38TreeFace = get_tree().root.find_child("R38TreeFace", true, false) as R38TreeFace
			var pg: String = String(f3.page) if f3 != null else "-"
			print("R62F tab %s page=%s node=%s grey=%s why=%s weapon=%s class=%s" % [_beat, pg, String(f3.ckey) if f3 != null else "-", str(f3.grey(f3.ckey)) if f3 != null else "-", f3.why_text() if f3 != null else "-", String(Loadout.weapon), String(Story.picked)])
			_shot("tab_%s_%s" % [_beat, pg])
			_pg += 1
			_phase = 4
		6:
			_next()


## N23: the hero's look as his saved settings leave it (row OFF: his saved "awakened" cheat = the white hair; ON: his own hair), then Tab's preview.
func _look() -> void:
	match _phase:
		0:
			if _control():
				for n: Node in get_tree().get_nodes_in_group(&"enemies"):
					n.queue_free()
				_wait = 70
				_phase = 1
		1:
			var h: Node = get_tree().get_first_node_in_group(&"hero")
			print("R62F look %s awakened=%s test_mode=%s awakening=%d" % [_beat, str(h.get(&"awakened")) if h != null else "-", str(Loadout.test_mode), GameState.awakening])
			_shot("look_%s" % _beat)
			_tap(_key_of(&"skills"))
			_wait = 50
			_phase = 2
		2:
			_shot("look_%s_tab" % _beat)
			_tap(_key_of(&"skills"))
			_wait = 30
			_phase = 3
		3:
			_next()

## N9: a person's SKIP ROOM: Esc, Down to the SKIP ROOM row (0.2 s a press), Enter (it asks), Enter; then where he lands (scene, x) and a still.
var _skip_scene: String = ""
var _downs: int = 0


func _skip() -> void:
	match _phase:
		0:
			if _control():
				_wait = 60
				_phase = 1
		1:
			Showcase.begin_run = true  # as NEW GAME leaves it (a JUMP TO does not): the route's end is END OF CHAPTER 1, not the title
			_skip_scene = get_tree().current_scene.scene_file_path
			var h0: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
			print("R62F skip %s from %s x=%.0f" % [_beat, _skip_scene, h0.global_position.x if h0 != null else -1.0])
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 2
		2:
			var m: PauseMenu = _menu_open()
			if m == null:
				print("R62F skip %s NO MENU" % _beat)
				_next()
				return
			var want: int = -1
			var rs: Array[Dictionary] = m.rows()
			for i: int in rs.size():
				if rs[i]["id"] == R61Menu.SKIP_ID:
					want = i
			if want < 0:
				print("R62F skip %s NO SKIP ROW rows=%s" % [_beat, str(rs.map(func(r: Dictionary) -> String: return String(r["label"])))])
				_tap(_key_of(&"pause"))
				_wait = 20
				_phase = 9
				return
			if m.row_index < want:
				_tap(KEY_DOWN)
				_wait = 12
				return
			_shot("skip_%s_menu" % _beat)
			_tap(KEY_ENTER)
			_wait = 20
			_phase = 3
		3:
			var m2: PauseMenu = _menu_open()
			print("R62F skip %s asks: %s" % [_beat, m2.warning if m2 != null else "-"])
			_shot("skip_%s_ask" % _beat)
			_tap(KEY_ENTER)
			_wait = 30
			_phase = 4
		4:
			_downs += 1
			var sc: Node = get_tree().current_scene
			var moved: bool = sc != null and sc.scene_file_path != _skip_scene
			if (moved and _control()) or _downs > 420:
				_wait = 12  # polish: the landing plate is up for one second
				_phase = 5
			elif not moved and _downs > 90 and _control():  # the yard moves him inside one scene
				_wait = 10
				_phase = 5
		5:
			var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
			print("R62F skip %s landed %s x=%.0f results=%s purse=%d plate=%s" % [_beat, get_tree().current_scene.scene_file_path, h.global_position.x if h != null else -1.0, str(GameState.boss_results), Inventory.ichor(), R61Plate.last_text])
			_shot("skip_%s_landed" % _beat)
			_downs = 0
			_next()
		9:
			_next()

## NEXT 15: Esc, Down to MAIN MENU, Enter once: the ask line (in a boss arena it says where CONTINUE starts); Esc closes the menu.
func _main_ask() -> void:
	match _phase:
		0:
			if _control():
				_wait = 60
				_phase = 1
		1:
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 2
		2:
			var m: PauseMenu = _menu_open()
			if m == null:
				_next()
				return
			var want: int = -1
			var rs: Array[Dictionary] = m.rows()
			for i: int in rs.size():
				if rs[i]["id"] == R61Menu.TITLE_ID:
					want = i
			if want >= 0 and m.row_index < want:
				_tap(KEY_DOWN)
				_wait = 12
				return
			_tap(KEY_ENTER)
			_wait = 20
			_phase = 3
		3:
			var m2: PauseMenu = _menu_open()
			print("R62F main %s asks: %s" % [_beat, m2.warning if m2 != null else "-"])
			_shot("main_%s_ask" % _beat)
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 4
		4:
			_next()

## The exit crash (the lead, 11:23): a person's QUIT from Esc (Esc, Down to QUIT, Enter, Enter: it asks once), whatever the plan's beat; the
## process's exit code is godot_slot's answer (0 = clean).
func _quit() -> void:
	match _phase:
		0:
			if _control():
				_wait = 120
				_phase = 1
		1:
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 2
		2:
			var m: PauseMenu = _menu_open()
			if m == null:
				print("R62F quit %s NO MENU" % _beat)
				get_tree().quit(9)
				return
			var want: int = -1
			var rs: Array[Dictionary] = m.rows()
			for i: int in rs.size():
				if rs[i]["id"] == &"quit":
					want = i
			if want >= 0 and m.row_index < want:
				_tap(KEY_DOWN)
				_wait = 12
				return
			print("R62F quit %s: QUIT pressed twice in %s" % [_beat, get_tree().current_scene.scene_file_path])
			_tap(KEY_ENTER)
			_wait = 20
			_phase = 3
		3:
			_tap(KEY_ENTER)
			_wait = 600
			_phase = 4
		4:
			print("R62F quit %s: still running 10 s after QUIT" % _beat)
			get_tree().quit(8)

## N9 end to end: one JUMP TO, then SKIP ROOM pressed like a person (Esc, Down to it, Enter, Enter) every few seconds until the credits (END
## OF CHAPTER 1) or 40 skips; prints each landing (scene, x, the skip's log line).
var _chain_n: int = 0
var _chain_f: int = 0


func _chain() -> void:
	var sc: Node = get_tree().current_scene
	if sc != null and sc.scene_file_path.contains("credits"):
		print("R62F chain END: the credits after %d skips; R61Skip.log=%s results=%s" % [_chain_n, str(R61Skip.log), str(GameState.boss_results)])
		_shot("chain_credits")
		_next()
		return
	match _phase:
		0:
			Showcase.begin_run = true
			if _control():
				_chain_f = 0
				_wait = 90
				_phase = 1
		1:
			if _chain_n >= 60:
				print("R62F chain STOP: 40 skips, at %s" % (sc.scene_file_path if sc != null else "-"))
				_next()
				return
			_tap(_key_of(&"pause"))
			_wait = 24
			_phase = 2
		2:
			var m: PauseMenu = _menu_open()
			if m == null:
				_phase = 1
				_wait = 30
				return
			var want: int = -1
			var rs: Array[Dictionary] = m.rows()
			for i: int in rs.size():
				if rs[i]["id"] == R61Menu.SKIP_ID:
					want = i
			if want < 0:
				print("R62F chain no SKIP ROOM in %s (rows %s)" % [sc.scene_file_path if sc != null else "-", str(rs.map(func(r: Dictionary) -> String: return String(r["label"])))])
				_tap(_key_of(&"pause"))
				_wait = 120
				_phase = 1
				_chain_n += 1
				return
			if m.row_index < want:
				_tap(KEY_DOWN)
				_wait = 10
				return
			_tap(KEY_ENTER)
			_wait = 14
			_phase = 3
		3:
			_tap(KEY_ENTER)
			_chain_n += 1
			_chain_f = 0
			_wait = 30
			_phase = 4
		4:
			_chain_f += 1
			if (_control() and _chain_f > 150) or _chain_f > 900:
				var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
				print("R62F chain %d -> %s x=%.0f last=%s" % [_chain_n, sc.scene_file_path if sc != null else "-", h.global_position.x if h != null else -1.0, R61Skip.log[R61Skip.log.size() - 1] if not R61Skip.log.is_empty() else "-"])
				_phase = 1

## Run 62 F: a person's CONTINUE from the title (his copy: the Wasteland): the first screen after it, then 5 s later (the KEYS card, the goal plate).
func _cont() -> void:
	match _phase:
		0:
			var t: ShowcaseTitle = get_tree().current_scene as ShowcaseTitle
			if t == null or t.card != &"title" or not t.intro_done():
				return
			var i: int = t.shown.find("CONTINUE")
			if i < 0:
				_next()
				return
			t.entry = i
			_wait = 20
			_phase = 1
		1:
			_tap(KEY_ENTER)
			_phase = 2
		2:
			if _control():
				_wait = 30
				_phase = 3
		3:
			print("R62F cont scene=%s" % get_tree().current_scene.scene_file_path)
			_shot("cont_first")
			_wait = 300
			_phase = 4
		4:
			_shot("cont_5s")
			_next()


## Run 62 F: Esc > MAP as a person does it: Esc, Down to MAP, Enter: the map over the menu; Esc closes the map (the menu is still there); Esc again.
func _esc_map() -> void:
	match _phase:
		0:
			if _control():
				_wait = 60
				_phase = 1
		1:
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 2
		2:
			var m: PauseMenu = _menu_open()
			if m == null:
				print("R62F escmap %s NO MENU" % _beat)
				_next()
				return
			var want: int = -1
			var rs: Array[Dictionary] = m.rows()
			for i: int in rs.size():
				if rs[i]["id"] == R62Frame.MAP_ID:
					want = i
			print("R62F escmap %s rows=%s" % [_beat, str(rs.map(func(r: Dictionary) -> String: return String(r["label"])))])
			if want < 0:
				_tap(_key_of(&"pause"))
				_wait = 20
				_phase = 9
				return
			if m.row_index < want:
				_tap(KEY_DOWN)
				_wait = 12
				return
			_shot("escmap_%s_menu" % _beat)
			_tap(KEY_ENTER)
			_wait = 45
			_phase = 3
		3:
			print("R62F escmap %s opened=%s log=%s paused=%s" % [_beat, str(R62Frame.log), str(R62Frame.log), str(get_tree().paused)])
			_shot("escmap_%s_map" % _beat)
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 4
		4:
			var m2: PauseMenu = _menu_open()
			print("R62F escmap %s after Esc: menu_open=%s paused=%s" % [_beat, str(m2 != null), str(get_tree().paused)])
			_shot("escmap_%s_back" % _beat)
			_tap(_key_of(&"pause"))
			_wait = 30
			_phase = 5
		5:
			print("R62F escmap %s closed: menu_open=%s paused=%s" % [_beat, str(_menu_open() != null), str(get_tree().paused)])
			_next()
		9:
			_next()
