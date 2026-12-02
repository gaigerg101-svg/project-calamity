extends Node
## Run 13 E: the Grimoire's guide with the REAL mouse path in a REAL window (paused menus stop capture.py's tape), the way menu_mouse_window_check.gd does it: real click
## events in window pixels. Checks: a click moves the guide on, a click on ESC SKIP ends it without closing the book, H brings it back, Esc skips it, a click on a tab turns the
## page, and the loop keeps running while the game is paused. Clicks only on the guide and a tab, so nothing is bought.
## A SCENE, never a `-s` script: run with -s the project's classes fail to compile against the autoloads, and that broken start rewrote GG's saved files (10 Nov, 23:07).
##   python tools/capture_lock.py --who E -- python tools/godot_slot.py --timeout 120 -- --path . --resolution 1280x720 --windowed --audio-driver Dummy res://tools/r13e_grimoire_window_check.tscn
## Exit codes: 0 pass, 1 a check failed, 2 no mouse reached the window, 3 watchdog.

const LAB: String = "res://rooms/test/movement_lab.tscn"
const GAME_SIZE: Vector2 = Vector2(640.0, 360.0)

var _bad: int = 0
var _checks: int = 0
var _scale: int = 2
var _bars: Vector2 = Vector2.ZERO
var _s: SkillTreeScreen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false  # first: nothing below may reach a saved file
	Loadout.persist = false
	Loadout.test_mode = true  # Run 59 flip: UI > R59 TITLE ON by default puts F1 / F2 / F3 behind TEST MODE; this tool presses them
	Loadout.save_path = ""
	GrimoireHelp.persist = false
	SkillNodes.persist = false
	HeroHud.card_seen = true
	get_tree().create_timer(80.0, true, false, true).timeout.connect(func() -> void:
		print("r13e_grimoire_window_check: WATCHDOG")
		get_tree().quit(3))
	_run()


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _win(vp: Vector2) -> Vector2:
	return (_bars + vp * float(_scale)).round()


func _click(vp: Vector2) -> void:
	var wp: Vector2 = _win(vp)
	Input.warp_mouse(wp)
	await _frames(3)
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.position = wp
		e.global_position = wp
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)
		await _frames(2)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var k: InputEventKey = InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		await _frames(2)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("r13e_grimoire_window_check: needs a window")
		get_tree().quit(2)
		return
	var world: Node = (load(LAB) as PackedScene).instantiate()
	add_child(world)
	await _frames(30)
	SkillNodes.persist = false
	var hero: Hero = world.get_node("Hero") as Hero
	for c: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
		_s = c as SkillTreeScreen
	if _s == null:
		_s = SkillTreeScreen.attach(hero)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	DisplayServer.window_move_to_foreground()
	await _frames(20)
	var win: Vector2i = DisplayServer.window_get_size()
	_scale = maxi(1, int(floorf(minf(float(win.x) / GAME_SIZE.x, float(win.y) / GAME_SIZE.y))))
	_bars = (Vector2(win) - GAME_SIZE * float(_scale)) * 0.5
	var root: Window = get_tree().root
	var before: Vector2 = root.get_mouse_position()
	Input.warp_mouse(Vector2(float(win.x) * 0.25, float(win.y) * 0.25))
	await _frames(10)
	if root.get_mouse_position().distance_to(before) < 0.5:
		print("r13e_grimoire_window_check: ENV, no mouse reached the window")
		get_tree().quit(2)
		return
	_s.open()
	await _frames(6)
	_expect(_s.guide_step == -1, "no guide when persist is off (a still or a check never starts with it)")
	_s.show_intro()
	await _frames(4)
	_expect(_s.guide_step == 0, "the guide is on card 1")
	await _click(Vector2(300.0, 300.0))
	_expect(_s.guide_step == 1, "a click moves it to card 2 (%d)" % _s.guide_step)
	var page0: StringName = _s.page
	await _click(_s.guide_skip_rect().get_center())
	_expect(_s.guide_step == -1, "a click on ESC SKIP ends it")
	_expect(_s.is_open, "and the book stays open")
	_expect(_s.page == page0, "and the page did not turn")
	await _key(KEY_H)
	_expect(_s.guide_step == 0, "H brings it back")
	await _key(KEY_ESCAPE)
	_expect(_s.guide_step == -1 and _s.is_open, "Esc skips it and leaves the book open")
	await _click(_s.tab_rect(_s.page_ids().find(&"arms")).get_center())
	_expect(_s.page == &"arms", "a click on a tab turns the page (%s)" % _s.page)
	_s.set_page(&"sagitta")
	_s.select(&"sn:bow_ricochet")
	var t0: int = int(_s._demo.get("_t"))
	await _frames(20)
	_expect(_s._demo.visible and int(_s._demo.get("_t")) != t0, "the loop runs while the game is paused")
	_expect(get_tree().paused, "the game is paused behind it")
	_s.close()
	await _frames(3)
	_expect(not get_tree().paused, "closing it unpauses")
	print("r13e_grimoire_window_check: %s" % ("FAIL (%d of %d)" % [_bad, _checks] if _bad > 0 else "PASS (%d checks)" % _checks))
	get_tree().quit(1 if _bad > 0 else 0)
