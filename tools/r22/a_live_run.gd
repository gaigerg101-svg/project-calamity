extends Node
## Run 22 lane A: live stills of a RUNNING three-hit chain (the arc rides with him, the plant slide, the strikes): the hero runs right in the landing room and swings three times; a still every 3 ticks.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/a_live_run.tscn -- --out=<dir> [--off]
## --off turns the Run 22 rows off (the plant slide, the softer strikes, the arc ride) for the before row.

const LANDING: String = "res://rooms/showcase/landing.tscn"
var out: String = "user://a_live_run"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	var off: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--off":
			off = true
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Loadout.test_mode = true
	if off:
		for id: StringName in [&"r22a_plant_slide", &"r22a_soft_strikes", &"r22a_arc_ride"]:
			F2Tunables.set_value(id, false)
	var r: Node = (load(LANDING) as PackedScene).instantiate()
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.set(&"wave", 99)
	r.set(&"lancer_met", true)
	await _phys(2)
	var hero: Hero = r.get(&"hero") as Hero
	hero.global_position = Vector2(300.0, 320.0)
	hero.invulnerable = true
	hero.combat.set_slot(&"a", &"ferrum")
	var cam: PixelCamera = r.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	await _phys(30)
	hero.input.mouse_override = hero.global_position + Vector2(160.0, -26.0)
	Input.action_press(&"move_right")
	await _phys(26)
	var n: int = 0
	for hit: int in 3:
		Input.action_press(&"attack_a")
		await _phys(2)
		Input.action_release(&"attack_a")
		for k: int in 6:
			await _phys(3)
			await _shot("run_%02d" % n)
			n += 1
		await _phys(2)
	Input.action_release(&"move_right")
	print("R22A LIVE RUN done ", out)
	get_tree().quit()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.save_png("%s/%s.png" % [out, label])


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
