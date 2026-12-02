extends Node
## Run 55 lane D: 1x stills (640x360, the game's own picture, lights ON) of a Snow room at fixed hero spots, for the world art beside the last build GG saw.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r55d/look_room.tscn --
##     --scene=falls --spots=200,320;420,-1030;250,-2880 --out=<abs dir> --tag=on [--f2.r55_world_art=on]
## The hero is invulnerable and held at each spot (the camera settles 90 ticks), then one still: <tag>_<i>.png. Prints the room's band holders.

const SCENES: Dictionary = {"trail": "res://rooms/snow/trail.tscn", "falls": "res://rooms/snow/falls.tscn", "ridge": "res://rooms/snow/ridge.tscn", "mountain": "res://rooms/snow/mountain.tscn"}
var scene: String = "falls"
var out: String = ""
var tag: String = "shot"
var spots: Array[Vector2] = []
var pins: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--spots="):
			for s: String in a.substr(8).split(";"):
				var xy: PackedStringArray = s.split(",")
				spots.append(Vector2(float(xy[0]), float(xy[1])))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] in ["true", "on", "1"]
	DirAccess.make_dir_recursive_absolute(out)
	seed(1)
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.register_r55()
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	SnowEnemies.busy_until = 0
	SnowRoom.register_f2()
	SnowRoom.killed.clear()
	SnowRoom.entry = spots[0] if not spots.is_empty() else Vector2.INF
	Kit.force_active = 1
	Kit.reset_story()
	WalkFirst.force = -1
	R35Move.approach_seen = true
	var room: Node = (load(String(SCENES.get(scene, scene))) as PackedScene).instantiate()
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(30)
	var hero: Hero = (room as SnowRoom).hero
	hero.invulnerable = true
	var names: PackedStringArray = []
	for n: Node in room.get_children():
		if String(n.name).begins_with("Band_") or String(n.name).begins_with("R55Band"):
			for c: Node in n.get_children():
				names.append("%s/%s%s" % [n.name, c.name, "" if (c as CanvasItem).visible else "(hidden)"])
	print("R55D LOOK ROOM bands: ", ", ".join(names))
	for i: int in spots.size():
		for _t: int in 90:
			hero.global_position = spots[i]
			hero.velocity = Vector2.ZERO
			await _phys(1)
		await RenderingServer.frame_post_draw
		var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
		img.save_png("%s/%s_%d.png" % [out, tag, i])
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam != null:
			print("R55D LOOK ROOM spot %d cam_topleft %s" % [i, cam.get_screen_center_position() - Vector2(320.0, 180.0)])
	print("R55D LOOK ROOM ", scene, " ", spots.size(), " stills -> ", out)
	get_tree().quit()


func _phys(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame
