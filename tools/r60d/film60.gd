extends Node
## Run 60 lane D: the Headmaster filmed IN GAME per tick (a real window, sRGB-converted like every still), the row r59_final_boss ON: the arena,
## the boss's own brain held (gap huge), each move started by hand with him at its range, one crop a tick; the stand and the walk filmed as the brain
## plays them. The body is lane D's rig (R59RigArt) put in place of the stand-in at load (main's boss code predates B's by-path pick); --standin=1
## films today's stand-in instead (the "before"). Crops (2x, around both fighters) -> <out>/<clip>/t<NNN>.png; tools/r59h/strip.py lays them out.
## Until B's code is on main, this tool plays B's contract itself: crook_sweep's raise / strike are shown as reap / reap_strike (B's names since
## 01:50) and the marks are drawn by R59ArtMarks.draw_mark (B's by-path call), the old rectangles disconnected.
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r60d/film60.tscn -- --out=<abs dir>

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const SHOTS: Array = [[&"stand", -90.0, 48], [&"walk", -420.0, 48], [&"crook_sweep", -80.0, 92], [&"lantern_motes", -200.0, 104], [&"gold_question", -220.0, 84], [&"reel", -150.0, 0], [&"phase2", -150.0, 0], [&"door", -150.0, 0]]
## --only=reel: every pose B's fight calls, played by hand on the rig at B's spans (main's boss code predates B's moves): one folder per pose
const REEL: Array = [[&"raise", 44], [&"slam", 8], [&"slam_rec", 34], [&"cast", 42], [&"release", 8], [&"cast_rec", 30], [&"cast_red", 42],
	[&"release_red", 10], [&"kneel", 60], [&"parried", 60], [&"blink", 12], [&"hurt", 12], [&"plea", 48], [&"death", 40], [&"walk", 36]]
var out_dir: String = ""
var standin: bool = false
var hall: bool = false  ## --hall=1: the painted hall (R59ArtArena, forced on; B's by-path call is not on main yet)
var only: String = ""  ## --only=<shot>: one shot
var native: bool = false  ## --native=1: the merged build (B's code picks the rig, the marks and the hall by path): no swap, no hook, no mapping


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		if a == "--standin=1":
			standin = true
		if a == "--hall=1":
			hall = true
		if a.begins_with("--only="):
			only = a.substr(7)
		if a == "--native=1":
			native = true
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
	for sh: Array in SHOTS:
		var id: StringName = sh[0] as StringName
		if only != "" and String(id) != only:
			continue
		R59Arena.hero_spawn = Vector2(1500.0 + float(sh[1]), 296.0)
		var room: R59Arena = (load(SCENE) as PackedScene).instantiate() as R59Arena
		get_tree().root.add_child(room)
		get_tree().current_scene = room
		if hall:
			R59ArtArena.force = 1
			R59ArtArena.dress(room)
		if id == &"door":
			await _door(room)
			room.free()
			await get_tree().physics_frame
			continue
		if id == &"phase2":
			await _phase2(room)
			room.free()
			await get_tree().physics_frame
			continue
		if not standin and not native:
			var old: Node = room.boss.art
			var rig_art: R59StandinArt = (load("res://game/bosses/r59/r59_art_rig.gd") as GDScript).new() as R59StandinArt
			rig_art.name = "ArtRig"
			room.boss.add_child(rig_art)
			room.boss.art = rig_art
			old.queue_free()
			var bfx: Node2D = room.boss.fx
			for c: Dictionary in bfx.draw.get_connections():
				bfx.draw.disconnect(c["callable"] as Callable)
			var bb: Node = room.boss
			bfx.draw.connect(func() -> void:
				for m: Dictionary in bb.call(&"danger_marks"):
					if not bool(m.get("drawn", false)):
						R59ArtMarks.draw_mark(bfx, m, int(bb.get(&"tick")))
			)
		for i: int in 30:
			await get_tree().physics_frame
			room.hero.invulnerable = true
			room.boss.gap_f = 1000000
		room.hero.global_position = Vector2(room.boss.global_position.x + float(sh[1]), 296.0)
		room.cam.reset()
		for i: int in 6:
			await get_tree().physics_frame
		var dir: String = out_dir.path_join(String(id))
		DirAccess.make_dir_recursive_absolute(dir)
		if id == &"reel":
			await _reel(room)
			room.free()
			await get_tree().physics_frame
			continue
		var is_move: bool = not (id in [&"stand", &"walk"])
		if is_move:
			room.boss._begin_move(id)
		var n: int = 0
		while n < int(sh[2]) and (not is_move or room.boss.move_id == id):
			await get_tree().physics_frame
			await get_tree().process_frame  # after the boss's own tick (physics_frame fires before the physics callbacks)
			room.hero.invulnerable = true
			if not standin and not native and id == &"crook_sweep":
				var bp: StringName = room.boss.pose_id
				var mapped: StringName = {&"raise": &"reap", &"strike": &"reap_strike"}.get(bp, bp) as StringName
				room.boss.art.set_pose(mapped, room.boss.pose_t, int(room.boss._mv.get("span", 0)))
			room.boss.fx.queue_redraw()
			if not is_move:
				room.hero.global_position = Vector2(room.boss.global_position.x + float(sh[1]), 296.0)
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			ColliderDump.to_srgb8(img)
			var bs: Vector2 = room.boss.get_global_transform_with_canvas().origin
			var cx: int = clampi(int(bs.x) - 200, 0, 640 - 320)
			if n == 0 or n == int(sh[2]) / 2:
				img.save_png(out_dir.path_join("full_%s_%s_t%03d.png" % [String(id), "hall" if hall else ("standin" if standin else "grey"), n]))
			var crop: Image = img.get_region(Rect2i(cx, 100, 320, 230))
			crop.resize(640, 460, Image.INTERPOLATE_NEAREST)
			crop.save_png(dir.path_join("t%03d.png" % n))
			n += 1
		print("R60D FILM %s frames=%d" % [String(id), n])
		room.free()
		await get_tree().physics_frame
	print("R60D FILM DONE")
	get_tree().quit(0)


func _reel(room: R59Arena) -> void:
	for pr: Array in REEL:
		var pose: StringName = pr[0] as StringName
		var span: int = int(pr[1])
		var dir: String = out_dir.path_join("reel_" + String(pose))
		DirAccess.make_dir_recursive_absolute(dir)
		for t: int in span:
			await get_tree().physics_frame
			await get_tree().process_frame
			room.hero.invulnerable = true
			room.hero.global_position = Vector2(room.boss.global_position.x - 150.0, 296.0)
			room.boss.art.set_pose(pose, t, 0 if pose in [&"walk", &"plea"] else span)
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			ColliderDump.to_srgb8(img)
			var bs: Vector2 = room.boss.get_global_transform_with_canvas().origin
			var cx: int = clampi(int(bs.x) - 200, 0, 640 - 320)
			var crop: Image = img.get_region(Rect2i(cx, 100, 320, 230))
			crop.resize(640, 460, Image.INTERPOLATE_NEAREST)
			crop.save_png(dir.path_join("t%03d.png" % t))
		print("R60D REEL %s %d" % [String(pose), span])


## The phase line in the merged build: a full still before, the bar taken to 49 % (B's own _check_lines turns phase 2: the release beat, his
## lantern crimson through set_crimson, my hall's windows through phase_changed), a full still 70 ticks later.
func _phase2(room: R59Arena) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i: int in 40:
		await get_tree().physics_frame
		room.hero.invulnerable = true
		room.boss.gap_f = 1000000
	room.hero.global_position = Vector2(room.boss.global_position.x - 150.0, 296.0)
	room.cam.reset()
	for i: int in 8:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	var a: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(a)
	a.save_png(out_dir.path_join("phase2_before.png"))
	room.boss.health.take(int(float(room.boss.health.hp) * 0.52))
	room.boss.call(&"_check_lines")
	for i: int in 70:
		await get_tree().physics_frame
		room.hero.invulnerable = true
		room.hero.global_position = Vector2(room.boss.global_position.x - 150.0, 296.0)
	await RenderingServer.frame_post_draw
	var b: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(b)
	b.save_png(out_dir.path_join("phase2_after.png"))
	print("R60D PHASE2 phase=%d" % int(room.boss.phase))


## The corridor after the fight in the merged build: the fight ended (killed), the hero walked to the side door, a full still.
func _door(room: R59Arena) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i: int in 30:
		await get_tree().physics_frame
		room.hero.invulnerable = true
		room.boss.gap_f = 1000000
	room.boss.emit_signal(&"fight_ended", &"killed")
	for i: int in 90:
		await get_tree().physics_frame
		room.hero.invulnerable = true
		room.hero.global_position = Vector2(2250.0, 296.0)
	room.cam.reset()
	for i: int in 20:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out_dir.path_join("door_after_fight.png"))
	print("R60D DOOR visible=%s" % str((room.find_child("SideDoor", true, false) as Node2D).visible))
