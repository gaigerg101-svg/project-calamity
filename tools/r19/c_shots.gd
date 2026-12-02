extends Node
## Run 19 lane C: stills for the lane's own looking (640x360, one windowed run per set, <= 5 min, in the background):
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r19/c_shots.tscn -- --shot=<hall|cloister|fall|title|opening|all> --out=<abs dir>
##   hall      GG's 02_hall_tall_form spot: the hero on the floor, the tall form beside him over the floor, two camera places
##   cloister  GG's 04 spot (the deck, the towers, the dead god), two places
##   fall      GG's 06 spot (the Fall at about 576 m: dawn), three depths
## DAMAGE x10 (GG, Run 19) is set for every run. Never writes GG's user:// (godot_slot gives the run its own).

const FINALE: String = "res://rooms/finale/finale.tscn"

var shot: String = "hall"
var out_dir: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r19/c/_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	await get_tree().process_frame
	var shots: Array[String] = [shot]
	if shot == "all":
		shots = ["hall", "cloister", "fall", "title", "opening"]
	for s: String in shots:
		match s:
			"hall":
				await _hall()
			"cloister":
				await _cloister()
			"fall":
				await _fall()
			"god":
				await _god()
			"lip":
				await _lip()
			"storm":
				await _storm()
			"breach":
				await _breach()
			"rim":
				await _rim()
			"gaps":
				await _gaps()
			"opening":
				await _scene("res://rooms/finale/opening.tscn", "opening", [30, 200, 400, 700, 1000, 1300])
			"title":
				await _scene("res://rooms/showcase/title.tscn", "title", [60, 200, 400])
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _grab(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join(name_ + ".png"))


func _load(cp: int) -> FinaleRoom:
	ArenaStack.register_f2()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	GameState.door_arrival = &""
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(30)
	return room


func _close(room: Node) -> void:
	Beats.clear()
	room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)


func _hall() -> void:
	var room: FinaleRoom = await _load(1)
	F2Tunables.set_value(&"desire_ai", false)
	var spots: Array = [[Vector2(450.0, FinaleRoom.FLOOR_Y), Vector2(590.0, FinaleRoom.FLOOR_Y - 80.0)],
		[Vector2(760.0, FinaleRoom.FLOOR_Y), Vector2(900.0, FinaleRoom.FLOOR_Y - 120.0)],
		[Vector2(240.0, FinaleRoom.FLOOR_Y), Vector2(380.0, FinaleRoom.FLOOR_Y - 60.0)]]
	for i: int in spots.size():
		room.hero.global_position = spots[i][0]
		room.hero.facing = 1
		room.desire.global_position = spots[i][1]
		if "_fx" in room.desire:
			room.desire.set(&"_fx", (spots[i][1] as Vector2).x)
			room.desire.set(&"_fy", (spots[i][1] as Vector2).y)
		await _phys(50)
		await _grab("hall_%d" % i)
	await _close(room)


func _cloister() -> void:
	var room: FinaleRoom = await _load(2)
	F2Tunables.set_value(&"desire_ai", false)
	var xs: Array[float] = [1700.0, 2200.0, 2600.0]
	for i: int in xs.size():
		room.hero.global_position = Vector2(xs[i], float(FinaleRoom.LEDGE_Y))
		room.desire.global_position = Vector2(xs[i] + 150.0, float(FinaleRoom.LEDGE_Y) - 90.0)
		if "_fx" in room.desire:
			room.desire.set(&"_fx", xs[i] + 150.0)
			room.desire.set(&"_fy", float(FinaleRoom.LEDGE_Y) - 90.0)
		await _phys(50)
		await _grab("cloister_%d" % i)
	await _close(room)


func _fall() -> void:
	var room: FinaleRoom = await _load(3)
	F2Tunables.set_value(&"desire_ai", false)
	for k: int in 4:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * (1.0 - 0.3 * float(k))))
		Events.boss_stage_changed.emit(room.desire, &"fall", mini(k, 3))
		await _phys(200)
		await _grab("fall_%d_%dm" % [k, room.depth_m])
	room.arena_fall.strike(8)
	await _phys(2)
	await _grab("fall_lightning")
	await _close(room)


func _scene(path: String, name_: String, at: Array) -> void:
	var r: Node = (load(path) as PackedScene).instantiate()
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var t: int = 0
	for f: Variant in at:
		await _phys(int(f) - t)
		t = int(f)
		await _grab("%s_%03d" % [name_, t])
	r.get_parent().remove_child(r)
	r.queue_free()
	await _phys(4)


## The dead god where GG saw it: the Cloister at its 66% and 33% stages (04) and the Fall at each stage (06, the dawn).
func _god() -> void:
	var room: FinaleRoom = await _load(2)
	F2Tunables.set_value(&"desire_ai", false)
	room.desire.visible = false
	for st: int in [1, 2]:
		Events.boss_stage_changed.emit(room.desire, &"ledge", st)
		for x: int in [1700, 2300, 2800]:
			room.hero.global_position = Vector2(float(x), float(FinaleRoom.LEDGE_Y))
			room.cam.reset()
			await _phys(60)
			await _grab("god_cloister_s%d_x%d" % [st, x])
	await _close(room)
	room = await _load(3)
	for st: int in [1, 2, 3]:
		Events.boss_stage_changed.emit(room.desire, &"fall", st)
		await _phys(90)
		await _grab("god_fall_s%d" % st)
	await _close(room)


## Lightning in the storms (the lead, B3 item 3): the Cloister before 66% and the Fall's first stage, before a stroke and 1 / 3 / 6 ticks in.
func _storm() -> void:
	var room: FinaleRoom = await _load(2)
	F2Tunables.set_value(&"desire_ai", false)
	room.desire.visible = false
	for x: int in [2300, 2800]:
		room.hero.global_position = Vector2(float(x), float(FinaleRoom.LEDGE_Y))
		room.cam.reset()
		await _phys(40)
		await _grab("storm_clo_x%d_0before" % x)
		room.arena_ledge.strike(6)
		for k: int in [1, 3, 6]:
			await _phys(k - (0 if k == 1 else (1 if k == 3 else 3)))
			await _grab("storm_clo_x%d_%dtick" % [x, k])
	await _close(room)
	room = await _load(3)
	F2Tunables.set_value(&"desire_ai", false)
	await _phys(120)
	await _grab("storm_fall_0before")
	room.arena_fall.strike(6)
	for k: int in [1, 3, 6]:
		await _phys(1 if k == 1 else (2 if k == 3 else 3))
		await _grab("storm_fall_%dtick" % k)
	await _close(room)


## The join through the hole (the B3 joins pass): him in the breach looking east, with the Hall's floor pieces switched off one by one.
func _breach() -> void:
	var room: FinaleRoom = await _load(1)
	F2Tunables.set_value(&"desire_ai", false)
	if room.desire != null:
		room.desire.visible = false
	room.cam.limit_left = -100000
	room.cam.limit_right = 100000
	room.hero.global_position = Vector2(1250.0, FinaleRoom.FLOOR_Y)
	room.cam.reset()
	await _phys(30)
	await _grab("breach_0")
	var wets: Array[Node] = room.find_children("*", "WetFloor", true, false)
	for w: Node in wets:
		w.set(&"visible", false)
	await _phys(3)
	await _grab("breach_1_nowet")
	for w: Node in wets:
		w.set(&"visible", true)
	print("C_SHOTS wet floors: ", wets.size())
	await _close(room)


## The hero's rim (the B2 critic: a lavender rim on his whole body): the same spot with the rig's rim off, the normals off, both.
func _rim() -> void:
	var room: FinaleRoom = await _load(1)
	F2Tunables.set_value(&"desire_ai", false)
	room.hero.global_position = Vector2(450.0, FinaleRoom.FLOOR_Y)
	room.cam.reset()
	var fl: Node = room.get_node_or_null(^"FinaleLight")
	var rig: LightRig = fl.get(&"rig") as LightRig if fl != null else null
	await _phys(30)
	await _grab("rim_0_default")
	var hm: Variant = room.hero.get(&"material")
	print("C_SHOTS hero material same as rig: ", hm == rig.hero_mat if rig != null else "no rig", " rim_strength ", rig.hero_mat.get_shader_parameter(&"rim_strength") if rig != null else -1, " rig.hero_rim ", rig.hero_rim if rig != null else Color())
	if rig != null:
		rig.hero_rim_strength = 0.0
		rig.hero_mat.set_shader_parameter(&"rim_strength", 0.0)
		await _phys(4)
		await _grab("rim_1_norim")
		rig.hero_mat.set_shader_parameter(&"normals_on", false)
		await _phys(4)
		await _grab("rim_2_norim_nonormals")
		rig.hero_rim_strength = 0.7
		rig.hero_mat.set_shader_parameter(&"rim_strength", 0.7)
		await _phys(4)
		await _grab("rim_3_nonormals")
		print("C_SHOTS rim: outline ", rig.hero_mat.get_shader_parameter(&"outline_strength"), " rim_px ", rig.hero_mat.get_shader_parameter(&"rim_px"), " rim_color ", rig.hero_mat.get_shader_parameter(&"rim_color"))
	await _close(room)


## Under the crumbled stretches: every non-rope section dropped (each leaves its RopeBridge), the camera along the deck.
func _gaps() -> void:
	var room: FinaleRoom = await _load(2)
	F2Tunables.set_value(&"desire_ai", false)
	room.desire.visible = false
	for i: int in [0, 1, 2]:
		room.sections[i].crack(2)
	await _phys(60)
	for x: int in [1450, 1700, 1950]:
		room.hero.global_position = Vector2(float(x), float(FinaleRoom.LEDGE_Y) - 60.0)
		room.cam.reset()
		await _phys(30)
		await _grab("gaps_x%d" % x)
	await _close(room)


## The Lip, the rubble steps and the deck's first sections (GG's 04 notes: the Lip, the grey stairs, the walkway step seam).
func _lip() -> void:
	var room: FinaleRoom = await _load(2)
	F2Tunables.set_value(&"desire_ai", false)
	room.desire.visible = false
	for x: int in [1200, 1320, 1600, 1830]:
		room.hero.global_position = Vector2(float(x), float(FinaleRoom.LEDGE_Y) if x > 1344 else FinaleRoom.FLOOR_Y)
		room.cam.reset()
		await _phys(40)
		await _grab("lip_x%d" % x)
	await _close(room)
