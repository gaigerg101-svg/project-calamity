extends Node
## Run 59 F item 0: does a player's QUIT exit clean? A scene probe (not a -s script: the autoloads exist).
## Run: python tools/godot_slot.py --timeout 90 -- --path . res://tools/r59f/quit_probe.tscn -- --scene=<res path> --how=<pause|tree|close> [--wait=240]
##   pause = Esc opens the player pause menu, QUIT is pressed (twice: Run 58's flow asks once): the pause menu's own path
##   tree  = get_tree().quit() from the scene (what a title QUIT button does)
##   close = the window's X (the root's close_requested, what Windows sends)
## Prints "R59F QUIT <how> at frame N" just before; the exit code is read by the caller (0 = clean; 0xC0000005 = a crash on exit).

var scene_path: String = "res://rooms/test/movement_lab.tscn"
var how: String = "pause"
var wait_frames: int = 240
var frames: int = 0
var stage: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--how="):
			how = a.substr(6)
		elif a.begins_with("--wait="):
			wait_frames = int(a.substr(7))
	process_mode = Node.PROCESS_MODE_ALWAYS
	# survive the scene change: move under the root, then load the target
	var root: Window = get_tree().root
	(func() -> void:
		get_parent().remove_child(self)
		root.add_child(self)
		get_tree().change_scene_to_file(scene_path)).call_deferred()


func _process(_delta: float) -> void:
	frames += 1
	if frames == wait_frames and stage == 0:
		stage = 1
		print("R59F QUIT %s scene %s at frame %d" % [how, scene_path, frames])
		match how:
			"tree":
				get_tree().quit()
			"close":
				get_tree().root.close_requested.emit()
			_:
				var ev: InputEventAction = InputEventAction.new()
				ev.action = &"pause"
				ev.pressed = true
				Input.parse_input_event(ev)
	elif stage == 1 and how == "pause" and frames == wait_frames + 30:
		var pm: Node = _find_pause(get_tree().root)
		print("R59F QUIT pause menu found: %s" % [pm != null])
		if pm == null:
			get_tree().quit(3)
			return
		pm.call(&"_run", &"quit")  # Run 58 flow: the first press asks
		pm.call(&"_run", &"quit")  # the second closes the game
		stage = 2
	elif frames > wait_frames + 600:
		print("R59F QUIT did not exit after 10 s")
		get_tree().quit(4)


func _find_pause(n: Node) -> Node:
	if n.get_script() != null and String((n.get_script() as Script).resource_path).ends_with("pause_menu.gd"):
		return n
	for c: Node in n.get_children():
		var f: Node = _find_pause(c)
		if f != null:
			return f
	return null
