extends Node
## Run 59 lane H: per-tick strips of the grey box's three moves IN GAME (a real window, sRGB-converted like every still): the brain held, each
## move started by hand with him at its range (crook 80 px, lantern 200 px), one crop a tick from the move's tick 0 to its first live tick + 8,
## saved as <out>/<move>/t<NNN>.png; tools/r59h/strip.py lays them out with the tick under each.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r59h/strip.tscn -- --out=<abs dir>

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const MOVES: Array = [[&"crook_sweep", -80.0, 62], [&"lantern_motes", -200.0, 80], [&"gold_question", -220.0, 70]]
var out_dir: String = ""


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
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
	R59Arena.skip_entrance = true
	R59Route.scene_handler = func(_p: String) -> void: pass
	for mv: Array in MOVES:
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
		room.boss._begin_move(id)
		var n: int = 0
		while n < int(mv[2]) and room.boss.move_id == id:
			await get_tree().physics_frame
			room.hero.invulnerable = true
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			ColliderDump.to_srgb8(img)
			var bs: Vector2 = room.boss.get_global_transform_with_canvas().origin
			var cx: int = clampi(int(bs.x + float(mv[1]) * 0.5) - 160, 0, 640 - 320)
			img.get_region(Rect2i(cx, 150, 320, 190)).save_png(dir.path_join("t%03d.png" % room.boss.move_t))
			n += 1
		print("R59H STRIP %s frames=%d" % [String(id), n])
		room.free()
		await get_tree().physics_frame
	print("R59H STRIP DONE")
	get_tree().quit(0)
