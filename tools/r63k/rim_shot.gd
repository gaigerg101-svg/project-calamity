extends Node
## Run 63 K (the grapple's opal rim, FEEL > R63 COMBAT --row=on|off): MoveKit's flat arena (a picture of the rim, not of a room), two rings: one in reach
## on his aim, one out of reach; a camera on him; the mouse (aim_point) on the near ring. A 1x still and a 3x crop at t 40, 48, 56, 64 (the colour cycle).
##   python tools/godot_slot.py --timeout 60 -- --path . --resolution 640x360 --windowed --audio-driver Dummy --fixed-fps 60 res://tools/r63k/rim_shot.tscn -- --row=on --out=<abs dir>

var row_on: bool = true
var out_dir: String = ""
var _hero: Hero = null
var _near: GrappleRing = null
var _t: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--row="):
			row_on = a.substr(6) == "on"
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	await get_tree().process_frame
	F2Tunables.persist = false
	HeroHud.enabled = false
	R61Scope.register_f2()
	R62Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_COMBAT, row_on)
	_hero = MoveKit.arena(get_tree(), Vector2(100, MoveKit.FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	_near = GrappleRing.new()
	_near.global_position = Vector2(300, MoveKit.FLOOR_Y - 160)
	_hero.get_parent().add_child(_near)
	var far: GrappleRing = GrappleRing.new()
	far.global_position = Vector2(520, MoveKit.FLOOR_Y - 120)
	_hero.get_parent().add_child(far)
	var cam: Camera2D = Camera2D.new()
	cam.global_position = Vector2(300, MoveKit.FLOOR_Y - 120)
	_hero.get_parent().add_child(cam)
	cam.make_current()
	DirAccess.make_dir_recursive_absolute(out_dir)


func _physics_process(_d: float) -> void:
	if _hero == null:
		return
	_t += 1
	_hero.grapple.aim_point = _near.global_position
	if _t in [40, 48, 56, 64]:
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.linear_to_srgb()
		img.convert(Image.FORMAT_RGB8)
		var tag: String = "%s_t%d" % ["on" if row_on else "off", _t]
		img.save_png(out_dir.path_join("rim_arena_%s_1x.png" % tag))
		var sp: Vector2 = get_viewport().get_canvas_transform() * _near.global_position
		var crop: Image = img.get_region(Rect2i(clampi(int(sp.x) - 40, 0, 560), clampi(int(sp.y) - 30, 0, 300), 80, 60))
		crop.resize(240, 180, Image.INTERPOLATE_NEAREST)
		crop.save_png(out_dir.path_join("rim_arena_%s_3x.png" % tag))
		var rn: R63RingRim = _hero.get_node_or_null(^"R63RingRim") as R63RingRim
		print("R63K RIM %s target=%s" % [tag, str(rn != null and rn.target == _near)])
	if _t > 66:
		get_tree().quit(0)
