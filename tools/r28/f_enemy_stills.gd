extends Node
## Run 28 lane F: judge frames of the Forest's four enemies beside the hero, in the landing room on its floor line (native 640x360, lights
## ON, frames.json in the Run 26 format). left = the Mawroot at rest, middle = the Logroller heaving (the log over his head), right = the
## Rot Crow perched (low perch, 80 px up), door = the Hanging Husk on its root. Enemies are held from attacking except the heave.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r28/f_enemy_stills.tscn -- --out=<dir>

const LANDING: String = "res://rooms/showcase/landing.tscn"
var out: String = "user://f_enemies"
var hero: Hero
var cam: PixelCamera
var room: Node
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
	room = (load(LANDING) as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	room.set(&"wave", 99)
	room.set(&"lancer_met", true)
	await _phys(2)
	hero = room.get(&"hero") as Hero
	hero.invulnerable = true
	cam = room.get(&"cam") as PixelCamera
	await _one("left", "res://game/enemies/forest/mawroot.tscn", Vector2(372, 320), false)
	await _one("middle", "res://game/enemies/forest/logroller.tscn", Vector2(440, 320), true)
	await _one("right", "res://game/enemies/forest/rot_crow.tscn", Vector2(380, 240), false)
	await _one("door", "res://game/enemies/forest/hanging_husk.tscn", Vector2(380, 250), false)
	var f: FileAccess = FileAccess.open("%s/frames.json" % out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames": rows}, " "))
	f.close()
	print("R28F ENEMY STILLS ", rows.size(), " -> ", out)
	get_tree().quit()


func _one(stop: String, scene: String, at: Vector2, heave: bool) -> void:
	hero.global_position = Vector2(300.0, 320.0)
	hero.velocity = Vector2.ZERO
	hero.facing = 1
	var e: IchorEnemy = (load(scene) as PackedScene).instantiate() as IchorEnemy
	e.position = at
	room.add_child(e)
	e.cooldown_f = 100000
	await _phys(40)
	if heave:
		e.cooldown_f = 0
		var g: int = 0
		while not (e.state == &"tell" and e.state_f >= 26) and g < 200:
			await _phys(1)
			g += 1
	await _shot(stop, String(e.name) + " " + String(e.state))
	e.queue_free()
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		n.queue_free()
	await _phys(4)


func _shot(stop: String, what: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var file: String = "enemies_%s.png" % stop
	img.save_png("%s/%s" % [out, file])
	var c: Vector2 = cam.get_screen_center_position() if cam != null else Vector2(320, 180)
	rows.append({"room": "enemies", "stop": stop, "file": file, "floor_y": 320, "room_w": 640,
		"cam_left": roundi(c.x - 320.0), "cam_top": roundi(c.y - 180.0),
		"hero_screen": [roundi(hero.global_position.x - c.x + 320.0), roundi(hero.global_position.y - c.y + 180.0)], "what": what})


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
