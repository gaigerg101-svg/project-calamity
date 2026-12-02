extends Node
## Run 37 lane A: stills of Rimefang's Shaft (rooms/snow/boss/rimefang_arena.tscn) with the look layered on (SnowLook "boss": the braziers' lights, the lit pictures), the hero placed at each --at spot.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r37a/boss_view.tscn -- --out=<abs dir> --at=80:850,480:500,480:100
var out: String = ""
var spots: Array[Vector2] = []
var nolook: bool = false
var room: Node2D = null
var _i: int = 0
var _f: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--nolook="):
			nolook = a.substr(9) == "1"
		elif a.begins_with("--at="):
			for s: String in a.substr(5).split(",", false):
				var p: PackedStringArray = s.split(":")
				spots.append(Vector2(float(p[0]), float(p[1])))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	HeroHud.card_seen = true
	Loadout.persist = false
	F2Tunables.persist = false
	Kit.force_active = 1
	Kit.reset_story()
	room = (load("res://rooms/snow/boss/rimefang_arena.tscn") as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	if room.get("boss") != null and is_instance_valid(room.get("boss")):
		(room.get("boss") as Node).queue_free()
	if OS.get_cmdline_user_args().has("--env=1"):
		var we: WorldEnvironment = WorldEnvironment.new()
		var e: Environment = Environment.new()
		e.background_mode = Environment.BG_CANVAS
		we.environment = e
		room.add_child(we)
	if OS.get_cmdline_user_args().has("--swatch=1"):  # a ColorRect and a Sprite2D of #5e6a90 above the hero: what the arena renders them as
		var cl: CanvasLayer = CanvasLayer.new()
		cl.layer = 60
		room.add_child(cl)
		var cr: ColorRect = ColorRect.new()
		cr.color = Color("5e6a90")
		cr.position = Vector2(200, 10)
		cr.size = Vector2(40, 40)
		cl.add_child(cr)
		var im: Image = Image.create(40, 40, false, Image.FORMAT_RGBA8)
		im.fill(Color("5e6a90"))
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = ImageTexture.create_from_image(im)
		sp.centered = false
		sp.position = Vector2(260, 10)
		cl.add_child(sp)
	await get_tree().physics_frame
	if OS.get_cmdline_user_args().has("--nopost=1"):
		for n: Node in get_tree().get_nodes_in_group(&"post_grade"):
			(n as CanvasLayer).visible = false
		print("POSTGRADE hidden: ", get_tree().get_nodes_in_group(&"post_grade").size())
	if not nolook and not room.has_node(^"SnowLook"):
		SnowLook.build(room, room.get("cam") as Camera2D, "boss")  # until E's arena adds the hook itself


func _physics_process(_d: float) -> void:
	if room == null or not is_instance_valid(room):
		return
	if _i >= spots.size():
		get_tree().quit(0)
		return
	var h: Hero = room.get("hero") as Hero
	_f += 1
	h.global_position = spots[_i]
	h.velocity = Vector2.ZERO
	h.invulnerable = true
	if _f == 1:
		(room.get("cam") as PixelCamera).reset()
	if _f == 70:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		ColliderDump.to_srgb8(img)  # the viewport image is linear HDR: without this every still is ~3x too dark (E's "pitch black greybox")
		img.save_png(out.path_join("at_%d_%d.png" % [int(spots[_i].x), int(spots[_i].y)]))
	elif _f > 74:
		_f = 0
		_i += 1
