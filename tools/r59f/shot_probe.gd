extends Node
## Run 59 F: in-game stills for the heads (windowed, 1x). A scene probe (the autoloads exist).
## python tools/godot_slot.py --timeout 90 -- --path . res://tools/r59f/shot_probe.tscn -- --scene=<res> --shot=<what> --out=<abs png> [--f2.<row>=on]
##   --shot=line   a typed story line ("town_v1") over the hero, held until its key cap shows (the talk key's cap)
##   --shot=title  the title once its entries show
##   --shot=frames --every=1 --n=40 --at=<frame>  one png per frame from frame <at> (the fades), named <out>_NNN.png
## Prints "R59F SHOT <path>" per file; quits 0.

var scene_path: String = "res://rooms/story/street.tscn"
var shot: String = "line"
var out: String = ""
var frames: int = 0
var at_f: int = 150
var n: int = 1
var every: int = 1
var _line_f: int = -1
var _taken: int = 0
var shot_open_path: bool = true  ## --closed: Tab open with the PATH key showing, the panel not opened


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--at="):
			at_f = int(a.substr(5))
		elif a.begins_with("--n="):
			n = int(a.substr(4))
		elif a == "--closed":
			shot_open_path = false
		elif a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root: Window = get_tree().root
	(func() -> void:
		get_parent().remove_child(self)
		root.add_child(self)
		get_tree().change_scene_to_file(scene_path)).call_deferred()


func _save(path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("R59F SHOT %s" % path)


func _physics_process(_d: float) -> void:
	frames += 1
	match shot:
		"line":
			if frames == at_f:
				var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
				if h != null:
					StoryLines.say("town_v1", h, 30.0)
					_line_f = frames
			if _line_f > 0 and _taken == 0 and StoryLines.busy() and StoryLines.current.r58f_cap_on():
				_taken = 1
				_line_f = frames
			elif _taken == 1 and frames == _line_f + 10:
				_save(out)
				get_tree().quit(0)
		"title":
			if frames == at_f:
				_save(out)
				get_tree().quit(0)
		"tab_path":  # Run 59 F (N17): Tab open on the PATH page, two bosses met (one killed, one spared)
			if frames == at_f - 45:
				Loadout.test_mode = false  # a player's Tab (the simple one; TEST MODE keeps the full Grimoire)
			if frames == at_f - 40:
				GameState.record_boss(&"forest", &"spared")
				GameState.record_boss(&"rimefang", &"killed")
				var ev: InputEventAction = InputEventAction.new()
				ev.action = &"skills"
				ev.pressed = true
				Input.parse_input_event(ev)
			if frames == at_f - 37:
				var ev2: InputEventAction = InputEventAction.new()
				ev2.action = &"skills"
				ev2.pressed = false
				Input.parse_input_event(ev2)
			if frames == at_f - 30 and shot_open_path:
				pass
			if frames == at_f - 10 and shot_open_path:
				for n: Node in get_tree().root.find_children("*", "", true, false):
					if n is SimpleTab:
						n.set(&"r59_page", true)
						(n as CanvasItem).queue_redraw()
					elif n is PathPanel:
						(n as PathPanel).open = true
						(n as CanvasItem).queue_redraw()
			if frames == at_f:
				_save(out)
				get_tree().quit(0)
		"title_settings":
			if frames == at_f - 10:
				var t: Node = get_tree().current_scene
				if t != null and t.has_method(&"advance"):
					var shown: Array = t.get(&"shown") as Array
					t.set(&"entry", shown.find("SETTINGS"))
					t.call(&"advance")
			if frames == at_f:
				_save(out)
				get_tree().quit(0)
		"frames":
			if frames >= at_f and (frames - at_f) % every == 0 and _taken < n:
				_save("%s_%03d.png" % [out.get_basename(), _taken])
				_taken += 1
			if _taken >= n:
				get_tree().quit(0)
	if frames > 3000:
		get_tree().quit(5)
