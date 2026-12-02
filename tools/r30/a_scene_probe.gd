extends Node
## Run 30 lane A: a direct launch of one story scene (never the whole game: LANE_RULES "test your piece from a direct scene launch"),
## Story.bot_walk ON so its own bot plays it, a still every --every ticks (default 120 = 2 s) for --secs seconds (default 40), then quit.
## Prints "A PROBE n" and every SCRIPT ERROR lands in the log as usual.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r30/a_scene_probe.tscn -- --out=<abs dir> --scene=res://rooms/story/home28.tscn

var out: String = ""
var scene_path: String = "res://rooms/story/home28.tscn"
var every: int = 120
var secs: float = 40.0
var _t: int = 0
var _n: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene_path = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
	DirAccess.make_dir_recursive_absolute(out)
	Story.bot_walk = true
	await get_tree().process_frame
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc  # the probe stays alive beside it (change_scene would free it)


func _physics_process(_d: float) -> void:
	_t += 1
	if _t % every == 0:
		_shot()
	if float(_t) / 60.0 >= secs:
		print("A PROBE %d" % _n)
		get_tree().quit(0)


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out.path_join("%04d.png" % _t))
	_n += 1
