extends Node
## Run 56 lane B: a story space IN GAME at 1x (640x360, windowed), Run 55's art (OFF) and with R56Bands applied from
## data/world_r56/bands/<place>.json (ON), the camera at each given left edge; a still of the hero's idle drawing stands at --hero_x on the
## floor for scale (a picture, not the actor). Raw call (through godot_slot, windowed: the viewport is read back):
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r56b/space_shots.tscn
##     -- --out=<abs dir> --space=training31 --place=training [--lefts=0,80,160] [--hero_x=260] [--mode=both|on|off] [--pairs=left:world_x,...]
## Writes <out>/<space>_<on|off>_<left>.png and prints "R56B SHOTS DONE <n>".

const SETTLE_F: int = 6

var out: String = ""
var space_id: String = "training31"
var place: String = "training"
var lefts: Array[int] = [0, 320, 640]
var hero_x: int = 260
var mode: String = "both"
var n_shots: int = 0
var hero_xs: Array[int] = []  ## per left (from --pairs); empty = hero_x for every left


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--space="):
			space_id = a.substr(8)
		elif a.begins_with("--place="):
			place = a.substr(8)
		elif a.begins_with("--lefts="):
			lefts.clear()
			for v: String in a.substr(8).split(",", false):
				lefts.append(int(v))
		elif a.begins_with("--hero_x="):
			hero_x = int(a.substr(9))
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--pairs="):  # left:hero_x pairs (the hero set down at a try spot for that camera)
			lefts.clear()
			for v: String in a.substr(8).split(",", false):
				lefts.append(int(v.get_slice(":", 0)))
				hero_xs.append(int(v.get_slice(":", 1)))
	if out == "":
		push_error("space_shots: --out=<dir> is required")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	if mode != "on":
		await _run(false)
	if mode != "off":
		await _run(true)
	print("R56B SHOTS DONE %d" % n_shots)
	get_tree().quit(0)


func _run(on: bool) -> void:
	var world: Node2D = Node2D.new()
	world.name = "World"
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var sp: StorySpace = (load("res://rooms/story/spaces/%s.tscn" % space_id) as PackedScene).instantiate() as StorySpace
	sp.name = "Space"
	world.add_child(sp)
	var hero: Sprite2D = Sprite2D.new()
	hero.texture = load("res://assets/approved/hero_pl/idle.png") as Texture2D
	hero.region_enabled = true
	hero.region_rect = Rect2(0.0, 0.0, 64.0, 64.0)
	hero.centered = false
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.add_child(hero)
	var cam: Camera2D = Camera2D.new()
	world.add_child(cam)
	cam.make_current()
	if on:
		R56Bands.apply(world, place)
	for li: int in lefts.size():
		var left: int = lefts[li]
		var hx: int = hero_xs[li] - left if li < hero_xs.size() else hero_x
		cam.global_position = Vector2(float(left) + 320.0, 180.0)
		cam.reset_smoothing()
		hero.global_position = Vector2(float(left + hx - 32), float(sp.floor_y) - 64.0)
		for _i: int in SETTLE_F:
			await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()  # the 2D buffer is linear (hdr_2d; as tools/bots/walkthrough.gd)
		img.convert(Image.FORMAT_RGB8)
		var tag: String = "%d" % left if li >= hero_xs.size() else "%d_h%d" % [left, hero_xs[li]]
		img.save_png(out.path_join("%s_%s_%s.png" % [space_id, "on" if on else "off", tag]))
		n_shots += 1
	world.get_parent().remove_child(world)
	world.free()
	await get_tree().process_frame
