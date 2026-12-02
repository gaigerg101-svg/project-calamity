extends SceneTree
## Run 53 lane V: does R53 LOOK BEGIN act when the Forest is entered by a real scene change (R53Scope reads current_scene in the room's _ready)?
##   python tools/godot_slot.py --timeout 120 -- --headless --path . -s res://tools/r53v/scope_check.gd
## Prints "SCOPE forest r53look=<true|false>".

var _f: int = 0


func _initialize() -> void:
	F2Tunables.persist = false
	F2Tunables.register_r53()
	F2Tunables.set_value(F2Tunables.R53_LOOK_BEGIN, true)
	change_scene_to_file("res://rooms/forest/forest.tscn")


func _process(_d: float) -> bool:
	_f += 1
	if _f == 20:
		var cs: Node = current_scene
		print("SCOPE forest r53look=%s scene=%s" % [str(cs != null and cs.get_node_or_null(^"R53Look") != null), cs.scene_file_path if cs != null else "-"])
		quit(0)
	return false
