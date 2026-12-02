extends Node
## Run 62 lane H: the Headmaster filmed IN GAME per tick, the merged build (B's code picks the rig, the marks and the hall by path), the row
## r59_final_boss ON. Each move started by hand with the hero at its range (the brain held between moves), one 1x crop a tick around the boss;
## the reel plays the poses B's fight calls outside a move (kneel = the 50 % beat, parried, hurt, plea, death) at B's spans / holds.
## Crops -> <out>/<clip>/tNNN.png (1x, sRGB); tools/r62h/strip62h.py lays them out (1x + 3x) and keeps the per-tick drawing index.
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r62h/film62h.tscn -- --out=<abs dir> [--only=a,b]

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
## [id, hero dx from the boss, max ticks]
const SHOTS: Array = [[&"stand", -150.0, 48], [&"walk", -420.0, 48], [&"crook_sweep", -80.0, 100], [&"hall_sweep", -150.0, 100],
	[&"lantern_motes", -200.0, 150], [&"gold_question", -220.0, 90], [&"ichor_rain", -200.0, 150], [&"blink_step", -150.0, 60], [&"reel", -150.0, 0], [&"contrast", -150.0, 0]]
const REEL: Array = [[&"kneel", 60], [&"parried", 60], [&"death", 48], [&"plea", 48]]
const CW: int = 260
const CH: int = 150
var out_dir: String = ""
var only: PackedStringArray = []
var crimson: bool = false  ## --p2=1: the lantern crimson (phase 2's twins)


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		if a == "--p2=1":
			crimson = true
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
	var log_lines: PackedStringArray = []
	for sh: Array in SHOTS:
		var id: StringName = sh[0] as StringName
		if not only.is_empty() and not only.has(String(id)):
			continue
		R59Arena.hero_spawn = Vector2(1500.0 + float(sh[1]), 296.0)
		var room: R59Arena = (load(SCENE) as PackedScene).instantiate() as R59Arena
		get_tree().root.add_child(room)
		get_tree().current_scene = room
		for i: int in 30:
			await get_tree().physics_frame
			room.hero.invulnerable = true
			room.boss.gap_f = 1000000
		if crimson and room.boss.art.has_method(&"set_crimson"):
			room.boss.art.call(&"set_crimson", true)
		room.hero.global_position = Vector2(room.boss.global_position.x + float(sh[1]), 296.0)
		room.cam.reset()
		for i: int in 6:
			await get_tree().physics_frame
		if id == &"contrast":
			await _contrast(room)
			room.free()
			await get_tree().physics_frame
			continue
		if id == &"reel":
			await _reel(room, log_lines)
			room.free()
			await get_tree().physics_frame
			continue
		var dir: String = out_dir.path_join(String(id))
		DirAccess.make_dir_recursive_absolute(dir)
		var is_move: bool = not (id in [&"stand", &"walk"])
		if is_move:
			room.boss._begin_move(id)
		var n: int = 0
		while n < int(sh[2]) and (not is_move or room.boss.move_id == id):
			await get_tree().physics_frame
			await get_tree().process_frame  # after the boss's own tick
			room.hero.invulnerable = true
			room.boss.fx.queue_redraw()
			if not is_move:
				room.hero.global_position = Vector2(room.boss.global_position.x + float(sh[1]), 296.0)
			await RenderingServer.frame_post_draw
			_save(room, dir, n)
			log_lines.append(_row(id, n, room))
			n += 1
		print("R62H FILM %s frames=%d" % [String(id), n])
		room.free()
		await get_tree().physics_frame
	var f: FileAccess = FileAccess.open(out_dir.path_join("ticks.tsv"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(log_lines) + "\n")
		f.close()
	print("R62H FILM DONE")
	get_tree().quit(0)


## One row a tick: the clip, the tick, the pose and its tick, the drawing shown (sheet cell), the hurtbox (world rect relative to his feet), the lantern.
func _row(id: StringName, n: int, room: R59Arena) -> String:
	var art: Node = room.boss.art
	var br: Rect2 = room.boss.body_box.rect
	var lan: Vector2 = art.call(&"lantern_local") as Vector2
	return "%s\t%d\t%s\t%d\t%d\t%d,%d,%d,%d\t%.1f,%.1f" % [String(id), n, String(room.boss.pose_id), int(room.boss.pose_t),
		int(art.get(&"_cell")), int(br.position.x), int(br.position.y), int(br.size.x), int(br.size.y), lan.x, lan.y]


func _save(room: R59Arena, dir: String, n: int) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	var bs: Vector2 = room.boss.get_global_transform_with_canvas().origin
	var cx: int = clampi(int(bs.x) - CW / 2, 0, 640 - CW)
	var cy: int = clampi(int(bs.y) - CH + 16, 0, 360 - CH)
	img.get_region(Rect2i(cx, cy, CW, CH)).save_png(dir.path_join("t%03d.png" % n))


func _reel(room: R59Arena, log_lines: PackedStringArray) -> void:
	for pr: Array in REEL:
		var pose: StringName = pr[0] as StringName
		var span: int = int(pr[1])
		var dir: String = out_dir.path_join("reel_" + String(pose))
		DirAccess.make_dir_recursive_absolute(dir)
		for t: int in span:
			await get_tree().physics_frame
			await get_tree().process_frame
			room.hero.invulnerable = true
			room.boss.gap_f = 1000000
			room.hero.global_position = Vector2(room.boss.global_position.x - 150.0, 296.0)
			# B's spans: kneel (release_f) and parried (parried_f) are spanned; hurt, death and plea play their holds
			room.boss.art.set_pose(pose, t, span if pose in [&"kneel", &"parried"] else 0)
			await RenderingServer.frame_post_draw
			_save(room, dir, t)
			var art: Node = room.boss.art
			log_lines.append("reel_%s\t%d\t%s\t%d\t%d\t-\t-" % [String(pose), t, String(pose), t, int(art.get(&"_cell"))])
		print("R62H REEL %s %d" % [String(pose), span])


## --only=contrast: the boss standing at six places along the hall (the hero 150 px to his left), a full still and the same tick with his art hidden
## (the backdrop behind him), sRGB; tools/r62h/contrast62h.py measures art_checks' contrast_pair on each pair.
func _contrast(room: R59Arena) -> void:
	var dir: String = out_dir.path_join("contrast")
	DirAccess.make_dir_recursive_absolute(dir)
	var hx: Vector2 = room.boss.get(&"hall") as Vector2
	for k: int in 6:
		var x: float = lerpf(hx.x + 200.0, hx.y - 60.0, float(k) / 5.0)
		for i: int in 12:
			await get_tree().physics_frame
			room.boss.gap_f = 1000000
			room.boss.global_position.x = x
			room.hero.invulnerable = true
			room.hero.global_position = Vector2(x - 150.0, 296.0)
			if i == 2:
				room.cam.reset()
		get_tree().paused = true  # the camera and the hall's dust hold still between the two stills
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var a: Image = get_viewport().get_texture().get_image()
		ColliderDump.to_srgb8(a)
		a.save_png(dir.path_join("c%d_full.png" % k))
		var bs: Vector2 = room.boss.get_global_transform_with_canvas().origin
		var pf: FileAccess = FileAccess.open(dir.path_join("c%d_pos.txt" % k), FileAccess.WRITE)
		pf.store_string("%d %d" % [int(bs.x), int(bs.y)])
		pf.close()
		var spr: CanvasItem = room.boss.art.get(&"sprite") as CanvasItem
		spr.visible = false
		room.boss.fx.visible = false
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var b: Image = get_viewport().get_texture().get_image()
		ColliderDump.to_srgb8(b)
		b.save_png(dir.path_join("c%d_bg.png" % k))
		spr.visible = true
		room.boss.fx.visible = true
		get_tree().paused = false
	print("R62H CONTRAST 6")
