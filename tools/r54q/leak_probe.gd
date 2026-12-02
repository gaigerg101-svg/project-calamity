extends Node
## Run 54 lane Q (S9 / Q6): what is still alive at exit. Loads one scene (--scene=res://...), lets it run --frames= physics frames (default 240),
## frees it, waits, quits. Run with Godot's --verbose to get the list of the resources and objects still in use / leaked:
##   python tools/godot_slot.py --timeout 120 -- --headless --verbose --fixed-fps 60 --path . res://tools/r54q/leak_probe.tscn -- --scene=res://rooms/snow/boss49/arena49.tscn
## Prints "R54Q LEAK scene=<file> frames=<n> done" before the engine's own exit report.


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	var path: String = _arg("scene", "res://rooms/snow/boss49/arena49.tscn")
	var frames: int = int(_arg("frames", "240"))
	var n: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(n)
	for i: int in frames:
		await get_tree().physics_frame
	n.queue_free()
	for i: int in 10:
		await get_tree().process_frame
	print("R54Q LEAK scene=%s frames=%d done" % [path.get_file(), frames])
	get_tree().quit(0)
