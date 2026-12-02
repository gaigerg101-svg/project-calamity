extends Node
## Run 16 lane C: stills of the arenas, one windowed run per shot set:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16/c_shots.tscn -- --shot=chamber --out=<abs dir>
## Shots: chamber (both fighters in frame at several distances and heights, blockout on and off), stages (s0..s3 and the middle of a change),
## t2 (the throw through the far wall, every 4th tick), fall (the wind lines at three fall speeds).
## Frames are <out>/<name>.png at 640x360. Nothing here ever writes GG's user:// files (godot_slot gives the run its own).

const FINALE: String = "res://rooms/finale/finale.tscn"

var shot: String = "chamber"
var out_dir: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r16/c/_frames")
	DirAccess.make_dir_recursive_absolute(out_dir)
	HeroHud.card_seen = true
	await get_tree().process_frame  # the root is still adding this node: rooms go on the root (/root/World) from the next frame on
	match shot:
		"chamber":
			await _chamber()
		"stages":
			await _stages()
		"t2":
			await _t2()
		"t1":
			await _t1()
		"cloister":
			await _cloister()
		"timeline":
			await _timeline()
		"join":
			await _join()
		"t4":
			await _t4()
		"disc":
			await _disc()
		"script":
			await _script()
		"light":
			await _light()
		"pitch":
			await _pitch()
		"strike":
			await _strike()
		"fall":
			await _fall()
	get_tree().quit(0)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _grab(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (see post_grade)
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir.path_join(name_ + ".png"))


func _load(checkpoint: int, blockout: bool, skip: bool = true) -> FinaleRoom:
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ROW, blockout)
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = skip
	GameState.door_arrival = &""
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(30)
	var hud: Node = room.hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	return room


func _close(room: Node) -> void:
	Beats.clear()
	room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)


func _put(room: FinaleRoom, hero_at: Vector2, her_at: Vector2, settle: int = 70) -> void:
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED  # it holds still for the picture
	room.desire.set(&"_fx", her_at.x)
	room.desire.set(&"_fy", her_at.y)
	room.desire.global_position = her_at
	room.desire.facing = -1 if hero_at.x < her_at.x else 1
	room.hero.global_position = hero_at
	room.hero.velocity = Vector2.ZERO
	room.hero.facing = 1 if hero_at.x < her_at.x else -1
	room.hero.set_physics_process(is_equal_approx(hero_at.y, FinaleRoom.FLOOR_Y))  # in the air he is held where he was put
	await _phys(settle)


func _chamber() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _load(1, true)
	await _put(room, Vector2(128.0, fy), Vector2(488.0, fy))
	await _grab("chamber_01_start")
	await _put(room, Vector2(520.0, fy), Vector2(640.0, fy))
	await _grab("chamber_02_gap120")
	await _put(room, Vector2(420.0, fy), Vector2(720.0, fy))
	await _grab("chamber_03_gap300")
	await _put(room, Vector2(330.0, fy), Vector2(810.0, fy))
	await _grab("chamber_04_gap480")
	room.cam.tell_hold(200)
	await _put(room, Vector2(330.0, fy), Vector2(820.0, fy))
	await _grab("chamber_05_gap490_tell")
	await _put(room, Vector2(1000.0, fy), Vector2(700.0, fy))
	await _grab("chamber_06_east_gap300")
	await _put(room, Vector2(600.0, fy - 150.0), Vector2(760.0, fy))
	await _grab("chamber_07_hero_150_up")
	await _put(room, Vector2(600.0, fy - 330.0), Vector2(760.0, fy))
	await _grab("chamber_08_hero_330_up")
	await _put(room, Vector2(500.0, fy), Vector2(700.0, fy - 60.0))
	await _grab("chamber_09_it_60_up")
	await _put(room, Vector2(200.0, fy), Vector2(1050.0, fy))
	await _grab("chamber_10_gap850_hero_wins")
	await _close(room)
	room = await _load(1, false)
	await _put(room, Vector2(420.0, fy), Vector2(720.0, fy))
	await _grab("chamber_11_plain_gap300")
	await _put(room, Vector2(1000.0, fy), Vector2(700.0, fy))
	await _grab("chamber_12_plain_east")
	await _close(room)


func _stages() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _load(1, true)
	await _put(room, Vector2(560.0, fy), Vector2(800.0, fy))
	await _grab("stage_s0")
	for s: int in [1, 2, 3]:
		Events.boss_stage_changed.emit(room.desire, &"chamber", s)
		await _phys(10)
		await _grab("stage_s%d_change_t10" % s)
		await _phys(14)
		await _grab("stage_s%d_change_t24" % s)
		await _phys(60)
		await _grab("stage_s%d" % s)
	await _close(room)
	room = await _load(1, false)  # the plain room: the stage shows as cracks and falling stone only
	await _put(room, Vector2(820.0, fy), Vector2(1000.0, fy))
	await _grab("stage_plain_s0")
	Events.boss_stage_changed.emit(room.desire, &"chamber", 2)
	await _phys(24)
	await _grab("stage_plain_s2_change_t24")
	await _phys(60)
	await _grab("stage_plain_s2")
	await _close(room)


func _t2() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _load(1, false)
	await _put(room, Vector2(300.0, fy), Vector2(520.0, fy), 40)
	room.desire.process_mode = Node.PROCESS_MODE_INHERIT
	room.hero.set_physics_process(true)
	room._on_last_gift_parried()
	var i: int = 0
	while room.stage == &"t1" and i < 400:
		var step: int = 1 if (i >= 28 and i < 46) else 4  # every tick round the break: the shake, the floor's mirror, the wall
		await _phys(step)
		i += step
		await _grab("t2_%03d" % i)
	await _phys(20)
	await _grab("t2_end")
	await _close(room)


## T1, the entrance, in the big hall: every 12th tick until the beat ends.
func _t1() -> void:
	var room: FinaleRoom = await _load(1, false, false)
	var i: int = 30
	await _grab("t1_%03d" % i)
	while i < 330:  # a fixed length: the entrance is about 5 s (Beats.current() reads empty between its steps' hand-overs)
		await _phys(12)
		i += 12
		await _grab("t1_%03d" % i)
	await _phys(30)
	await _grab("t1_end")
	await _close(room)


## Session 2. The Cloister (blockout on, the colour script on): the west end with the tower and the breach, the middle, the Edge; its four stages.
func _cloister() -> void:
	var dy: float = float(FinaleRoom.LEDGE_Y)
	var room: FinaleRoom = await _load(2, true)
	await _put_ledge(room, Vector2(1420.0, dy), Vector2(1700.0, dy - 70.0))
	await _grab("cloister_01_west_end")
	await _put_ledge(room, Vector2(2000.0, dy), Vector2(2300.0, dy - 70.0))
	await _grab("cloister_02_middle")
	await _put_ledge(room, Vector2(2700.0, dy), Vector2(2860.0, dy - 70.0))
	await _grab("cloister_03_the_edge")
	await _put_ledge(room, Vector2(2000.0, dy), Vector2(2300.0, dy - 70.0))
	for s: int in [1, 2, 3]:
		Events.boss_stage_changed.emit(room.desire, &"ledge", s)
		await _phys(3)
		await _grab("cloister_s%d_cue_t3" % s)
		await _phys(40)
		await _grab("cloister_s%d_blend_t43" % s)
		await _phys(70)
		await _grab("cloister_s%d" % s)
	await _close(room)
	room = await _load(2, false)  # the plain Cloister: the deck at y 400, no plates
	await _put_ledge(room, Vector2(1420.0, dy), Vector2(1700.0, dy - 70.0))
	await _grab("cloister_plain_west_end")
	await _put_ledge(room, Vector2(2700.0, dy), Vector2(2860.0, dy - 70.0))
	await _grab("cloister_plain_the_edge")
	await _close(room)


func _put_ledge(room: FinaleRoom, hero_at: Vector2, it_at: Vector2, settle: int = 80) -> void:
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.desire.set(&"_fx", it_at.x)
	room.desire.set(&"_fy", it_at.y)
	room.desire.global_position = it_at
	room.hero.global_position = hero_at
	room.hero.velocity = Vector2.ZERO
	await _phys(settle)


## The join: the Hall after the wall breaks, the hero on the Lip, the steps, the deck (blockout on and off).
func _join() -> void:
	for on: bool in [true, false]:
		var tag: String = "plates" if on else "plain"
		var room: FinaleRoom = await _load(1, on)
		room.desire.process_mode = Node.PROCESS_MODE_DISABLED
		room.desire.visible = false
		room._break_wall()
		room._throw_her_out()
		room._end_t1()
		var i: int = 0
		for x: float in [1040.0, 1190.0, 1270.0, 1320.0]:
			room.hero.global_position = Vector2(x, 290.0)
			room.hero.velocity = Vector2.ZERO
			await _phys(60)
			i += 1
			await _grab("join_%s_%d_x%d" % [tag, i, int(x)])
		await _close(room)


## The fall's depth timeline (blockout on, the colour script on): the top, three bands down, the turn (4 frames), after it, near the ground.
func _timeline() -> void:
	var room: FinaleRoom = await _load(3, true)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.hero.set_physics_process(false)
	room.hero.global_position = Vector2(2900.0, 1150.0)  # near the cliff, so its 96 px are in shot before the turn ...
	room.desire.set(&"_fx", 3040.0)  # ... with Desire close by: the view holds both, and stays on its left limit
	room.desire.set(&"_fy", 1230.0)
	room.desire.global_position = Vector2(3040.0, 1230.0)
	await _phys(60)
	await _grab("timeline_p00_top")
	for step: Array in [[0.85, "p15"], [0.7, "p30"], [0.58, "p42"]]:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * float(step[0])))
		await _phys(300)
		await _grab("timeline_%s" % String(step[1]))
	Events.boss_stage_changed.emit(room.desire, &"fall", 1)
	room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * 0.5))
	await _phys(2)
	room.timeline.turn(90)
	for t: int in [15, 30, 30, 30]:
		await _phys(t)
		await _grab("timeline_turn_u%03d" % int(room.timeline.turn_u * 100.0))
	room.hero.global_position = Vector2(3200.0, 1150.0)
	for step: Array in [[0.33, "p67", 2], [0.12, "p88", -1], [0.02, "p98", -1]]:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * float(step[0])))
		if int(step[2]) >= 0:
			Events.boss_stage_changed.emit(room.desire, &"fall", int(step[2]))
		await _phys(300)
		await _grab("timeline_%s" % String(step[1]))
	await _close(room)


## Session 3, the critic's round disc on Desire: the same still with one suspect switched off at a time (tools/r16/c_disc.py measures them).
func _disc() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _load(1, false)
	await _put(room, Vector2(300.0, fy), Vector2(520.0, fy), 60)
	await _grab("disc_0_base")
	var d: DesireFinale = room.desire
	d.halo_light.visible = false
	await _phys(3)
	await _grab("disc_1_no_halo_light")
	d.halo_light.visible = true
	var pg: PostGrade = get_tree().get_first_node_in_group(&"post_grade") as PostGrade
	if pg != null:
		pg.set_glow_for_test(false)
		await _phys(3)
		await _grab("disc_2_no_true_glow")
		pg.set_glow_for_test(true)
	d.visual.glow.visible = false
	await _phys(3)
	await _grab("disc_3_no_glow_layer")
	d.visual.glow.visible = true
	F2Tunables.set_value(&"r10e_glow_lights", false)
	await _phys(3)
	await _grab("disc_4_no_rig_glow_lights")
	F2Tunables.set_value(&"r10e_glow_lights", true)
	for n: Node in d.get_children():
		if n is CanvasItem and n != d.visual and n != d.halo_light:
			(n as CanvasItem).visible = false
	await _phys(3)
	await _grab("disc_5_only_body_and_halo_light")
	d.visible = false
	await _phys(3)
	await _grab("disc_6_no_desire")
	await _close(room)


## T4 (over the Edge) on the moved geometry: every 6th tick, only to see that it still runs.
func _t4() -> void:
	var room: FinaleRoom = await _load(2, false)
	await _phys(30)
	room.desire.health.hp = 0
	room.desire._check_end()
	await _phys(200)
	room._start_t2()
	var i: int = 0
	while i < 330:
		await _phys(6)
		i += 6
		await _grab("t4_%03d" % i)
	await _close(room)


## Session 3: the colour script in all 12 stages, blockout OFF (the plain game) and ON.
func _script() -> void:
	for on: bool in [false, true]:
		var tag: String = "plates" if on else "plain"
		var fy: float = FinaleRoom.FLOOR_Y
		var room: FinaleRoom = await _load(1, on)
		await _put(room, Vector2(430.0, fy), Vector2(650.0, fy), 60)
		await _grab("script_%s_hall_s0" % tag)
		for s: int in [1, 2]:
			Events.boss_stage_changed.emit(room.desire, &"chamber", s)
			await _phys(2)
			await _grab("script_%s_hall_s%d_cue" % [tag, s])
			await _phys(110)
			await _grab("script_%s_hall_s%d" % [tag, s])
		room._break_wall()
		await _put(room, Vector2(900.0, fy), Vector2(1060.0, fy), 130)
		await _grab("script_%s_hall_s3" % tag)
		await _close(room)
		var dy: float = float(FinaleRoom.LEDGE_Y)
		room = await _load(2, on)
		await _put_ledge(room, Vector2(2000.0, dy), Vector2(2260.0, dy - 70.0))
		await _grab("script_%s_cloister_s0" % tag)
		for s: int in [1, 2, 3]:
			Events.boss_stage_changed.emit(room.desire, &"ledge", s)
			await _phys(2)
			await _grab("script_%s_cloister_s%d_cue" % [tag, s])
			await _phys(110)
			await _grab("script_%s_cloister_s%d" % [tag, s])
		await _close(room)
		room = await _load(3, on)
		room.desire.process_mode = Node.PROCESS_MODE_DISABLED
		room.hero.set_physics_process(false)
		room.hero.global_position = Vector2(3000.0, 1160.0)
		room.desire.set(&"_fx", 3220.0)
		room.desire.set(&"_fy", 1230.0)
		room.desire.global_position = Vector2(3220.0, 1230.0)
		await _phys(60)
		await _grab("script_%s_fall_s0" % tag)
		for step: Array in [[1, 0.6], [2, 0.3], [3, 0.05]]:
			room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * float(step[1])))
			Events.boss_stage_changed.emit(room.desire, &"fall", int(step[0]))
			await _phys(2)
			await _grab("script_%s_fall_s%d_cue" % [tag, int(step[0])])
			await _phys(150)
			await _grab("script_%s_fall_s%d" % [tag, int(step[0])])
		await _close(room)


## Session 3: light in the plain Hall: the shaft, Desire with no round light on it, the tell's frame with him far above, the mirror on the Lip.
func _light() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _load(1, false)
	await _put(room, Vector2(250.0, fy), Vector2(520.0, fy), 60)
	await _grab("light_hall_shaft_and_desire")
	await _grab("disc_0_base")  # tools/r16/c_disc.py reads it
	room.cam.tell_hold(400)
	await _put(room, Vector2(600.0, fy - 330.0), Vector2(760.0, fy), 120)
	await _grab("light_tell_hero_330_up")
	room.cam.tell_f = 0
	await _put(room, Vector2(600.0, fy - 330.0), Vector2(760.0, fy), 120)
	await _grab("light_no_tell_hero_330_up")
	room.desire.visible = false
	room._break_wall()
	room._throw_her_out()
	room._end_t1()
	room.hero.set_physics_process(true)
	room.hero.global_position = Vector2(1200.0, fy)
	room.hero.velocity = Vector2.ZERO
	await _phys(90)
	await _grab("light_lip_mirror")
	await _close(room)


## Session 4. The storm's lightning in the Cloister, at its first stage (the god still hidden): the tick before a stroke and the first tick of
## it, with the plates and in the plain game. The far layer alone is lit, and with plates the dead god stands on the horizon for the stroke.
func _strike() -> void:
	var dy: float = float(FinaleRoom.LEDGE_Y)
	for on: bool in [true, false]:
		var tag: String = "plates" if on else "plain"
		var room: FinaleRoom = await _load(2, on)
		await _put_ledge(room, Vector2(2300.0, dy), Vector2(2560.0, dy - 70.0))
		await _grab("strike_%s_0_before" % tag)
		var fl: FinaleLight = room.get_node(^"FinaleLight") as FinaleLight
		fl._flash_f = 5
		fl._strike()
		room.arena_ledge.strike(40)  # held for the still: in play a stroke is FinaleLight.STRIKE_F ticks, and this window runs several ticks a frame
		await _phys(1)
		await _grab("strike_%s_1_stroke" % tag)
		await _phys(8)
		await _grab("strike_%s_2_after" % tag)
		await _close(room)


## Session 4. The pitch room: him standing in a ceiling shaft's light (lane D's eye still showed a white bloom over his face there), then
## standing clear of it, for the room's veins and shafts.
func _pitch() -> void:
	var room: Node = (load("res://rooms/light/pitch_room.tscn") as PackedScene).instantiate()
	room.name = "World"
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	await _phys(30)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	var shafts: Array[Node] = get_tree().get_nodes_in_group(&"sky_shafts")
	if not shafts.is_empty():
		var s: SkyShaft = shafts[0] as SkyShaft
		hero.global_position = Vector2(s.global_position.x + float(s.lean), hero.global_position.y)
	hero.velocity = Vector2.ZERO
	await _phys(70)
	var at: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	print("[c_shots] pitch: hero on screen at %s" % at)
	await _grab("pitch_under_the_lamp")
	hero.global_position.x += 110.0
	await _phys(70)
	await _grab("pitch_beside_the_lamp")
	room.get_parent().remove_child(room)
	room.queue_free()
	await _phys(6)


func _fall() -> void:
	var room: FinaleRoom = await _load(3, false)
	await _phys(60)
	for share: float in [1.0, 0.6, 0.3]:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * share))
		await _phys(90)
		await _grab("fall_hp%02d_a" % int(share * 100.0))
		await _phys(3)
		await _grab("fall_hp%02d_b" % int(share * 100.0))
	await _close(room)
