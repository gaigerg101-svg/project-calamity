extends Node
## Run 54 lane B (S9): lane Q's leak probe (tools/r54q/leak_probe.gd) with R54 BOSS FIXES set from the command line, so the same den can be measured
## with the row OFF (Run 53: Rimefang's brain cycles survive the den) and ON (cut at her predelete). Loads --scene= (default the den), runs --frames=
## physics frames, frees it, waits, quits; Godot's --verbose exit report lists what is still in use:
##   python tools/godot_slot.py --timeout 150 -- --headless --verbose --fixed-fps 60 --path . res://tools/r54b/brain_leak_probe.tscn -- --boss_fixes=1
## Prints "R54B LEAK scene=<file> frames=<n> boss_fixes=<0|1> done" before the engine's own report.


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	F2Tunables.register_r54()
	var on: bool = _arg("boss_fixes", "1") == "1"
	F2Tunables.set_value(&"r54_boss_fixes", on)
	var path: String = _arg("scene", "res://rooms/snow/boss49/arena49.tscn")
	var frames: int = int(_arg("frames", "240"))
	var n: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(n)
	for i: int in frames:
		await get_tree().physics_frame
	n.queue_free()
	for i: int in 10:
		await get_tree().process_frame
	print("R54B LEAK scene=%s frames=%d boss_fixes=%d done" % [path.get_file(), frames, 1 if on else 0])
	get_tree().quit(0)
