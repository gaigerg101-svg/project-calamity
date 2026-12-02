extends SceneTree
## Prints where user:// points. Run through tools/godot_slot.py: it must NOT be GG's real save folder.
## python tools/godot_slot.py --timeout 60 -- --headless --path . -s res://tools/user_dir_probe.gd


func _init() -> void:
	print("USER_DIR=" + OS.get_user_data_dir())
	quit(0)
