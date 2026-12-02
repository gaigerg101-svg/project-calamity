extends Node
## Run 24 lane B: seeds a chain checkpoint in this checkout's user:// (never GG's: run it through tools/godot_slot.py) as a BEGIN run that
## walked into the Cistern would have saved it (Chain.room_entered: the real save), so the walk can press CONTINUE on the title.
##   python tools/godot_slot.py --timeout 60 -- --headless --path . res://tools/r24/b_seed_continue.tscn -- [--room=cistern]

func _ready() -> void:
	var room_id: String = "cistern"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			room_id = a.trim_prefix("--room=")
	Loadout.persist = false  # the player's own file is never touched (and this user:// is the checkout's, not GG's)
	Chain.chain_path = "user://chain.cfg"
	Chain._begin_common()
	Chain._keep_outside()
	Trials.active = true
	Trials.chain = true
	var i: int = Chain.room_index_of(room_id, 2)
	Trials.room_index = i
	for k: int in i:
		var g: StringName = Chain.grant_of(k)
		if g != &"":
			Chain.grant(g)
	Loadout.xp = 0
	for k: int in i:
		Loadout.xp += _ichor_of(k)
	Chain.room_entered(i, null)
	var cp: Dictionary = Chain.load_checkpoint()
	print("SEED ", JSON.stringify(cp))
	Chain.leave()
	get_tree().quit(0 if not cp.is_empty() else 1)


func _ichor_of(k: int) -> int:
	var n: int = 0
	for w: Variant in (Trials.room(k).get("waves", []) as Array):
		for row: Variant in ((w as Dictionary).get("spawn", []) as Array):
			var id: String = String((row as Array)[0])
			var p: String = "res://data/enemies/%s.json" % ("mote_moth" if id == "mote_swarm" else id)
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else {}
			n += int((d as Dictionary).get("ichor_drop", 0)) * (6 if id == "mote_swarm" else 1) if d is Dictionary else 0
	return n
