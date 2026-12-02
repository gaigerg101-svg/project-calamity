extends Node
## Run 45 lane B: 1x stills (native 640x360, lights ON, the real arena) of a boss's death, one every `--step` ticks from the killing blow.
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --fixed-fps 60 --audio-driver Dummy res://tools/r45b/boss_look.tscn -- --boss=serpent|sapheart|rimefang --out=<abs dir> [--step=4] [--ticks=190] [--hero=x] [--f2.<row>=true|false]
## The hero is invulnerable and stands off to one side; the boss is put into its plea, then killed (the same call the hit makes), and the picture is saved every `step` physics ticks
## (the freeze and the slow-mo included: the files are numbered by tick since the blow). tools/r45b/sheet.py makes the 3x contact sheet.

var boss_kind: String = "rimefang"
var out: String = ""
var step: int = 4
var ticks: int = 190
var hero_x: float = -1.0
var spare: bool = false  ## --spare=1: the plea, then the spare exit instead of the kill
var bends: bool = false  ## --bends=1: the serpent's tube alone on a transparent viewport along paths of known bend radius (tools/r45b/tube_bend_check.py measures them)
var moves: Array[StringName] = []  ## --moves=a,b: run these moves in a real fight instead of the death (stills every `step` ticks)
var pins: Dictionary = {}
var room: Node2D = null
var boss: Node2D = null
var hero: Hero = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--boss="):
			boss_kind = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--step="):
			step = int(a.substr(7))
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--moves="):
			for m: String in a.substr(8).split(",", false):
				moves.append(StringName(m))
		elif a.begins_with("--bends="):
			bends = a.substr(8) == "1"
		elif a.begins_with("--spare="):
			spare = a.substr(8) == "1"
		elif a.begins_with("--hero="):
			hero_x = float(a.substr(7))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] == "true"
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame
	if bends:
		await _bends()
		get_tree().quit()
		return
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	F2Tunables.set_value(&"hero_body_new", true)
	Sapheart.register_f2()
	RotSerpent.register_r36()
	Rimefang.register_f2()
	for k0: StringName in pins.keys():
		F2Tunables.set_value(k0, bool(pins[k0]))
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	R35Move.approach_seen = true
	Rimefang.result_memory = &""
	var path: String = "res://rooms/snow/boss/rimefang_arena.tscn" if boss_kind == "rimefang" else "res://rooms/boss/forest_boss.tscn"
	if boss_kind == "sapheart":
		F2Tunables.set_value(RotSerpent.R36_ROW, false)
	room = (load(path) as PackedScene).instantiate() as Node2D
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	boss = room.get(&"boss") as Node2D
	hero = room.get(&"hero") as Hero
	room.set(&"approach_f", -1)
	hero.input.set_lock(&"sapheart_approach", false)
	hero.invulnerable = true
	if not moves.is_empty():
		boss.set(&"intro_f", 1)
		boss.set(&"gap_f", 6)
		await _phys(20)
		hero.global_position = Vector2(hero_x if hero_x >= 0.0 else 540.0, hero.global_position.y)
		hero.velocity = Vector2.ZERO
		var cm0: Variant = room.get(&"cam")
		if cm0 != null:
			(cm0 as PixelCamera).reset()
		for m: StringName in moves:
			(boss.get(&"forced_queue") as Array).append(m)
		await _phys(10)
		for i0: int in ticks:
			await get_tree().physics_frame
			hero.global_position.x = hero_x if hero_x >= 0.0 else 540.0
			if i0 % step == 0:
				await _shot("m%03d" % i0)
				print("R45B MOVE t%d state=%s pose=%s atk=%s" % [i0, str(boss.get(&"state")), str(boss.get(&"pose")), str(boss.get(&"attack_id"))])
		get_tree().quit()
		return
	boss.set(&"intro_f", 99999)
	boss.set(&"gap_f", 99999)
	await _phys(30)
	if hero_x >= 0.0:
		hero.global_position.x = hero_x
	boss.call(&"_begin_plea")
	await _phys(20)
	var sp: Vector2 = boss.call(&"plea_spot")
	hero.global_position.x = sp.x + 170.0 if (hero_x < 0.0 and sp.x < 480.0) else (sp.x - 170.0 if hero_x < 0.0 else hero_x)
	hero.velocity = Vector2.ZERO
	var cm: Variant = room.get(&"cam")
	if cm != null:
		(cm as PixelCamera).reset()
	await _phys(220)  # the boss walks (or swims under the floor) to where it lies: the still beat, then up to 7 px a tick
	await _shot("plea")
	if boss.get(&"hdir") != null:
		print("R45B HEAD plea head=%s hdir=%s laid=%s" % [str(boss.get(&"head")), str(boss.get(&"hdir")), str(boss.get(&"_laid"))])
	var n: int = 0
	boss.call(&"_begin_spare" if spare else &"_begin_kill")
	for i: int in ticks:
		await get_tree().physics_frame
		if i % step == 0:
			await _shot("t%03d" % i)
			n += 1
			if boss.get(&"hdir") != null:
				print("R45B HEAD t%d head=%s hdir=%s state=%s" % [i, str(boss.get(&"head")), str(boss.get(&"hdir")), str(boss.get(&"state"))])
	print("R45B LOOK ", boss_kind, " ", n, " -> ", out)
	get_tree().quit()


## The bends: (samples, curvature) legs walked at 8 px a sample from (40, 250) heading east; the curvature is 1 / radius, + turns up. One PNG (alpha = the body) and one JSON (the path) each.
const BEND_SPECS: Dictionary = {
	"r040": [[10, 0.0], [16, 0.025], [10, 0.0]],
	"r060": [[8, 0.0], [20, 0.0166667], [8, 0.0]],
	"r090": [[8, 0.0], [20, 0.0111111], [8, 0.0]],
	"r140": [[8, 0.0], [18, 0.0071429], [8, 0.0]],
	"s070": [[6, 0.0], [14, 0.0142857], [14, -0.0142857], [6, 0.0]],
	"s045": [[4, 0.0], [10, 0.0222222], [10, -0.0222222], [4, 0.0]],
}


func _bends() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	await get_tree().process_frame
	for name: String in BEND_SPECS.keys():
		var p: Vector2 = Vector2(40.0, 250.0)
		var ang: float = 0.0
		var pts: PackedVector2Array = PackedVector2Array([p])
		for leg: Array in BEND_SPECS[name] as Array:
			for _i: int in int(leg[0]):
				ang -= float(leg[1]) * 8.0
				p += Vector2.from_angle(ang) * 8.0
				pts.append(p)
		var tube: SerpentTube = SerpentTube.standalone(float(pts.size() - 1) * SerpentTube.STEP)
		vp.add_child(tube)
		tube.apply_path(pts, 100000.0)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = vp.get_texture().get_image()
		img.save_png(out.path_join("bend_%s.png" % name))
		var rows: Array = []
		for q: Vector2 in pts:
			rows.append([q.x, q.y])
		var f: FileAccess = FileAccess.open(out.path_join("bend_%s.json" % name), FileAccess.WRITE)
		f.store_string(JSON.stringify({"pts": rows, "step": SerpentTube.STEP, "length": tube.length, "radii": _radii(tube, pts.size())}))
		f.close()
		tube.queue_free()
		await get_tree().process_frame
	print("R45B BENDS ", BEND_SPECS.size(), " -> ", out)


func _radii(tube: SerpentTube, n: int) -> Array:
	var rs: Array = []
	for i: int in n:
		rs.append(tube.radius_at(float(i) * SerpentTube.STEP))
	return rs


func _phys(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	img.save_png(out.path_join("%s.png" % tag))
