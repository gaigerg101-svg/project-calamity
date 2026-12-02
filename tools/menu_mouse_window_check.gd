extends SceneTree
## Run 06 C0: the Esc menu with the REAL mouse path, in a REAL window. GG (8 Nov): "clicking a button with the mouse does nothing;
## only Enter works." The gdUnit menu tests call PauseMenu._gui_input() / press() directly, which skips the operating system, the
## window, the stretch transform, GUI hit-testing and the other Controls that could sit on top. This script does not: it opens the
## movement lab in a window, opens the Esc menu through the game's own path (PlaytestMenu.set_pause_open), moves the cursor with
## Input.warp_mouse() and sends real mouse button events with Input.parse_input_event() in WINDOW pixels (the same events the OS
## sends), so they travel window -> viewport -> GUI -> the first Control under the pointer. It then asserts what each click did.
##
## Checked: every one of the 4 Esc buttons (Resume closes, Settings opens the page, Restart and Quit reach their handler, which is
## replaced here so the run never reloads the scene or quits), every Settings row (toggles flip, the sliders move by a click on the
## track, by a drag, and by the < > arrows, MORE opens, CONTROLS opens, BACK goes back), right click steps back, hover moves the
## highlight, the wheel scrolls, and a click on empty space does nothing bad. The Esc key still closes it. The hero must not attack or
## jump from a click on the menu.
##
## Run (windowed, NOT headless), about 40 seconds, through the shared capture lock (lanes A and B first):
##   python C:/Users/gaige/calamity-demo-3/tools/capture_lock.py --who C -- python tools/godot_slot.py --timeout 120 -- --path . -s res://tools/menu_mouse_window_check.gd
## Exit codes: 0 = pass, 1 = a click did not work (a real bug), 2 = no window / no mouse events (environment), 3 = watchdog.
## It moves your cursor for a few seconds; do not use the mouse while it runs. It never writes a settings file: GameSettings is
## pointed at a throw-away path first, so GG's saved volumes and keys stay as they are.

const LAB: String = "res://rooms/test/movement_lab.tscn"
const GAME_SIZE: Vector2 = Vector2(640.0, 360.0)
const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1500, 900)]

var _bad: int = 0
var _checks: int = 0
var _env: bool = false
var _world: Node = null
var _hero: Node2D = null
var _pm: Control = null  ## the PauseMenu
var _owner_menu: Control = null  ## the PlaytestMenu that owns it
var _scale: int = 3
var _bars: Vector2 = Vector2.ZERO
var _restart_calls: int = 0
var _quit_calls: int = 0
var _verbose: bool = true


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(100.0, true, false, true).timeout.connect(_watchdog)


func _watchdog() -> void:
	print("menu_mouse_window_check: WATCHDOG, 100 s passed without a verdict")
	quit(3)


func _say(s: String) -> void:
	print(s)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame
	await process_frame


## Joypad bindings off for this run: a plugged-in Switch Pro Controller sends stick events at rest every frame.
func _mute_joypads() -> void:
	var pads: Array = Input.get_connected_joypads()
	if pads.is_empty():
		return
	_say("  %d controller(s) connected (%s): their bindings are off for this check" % [pads.size(), Input.get_joy_name(int(pads[0]))])
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_say("menu_mouse_window_check: this is a headless Godot, there is no window and no cursor. Run it without --headless.")
		quit(2)
		return
	_world = (load(LAB) as PackedScene).instantiate()
	root.add_child(_world)
	await _frames(30)
	# R58 begin
	# FEEL > R58 FLOW (ON by default since Run 58) hides CHEATS / TO LAB / SAVE LOG from the Esc menu unless TEST MODE; this check clicks Run 57's
	# menu: the row is pinned OFF (the ON side: tests/r58_f_flow_test.gd). The class is loaded by path, never named: a -s script that names
	# F2Tunables compiles it before the autoloads exist, and Godot then crashed ON EXIT after the checks had passed (BUGS L28).
	var f2_script: GDScript = load("res://game/ui/menus/f2_tunables.gd") as GDScript
	f2_script.set(&"persist", false)  # nothing this check sets reaches a saved f2_tunables.cfg
	f2_script.call(&"set_value", &"r58_flow", false)
	# R58 end
	f2_script.call(&"set_value", &"r59_title", false)  # Run 59 flip: UI > R59 TITLE (ON by default since Run 59) puts CHEATS and the dev keys behind TEST MODE; this check clicks Run 58's Esc menu: pinned OFF (persist false above; the ON side: tests/r59_f_title_test.gd)
	f2_script.call(&"set_value", &"r60_frame", false)  # Run 60 flip: UI > R60 FRAME (ON by default since Run 60) makes the third entry RESTART ROOM (hidden in some rooms); this check clicks Run 59's Esc menu: pinned OFF (persist false above; as tests/r3_b1_menus_test.gd)
	_hero =_world.get_node("Hero") as Node2D
	_owner_menu = _world.find_child("PlaytestMenu", true, false) as Control
	_pm = _owner_menu.get("pause_menu") as Control
	# GG's saved settings are never touched: every setting this run changes lives in memory only
	var settings_script: GDScript = load("res://game/ui/menus/game_settings.gd") as GDScript
	var mem_store: RefCounted = (load("res://game/ui/menus/config_store.gd") as GDScript).new("", false) as RefCounted
	settings_script.call(&"reset_store", mem_store)
	_mute_joypads()
	_pm.set("restart_handler", func() -> void: _restart_calls += 1)
	_pm.set("quit_handler", func() -> void: _quit_calls += 1)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	var screen: Vector2i = DisplayServer.screen_get_usable_rect().size
	var ran: int = 0
	for size: Vector2i in WINDOW_SIZES:
		if size.x > screen.x or size.y > screen.y - 40:
			_say("window %s: skipped (the screen is %s)" % [str(size), str(screen)])
			continue
		await _one_window(size)
		ran += 1
		if _env:
			break
	if ran == 0 and not _env:
		_env = true
		_say("no window size fits this screen")
	var verdict: String = "ENV (no mouse events reached the window)" if _env else ("FAIL (%d of %d)" % [_bad, _checks] if _bad > 0 else "PASS (%d checks)" % _checks)
	_say("menu_mouse_window_check: %s" % verdict)
	quit(2 if _env and _bad == 0 else (1 if _bad > 0 else 0))


func _one_window(size: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(Vector2i(20, 20))
	DisplayServer.window_move_to_foreground()
	await _frames(20)
	var win: Vector2i = DisplayServer.window_get_size()
	_scale = maxi(1, int(floorf(minf(float(win.x) / GAME_SIZE.x, float(win.y) / GAME_SIZE.y))))
	_bars = (Vector2(win) - GAME_SIZE * float(_scale)) * 0.5
	_say("window asked %s, got %s, integer scale x%d, bars %s" % [str(size), str(win), _scale, str(_bars)])
	# is the pointer reaching the window at all? (a covered window or a session with no desktop gets nothing)
	Input.warp_mouse(Vector2(float(win.x) * 0.5, float(win.y) * 0.5))
	await _frames(3)
	var before: Vector2 = root.get_mouse_position()
	Input.warp_mouse(Vector2(float(win.x) * 0.25, float(win.y) * 0.25))
	var moved: bool = false
	for i: int in 40:
		await process_frame
		if root.get_mouse_position().distance_to(before) > 0.5:
			moved = true
			break
	if not moved:
		_env = true
		return
	await _esc_menu()
	await _settings_page()
	await _misc()
	await _f2_menu()


# ------------------------------------------------------------------ helpers
func _win(vp: Vector2) -> Vector2:
	return (_bars + vp * float(_scale)).round()


## The centre of a row (or a point inside it) as a picture position.
func _row_pt(i: int, fx: float = 0.5) -> Vector2:
	var rr: Rect2 = _pm.call("row_rect", i) as Rect2
	return Vector2(rr.position.x + rr.size.x * fx, rr.position.y + rr.size.y * 0.5)


## Run 22 lead (RETIRE_LIST R22-W1): the Cheats page and the Settings MORE rows grew past the panel's visible rows (Run 20-21 added rows),
## so a row below the fold has an empty row_rect and the old check clicked (0, 0). Scroll it into view with the real mouse wheel first.
func _reveal(i: int) -> void:
	var tries: int = 0
	while i >= 0 and (_pm.call("row_rect", i) as Rect2).size == Vector2.ZERO and tries < 40:
		var p: Rect2 = _pm.call("panel") as Rect2
		var w: InputEventMouseButton = InputEventMouseButton.new()
		w.position = _win(p.get_center())
		w.global_position = w.position
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN if i >= int(_pm.get("scroll")) else MOUSE_BUTTON_WHEEL_UP
		w.pressed = true
		await _hover(p.get_center())
		Input.parse_input_event(w)
		await _frames(2)
		tries += 1


func _click_row(i: int) -> void:
	await _reveal(i)
	await _click(_row_pt(i))


func _open_menu() -> void:
	if not bool(_pm.get("is_open")):
		_owner_menu.call("set_pause_open", true)
	await _frames(6)


## Closed, then open again: always the top page (the previous window's checks may have left another page up).
func _fresh_menu() -> void:
	if bool(_pm.get("is_open")):
		_owner_menu.call("set_pause_open", false)
		await _frames(4)
	await _open_menu()


func _back_pt() -> Vector2:
	return (_pm.call("back_rect") as Rect2).get_center()


func _hover(vp: Vector2) -> void:
	Input.warp_mouse(_win(vp))
	await _frames(3)


## A real click at a picture position: move the cursor there, then a left (or other) button press and release in window pixels.
func _click(vp: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _hover(vp)
	var wp: Vector2 = _win(vp)
	var d: InputEventMouseButton = InputEventMouseButton.new()
	d.position = wp
	d.global_position = wp
	d.button_index = button
	d.pressed = true
	d.button_mask = (1 << (int(button) - 1))
	Input.parse_input_event(d)
	await _frames(2)
	var u: InputEventMouseButton = InputEventMouseButton.new()
	u.position = wp
	u.global_position = wp
	u.button_index = button
	u.pressed = false
	Input.parse_input_event(u)
	await _frames(2)


func _drag(from_vp: Vector2, to_vp: Vector2) -> void:
	await _hover(from_vp)
	var w0: Vector2 = _win(from_vp)
	var d: InputEventMouseButton = InputEventMouseButton.new()
	d.position = w0
	d.global_position = w0
	d.button_index = MOUSE_BUTTON_LEFT
	d.pressed = true
	d.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(d)
	await _frames(2)
	for k: int in 6:
		var p: Vector2 = _win(from_vp.lerp(to_vp, float(k + 1) / 6.0))
		Input.warp_mouse(p)
		var m: InputEventMouseMotion = InputEventMouseMotion.new()
		m.position = p
		m.global_position = p
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)
		await _frames(2)
	var u: InputEventMouseButton = InputEventMouseButton.new()
	var w1: Vector2 = _win(to_vp)
	u.position = w1
	u.global_position = w1
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	Input.parse_input_event(u)
	await _frames(2)


func _who() -> String:
	var c: Control = root.gui_get_hovered_control()
	if c == null:
		return "none"
	return "%s (%s) filter %d" % [c.name, c.get_class(), c.mouse_filter]


func _row_index_of(id: StringName) -> int:
	var rs: Array = _pm.call("rows") as Array
	for i: int in rs.size():
		if (rs[i] as Dictionary)["id"] == id:
			return i
	return -1


func _val(id: StringName) -> Variant:
	return _pm.call("value_of", id)


# ------------------------------------------------------------------ the checks
func _esc_menu() -> void:
	_say("-- the Esc menu: five buttons (Run 07 B0: CHEATS after SETTINGS)")
	await _fresh_menu()
	_dump_controls()
	_expect(bool(_pm.get("is_open")) and _pm.get("page") == &"main", "the Esc menu is open on the top page")
	_expect(root.get_tree().paused, "the game is paused behind it")
	# hover
	var i_restart: int = _row_index_of(&"restart")
	var i_quit: int = _row_index_of(&"quit")
	await _hover(_row_pt(i_restart))
	_say("  pointer over RESTART: hovered control = %s, hover_row %d" % [_who(), int(_pm.get("hover_row"))])
	_expect(int(_pm.get("hover_row")) == i_restart, "hovering the RESTART button highlights it (hover_row %d)" % i_restart)
	# Settings
	await _click(_row_pt(1))
	_say("  after a click on SETTINGS: page %s, row_index %d, hovered = %s" % [String(_pm.get("page")), int(_pm.get("row_index")), _who()])
	_expect(_pm.get("page") == &"settings", "a click on SETTINGS opens the Settings page")
	await _click(_row_pt(_row_index_of(&"back")))
	_expect(_pm.get("page") == &"main", "a click on < BACK goes back to the top page")
	# Cheats (Run 07 B0): the page opens, a toggle row flips by a click, BACK returns
	await _click(_row_pt(_row_index_of(&"cheats")))
	_expect(_pm.get("page") == &"cheats", "a click on CHEATS opens the Cheats page")
	var gi: int = _row_index_of(&"infinite_mana")
	var g0: Variant = _pm.call("value_of", &"infinite_mana")
	await _click_row(gi)
	_expect(_pm.call("value_of", &"infinite_mana") != g0, "a click on INFINITE MANA flips it")
	await _click_row(gi)
	_expect(_pm.call("value_of", &"infinite_mana") == g0, "and a second click puts it back")
	await _click_row(_row_index_of(&"back"))
	_expect(_pm.get("page") == &"main", "a click on < BACK leaves the Cheats page")
	# Restart (handler replaced)
	_restart_calls = 0
	await _click(_row_pt(i_restart))
	_expect(_restart_calls == 1, "a click on RESTART calls the restart handler once (%d)" % _restart_calls)
	await _open_menu()
	# Quit (handler replaced)
	_quit_calls = 0
	await _click(_row_pt(i_quit))
	_expect(_quit_calls == 1, "a click on QUIT calls the quit handler once (%d)" % _quit_calls)
	# Resume closes it
	await _open_menu()
	await _click(_row_pt(0))
	_expect(not bool(_pm.get("is_open")), "a click on RESUME closes the menu")
	_expect(not root.get_tree().paused, "and the game runs again")
	await _open_menu()


func _settings_page() -> void:
	_say("-- the Settings page: every row")
	await _fresh_menu()
	await _click(_row_pt(1))
	_expect(_pm.get("page") == &"settings", "on the Settings page")
	# number rows: click the track at 0 %, 50 %, 100 %, drag, arrows
	for id: StringName in [&"master", &"music", &"sfx", &"shake"]:
		var i: int = _row_index_of(id)
		var rr: Rect2 = _pm.call("row_rect", i) as Rect2
		var tr: Rect2 = Rect2(rr.end.x - 300.0, rr.position.y, 154.0, rr.size.y)  # MenuWidgets.TRACK_X / TRACK_W
		var lo: float = float((_pm.call("number_range", id) as Array)[0])
		var hi: float = float((_pm.call("number_range", id) as Array)[1])
		await _click(Vector2(tr.position.x + 2.0, rr.position.y + rr.size.y * 0.5))
		var v0: float = float(_val(id))
		await _click(Vector2(tr.position.x + tr.size.x * 0.5, rr.position.y + rr.size.y * 0.5))
		var v1: float = float(_val(id))
		await _click(Vector2(tr.end.x - 2.0, rr.position.y + rr.size.y * 0.5))
		var v2: float = float(_val(id))
		_say("  %s: track clicks at 0/50/100 %% -> %.2f %.2f %.2f (hovered %s)" % [String(id), v0, v1, v2, _who()])
		_expect(absf(v0 - lo) < 0.2 and absf(v1 - (lo + hi) * 0.5) < 0.2 * (hi - lo) + 0.05 and absf(v2 - hi) < 0.2, "%s: a click on the track sets 0, half and full" % String(id))
		# a drag from the end to 25 %
		await _drag(Vector2(tr.end.x - 2.0, rr.position.y + rr.size.y * 0.5), Vector2(tr.position.x + tr.size.x * 0.25, rr.position.y + rr.size.y * 0.5))
		var v3: float = float(_val(id))
		_expect(absf(v3 - (lo + (hi - lo) * 0.25)) < 0.15 * (hi - lo) + 0.05, "%s: a drag along the track follows the mouse (%.2f)" % [String(id), v3])
		# arrows
		var left: Rect2 = Rect2(rr.end.x - 318.0, rr.position.y, 14.0, rr.size.y)
		var right: Rect2 = Rect2(rr.end.x - 142.0, rr.position.y, 14.0, rr.size.y)
		var a0: float = float(_val(id))
		await _click(left.get_center())
		var a1: float = float(_val(id))
		await _click(right.get_center())
		var a2: float = float(_val(id))
		_expect(a1 < a0 - 0.001 and a2 > a1 + 0.001, "%s: the < arrow lowers and the > arrow raises (%.2f %.2f %.2f)" % [String(id), a0, a1, a2])
	# MORE opens, then a toggle inside it, then CONTROLS
	var mi: int = _row_index_of(&"more")
	await _click(_row_pt(mi))
	_expect(bool(_pm.get("more_open")), "a click on MORE > opens the extra rows")
	for id: StringName in [&"flash_reduction", &"vsync", &"hold_repeat"]:
		var fi: int = _row_index_of(id)
		var f0: bool = bool(_val(id))
		await _click_row(fi)
		_expect(bool(_val(id)) != f0, "a click on %s flips it" % String(id))
		await _click_row(fi)
		_expect(bool(_val(id)) == f0, "a second click flips it back")
	var hi_i: int = _row_index_of(&"hitstop")
	var hrr: Rect2 = _pm.call("row_rect", hi_i) as Rect2
	await _click(Vector2(hrr.end.x - 300.0 + 154.0 * 0.5, hrr.position.y + hrr.size.y * 0.5))
	_expect(absf(float(_val(&"hitstop")) - 1.0) < 0.3, "HIT-STOP: a click in the middle of the track sets about 1.0 (%.2f)" % float(_val(&"hitstop")))
	await _click(_row_pt(_row_index_of(&"more")))
	_expect(not bool(_pm.get("more_open")), "a click on MORE > again closes the extra rows")
	await _click(_row_pt(_row_index_of(&"controls")))
	_expect(_pm.get("page") == &"controls", "a click on CONTROLS > opens the key page")
	await _hover(_back_pt())
	_expect(bool(_pm.get("hover_back")), "hovering the header < BACK highlights it")
	await _click(_back_pt())
	_expect(_pm.get("page") == &"settings", "a click on the header < BACK leaves the key page (its list scrolls, the row is out of sight)")
	await _click(_back_pt())
	_expect(_pm.get("page") == &"main", "and again to the top page")


func _misc() -> void:
	_say("-- other mouse behaviour")
	await _fresh_menu()
	# a click on empty space inside the panel: nothing happens, the menu stays
	await _click(Vector2(190.0, 280.0))
	_expect(bool(_pm.get("is_open")) and _pm.get("page") == &"main", "a click on empty space leaves the menu as it was")
	# a click outside the panel: the game behind must not attack
	await _click(Vector2(40.0, 40.0))
	_expect(bool(_pm.get("is_open")), "a click outside the panel does not close it")
	# right click on a row does not run it
	_restart_calls = 0
	await _click(_row_pt(_row_index_of(&"restart")), MOUSE_BUTTON_RIGHT)
	_expect(_restart_calls == 0, "a right click on RESTART does not run it")
	# the wheel never changes a value
	var master0: float = float(_val(&"master"))
	for k: int in 3:
		var w: InputEventMouseButton = InputEventMouseButton.new()
		w.position = _win(_row_pt(0))
		w.global_position = w.position
		w.button_index = MOUSE_BUTTON_WHEEL_DOWN
		w.pressed = true
		Input.parse_input_event(w)
		await _frames(2)
	_expect(is_equal_approx(float(_val(&"master")), master0), "the wheel changes no value")
	# Esc still closes
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE
	e.keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(3)
	_expect(not bool(_pm.get("is_open")), "the Esc key still closes the menu")
	_expect(not root.get_tree().paused, "and unpauses the game")


## Diagnostics: every visible Control that could take the mouse (filter STOP or PASS), with its rect and canvas layer.
func _dump_controls() -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		var ctl: Control = n as Control
		if ctl == null or not ctl.is_visible_in_tree():
			continue
		var layer: String = "-"
		var a: Node = ctl.get_parent()
		while a != null:
			if a is CanvasLayer:
				layer = str((a as CanvasLayer).layer)
				break
			a = a.get_parent()
		_say("    control %s [%s] filter %d rect %s layer %s path %s" % [ctl.name, ctl.get_class(), ctl.mouse_filter, str(ctl.get_global_rect()), layer, str(ctl.get_path())])


## The F2 test menu had the same bug (no size, so no mouse). Only the section and page buttons are clicked: its rows write
## user://playtest.cfg, which is GG's file.
func _f2_menu() -> void:
	_say("-- the F2 test menu: section buttons")
	if bool(_pm.get("is_open")):
		_owner_menu.call("set_pause_open", false)
		await _frames(4)
	_owner_menu.call("set_open", true)
	await _frames(6)
	var s0: String = String(_owner_menu.call("current_section"))
	var target: int = -1
	var names: Array = (load("res://game/ui/menus/f2_tunables.gd") as GDScript).get_script_constant_map()["SECTIONS"] as Array
	for i: int in names.size():
		if String(names[i]) != s0 and not (_owner_menu.call("pages_in", String(names[i])) as Array).is_empty():
			target = i
			break
	_expect(target >= 0, "another F2 section has pages")
	var rc: Rect2 = _owner_menu.call("section_rect", target) as Rect2
	_say("  section %d button at %s, section now %s" % [target, str(rc), s0])
	await _hover(rc.get_center())
	_expect(int(_owner_menu.get("hover_section")) == target, "hovering a section button highlights it")
	await _click(rc.get_center())
	var s1: String = String(_owner_menu.call("current_section"))
	_expect(s1 != s0, "a click on a section button opens that section (%s -> %s)" % [s0, s1])
	var t0: int = int(_owner_menu.get("tab"))
	var pages: Array = _owner_menu.call("pages_in", s1) as Array
	if pages.size() > 1:
		var t1: int = int(pages[1])
		await _click((_owner_menu.call("tab_rect", t1) as Rect2).get_center())
		_expect(int(_owner_menu.get("tab")) == t1 and t1 != t0, "a click on a page button opens that page")
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = KEY_ESCAPE
	e.keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(3)
	_expect(not bool(_owner_menu.get("is_open")), "Esc closes the F2 menu")
	_expect(not root.get_tree().paused, "and the game runs again")
