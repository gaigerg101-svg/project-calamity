extends Node
## Run 54 lane M: the death-to-control probe's stub (the runner, tools/r54m/death_runner.gd, lives on the root so JUMP TO's scene changes and a
## chain room's restart never free it).
##   python tools/godot_slot.py --timeout 300 -- --headless --fixed-fps 60 --path C:/Users/gaige/calamity-demo-3-r54m res://tools/r54m/death_probe.tscn -- --beats=forest_edge,snow_s1 --out=<abs dir> [--f2.<row>=on]


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	F2Tunables.register_r54()
	var beats: Array[String] = []
	var out: String = ProjectSettings.globalize_path("user://r54m_death")
	var far_on: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--beats="):
			for b: String in a.substr(8).split(","):
				beats.append(b)
		elif a == "--far=1":
			far_on = true
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			if kv.size() == 2:
				F2Tunables.set_value(StringName(kv[0]), kv[1] == "on")
	DirAccess.make_dir_recursive_absolute(out)
	var r: Node = (load("res://tools/r54m/death_runner.gd") as GDScript).new() as Node
	r.set(&"beats", beats)
	r.set(&"out", out)
	r.set(&"far", far_on)
	r.name = "R54mDeathRunner"
	get_tree().root.add_child.call_deferred(r)
