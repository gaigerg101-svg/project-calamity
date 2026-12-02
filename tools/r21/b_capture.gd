extends Node
## Run 21 lane B: one still of the landing room with the mixed wave staged (the Duelist, the Hound, the Acolyte warding them), for the
## look of the bays, the floor, the pit and the ward lines. Lean: one PNG, no walk.
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r21/b_capture.tscn -- --out=<png> [--x=<camera x>]

const LANDING: String = "res://rooms/showcase/landing.tscn"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var out: String = "user://b_capture.png"
	var hx: float = 860.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--x="):
			hx = float(a.substr(4))
	await get_tree().process_frame
	var r: Node = (load(LANDING) as PackedScene).instantiate()
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.set(&"wave", 99)
	r.set(&"lancer_met", true)
	await _phys(2)
	var hero: Hero = r.get(&"hero") as Hero
	hero.global_position = Vector2(hx, 320.0)
	hero.invulnerable = true
	var cam: PixelCamera = r.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	var d: IchorEnemy = r.call(&"spawn", &"gilt_duelist", hx + 110.0) as IchorEnemy
	r.call(&"spawn", &"bloat_hound", hx + 170.0)
	var ac: IchorEnemy = r.call(&"spawn", &"hollow_acolyte", hx + 230.0) as IchorEnemy
	await _phys(40)
	if ac != null and ac.has_method(&"_cast_ward"):
		ac.call(&"_cast_ward")
	await _phys(20)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png(out)
	print("R21B CAPTURE ", out, " duelist ", d != null)
	get_tree().quit()


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
