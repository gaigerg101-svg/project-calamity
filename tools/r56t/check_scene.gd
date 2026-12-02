extends Node
## Run 56 T: loads a scene and prints what it holds (a blockout's sanity check).
##   python tools/godot_slot.py --timeout 100 -- --headless --path . res://tools/r56t/check_scene.tscn -- <res path>


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var p: String = args[0] if args.size() > 0 else "res://rooms/story/spaces/training56.tscn"
	var ps: PackedScene = load(p) as PackedScene
	if ps == null:
		print("R56T SCENE FAIL: cannot load ", p)
		get_tree().quit(1)
		return
	var n: Node = ps.instantiate()
	print("R56T SCENE OK ", p, " children ", n.get_child_count(), " lessons ", n.get_node("Lessons").get_child_count() if n.has_node("Lessons") else -1)
	n.free()
	get_tree().quit(0)
