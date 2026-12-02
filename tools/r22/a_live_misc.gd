extends Node
## Run 22 lane A: live stills of the hero's other verbs for a look: the parry (guard stance), a hurt, a dash, a dash slash (right click), a wall jump off a wall. The landing room, the hero invulnerable.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/a_live_misc.tscn -- --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
var out: String = "user://a_live_misc"
var hero: Hero


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Loadout.test_mode = true
	var r: Node = (load(LANDING) as PackedScene).instantiate()
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	r.set(&"wave", 99)
	r.set(&"lancer_met", true)
	await _phys(2)
	hero = r.get(&"hero") as Hero
	hero.global_position = Vector2(300.0, 320.0)
	hero.invulnerable = true
	hero.combat.set_slot(&"a", &"ferrum")
	hero.combat.set_option(&"infinite_mana", true)
	var cam: PixelCamera = r.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	await _phys(30)
	hero.input.mouse_override = hero.global_position + Vector2(120.0, -26.0)
	# the parry
	Input.action_press(&"parry")
	await _phys(2)
	Input.action_release(&"parry")
	for k: int in 7:
		await _phys(4)
		await _shot("parry_%d" % k)
	await _phys(40)
	# a dash
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	await _phys(2)
	Input.action_release(&"dash")
	for k2: int in 6:
		await _phys(3)
		await _shot("dash_%d" % k2)
	Input.action_release(&"move_right")
	await _phys(40)
	# the right-click special (dash slash / cleave)
	Input.action_press(&"attack_b")
	await _phys(2)
	Input.action_release(&"attack_b")
	for k3: int in 7:
		await _phys(5)
		await _shot("rmb_%d" % k3)
	await _phys(60)
	# a hurt (he is invulnerable: the take_hit still plays the reaction)
	hero.invulnerable = false
	hero.take_hit(1, hero.global_position + Vector2(24.0, -10.0))
	hero.invulnerable = true
	for k4: int in 6:
		await _phys(3)
		await _shot("hurt_%d" % k4)
	print("R22A LIVE MISC done ", out)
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
