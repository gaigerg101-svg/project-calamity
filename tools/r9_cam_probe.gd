extends SceneTree
## Run 09 lead probe (GG: "camera is fixed in a position"): starts the main scene, runs right, opens and closes Tab, runs right again,
## and prints the hero and camera x. Run: python tools/godot_slot.py --timeout 120 -- --headless --path . -s res://tools/r9_cam_probe.gd

var _f: int = 0
var _hero: Node2D = null
var _cam: Camera2D = null


func _initialize() -> void:
	change_scene_to_file("res://rooms/test/movement_lab.tscn")


func _physics_process(_delta: float) -> bool:
	_f += 1
	if _f < 5 or current_scene == null:
		return false
	if _hero == null:
		_hero = current_scene.get_node_or_null(^"Hero") as Node2D
		_cam = current_scene.get_node_or_null(^"Camera") as Camera2D
		print("probe: hero ", _hero, " cam ", _cam, " current cam ", root.get_viewport().get_camera_2d())
		Input.action_press(&"move_right")
	if _f == 90:
		Input.action_release(&"move_right")
		_tab()
	if _f == 110:
		_tab()
	if _f == 120:
		Input.action_press(&"move_right")
	if _f == 200:
		Input.action_release(&"move_right")
	if _f % 20 == 0 and _hero != null and _cam != null:
		print("probe f%d paused=%s hero x %.0f cam x %.0f current=%s" % [_f, str(paused), _hero.global_position.x, _cam.global_position.x, str(root.get_viewport().get_camera_2d())])
	return _f > 220


func _tab() -> void:
	var ev: InputEventAction = InputEventAction.new()
	for a: StringName in [&"skill_tree", &"open_tree", &"tab", &"ui_focus_next"]:
		if InputMap.has_action(a):
			ev.action = a
			break
	ev.pressed = true
	Input.parse_input_event(ev)
	var up: InputEventAction = ev.duplicate() as InputEventAction
	up.pressed = false
	Input.parse_input_event(up)
	print("probe: tab via ", ev.action)
