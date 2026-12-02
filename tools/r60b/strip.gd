extends Node
## Run 60 lane B (from tools/r59h/strip.gd): per-tick strips of the final boss's SIX moves and the 50 % beat IN GAME (a real window, force_draw,
## sRGB-converted), the brain held, each move started by hand with the hero at its range, the P2 moves in phase 2; one crop every 2nd tick from the
## move's tick 0 to its first live tick + ~12, saved as <out>/<move>/t<NNN>.png; tools/r59h/strip.py lays them out (8 a row, 1x, the tick under each).
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r60b/strip.tscn -- --out=<abs dir>

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const MOVES: Array = [[&"crook_sweep", -80.0, 62, 1], [&"lantern_motes", -200.0, 84, 1], [&"gold_question", -220.0, 70, 1], [&"blink_step", -100.0, 32, 1],
	[&"ichor_rain", -200.0, 76, 2], [&"hall_sweep", -120.0, 72, 2], [&"_beat", -150.0, 62, 2]]
var out_dir: String = ""
var crop: String = ""  ## --crop=fighters: round the two fighters (the lead's per-pose yes)
# R63H begin
var r63h_rows: PackedStringArray = PackedStringArray()
var r63h_moves: Array = []
# R63H end


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--crop="):
			crop = a.substr(7)
		# R63H begin
		elif a.begins_with("--rows="):
			r63h_rows = a.substr(7).split(",", false)  # Run 63 H: rows ON for the strips (BOSSES > R63 WAR + HALL BOSS)
		elif a.begins_with("--moves="):
			r63h_moves.clear()  # Run 63 H: id:hero_dx:ticks:phase,... in place of Run 60's six
			for spec: String in a.substr(8).split(",", false):
				var p: PackedStringArray = spec.split(":")
				r63h_moves.append([StringName(p[0]), float(p[1]), int(p[2]), int(p[3])])
		# R63H end
	await get_tree().process_frame
	HeroHud.card_seen = true
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", true)
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	# R63H begin
	for r: String in r63h_rows:
		F2Tunables.set_value(StringName(r), true)
	# R63H end
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	R59Arena.reset_for_test()
	R59Arena.no_auto_reload = true
	R59Arena.skip_entrance = true
	R59Route.scene_handler = func(_p: String) -> void: pass
	# R63H begin
	var moves: Array = r63h_moves if not r63h_moves.is_empty() else MOVES
	for mv: Array in moves:
	# R63H end
		var id: StringName = mv[0] as StringName
		R59Arena.hero_spawn = Vector2(1500.0 + float(mv[1]), 296.0)
		var room: R59Arena = (load(SCENE) as PackedScene).instantiate() as R59Arena
		get_tree().root.add_child(room)
		get_tree().current_scene = room
		for i: int in 30:
			await get_tree().physics_frame
			room.hero.invulnerable = true
			room.boss.gap_f = 1000000
		room.hero.global_position = Vector2(room.boss.global_position.x + float(mv[1]), 296.0)
		room.cam.reset()
		for i: int in 6:
			await get_tree().physics_frame
		var dir: String = out_dir.path_join(String(id))
		DirAccess.make_dir_recursive_absolute(dir)
		room.boss.phase = int(mv[3])
		if id == &"_beat":
			room.boss._begin_beat()
		else:
			room.boss._begin_move(id)
		var n: int = 0
		var k: int = 0
		while n < int(mv[2]) and (room.boss.move_id == id or (id == &"_beat" and room.boss.state == &"release")):
			await get_tree().physics_frame
			room.hero.invulnerable = true
			k += 1
			n += 1
			if k % 2 == 0:
				continue
			RenderingServer.force_draw(false)
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			var bs: Vector2 = room.boss.get_global_transform_with_canvas().origin
			var hs: Vector2 = room.hero.get_global_transform_with_canvas().origin
			var rg: Rect2i = Rect2i(clampi(int(bs.x + float(mv[1]) * 0.5) - 160, 0, 640 - 320), 10, 320, 340)
			if crop == "fighters":  # the lead (03:33): a crop round the fighters (feet to above his head), laid out at 2x by tools/r60b/sheet.py
				var mid: float = (bs.x + hs.x) * 0.5
				var wd: int = clampi(int(absf(bs.x - hs.x)) + 120, 200, 400)
				rg = Rect2i(clampi(int(mid) - wd / 2, 0, 640 - wd), clampi(int(bs.y) - 130, 0, 360 - 160), wd, 160)
			img.get_region(rg).save_png(dir.path_join("t%03d.png" % (room.boss.move_t if id != &"_beat" else room.boss.state_f)))
			# R63H begin
			if k == 1 or room.boss.move_t == 41 or room.boss.move_t == 61:
				img.save_png(dir.path_join("full_t%03d.png" % room.boss.move_t))  # the whole 640 x 360 view (the hall's props, the hex over his head)
			# R63H end
		print("R60B STRIP %s frames=%d" % [String(id), n])
		room.free()
		await get_tree().physics_frame
	print("R60B STRIP DONE")
	get_tree().quit(0)
