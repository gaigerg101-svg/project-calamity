extends "res://tools/r57d/look_d.gd"
## Run 62 lane H: tools/r57d/look_d.gd (the Iron Procession's poses IN GAME per tick on its real floor) with --data=<res path of a rig json>:
## the "before" plays main's sheets (a copy of main's json + atlases) beside today's. Same args as look_d otherwise.


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--data="):
			R57RigPlayer.data_path = a.substr(7)
	super._ready()
