extends Node
## Run 11 lane B: stills of one enemy in the Enemy Hall, windowed (the dummy renderer draws nothing):
##   python tools/godot_slot.py --timeout 120 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/enemies/enemy_stills.tscn -- --enemy=bloat_hound --every=3 --count=60 --hero_x=300 --enemy_x=440
## Saves proofs/r11b/stills/<id>_<tick>.png (640x360, sRGB) + <id>_log.json {tick: {x, y, state, clip, frame, tell}} (screen px of its feet),
## then tools/enemies/stills_sheet.py crops a 3x contact sheet around it.

const OUT: String = "res://proofs/r11b/stills/"


func _ready() -> void:
	var args: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var id: StringName = StringName(String(args.get("enemy", "bloat_hound")))
	var every: int = int(args.get("every", "3"))
	var count: int = int(args.get("count", "60"))
	var hall: Node = (load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate()
	add_child(hall)
	await _physics(10)
	var hero: Hero = hall.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	hero.position = Vector2(float(args.get("hero_x", "300")), 320.0)
	await _physics(4)
	var e: IchorEnemy = hall.call("spawn_enemy", id, float(args.get("enemy_x", "440"))) as IchorEnemy
	var log: Dictionary = {}
	var grapple_at: int = int(args.get("grapple_at", "-1"))  # a tick: the hero throws the grapple at the enemy's hook (the Pilgrim's ward)
	var attack_from: int = int(args.get("attack_from", "-1"))  # from this tick on he mashes attack at it
	for i: int in count:
		for k: int in every:
			var tk: int = i * every + k
			if tk == grapple_at and is_instance_valid(e) and e.get(&"hook") != null:
				var hp: Vector2 = (e.get(&"hook") as Node2D).global_position
				hero.grapple.aim_point = hp
				hero.input.mouse_override = hp
				Input.action_press(&"grapple")
			elif tk == grapple_at + 2:
				Input.action_release(&"grapple")
			if attack_from >= 0 and tk >= attack_from and is_instance_valid(e):
				hero.input.mouse_override = e.global_position + Vector2(0.0, -24.0)
				if tk % 2 == 0:
					Input.action_press(&"attack_a")
				else:
					Input.action_release(&"attack_a")
			await get_tree().physics_frame
		if not is_instance_valid(e):
			break
		var sp: Vector2 = e.get_global_transform_with_canvas().origin
		log[str(i * every)] = {"x": sp.x, "y": sp.y, "state": String(e.state), "clip": String(e.clip), "frame": e._frame_index(), "tell": String(e.tell_mark.kind)}
		await _save("%s_%03d.png" % [id, i * every])
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUT + "%s_log.json" % id), FileAccess.WRITE)
	f.store_string(JSON.stringify(log, " "))
	f.close()
	get_tree().quit(0)


func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var src: Image = get_viewport().get_texture().get_image()
	src.convert(Image.FORMAT_RGBA8)
	src.save_png(ProjectSettings.globalize_path(OUT + file))
