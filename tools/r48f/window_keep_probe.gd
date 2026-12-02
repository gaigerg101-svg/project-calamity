extends SceneTree
## Run 48 lane F (REDTEAM 15): why tools/window_keep_check.gd says "room desire has no open return door". Headless is enough (no window is
## checked): the lab, its Desire door, then what the arena has: the current scene, GameState's last room / door, every room door and its target.
##   python tools/godot_slot.py --timeout 120 -- --headless --path . -s res://tools/r48f/window_keep_probe.gd

const LAB: String = "res://rooms/test/movement_lab.tscn"


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(100.0, true, false, true).timeout.connect(func() -> void:
		print("window_keep_probe: WATCHDOG")
		quit(3))


func _frames(n: int) -> void:
	for i: int in n:
		await physics_frame
	await process_frame


func _dump(label: String) -> void:
	var cs: Node = current_scene
	var gs: Node = root.get_node_or_null(^"GameState")  # an autoload is no compile-time name in a -s main loop script
	print("window_keep_probe: [%s] current_scene %s (%s), last_room '%s', last_door '%s', door_arrival '%s'" % [label,
		cs.name if cs != null else "<null>", cs.scene_file_path if cs != null else "", str(gs.get(&"last_room")) if gs != null else "?",
		str(gs.get(&"last_door")) if gs != null else "?", str(gs.get(&"door_arrival")) if gs != null else "?"])
	for d: Node in get_nodes_in_group(&"room_doors"):
		print("  door %s in %s: target '%s', open %s, id %s" % [d.get_path(), d.owner.name if d.owner != null else "-", String(d.get(&"target_scene")),
			str(d.call(&"is_open")), String(d.get(&"door_id"))])


func _wait_scene(not_this: Node) -> int:
	for i: int in 240:
		await physics_frame
		if current_scene != null and current_scene != not_this and current_scene.is_inside_tree():
			await _frames(20)
			return i
	await _frames(20)
	return -1


## The check's own sequence: through each lab door and back by the room's open door to the lab, then the Desire door.
func _run() -> void:
	var lab: Node = (load(LAB) as PackedScene).instantiate()
	root.add_child(lab)
	current_scene = lab
	await _frames(40)
	_dump("lab")
	for id: StringName in [&"bright", &"rain", &"pitch", &"desire"]:
		lab = current_scene
		var doors: Variant = lab.get(&"doors")
		if not doors is Dictionary or not (doors as Dictionary).has(id):
			print("window_keep_probe: the current scene %s has no lab door %s" % [lab.name, id])
			_dump("no lab")
			break
		var went: bool = bool(((doors as Dictionary)[id] as Node).call(&"enter"))
		var f: int = await _wait_scene(lab)
		print("window_keep_probe: door %s enter() -> %s, the scene changed after %d frames" % [id, str(went), f])
		_dump("in room " + String(id))
		var room: Node = current_scene
		var back: Node = null
		for d: Node in get_nodes_in_group(&"room_doors"):
			if bool(d.call(&"is_open")) and String(d.get(&"target_scene")) == LAB:
				back = d
				break
		if back == null:
			print("window_keep_probe: room %s has NO open return door" % id)
			break
		back.call(&"enter")
		var f2: int = await _wait_scene(room)
		print("window_keep_probe: back from %s after %d frames" % [id, f2])
		_dump("back from " + String(id))
	quit(0)
