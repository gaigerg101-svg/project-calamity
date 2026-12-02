extends Node
## Run 56 lane B: the Forest's lesson spots IN GAME at 1x, R56 BACKGROUNDS OFF then ON (the landmarks of data/world_r56/bands/forest.json),
## the hero (invulnerable) set down at each given x and the camera left to follow him. Raw call (through godot_slot, windowed):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r56b/forest_shots.tscn
##     -- --out=<abs dir> [--xs=1180,1490,1730,2560]
## Writes <out>/forest_<on|off>_<x>.png and prints "R56B FOREST SHOTS DONE <n>".

var out: String = ""
var xs: Array[int] = [1180, 1490, 1730, 2560]
var n_shots: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--xs="):
			xs.clear()
			for v: String in a.substr(5).split(",", false):
				xs.append(int(v))
	if out == "":
		push_error("forest_shots: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	F2Tunables.register_r48()
	await get_tree().process_frame
	for on: bool in [false, true]:
		await _run(on)
	print("R56B FOREST SHOTS DONE %d" % n_shots)
	get_tree().quit(0)


func _run(on: bool) -> void:
	F2Tunables.set_value(&"r56_backgrounds", on)
	R55Scope.force = 3
	R56Scope.force_place = "forest"
	var room: Node = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for _i: int in 120:  # the landing beat holds him at the land spot for its first second: set him down only after it
		await get_tree().physics_frame
	var hero: Node2D = room.get(&"hero") as Node2D
	if hero != null:
		hero.set(&"invulnerable", true)
	for x: int in xs:
		if hero != null:
			hero.global_position = Vector2(float(x), 300.0)
			hero.set(&"velocity", Vector2.ZERO)
		for _i: int in 45:
			await get_tree().physics_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()  # the 2D buffer is linear (hdr_2d; as tools/bots/walkthrough.gd)
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out.path_join("forest_%s_%d.png" % ["on" if on else "off", x]))
		n_shots += 1
	get_tree().root.remove_child(room)
	room.free()
	R55Scope.force = -1
	R56Scope.force_place = "-"
	await get_tree().process_frame
