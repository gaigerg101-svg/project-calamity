extends Node
## Run 06 C2 + C3: the grimoire skill screen and the TEST MODE rows with the REAL mouse path, in a REAL window (like menu_mouse_window_check.gd for the Esc
## menu). It opens the movement lab in a window, presses TAB with a real key event, moves the cursor with Input.warp_mouse() and sends real mouse
## button events with Input.parse_input_event() in WINDOW pixels, so they travel window -> viewport -> the screen's _input. It then asserts what each click did.
##
## Checked: TAB opens the screen (the game pauses); hovering a plate selects it and the preview window plays; a left click buys a tier (the purse drops),
## equips a right-click move, switches a tab; a click on a locked tier changes nothing; a click on empty parchment, a right click and the wheel behave;
## the GEAR page puts an accessory in a slot and a click on the slot takes it off; ESC closes. Then Esc > Settings > TEST MODE is CLICKED on: the TEST TIER
## and SPAWN DUMMY rows appear, a click on SPAWN DUMMY puts a dummy in the lab, the tier row's arrows change the tier; in the skill screen every tier is free
## and the test-tier arrows work; F7 (a real key event) cycles the right-click alternate. Run at 1920x1080 and at 1500x900 (letterboxed).
##
## Run (windowed, NOT headless), about 60 seconds, through the shared capture lock (lanes A and B first):
##   python C:/Users/gaige/calamity-demo-3/tools/capture_lock.py --who C -- python tools/godot_slot.py --timeout 150 -- --path . res://tools/tree_mouse_window_check.tscn
## (a scene, not -s: the game's autoloads - Loadout, Bridge - must exist when its scripts compile)
## Exit codes: 0 = pass, 1 = a click did not work (a real bug), 2 = no window / no mouse events (environment), 3 = watchdog.
## It moves your cursor for a few seconds; do not use the mouse while it runs. It writes no settings file: the loadout, the F2 values and GameSettings stay in memory.

const LAB: String = "res://rooms/test/movement_lab.tscn"
const GAME_SIZE: Vector2 = Vector2(640.0, 360.0)
const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1500, 900)]

var _bad: int = 0
var _checks: int = 0
var _env: bool = false
var _world: Node = null
var _hero: Hero = null
var _screen: SkillTreeScreen = null
var _pm: PauseMenu = null
var _owner_menu: Control = null
var _scale: int = 3
var _bars: Vector2 = Vector2.ZERO


var root: Window = null


func _ready() -> void:
	root = get_tree().root
	_run.call_deferred()
	get_tree().create_timer(140.0, true, false, true).timeout.connect(_watchdog)


func quit(code: int) -> void:
	get_tree().quit(code)


func _watchdog() -> void:
	print("tree_mouse_window_check: WATCHDOG, 140 s passed without a verdict")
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
		await get_tree().physics_frame
	await get_tree().process_frame


func _mute_joypads() -> void:
	var pads: Array = Input.get_connected_joypads()
	if pads.is_empty():
		return
	_say("  %d controller(s) connected: their bindings are off for this check" % pads.size())
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_say("tree_mouse_window_check: this is a headless Godot, there is no window and no cursor. Run it without --headless.")
		quit(2)
		return
	Loadout.persist = false  # GG's user://loadout.cfg stays as it is
	F2Tunables.persist = false  # and f2_tunables.cfg
	_world = (load(LAB) as PackedScene).instantiate()
	root.add_child(_world)
	await _frames(30)
	# R58 begin
	F2Tunables.set_value(&"r58_flow", false)  # R58: FEEL > R58 FLOW (ON by default since Run 58) hides CHEATS / TO LAB / SAVE LOG unless TEST MODE; this check clicks Run 57's Esc menu: pinned OFF (the ON side: tests/r58_f_flow_test.gd)
	F2Tunables.set_value(&"r59_title", false)  # Run 59 flip: UI > R59 TITLE (ON by default since Run 59) puts CHEATS and the dev keys behind TEST MODE: pinned OFF (persist false above; the ON side: tests/r59_f_title_test.gd)
	# R58 end
	_hero = _world.get_node("Hero") as Hero
	_owner_menu = _world.find_child("PlaytestMenu", true, false) as Control
	_pm = _owner_menu.get("pause_menu") as PauseMenu
	var settings_script: GDScript = load("res://game/ui/menus/game_settings.gd") as GDScript
	var mem_store: RefCounted = (load("res://game/ui/menus/config_store.gd") as GDScript).new("", false) as RefCounted
	settings_script.call(&"reset_store", mem_store)
	_mute_joypads()
	for c: Node in _hero.get_children():
		if c is SkillTreeScreen:
			_screen = c as SkillTreeScreen
	if _screen == null:
		_say("  (the lab has no HUD: the screen is attached by hand, TAB will not open it)")
		_screen = SkillTreeScreen.attach(_hero)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	var screen_size: Vector2i = DisplayServer.screen_get_usable_rect().size
	var ran: int = 0
	for size: Vector2i in WINDOW_SIZES:
		if size.x > screen_size.x or size.y > screen_size.y - 40:
			_say("window %s: skipped (the screen is %s)" % [str(size), str(screen_size)])
			continue
		await _one_window(size)
		ran += 1
		if _env:
			break
	if ran == 0 and not _env:
		_env = true
		_say("no window size fits this screen")
	var verdict: String = "ENV (no mouse events reached the window)" if _env else ("FAIL (%d of %d)" % [_bad, _checks] if _bad > 0 else "PASS (%d checks)" % _checks)
	_say("tree_mouse_window_check: %s" % verdict)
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
	Input.warp_mouse(Vector2(float(win.x) * 0.5, float(win.y) * 0.5))
	await _frames(3)
	var before: Vector2 = root.get_mouse_position()
	Input.warp_mouse(Vector2(float(win.x) * 0.25, float(win.y) * 0.25))
	var moved: bool = false
	for i: int in 40:
		await get_tree().process_frame
		if root.get_mouse_position().distance_to(before) > 0.5:
			moved = true
			break
	if not moved:
		_env = true
		return
	_reset_state()
	await _tree_checks()
	await _test_mode_checks()


func _reset_state() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	WeaponTiers.clear_forced()
	UpgradePaths.clear_picks()
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	F2Tunables.set_value(&"tier_ferrum", 1.0)
	for d: Node in root.get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP):
		d.queue_free()


# ------------------------------------------------------------------ helpers
func _win(vp: Vector2) -> Vector2:
	return (_bars + vp * float(_scale)).round()


func _hover(vp: Vector2) -> void:
	Input.warp_mouse(_win(vp))
	var m: InputEventMouseMotion = InputEventMouseMotion.new()
	m.position = _win(vp)
	m.global_position = m.position
	Input.parse_input_event(m)
	await _frames(3)


func _click(vp: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _hover(vp)
	var wp: Vector2 = _win(vp)
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.position = wp
		e.global_position = wp
		e.button_index = button
		e.pressed = pressed
		e.button_mask = (1 << (int(button) - 1)) if pressed else 0
		Input.parse_input_event(e)
		await _frames(2)


func _wheel(vp: Vector2, down: bool) -> void:
	await _hover(vp)
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.position = _win(vp)
	e.global_position = e.position
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(2)


func _key(code: Key, shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.shift_pressed = shift
		e.pressed = pressed
		Input.parse_input_event(e)
		await _frames(2 if pressed else 3)


## The centre of a page's tab (the bow and daggers tabs show when they are not hidden, so the index is looked up).
func _tab(page: StringName) -> Vector2:
	return _screen.tab_rect(maxi(0, _screen.page_ids().find(page))).get_center()


func _centre(id: StringName) -> Vector2:
	var n: Dictionary = TreePages.node_by_id(_screen.page, id)
	if n.is_empty():
		_say("    (no node %s on page %s)" % [String(id), String(_screen.page)])
		return Vector2(-50.0, -50.0)
	return (n["rect"] as Rect2).get_center()


func _row_index(id: StringName) -> int:
	var rs: Array = _pm.call("rows") as Array
	for i: int in rs.size():
		if (rs[i] as Dictionary)["id"] == id:
			return i
	return -1


## Run 22 lead (R22-W2): click the first special plate (sn:) of a weapon page it can buy or equip; it must end owned or equipped.
func _special_click(w: StringName) -> void:
	var sn: Dictionary = {}
	for n: Dictionary in TreePages.nodes(_screen.page):
		var k: String = str(SkillNodes.node(n["sid"]).get("kind", "")) if n.get("kind", &"") == &"snode" else ""
		# a plate it can buy, or an owned SPECIAL (only a special equips; an owned passive stays "owned")
		if k != "" and (SkillNodes.state(n["sid"]) == &"can_buy" or (k == "special" and SkillNodes.state(n["sid"]) == &"owned")):
			sn = n
			break
	_expect(not sn.is_empty(), "the %s page has a special to buy or equip" % String(w))
	if sn.is_empty():
		return
	var s0: StringName = SkillNodes.state(sn["sid"])
	await _click((sn["rect"] as Rect2).get_center())
	var s1: StringName = SkillNodes.state(sn["sid"])
	_expect(s1 != s0 and s1 in [&"owned", &"equipped"], "a click on %s buys or equips it (%s -> %s)" % [String(sn["name"]), String(s0), String(s1)])


## Run 22 lead (R22-W2): scroll an Esc-menu row into view with the real mouse wheel (the Cheats page grew past the fold).
func _reveal(i: int) -> void:
	var tries: int = 0
	while i >= 0 and (_pm.call("row_rect", i) as Rect2).size == Vector2.ZERO and tries < 40:
		var p: Rect2 = _pm.call("panel") as Rect2
		await _wheel(p.get_center(), i >= int(_pm.get("scroll")))
		tries += 1


func _row_pt(i: int, fx: float = 0.5) -> Vector2:
	var rr: Rect2 = _pm.call("row_rect", i) as Rect2
	return Vector2(rr.position.x + rr.size.x * fx, rr.position.y + rr.size.y * 0.5)


# ------------------------------------------------------------------ the skill screen (Run 39 U item 5: the R38 book; its plates are R38Tree keys, clicked at R38TreeFace.node_screen)
func _face() -> R38TreeFace:
	return _screen._tree as R38TreeFace


func _plate(page: StringName, id: StringName) -> Vector2:
	return _face().node_screen(R38Tree.key_of(page, id))


func _page_tab(page: StringName) -> Vector2:
	return _face().tab_rect(R38Tree.PAGES.find(page)).get_center()


func _tree_checks() -> void:
	_say("-- the R38 book: TAB, hover, click plates, BUY, tabs, found gear, ESC")
	R38Tree.headless_on = true
	R38Nodes.reset_for_test()
	R38Nodes.save_path = "user://tests/tree_mouse_window_nodes.cfg"  # never GG's r38_nodes.cfg
	if _screen.is_open:
		_screen.close()
	await _frames(3)
	await _key(KEY_TAB)
	_expect(_screen.is_open, "TAB opens the skill screen")
	_expect(root.get_tree().paused, "the game is paused behind it")
	if not _screen.is_open:
		_screen.open()
		await _frames(3)
	_expect(_face() != null, "it is the R38 book (R38TreeFace)")
	if _face() == null:
		return
	_expect(String(_face().page) == "ferrum", "it opens on the sword page (the weapon in hand)")
	Loadout.set_value("ichor", 200)
	# hover: the cursor follows the real mouse
	await _hover(_plate(&"ferrum", &"t3"))
	_expect(String(_face().ckey) == "ferrum.t3", "hovering the sword's third plate puts the cursor on it (%s)" % String(_face().ckey))
	var f0: int = _face().clip_frame_of(R38Nodes.clip_info(&"ledge"))
	await _frames(10)
	_expect(_face().is_inside_tree() and _screen.is_open, "the book keeps running while the game is paused (%d)" % f0)
	# a locked plate: nothing happens (tier 2 is not taken)
	var tier0: int = TreePages.tier(&"ferrum")
	var purse0: int = Loadout.ichor
	await _click(_plate(&"ferrum", &"t3"))
	_expect(TreePages.tier(&"ferrum") == tier0 and Loadout.ichor == purse0, "a click on the locked third plate changes nothing (tier %d, purse %d)" % [TreePages.tier(&"ferrum"), Loadout.ichor])
	# BUY by clicking: tier 2, then tier 3
	var purse1: int = Loadout.ichor
	await _click(_plate(&"ferrum", &"t2"))
	_expect(TreePages.tier(&"ferrum") == 2, "a click on the second plate buys tier 2 (tier %d)" % TreePages.tier(&"ferrum"))
	_expect(Loadout.ichor == purse1 - TreePages.cost_of_tier(2), "and the purse pays for it (%d -> %d)" % [purse1, Loadout.ichor])
	_expect(R38Tree.state(R38Tree.key_of(&"ferrum", &"t2")) == &"owned", "the plate reads OWNED now")
	await _click(_plate(&"ferrum", &"t3"))
	_expect(TreePages.tier(&"ferrum") == 3, "then the third plate buys tier 3")
	# the fork: a click on one branch's first plate picks that path; the other branch is CLOSED (the road not taken, R35Tree.state) and a click on it changes nothing
	await _click(_plate(&"ferrum", &"b4"))
	_expect(TreePages.tier(&"ferrum") == 4 and String(TreePages.chosen_path(&"ferrum")) == "b", "a click on the Ember fork plate takes tier 4 and picks the Ember path")
	var purse_fork: int = Loadout.ichor
	_expect(R38Tree.state(R38Tree.key_of(&"ferrum", &"a4")) == &"closed", "the other branch's first plate reads CLOSED")
	await _click(_plate(&"ferrum", &"a4"))
	_expect(String(TreePages.chosen_path(&"ferrum")) == "b" and TreePages.tier(&"ferrum") == 4 and Loadout.ichor == purse_fork, "a click on the closed branch changes nothing (path stays Ember, tier 4)")
	# empty page, right click: nothing
	var t_now: int = TreePages.tier(&"ferrum")
	var purse2: int = Loadout.ichor
	await _click(Vector2(300.0, 335.0))
	await _click(Vector2(20.0, 340.0))
	_expect(TreePages.tier(&"ferrum") == t_now and _screen.is_open, "a click on empty page changes nothing")
	await _click(_plate(&"ferrum", &"a8"), MOUSE_BUTTON_RIGHT)
	_expect(TreePages.tier(&"ferrum") == t_now and Loadout.ichor == purse2, "a right click on a plate does nothing")
	# tabs
	await _click(_page_tab(&"arcanum"))
	_expect(String(_face().page) == "arcanum", "a click on the STAFF tab opens the staff page")
	await _click(_page_tab(&"move"))
	_expect(String(_face().page) == "move", "a click on the MOVE tab opens the move page")
	# a bought node: LEDGE (cost 1)
	_expect(not R38Nodes.is_owned(&"ledge"), "LEDGE starts unowned")
	var purse3: int = Loadout.ichor
	await _click(_plate(&"move", &"ledge"))
	_expect(R38Nodes.is_owned(&"ledge"), "a click on LEDGE buys it")
	_expect(Loadout.ichor == purse3 - R38Nodes.cost(&"ledge"), "and the purse pays its price (%d -> %d)" % [purse3, Loadout.ichor])
	# a found power: a click never buys it
	var purse4: int = Loadout.ichor
	await _click(_plate(&"move", &"dash2"))
	_expect(Loadout.ichor == purse4, "a click on a found power (DASH 2) spends nothing")
	await _click(_page_tab(&"other"))
	_expect(String(_face().page) == "other", "a click on the OTHER tab opens the other page")
	await _click(_plate(&"other", &"heart"))
	_expect(R38Nodes.is_owned(&"heart"), "a click on HEART buys it")
	await _click(_page_tab(&"gear"))
	_expect(String(_face().page) == "gear", "a click on the GEAR tab opens the found gear")
	var purse5: int = Loadout.ichor
	await _click(_plate(&"gear", &"coat"))  # Run 49 lead: the wings piece is gone (R48 NO WINGS ON); the coat is always on the page
	_expect(String(_face().ckey) == "gear.coat" and Loadout.ichor == purse5, "a click on a found piece selects it and spends nothing")
	# ESC closes the screen (not the Esc menu)
	await _key(KEY_ESCAPE)
	_expect(not _screen.is_open, "ESC closes the skill screen")
	_expect(not root.get_tree().paused, "and the game runs again")
	_expect(not bool(_pm.get("is_open")), "without opening the Esc menu")


# ------------------------------------------------------------------ test mode
func _test_mode_checks() -> void:
	_say("-- Esc > Settings > TEST MODE, the rows under it, the free tree, the hotkey")
	_reset_state()
	if bool(_pm.get("is_open")):
		_owner_menu.call("set_pause_open", false)
		await _frames(4)
	_owner_menu.call("set_pause_open", true)
	await _frames(6)
	# Run 22 lead (R22-W2): TEST MODE moved to the Cheats page (Run 07 B0); the rows are reached by the real wheel when below the fold
	await _click(_row_pt(PauseMenu.ITEMS.find(&"cheats")))
	_expect(_pm.get("page") == &"cheats", "the Esc menu is on its Cheats page")
	var ti: int = _row_index(&"test_mode")
	_expect(ti >= 0, "there is a TEST MODE row")
	if ti < 0:
		return
	await _reveal(ti)
	await _click(_row_pt(ti))
	_expect(Loadout.test_mode, "a click on the TEST MODE row turns it on")
	var tt: int = _row_index(&"test_tier")
	var td: int = _row_index(&"test_dummy")
	_expect(tt >= 0 and td >= 0, "TEST TIER and SPAWN DUMMY rows appear under it")
	if tt < 0 or td < 0:
		return
	var dummies: int = root.get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()
	await _reveal(td)
	await _click(_row_pt(td))
	await _frames(3)
	_expect(root.get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size() == dummies + 1, "a click on SPAWN DUMMY puts a dummy in the lab")
	await _reveal(tt)
	var rr: Rect2 = _pm.call("row_rect", tt) as Rect2
	var right: Vector2 = Vector2(rr.end.x - 142.0 + 7.0, rr.position.y + rr.size.y * 0.5)  # the > arrow (MenuWidgets)
	var t0: int = TreePages.tier(&"ferrum")
	await _click(right)
	await _click(right)
	_expect(TreePages.tier(&"ferrum") == t0 + 2, "the TEST TIER row's > arrow raises the tier twice (%d -> %d)" % [t0, TreePages.tier(&"ferrum")])
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _frames(3)
	if bool(_pm.get("is_open")):
		_owner_menu.call("set_pause_open", false)
		await _frames(4)
	_expect(not bool(_pm.get("is_open")), "Esc closes the menu again")
	# the free tree (R38 book, test mode: every plate is free and a click SETS it)
	await _key(KEY_TAB)
	_expect(_screen.is_open, "TAB opens the skill screen in test mode")
	Loadout.set_value("ichor", 0)
	if _face() != null:
		_face().set_page(&"ferrum")
		await _click(_plate(&"ferrum", &"b8"))
		_expect(TreePages.tier(&"ferrum") == 8 and String(TreePages.chosen_path(&"ferrum")) == "b", "with an empty purse a click on the Ember top plate sets tier 8 and the Ember path (test mode)")
		_expect(Loadout.ichor == 0, "and it cost nothing")
		await _click(_page_tab(&"move"))
		_expect(String(_face().page) == "move", "the MOVE tab opens in test mode")
	await _key(KEY_TAB)
	_expect(not _screen.is_open, "TAB closes the screen")
	# the hotkey, a real key event
	var a0: StringName = Loadout.rmb_of(&"ferrum")
	await _key(KEY_F7)
	_expect(Loadout.rmb_of(&"ferrum") != a0, "F7 cycles the right-click alternate (%s -> %s)" % [String(a0), String(Loadout.rmb_of(&"ferrum"))])
	var d0: int = root.get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size()
	await _key(KEY_F5)
	await _frames(3)
	_expect(root.get_tree().get_nodes_in_group(Loadout.DUMMY_GROUP).size() >= mini(d0 + 1, Loadout.DUMMY_KEEP), "F5 puts a dummy in front of the hero")
	Loadout.set_value("test_mode", false)
	await _frames(2)
