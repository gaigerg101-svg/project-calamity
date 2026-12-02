extends Node
## Run 42 lane E: 1x stills of the Sap Lurker beside the hero in the Forest's landing room on its floor line (native 640x360, lights ON): rest, the tell at tick 20 and tick 36 (hot), the eruption, the open hang.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r42e/e_forest_look.tscn -- --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
const LURKER: String = "res://game/enemies/forest/sap_lurker.tscn"
var out: String = "user://e_forest_look"
var jump: String = ""  ## --jump=forest_climb: the real Forest at that JUMP TO beat (the lurker stands at --lx, default hero x + 90)
var lx: float = INF
var hero: Hero
var room: Node
var lur: SapLurker
var n: int = 0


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
		elif a.begins_with("--jump="):
			jump = a.substr(7)
		elif a.begins_with("--lx="):
			lx = float(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	Loadout.test_mode = true
	EmptyHands.force_story_unarmed = 1
	var base_x: float = 300.0
	if jump != "":  # the real Forest (the f_level_probe's way in), the hero put at --jump's x (a world x, not a beat id)
		CheatsPage.register_f2()
		F2Tunables.set_value(CheatsPage.GOD, true)
		ForestRoom.register_f2()
		Kit.force_active = 1
		Kit.reset_story()
		Kit.unlock(&"weapon")
		room = (load("res://rooms/forest/forest.tscn") as PackedScene).instantiate()
		room.name = "World"
		get_tree().root.add_child(room)
		get_tree().current_scene = room
		await _phys(150)
		hero = room.get(&"hero") as Hero
		base_x = float(jump)
		hero.global_position = Vector2(base_x, 300.0)
		await _phys(120)
	else:
		room = (load(LANDING) as PackedScene).instantiate()
		room.name = "World"
		get_tree().root.add_child(room)
		get_tree().current_scene = room
		room.set(&"wave", 99)
		room.set(&"lancer_met", true)
		await _phys(2)
		hero = room.get(&"hero") as Hero
	hero.invulnerable = true
	hero.global_position = Vector2(base_x, 320.0)
	lur = (load(LURKER) as PackedScene).instantiate() as SapLurker
	lur.position = Vector2(base_x + 100.0 if lx == INF else lx, 320.0)
	lur.cooldown_f = 100000
	room.add_child(lur)
	await _phys(60)
	hero.global_position.x = base_x
	hero.facing = 1
	await _phys(10)
	await _shot("rest")
	lur.cooldown_f = 0
	hero.global_position.x = lur.position.x - 50.0  # inside its 70 px: it tells
	var g: int = 0
	while not (lur.state == &"tell" and lur.state_f >= 20) and g < 160:
		await _phys(1)
		g += 1
	await _shot("tell_20")
	while not (lur.state == &"tell" and lur.state_f >= 36) and g < 260:
		await _phys(1)
		g += 1
	await _shot("tell_36")
	while not (lur.state == &"attack" and lur.state_f >= 5) and g < 360:
		await _phys(1)
		g += 1
	hero.global_position.x = base_x
	await _shot("strike")
	while not (lur.state == &"recover" and lur.state_f >= 24) and g < 460:
		await _phys(1)
		g += 1
	await _shot("open")
	print("R42E FOREST LOOK ", n, " -> ", out)
	get_tree().quit()


func _shot(stop: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png("%s/lurker_%02d_%s.png" % [out, n, stop])
	n += 1


func _phys(k: int) -> void:
	for i: int in k:
		await get_tree().physics_frame
