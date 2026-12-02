extends Node
## Run 59 lane H: 1x in-game stills of the last fight's arena at Cairnspire (rooms/boss/cairnspire_r59.tscn), the hero invulnerable, at fixed beats:
## the mouth, the entrance (the west seal rising, the pan to him), the hall in the fight, each of the boss's moves while it is drawn (warn + live),
## the plea with its two caps, the corridor after the end with the side door, and the far edge. A real window (the stills are what the screen shows).
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r59h/look.tscn -- --out=<abs dir> [--secs=60]
## It prints "R59H LOOK n=<stills> errors=<0>" and quits. Sound stays muted (the game's own mute; nothing is added).

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
var out_dir: String = ""
var secs: float = 60.0
var _room: Node = null
var _n: int = 0
var _t: int = 0
var _seen_moves: Dictionary = {}


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
	await get_tree().process_frame
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", true)
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	R59Arena.reset_for_test()
	R59Arena.no_auto_reload = true
	R59Route.scene_handler = func(p: String) -> void: print("R59H LOOK scene -> %s" % p)
	WastelandRoom.entry = Vector2.INF
	DirAccess.make_dir_recursive_absolute(out_dir)
	_room = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	get_tree().current_scene = _room
	var room: R59Arena = _room as R59Arena
	await _wait(20)
	await _shot("mouth")
	room.hero.global_position = Vector2(320.0, 296.0)
	await _wait(14)
	await _shot("entrance_seal")
	await _wait(60)
	await _shot("entrance_pan")
	await _wait(R59Arena.ENTRANCE_F)
	room.hero.global_position = Vector2(float(room.boss.global_position.x) - 180.0, 296.0)
	await _wait(30)
	await _shot("hall_fight")
	var max_f: int = _t + int(secs * 60.0)
	var near_from: int = _t + int(secs * 60.0 * 0.6)  # the last 40 %: he stands close (the crook sweep)
	while _t < max_f and room.boss.health.hp > room.boss.health.max_hp / 2:
		await _wait(1)
		room.hero.invulnerable = true
		var want_dx: float = -80.0 if _t >= near_from else -200.0
		if room.boss.state == &"idle" and absf(room.hero.global_position.x - (room.boss.global_position.x + want_dx)) > 8.0:
			room.hero.global_position = Vector2(room.boss.global_position.x + want_dx, 296.0)
		var mv: StringName = room.boss.move_id
		if mv != &"":
			var k1: String = "%s_warn" % String(mv)
			var k2: String = "%s_live" % String(mv)
			var live: bool = false
			for m: Dictionary in room.boss.danger_marks():
				live = live or m["stage"] == &"live"
			if not live and not _seen_moves.has(k1) and room.boss.move_t >= 24:
				_seen_moves[k1] = true
				await _shot(k1)
			elif live and not _seen_moves.has(k2):
				_seen_moves[k2] = true
				await _shot(k2)
		if _seen_moves.size() >= 6:
			break
	room.boss.phase = 2  # the Apostle's release beat is a story hook: the stills stay on the moves
	room.boss.health.take(room.boss.health.max_hp)
	room.boss.call(&"_check_lines")
	await _wait(10)
	room.hero.global_position = Vector2(float(room.boss.global_position.x) - 60.0, 296.0)
	await _wait(10)
	await _shot("plea")
	room.boss.call(&"_begin_spare")
	await _wait(int(R59Boss.data().get("spare_f", 120)) + R59Arena.SEAL_SINK_F + 10)
	await _shot("after_spare")
	room.hero.global_position = Vector2(room.door_rect.get_center().x, 296.0)
	room.cam.reset()
	await _wait(30)
	await _shot("corridor_door")
	print("R59H LOOK n=%d moves=%s" % [_n, str(_seen_moves.keys())])
	get_tree().quit(0)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_t += 1
		var room: R59Arena = _room as R59Arena
		if room != null and is_instance_valid(room.hero):
			room.hero.invulnerable = true


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out_dir.path_join("h_%02d_%s.png" % [_n, tag]))
	_n += 1
