extends SceneTree
## The REAL window across room changes (Run 04B B6). GG: "the window shrinks when I press Q at a door". The cause was
## GameSettings.apply_all(), which every room's PlaytestMenu ran on load and which forced the saved window mode and size
## again; now only the first room does, and only from a saved choice. gdUnit runs headless and has no window, so this check opens
## the movement lab in a real window, puts the window in a state the game would NOT choose by itself (a 1500x900 window, then
## borderless fullscreen), walks through lab doors 1-6 and back through each door's return door, and after every room change
## asserts that the window mode and size are exactly what they were.
##
## Run (windowed, NOT headless), about 40 seconds, hard kill included:
##   python tools/godot_slot.py --timeout 100 -- --path . -s res://tools/window_keep_check.gd
## Exit codes: 0 = the window was kept, 1 = a room change moved it (a real bug), 2 = no window (headless / no desktop), 3 = watchdog.
## It resizes and moves the game window for a few seconds; it restores a plain 1280x720 window at the end. It never writes a
## settings file (no setting is changed).

const LAB: String = "res://rooms/test/movement_lab.tscn"
const DOOR_IDS: Array[StringName] = [&"bright", &"rain", &"pitch", &"desire", &"worm"]  # Run 31 lead: the golem door left with the golem (Run 28); red since then
const ODD_SIZE: Vector2i = Vector2i(1500, 900)

var _bad: int = 0
var _checks: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(170.0, true, false, true).timeout.connect(_watchdog)  # Run 48 F: 95 -> 170 s (a loaded gate machine at 8 fps takes ~70 s)


func _watchdog() -> void:
	print("window_keep_check: WATCHDOG, 170 s passed without a verdict")
	quit(3)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame
	await process_frame


func _state() -> Array:
	return [DisplayServer.window_get_mode(), DisplayServer.window_get_size()]


func _name_of(s: Array) -> String:
	return "mode %d size %s" % [int(s[0]), str(s[1])]


## Waits until the scene tree has a new current scene (a door uses change_scene_to_file, deferred).
## Run 48 F (REDTEAM 15: Run 47's gate failed here once, not reproducible clean): a door's RoomIris counts IDLE frames (18 to close, 11 to
## open) and RoomIris.run drops a second change while one is still on screen ("one at a time"); this used to wait 240 PHYSICS frames. On a
## loaded gate machine the two clocks part: so the wait is wall time (15 s, the 95 s watchdog still bounds the whole check) and every hop
## waits until the iris is gone before the next door is used.
func _wait_scene(not_this: Node) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000:
		await physics_frame
		if current_scene != null and current_scene != not_this and current_scene.is_inside_tree():
			break
	await _frames(20)
	t0 = Time.get_ticks_msec()
	while root.get_node_or_null(^"RoomIris") != null and Time.get_ticks_msec() - t0 < 10000:
		await process_frame


## Through one lab door and back; the window must be what `want` says after each hop.
func _round_trip(door_id: StringName, want: Array, label: String) -> void:
	var lab: Node = current_scene
	var doors: Dictionary = lab.get(&"doors") as Dictionary
	if not doors.has(door_id):
		_expect(false, "%s: the lab has no door %s" % [label, door_id])
		return
	var door: Node = doors[door_id] as Node
	var went: bool = bool(door.call(&"enter"))
	if not went:
		print("  (door %s is shut: scene missing, skipped)" % door_id)
		return
	await _wait_scene(lab)
	_expect(_state() == want, "%s: through door %s -> %s (want %s)" % [label, door_id, _name_of(_state()), _name_of(want)])
	var room: Node = current_scene
	var back: Node = null
	for d: Node in get_nodes_in_group(&"room_doors"):
		if bool(d.call(&"is_open")) and String(d.get(&"target_scene")) == LAB:
			back = d
			break
	if back == null:
		_expect(false, "%s: room %s has no open return door" % [label, door_id])
		return
	back.call(&"enter")
	await _wait_scene(room)
	_expect(_state() == want, "%s: back from door %s -> %s (want %s)" % [label, door_id, _name_of(_state()), _name_of(want)])


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("window_keep_check: headless Godot, there is no window. Run it without --headless.")
		quit(2)
		return
	var screen: Vector2i = DisplayServer.screen_get_usable_rect().size
	if ODD_SIZE.x > screen.x or ODD_SIZE.y > screen.y:
		print("window_keep_check: the screen %s is too small for %s" % [str(screen), str(ODD_SIZE)])
		quit(2)
		return
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	root.add_child(lab)
	current_scene = lab
	await _frames(40)  # the lab loads; the first room may apply a SAVED window choice once: the baselines are set after it
	# case 1: a window the game would not choose (not scale x BASE)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(ODD_SIZE)
	DisplayServer.window_set_position(Vector2i(20, 20))
	await _frames(20)
	var want: Array = _state()
	print("window_keep_check: baseline 1 = %s" % _name_of(want))
	for id: StringName in DOOR_IDS:
		await _round_trip(id, want, "windowed")
	# case 2: borderless fullscreen set outside the Settings page
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await _frames(30)
	want = _state()
	print("window_keep_check: baseline 2 = %s" % _name_of(want))
	for id: StringName in [&"rain", &"pitch"]:
		await _round_trip(id, want, "fullscreen")
	# leave a plain window behind
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(5)
	var verdict: String = "PASS" if _bad == 0 and _checks > 0 else "FAIL (%d of %d)" % [_bad, _checks]
	print("window_keep_check: %s (%d checks)" % [verdict, _checks])
	quit(0 if _bad == 0 and _checks > 0 else 1)
