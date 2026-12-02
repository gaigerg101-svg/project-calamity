extends SceneTree
## The REAL mouse path, in a REAL window (Day 02 step A). The gdUnit aim tests feed `InputSampler.mouse_override`, which skips
## everything between the operating system's cursor and the sampler. This script does not: it opens the movement lab in a window,
## moves the actual cursor with Input.warp_mouse() (window pixels), leaves mouse_override null, and asserts the chain
## OS cursor -> window event -> root viewport mouse (640x360 space, stretch "viewport", integer scale, letterbox bars)
## -> world position (PixelCamera) -> InputSampler.aim / aim_index / aim_facing.
##
## Run (windowed, NOT headless: a headless Godot has no window and no cursor), about 10 seconds, hard kill included:
##   python tools/godot_slot.py --timeout 60 -- --path . -s res://tools/mouse_window_check.gd
## Another room: add  -- --scene=res://rooms/combat/combat_lab.tscn  (it needs a node "Hero" and a node "Camera" under the root).
## Exit codes: 0 = pass, 1 = the aim is wrong (a real bug), 2 = no mouse events reached the window at all (the window was hidden or
## covered, or the session has no desktop: an environment problem, not a verdict on the aim). check.ps1 runs it and shows 2 as WARN.
## It moves your cursor for a few seconds; do not use the mouse while it runs.

const LAB: String = "res://rooms/test/movement_lab.tscn"
const GAME_SIZE: Vector2 = Vector2(640.0, 360.0)
const CHEST: Vector2 = Vector2(0.0, -28.0)
const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1500, 900)]  ## the shipping size (x3), and a letterboxed one (x2 plus bars)
## world-pixel offsets from the hero's chest to the pointer: name, offset, expected facing (0 = the hero's current facing is kept)
const CASES: Array[Dictionary] = [
	{"name": "up-right 45", "off": Vector2(50.0, -50.0), "facing": 1},
	{"name": "left, 2 above level", "off": Vector2(-70.0, -2.0), "facing": -1},  # not exactly level: level is a tie between drawings 7 and 8
	{"name": "right, 20 above", "off": Vector2(80.0, -29.1), "facing": 1},
	{"name": "down-left 45", "off": Vector2(-40.0, 40.0), "facing": -1},
	{"name": "straight up", "off": Vector2(0.0, -80.0), "facing": 0},
	{"name": "straight down", "off": Vector2(0.0, 28.0), "facing": 0},
]

var _lines: Array[String] = []
var _bad: int = 0
var _env: bool = false
## Typed as plain Node2D / Object on purpose: naming Hero, PixelCamera or InputSampler here would compile their scripts before the
## autoloads (Bridge, Events) exist when this file is the main loop, and fail.
var _world: Node = null
var _hero: Node2D = null
var _cam: Node2D = null
var _sampler_script: GDScript = null


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)  # autoloads and scenes resolve once the tree is up
	create_timer(50.0, true, false, true).timeout.connect(_watchdog)


func _watchdog() -> void:
	_say("mouse_window_check: WATCHDOG, 50 s passed without a verdict")
	quit(3)


func _say(s: String) -> void:
	_lines.append(s)
	print(s)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
	_say("  [%s] %s" % ["ok" if ok else "FAIL", what])


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame
	await process_frame


## Waits until the hero and the camera stand still (the camera follows by whole pixels and lags a few frames behind a run).
func _settle() -> void:
	var still: int = 0
	var last: Vector4 = Vector4()
	for i: int in 200:
		await physics_frame
		var now: Vector4 = Vector4(_hero.global_position.x, _hero.global_position.y, _cam.global_position.x, _cam.global_position.y)
		still = still + 1 if now == last else 0
		last = now
		if still >= 8:
			return


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_say("mouse_window_check: this is a headless Godot, there is no window and no cursor. Run it without --headless.")
		quit(2)
		return
	var scene_path: String = LAB
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.trim_prefix("--scene=")
	_say("mouse_window_check: scene %s" % scene_path)
	_world = (load(scene_path) as PackedScene).instantiate()
	root.add_child(_world)
	await _frames(30)  # the hero spawns, lands and stands still
	_hero = _world.get_node("Hero") as Node2D
	_cam = _world.get_node("Camera") as Node2D
	_sampler_script = load("res://game/components/input_sampler.gd") as GDScript
	_hero.global_position += Vector2(240.0, -2.0)  # off the lab's left wall, so a pointer to the LEFT is still on the picture
	await _settle()  # the camera catches up
	var screen: Vector2i = DisplayServer.screen_get_usable_rect().size
	_say("mouse_window_check: screen %s, lab hero at %s, grounded %s" % [str(screen), str(_hero.global_position), str(bool(_hero.call(&"is_on_floor")))])
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true)
	_expect(not bool(root.get_node("Bridge").get(&"playing")), "live play is not treated as a tape playing (Bridge.playing is false)")
	var ran: int = 0
	for size: Vector2i in WINDOW_SIZES:
		if size.x > screen.x or size.y > screen.y - 40:
			_say("window %s: skipped (the screen is %s)" % [str(size), str(screen)])
			continue
		await _one_window(size)
		if ran == 0 and not _env:
			await _run_with_the_mouse_still()
		ran += 1
		if _env:
			break
	if ran == 0 and not _env:
		_env = true
		_say("no window size fits this screen")
	var verdict: String = "ENV (no mouse events reached the window)" if _env else ("FAIL (%d)" % _bad if _bad > 0 else "PASS")
	_say("mouse_window_check: %s" % verdict)
	quit(2 if _env and _bad == 0 else (1 if _bad > 0 else 0))


func _one_window(size: Vector2i) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(Vector2i(20, 20))
	DisplayServer.window_move_to_foreground()
	await _frames(15)
	await _settle()
	var win: Vector2i = DisplayServer.window_get_size()
	var scale_i: int = maxi(1, int(floorf(minf(float(win.x) / GAME_SIZE.x, float(win.y) / GAME_SIZE.y))))
	var bars: Vector2 = (Vector2(win) - GAME_SIZE * float(scale_i)) * 0.5
	_say("window asked %s, got %s, integer scale x%d, bars %s" % [str(size), str(win), scale_i, str(bars)])
	for c: Dictionary in CASES:
		var off: Vector2 = c["off"] as Vector2
		var chest_vp: Vector2 = _hero.global_position + CHEST - (_cam.global_position - GAME_SIZE * 0.5)
		var target_vp: Vector2 = chest_vp + off
		if target_vp.x < 4.0 or target_vp.y < 4.0 or target_vp.x > GAME_SIZE.x - 4.0 or target_vp.y > GAME_SIZE.y - 4.0:
			_say("  skip %s: the pointer would be off the picture (%s)" % [c["name"], str(target_vp)])
			continue
		var want_win: Vector2 = (bars + target_vp * float(scale_i)).round()
		# move away first so every case is a real motion even when two cases land close together
		Input.warp_mouse(Vector2(float(win.x) * 0.5, float(win.y) * 0.5))
		await _frames(3)
		var before: Vector2 = root.get_mouse_position()
		Input.warp_mouse(want_win)
		var moved: bool = false
		for i: int in 40:
			await process_frame
			if root.get_mouse_position().distance_to(before) > 0.5:
				moved = true
				break
		if not moved:
			_env = true
			_say("  no mouse event reached the window after warp_mouse(%s): cursor now at %s" % [str(want_win), str(DisplayServer.mouse_get_position())])
			return
		await _frames(5)  # a few physics ticks: the hero samples the aim every tick
		var s: Object = _hero.get(&"input") as Object
		var grounded: bool = bool(_hero.call(&"is_on_floor"))
		var aim: Vector2 = s.get(&"aim") as Vector2
		var src: StringName = s.get(&"aim_source") as StringName
		var idx: int = int(s.call(&"aim_index", grounded))
		var face: int = int(s.call(&"aim_facing"))
		var want_idx: int = int(_sampler_script.call(&"index_for", off.normalized(), grounded))
		var vp: Vector2 = root.get_mouse_position()
		_say("%s: warp %s -> viewport mouse %s (want %s), world mouse %s, source %s, aim %s idx %d facing %d" % [c["name"], str(want_win), str(vp),
			str(target_vp), str(_hero.get_global_mouse_position()), String(src), str(aim), idx, face])
		_expect(s.get(&"mouse_override") == null, "mouse_override stays null (the real path)")
		_expect(vp.distance_to(target_vp) < 1.01, "viewport mouse within 1 px of the target picture pixel")
		_expect(_hero.get_global_mouse_position().distance_to(_hero.global_position + CHEST + off) < 1.5, "world mouse = chest + offset")
		_expect(src == &"mouse", "the aim comes from the mouse (was %s)" % String(src))
		_expect(aim.distance_to(off.normalized()) < 0.03, "aim %s points the right way %s" % [str(aim), str(off.normalized())])
		_expect(idx == want_idx, "aim_index %d (want %d)" % [idx, want_idx])
		var want_face: int = int(c["facing"])
		if want_face != 0:
			_expect(face == want_face, "aim_facing %d (want %d)" % [face, want_face])


## Run 06 Step 0: a plugged-in controller (here a Switch Pro Controller) sends stick events at rest every frame, and Godot releases
## an Input.action_press() of an action bound to that stick axis on each one: the hero "never ran" (Run 05's failure). The check
## takes the joypad bindings off the actions for its own run; the game and its InputMap are untouched.
func _mute_joypads() -> void:
	var pads: Array = Input.get_connected_joypads()
	if pads.is_empty():
		return
	_say("  %d controller(s) connected (%s): their bindings are off for this check" % [pads.size(), Input.get_joy_name(int(pads[0]))])
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)


## The pointer stands still in the window while the hero runs and the camera scrolls: the world position under the pointer changes
## every tick, and the aim must keep pointing at it (no mouse movement events arrive, so "the mouse has moved" must be remembered).
func _run_with_the_mouse_still() -> void:
	var win: Vector2i = DisplayServer.window_get_size()
	var scale_i: int = maxi(1, int(floorf(minf(float(win.x) / GAME_SIZE.x, float(win.y) / GAME_SIZE.y))))
	var bars: Vector2 = (Vector2(win) - GAME_SIZE * float(scale_i)) * 0.5
	var vp: Vector2 = Vector2(430.0, 90.0)  # up and to the right of where the hero stands
	Input.warp_mouse(Vector2(float(win.x) * 0.5, float(win.y) * 0.5))
	await _frames(3)
	Input.warp_mouse((bars + vp * float(scale_i)).round())
	await _frames(6)
	var s: Object = _hero.get(&"input") as Object
	_say("run with the mouse still at picture pixel %s" % str(vp))
	_mute_joypads()
	Input.action_press(&"move_right")
	var x0: float = _hero.global_position.x
	var worst: float = 0.0
	var moved_aim: int = 0
	var last_aim: Vector2 = s.get(&"aim") as Vector2
	for i: int in 40:
		await physics_frame
		var aim: Vector2 = s.get(&"aim") as Vector2
		var want: Vector2 = (_hero.get_global_mouse_position() - (_hero.global_position + CHEST)).normalized()
		worst = maxf(worst, aim.distance_to(want))
		if aim.distance_to(last_aim) > 0.001:
			moved_aim += 1
		last_aim = aim
	Input.action_release(&"move_right")
	_say("  hero ran %d px, aim differed from the pointer direction by at most %.3f, changed on %d of 40 ticks, source %s" % [
		int(_hero.global_position.x - x0), worst, moved_aim, String(s.get(&"aim_source") as StringName)])
	_expect(_hero.global_position.x - x0 > 20.0, "the hero really ran")
	_expect(worst < 0.05, "the aim keeps pointing at the still pointer while the world scrolls")
	_expect((s.get(&"aim_source") as StringName) == &"mouse", "and it is still the mouse")
	await _settle()
