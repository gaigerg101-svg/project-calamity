extends SceneTree
## Run 62 T: loads the scripts named after `--` (res:// paths) and prints PARSE OK / PARSE FAIL per script (a fast check of one lane's files).
##   godot --headless --path . --script res://tools/r62t/parse_check.gd -- res://game/story/r62_lines.gd ...


func _init() -> void:
	var bad: int = 0
	for p: String in OS.get_cmdline_user_args():
		var s: Script = load(p) as Script
		if s == null or not s.can_instantiate():
			print("PARSE FAIL %s" % p)
			bad += 1
		else:
			print("PARSE OK %s" % p)
	print("PARSE DONE bad=%d" % bad)
	quit(1 if bad > 0 else 0)
