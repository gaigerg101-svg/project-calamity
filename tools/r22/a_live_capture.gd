extends Node
## Run 22 lane A: stills of the real game (not composites) for the things only a window can judge: the Ember Greaves' heel spark at top speed, the Seraph Wings' beat in flight, and the three tier-up
## looks (+ the big-tier pulse). The landing room (no enemies) as the stage, the hero invulnerable. One run, PNGs into --out=<dir>, composed by tools/r22/a_live_sheet.py.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r22/a_live_capture.tscn -- --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
var out: String = "user://a_live"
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
	for id: StringName in [&"ember_greaves", &"seraph_wings"]:
		Inventory.buy(id)
		Inventory.equip(id)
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
	var cam: PixelCamera = r.get(&"cam") as PixelCamera
	if cam != null:
		cam.reset()
	await _phys(30)
	# 1. top speed: run right until the greaves' top speed, a still every 7 ticks (the dust / spark cadence) for 4 samples
	Input.action_press(&"move_right")
	await _phys(125)
	for i: int in 6:
		await _phys(3)
		await _shot("heel_%02d" % i)
	Input.action_release(&"move_right")
	await _phys(50)
	# 2. flight: jump, then hold jump past the apex so the wings lift him; a still every 5 ticks
	Input.action_press(&"jump")
	await _phys(14)
	Input.action_release(&"jump")
	await _phys(10)
	Input.action_press(&"jump")
	for i2: int in 8:
		await _phys(5)
		await _shot("wing_%02d" % i2)
	Input.action_release(&"jump")
	await _phys(120)
	# 3. the tier-up looks
	var fx: TierUpFx = hero.get_node_or_null(^"TierUpFx") as TierUpFx
	for t: Array in [[&"ferrum", 3], [&"arcanum", 3], [&"sagitta", 3], [&"ferrum", 4]]:
		await _phys(30)
		fx.play(t[0] as StringName, int(t[1]))
		for k: int in 6:
			await _phys(4)
			await _shot("tier_%s_%d_%02d" % [t[0], t[1], k])
	print("R22A LIVE CAPTURE done ", out)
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
