extends Node
## Run 31 lane A: a space IN GAME at 640x360 with the hero standing at given stops (hero x,y; camera centre x,y), one still per stop, then
## quit. For the 6 play-it-like-GG stills of a space without its story logic (S's scene plays the lessons; this shows the place).
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r31/a_space_stops.tscn -- --out=<abs dir> --space=training31 --stops=84,320,320,180;324,296,400,180
## Optional --dummy=<deg> tilts DummyPivot (a swing's extreme).

const HERO: String = "res://game/actors/hero.tscn"

var out: String = ""
var space_id: String = "training31"
var stops: Array[PackedFloat32Array] = []
var dummy_deg: float = 0.0
var scene_override: String = ""  ## any scene path (e.g. a Forest chunk) instead of a story space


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
		elif a.begins_with("--space="):
			space_id = a.substr(8)
		elif a.begins_with("--scene="):
			scene_override = a.substr(8)
		elif a.begins_with("--dummy="):
			dummy_deg = float(a.substr(8))
		elif a.begins_with("--stops="):
			for s: String in a.substr(8).split(";"):
				stops.append(PackedFloat32Array(Array(s.split(",")).map(func(v: String) -> float: return float(v))))
	DirAccess.make_dir_recursive_absolute(out)
	var world: Node2D = Node2D.new()
	get_tree().root.add_child.call_deferred(world)
	await get_tree().process_frame
	var path: String = scene_override if scene_override != "" else "res://rooms/story/spaces/%s.tscn" % space_id
	var sp: Node2D = (load(path) as PackedScene).instantiate() as Node2D
	world.add_child(sp)
	var piv: Node2D = sp.get_node_or_null(^"DummyPivot") as Node2D
	if piv != null:
		piv.rotation_degrees = dummy_deg
	var fx: Node2D = Node2D.new()
	fx.name = "Effects"
	fx.add_to_group(&"fx_layer")
	world.add_child(fx)
	var hero: Node2D = (load(HERO) as PackedScene).instantiate() as Node2D
	world.add_child(hero)
	await get_tree().process_frame
	for n: Node in hero.find_children("*", "Camera2D", true, false):
		(n as Camera2D).enabled = false
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n.get_parent() != null and n.layer > 0:
			(n as CanvasLayer).visible = false  # the HUD and the keys card: the place is judged, not the HUD
	var cam: Camera2D = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	var i: int = 0
	for st: PackedFloat32Array in stops:
		hero.global_position = Vector2(st[0], st[1])
		if hero is CharacterBody2D:
			(hero as CharacterBody2D).velocity = Vector2.ZERO
		cam.global_position = Vector2(st[2], st[3])
		for f: int in 24:
			await get_tree().physics_frame
			hero.global_position.x = st[0]
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.save_png(out.path_join("%02d.png" % i))
		i += 1
	print("A STOPS %d" % i)
	get_tree().quit(0)
