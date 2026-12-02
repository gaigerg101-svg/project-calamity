extends "res://tools/r38/e_wl_room.gd"
## Run 55 lane N: tools/r38/e_wl_room.gd (the Wasteland's real-damage room run; read its header) with lane N's placements (the same as tools/r55n/e_room_n55.gd):
## --placements=<res:// or user:// json> points R55Overlay.placements_path at a file of its own (ANSWERS 7: a room's entry goes into
## data/enemies/r55/placements.json only after the lead's look + this balance run). Pass --f2.r55_new_enemies=true for ON (false = OFF).
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r55n/e_wl_room_n55.tscn -- --scene=w44
##     --rooms=res://data/wasteland/rooms44.json --room=w2_a --runs=5 --secs=200 --placements=res://tests/fixtures/r55/n_place_sapper.json --f2.r55_new_enemies=true


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--placements="):
			R55Overlay.placements_path = a.substr(13)
			print("R55N PLACEMENTS ", R55Overlay.placements_path)
	F2Tunables.register_r55()
	R55Kit.trace = true
	super._ready()


## The room bot's fighting brain gets lane N's answers (tools/r55n/n_pairs.gd extends tools/r37/e_pairs.gd by path): swapped in place the
## first frame after e_room made it, its settings carried over.
const N_PAIRS: GDScript = preload("res://tools/r55n/n_pairs.gd")


func _process(_delta: float) -> void:
	if _helper == null or not is_instance_valid(_helper) or _helper.get_script() == N_PAIRS:
		return
	var keep: Dictionary = {}
	for k: StringName in [&"helper_mode", &"rng", &"hero", &"person", &"seen", &"foes"]:
		keep[k] = _helper.get(k)
	_helper.set_script(N_PAIRS)
	for k: StringName in keep.keys():
		_helper.set(k, keep[k])
	print("R55N BOT n_pairs")
