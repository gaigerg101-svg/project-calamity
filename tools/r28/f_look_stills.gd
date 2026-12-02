extends Node
## Run 28 lane F: frames for the blind judge of lane F's new looks (the empty-handed kit, the Mawroot), native 640x360, lights ON, in the
## landing room on its floor line, beside the hero. Four fixed stops with frames.json in the Run 26 format (tools/r26/gg_frames.py):
##   left   the hero (bare hands, guard idle) and the Mawroot at rest
##   middle the Mawroot's tell at the gold window (the throat glints), the hero in front of it
##   right  the hero's kick landing on it (the crunch: frozen, flash, squash)
##   door   the hero's air kick
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r28/f_look_stills.tscn -- --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
const MAW: String = "res://game/enemies/forest/mawroot.tscn"
var out: String = "user://f_look"
var hero: Hero
var maw: Mawroot
var cam: PixelCamera
var rows: Array[Dictionary] = []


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
	EmptyHands.force_story_unarmed = 1
	Mawroot.parry_taught = false  # the first Mawroot of the session shows the PARRY key cap
	var room: Node = (load(LANDING) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	room.set(&"wave", 99)
	room.set(&"lancer_met", true)
	await _phys(2)
	hero = room.get(&"hero") as Hero
	hero.global_position = Vector2(300.0, 320.0)
	hero.invulnerable = true
	cam = room.get(&"cam") as PixelCamera
	maw = (load(MAW) as PackedScene).instantiate() as Mawroot
	maw.position = Vector2(372.0, 320.0)
	maw.cooldown_f = 100000
	room.add_child(maw)
	await _phys(50)
	hero.global_position.x = 300.0
	hero.facing = 1
	hero.input.mouse_override = hero.global_position + Vector2(120.0, -10.0)
	await _phys(20)
	await _shot("left")
	maw.cooldown_f = 0
	hero.global_position.x = 312.0  # inside its 70 px reach: it rears
	var g: int = 0
	while not (maw.state == &"tell" and maw.state_f >= 16) and g < 120:  # the rear (the shape), before the gold window
		await _phys(1)
		g += 1
	await _shot("middle")
	while not maw.gold_now() and g < 200:
		await _phys(1)
		g += 1
	await _phys(6)
	Mawroot.parry_taught = false
	await _shot("gold", false)  # the gold window: a proof beside the set (gold = the parry tell, by design), not a judge stop
	hero.global_position.x = 250.0  # back out of the bite
	maw.cooldown_f = 100000
	await _phys(140)
	hero.global_position.x = 340.0
	hero.input.mouse_override = hero.global_position + Vector2(120.0, -10.0)
	for k: int in 3:
		var before: int = maw.health.hp
		Input.action_press(&"attack_a")
		await _phys(2)
		Input.action_release(&"attack_a")
		var w: int = 0
		while maw.health.hp == before and w < 40:
			await _phys(1)
			w += 1
		if k == 2:
			await _phys(1)
			await _shot("right")
		await _phys(6)
	maw.cooldown_f = 100000
	var gi: int = 0
	while maw.state != &"idle" and gi < 300:
		await _phys(1)
		gi += 1
	await _phys(20)
	hero.global_position.x = 300.0
	Input.action_press(&"jump")
	await _phys(8)
	Input.action_release(&"jump")
	Input.action_press(&"attack_a")
	await _phys(2)
	Input.action_release(&"attack_a")
	await _phys(5)
	await _shot("door")
	var f: FileAccess = FileAccess.open("%s/frames.json" % out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames": rows}, " "))
	f.close()
	print("R28F LOOK STILLS ", rows.size(), " -> ", out)
	get_tree().quit()


func _shot(stop: String, judged: bool = true) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var file: String = "kit_%s.png" % stop
	img.save_png("%s/%s" % [out, file])
	if not judged:
		img.save_png("%s/../f_kit_mawroot_%s.png" % [out, stop])
		DirAccess.remove_absolute("%s/%s" % [out, file])
		return
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2(320, 180)
	rows.append({"room": "kit", "stop": stop, "file": file, "floor_y": 320, "room_w": 640,
		"cam_left": roundi(c.x - 320.0), "cam_top": roundi(c.y - 180.0),
		"hero_screen": [roundi(hero.global_position.x - c.x + 320.0), roundi(hero.global_position.y - c.y + 180.0)],
		"what": "%s: hero %s, mawroot %s" % [stop, String(hero.combat.runner.data.id) if hero.combat.runner.data != null else String(hero.state), String(maw.state)]})


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
