extends Node
## Run 22 lane A: stills of the real game for the hit looks: the hero hits a straw dummy in the landing room (no enemies): Ferrum's three-hit combo (hit 3 = the big burst), the Reaper special, Arcanum's bolt and
## Sagitta's arrow. PNGs into --out=<dir>, composed by tools/r22/a_live_sheet.py hits.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/a_live_hits.tscn -- --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
var out: String = "user://a_live_hits"
var hero: Hero
var dummy: StrawDummy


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
	hero.combat.set_option(&"infinite_mana", true)
	var cam: PixelCamera = r.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	dummy = StrawDummy.new()
	dummy.position = Vector2(352.0, 320.0)
	dummy.knockable = false
	r.add_child(dummy)
	await _phys(30)
	hero.input.mouse_override = hero.global_position + Vector2(120.0, -26.0)
	hero.combat.set_slot(&"a", &"ferrum")
	await _phys(6)
	for hit: int in 3:
		Input.action_press(&"attack_a")
		await _phys(2)
		Input.action_release(&"attack_a")
		for k: int in 5:
			await _phys(3 if k > 0 else 6)
			await _shot("ferrum_h%d_%d" % [hit + 1, k])
		await _phys(8)
	await _phys(40)
	hero.combat.set_slot(&"a", &"arcanum")
	await _phys(6)
	Input.action_press(&"attack_a")
	await _phys(2)
	Input.action_release(&"attack_a")
	for k2: int in 5:
		await _phys(5)
		await _shot("arcanum_%d" % k2)
	await _phys(40)
	hero.combat.set_slot(&"a", &"sagitta")
	await _phys(6)
	Input.action_press(&"attack_a")
	await _phys(2)
	Input.action_release(&"attack_a")
	for k3: int in 5:
		await _phys(5)
		await _shot("sagitta_%d" % k3)
	await _phys(40)
	hero.combat.set_slot(&"a", &"ferrum")
	Loadout._rmb["ferrum"] = "reaper"
	hero.combat.gain_mana(100.0)
	await _phys(6)
	Input.action_press(&"attack_b")
	await _phys(2)
	Input.action_release(&"attack_b")
	for k4: int in 6:
		await _phys(4)
		await _shot("reaper_%d" % k4)
	print("R22A LIVE HITS done ", out, " dummy hits ", dummy.hit_count)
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
