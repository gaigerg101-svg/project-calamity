extends Node
## Run 17 lane C: stills of the finale's spaces at game scale (640x360), one windowed run per shot set:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r17c/c_shots.tscn -- --shot=hall --out=<abs dir>
## Shots: hall (the Hall at s0 with both fighters at several places and heights), stages (s0..s3), cloister, plain (F2 ARENA ART off).
## Nothing here ever writes GG's user:// files (godot_slot gives the run its own).

const FINALE: String = "res://rooms/finale/finale.tscn"

var shot: String = "hall"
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
		elif a.begins_with("--art="):
			ArenaStack.art_dir = a.substr(6)  # a bake-off folder: <dir>/<phase>/s<N>/<layer>.png
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r17/c/_frames")
	DirAccess.make_dir_recursive_absolute(out_dir)
	HeroHud.card_seen = true
	await get_tree().process_frame
	match shot:
		"hall":
			await _hall(true)
		"plain":
			await _hall(false)
		"stages":
			await _stages()
		"cloister":
			await _cloister()
		"c1":
			await _c1()
		"wall":
			await _wall()
		"ending":
			await _ending()
		"tower":
			await _tower()
		"block":
			await _block()
		"perf":
			await _perf()
		"c3":
			await _c3()
		"c4":
			await _c4()
		"intro":
			await _intro()
		"turn":
			await _turn()
		"perf2":
			await _perf2()
		"perf3":
			await _perf3()
		"fps":
			await _fps()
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


func _load(checkpoint: int, art: bool, skip: bool = true, settle: int = 30) -> FinaleRoom:
	ArenaStack.register_f2()
	F2Tunables.set_value(ArenaStack.ART_ROW, art)
	FinaleRoom.start_checkpoint = checkpoint
	FinaleRoom.skip_beats = skip
	GameState.door_arrival = &""
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	room.name = "World"
	get_tree().root.add_child(room)
	if skip:
		get_tree().current_scene = room  # (with a beat playing this would count as a room change and land the beat: Beats._began_cs)
	await _phys(settle)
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
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.desire.set(&"_fx", her_at.x)
	room.desire.set(&"_fy", her_at.y)
	room.desire.global_position = her_at
	room.desire.facing = -1 if hero_at.x < her_at.x else 1
	room.hero.global_position = hero_at
	room.hero.velocity = Vector2.ZERO
	room.hero.facing = 1 if hero_at.x < her_at.x else -1
	room.hero.set_physics_process(is_equal_approx(hero_at.y, FinaleRoom.FLOOR_Y))
	await _phys(settle)


func _hall(art: bool) -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var pre: String = "hall" if art else "plain"
	var room: FinaleRoom = await _load(1, art)
	await _put(room, Vector2(128.0, fy), Vector2(488.0, fy))
	await _grab(pre + "_01_start")
	await _put(room, Vector2(420.0, fy), Vector2(720.0, fy))
	await _grab(pre + "_02_mid")
	await _put(room, Vector2(860.0, fy), Vector2(1040.0, fy))
	await _grab(pre + "_03_east")
	await _put(room, Vector2(120.0, HallSet.T1.z), Vector2(520.0, fy))
	await _grab(pre + "_04_tier1")
	await _put(room, Vector2(80.0, HallSet.T2.z), Vector2(420.0, fy - 60.0))
	await _grab(pre + "_05_tier2")
	await _put(room, Vector2(640.0, HallSet.CHANDELIER_TOP + HallSet.HOOK_DY + 30.0), Vector2(760.0, fy))
	await _grab(pre + "_06_chandelier")
	await _put(room, Vector2(1060.0, HallSet.TR.z), Vector2(800.0, fy))
	await _grab(pre + "_07_east_balcony")
	for i: int in 5:
		await _put(room, Vector2(260.0 + 140.0 * float(i), fy), Vector2(560.0 + 140.0 * float(i), fy), 40)
		await _grab(pre + "_08_scan%d" % i)
	await _close(room)


func _stages() -> void:
	var fy: float = FinaleRoom.FLOOR_Y
	var room: FinaleRoom = await _load(1, true)
	await _put(room, Vector2(560.0, fy), Vector2(820.0, fy))
	await _grab("stage_s0")
	for s: int in [1, 2]:
		Events.boss_stage_changed.emit(room.desire, &"chamber", s)
		await _phys(24)
		await _grab("stage_s%d_change_t24" % s)
		await _phys(90)
		await _grab("stage_s%d" % s)
	await _put(room, Vector2(300.0, fy), Vector2(560.0, fy))
	await _grab("stage_s2_west")
	Events.boss_stage_changed.emit(room.desire, &"chamber", 3)
	await _phys(120)
	await _put(room, Vector2(560.0, fy), Vector2(820.0, fy))
	await _grab("stage_s3")
	await _close(room)


func _cloister() -> void:
	var dy: float = float(FinaleRoom.LEDGE_Y)
	var room: FinaleRoom = await _load(2, true)
	await _put(room, Vector2(1400.0, dy), Vector2(1640.0, dy))
	await _grab("cloister_01_west")
	await _put(room, Vector2(2000.0, dy), Vector2(2240.0, dy))
	await _grab("cloister_02_mid")
	await _put(room, Vector2(2600.0, dy), Vector2(2840.0, dy))
	await _grab("cloister_03_edge")
	await _put(room, Vector2(2000.0, dy), Vector2(2240.0, dy - 80.0))
	for st: int in [1, 2, 3]:
		Events.boss_stage_changed.emit(room.desire, &"ledge", st)
		await _phys(110)
		await _grab("cloister_s%d" % st)
	await _close(room)


## C1, the entrance through the painted nave: a still every 12 ticks.
func _c1() -> void:
	F2Tunables.set_value(Beats.FULL_ROW, true)  # the first-time entrance, not the short one a seen scene plays
	Beats.finished.connect(func(id: StringName, sk: bool) -> void: print("R17C finished ", id, " skipped=", sk, " jump=", Input.is_action_pressed(&"jump"), " pause=", Input.is_action_pressed(&"pause")))
	var room: FinaleRoom = await _load(1, true, false, 2)
	print("R17C beats log: ", Beats.log.slice(maxi(0, Beats.log.size() - 4)), " current=", Beats.current(), " hero x=", room.hero.global_position.x, " it x=", room.desire.global_position.x)
	var i: int = 30
	await _grab("c1_%03d" % i)
	while i < 420:
		await _phys(5)
		i += 5
		await _grab("c1_%03d" % i)
	await _close(room)


## C2's start in the Hall: the Last Snatch parried, the throw, the wall bursting (the east balcony goes with it): a still every 8 ticks.
func _wall() -> void:
	var room: FinaleRoom = await _load(1, true)
	await _put(room, Vector2(820.0, FinaleRoom.FLOOR_Y), Vector2(940.0, FinaleRoom.FLOOR_Y), 20)
	room.desire.process_mode = Node.PROCESS_MODE_INHERIT
	room.call(&"_on_last_gift_parried")
	var i: int = 0
	var draws: Array[int] = []
	while i < 300:
		await _phys(5)
		i += 5
		draws.append(int(room.desire.visual.get(&"_t")))
		await _grab("wall_%03d" % i)
	print("R17C c2 anim ticks every 5: ", draws, " scene ticks: ", FinaleScenes.of(room).visual_ticks)
	await _close(room)


## C4's end: the choice (kill), the blow, the landing on the Bottom (mock-up 06): a still every 12 ticks for 6 s.
func _ending() -> void:
	var room: FinaleRoom = await _load(3, true, false)
	room.desire.health.hp = 1
	room.desire.begin_spent()
	await _phys(30)
	room.call(&"_choose", &"killed")
	var i: int = 0
	while i < 720:
		await _phys(12)
		i += 12
		await _grab("ending_%03d" % i)
	await _close(room)


## The tower's outer face over the Lip, from the Lip and from the deck.
func _tower() -> void:
	var room: FinaleRoom = await _load(2, true)
	await _put(room, Vector2(1200.0, FinaleRoom.FLOOR_Y), Vector2(1480.0, 330.0))
	await _grab("tower_lip")
	await _put(room, Vector2(1380.0, float(FinaleRoom.LEDGE_Y)), Vector2(1600.0, 330.0))
	await _grab("tower_deck")
	var bv: Node = room.get_node_or_null(^"BreachView")
	print("R17C breach outside=", bv.get(&"outside") if bv != null else "none", " face_vis=", (bv.get_node(^"Face") as CanvasItem).visible if bv != null else false)
	await _close(room)


## The fall's falling blocks (chipped ashlar chunks), next to a foothold, at game scale.
func _block() -> void:
	var room: FinaleRoom = await _load(3, true)
	await _phys(30)
	room.field.paused = true
	var c: Vector2 = room.cam.get_screen_center_position()
	for k: int in 3:
		var b: FallDebris = FallDebris.make(&"block", c + Vector2(-200.0 + 160.0 * float(k), -40.0 + 30.0 * float(k)))
		room.field.add_child(b)
	await _phys(4)
	await _grab("block")
	await _close(room)


## Frame cost in each space with the art on: the mean and worst of Performance's process + physics time over 180 frames (60 fps = 16.7 ms).
func _perf() -> void:
	for row: Array in [[1, false], [1, true], [2, true], [3, true]]:
		var cp: int = int(row[0])
		var room: FinaleRoom = await _load(cp, bool(row[1]))
		if cp == 1:
			Events.boss_stage_changed.emit(room.desire, &"chamber", 2)
		await _phys(60)
		var worst: float = 0.0
		var total: float = 0.0
		for i: int in 180:
			await get_tree().process_frame
			var ms: float = (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
			total += ms
			worst = maxf(worst, ms)
		print("R17C perf art=" + str(row[1]) + " cp%d mean %.2f ms worst %.2f ms fps %.0f" % [cp, total / 180.0, worst, Performance.get_monitor(Performance.TIME_FPS)])
		await _close(room)


func _measure(tag: String, n: int = 120) -> void:
	await _phys(30)
	var total: float = 0.0
	var phys: float = 0.0
	for i: int in n:
		await get_tree().process_frame
		total += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("R17C %-28s process %.2f ms  physics %.2f ms  nodes %d  draw %d" % [tag, total / float(n), phys / float(n), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])


## Which system costs the frame: the Hall at s2, then each part switched off in turn.
func _perf2() -> void:
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	lab.name = "World"
	get_tree().root.add_child(lab)
	await _measure("movement lab")
	get_tree().root.remove_child(lab)
	lab.queue_free()
	await _phys(4)
	var room: FinaleRoom = await _load(1, true)
	Events.boss_stage_changed.emit(room.desire, &"chamber", 2)
	await _phys(90)
	await _measure("hall s2 all")
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	await _measure("- desire")
	for n: String in ["HallSet", "FallTimeline", "ColourScript", "Arena_chamber", "Arena_ledge", "Arena_fall", "Debris", "FallFrame", "RainHost", "Dressing", "BreachView"]:
		var node: Node = room.get_node_or_null(NodePath(n))
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if node is CanvasItem:
				(node as CanvasItem).visible = false
			await _measure("- " + n)
	for c: Node in room.get_children():
		if c is CanvasLayer and c.name != "UI":
			for cc: Node in c.get_children():
				cc.process_mode = Node.PROCESS_MODE_DISABLED
			await _measure("- layer " + String(c.name))
	var ui: Node = room.get_node_or_null(^"UI")
	if ui != null:
		ui.process_mode = Node.PROCESS_MODE_DISABLED
		await _measure("- UI")
	for c: Node in room.get_children():
		if c != room.hero and c != room.cam and c.process_mode != Node.PROCESS_MODE_DISABLED:
			c.process_mode = Node.PROCESS_MODE_DISABLED
	await _measure("- everything but hero+cam")
	room.hero.process_mode = Node.PROCESS_MODE_DISABLED
	await _measure("- hero")
	await _close(room)


## Desire's own cost: its children one by one, then its own physics.
func _perf3() -> void:
	for cp: int in [1, 2, 3]:
		var room: FinaleRoom = await _load(cp, true)
		await _phys(60)
		await _measure("cp%d all" % cp)
		room.desire.set_physics_process(false)
		await _measure("cp%d - desire._physics_process" % cp)
		room.desire.set_physics_process(true)
		for c: Node in room.desire.get_children():
			var was: Node.ProcessMode = c.process_mode
			c.process_mode = Node.PROCESS_MODE_DISABLED
			await _measure("cp%d - desire/%s (%s)" % [cp, c.name, c.get_class()], 60)
			c.process_mode = was
		room.desire.process_mode = Node.PROCESS_MODE_DISABLED
		await _measure("cp%d - desire whole" % cp)
		await _close(room)


## True headroom: vsync off, no fps cap, Desire and him held still (the same picture every run), the real frames per second per space.
func _fps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lab: Node = (load("res://rooms/test/movement_lab.tscn") as PackedScene).instantiate()
	lab.name = "World"
	get_tree().root.add_child(lab)
	await _phys(60)
	var t0: int = Time.get_ticks_usec()
	for i: int in 300:
		await get_tree().process_frame
	print("R17C fps movement lab: %.0f fps (%.2f ms a frame)" % [300.0 / (float(Time.get_ticks_usec() - t0) / 1e6), float(Time.get_ticks_usec() - t0) / 300000.0])
	get_tree().root.remove_child(lab)
	lab.queue_free()
	for row: Array in [[1, false, 0], [1, true, 0], [1, true, 2], [2, true, 0], [3, true, 0]]:
		var room: FinaleRoom = await _load(int(row[0]), bool(row[1]))
		if int(row[2]) > 0:
			Events.boss_stage_changed.emit(room.desire, &"chamber", int(row[2]))
		room.desire.process_mode = Node.PROCESS_MODE_DISABLED
		await _phys(90)
		var a: int = Time.get_ticks_usec()
		var ph: float = 0.0
		for i: int in 300:
			await get_tree().process_frame
			ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var ms: float = float(Time.get_ticks_usec() - a) / 300000.0
		print("R17C fps cp%d art=%s stage=%d: %.0f fps (%.2f ms a frame, physics %.2f ms)" % [int(row[0]), str(row[1]), int(row[2]), 1000.0 / ms, ms, ph / 300.0])
		await _close(room)


## C3 (the Cloister to the Fall): the end of the Cloister, the hook, the drag, the break, the tilt: a still every 5 ticks.
func _c3() -> void:
	var room: FinaleRoom = await _load(2, true)
	await _phys(30)
	room.desire.health.hp = 0
	room.desire.call(&"_check_end")
	await _phys(200)
	room.hero.global_position = Vector2(room.desire.global_position.x - 150.0, float(FinaleRoom.LEDGE_Y))  # in reach of its chest ring, as the hook finds it
	room.hero.velocity = Vector2.ZERO
	await _phys(10)
	print("R17C c3 desire at ", room.desire.global_position, " hero at ", room.hero.global_position)
	room.call(&"_start_t2")
	var i: int = 0
	var seen: Array[StringName] = []
	while i < 330:
		if not room.desire.visual.anim in seen:
			seen.append(room.desire.visual.anim)
		await _phys(5)
		i += 5
		await _grab("c3_%03d" % i)
	print("R17C c3 clips: ", seen)
	await _close(room)


## C4: spent, the true form's change and its last dive, his dive connects (the impact, the crumpled hold), the choice (kill), the landing
## on 06's shore: a still every 6 ticks.
func _c4() -> void:
	F2Tunables.set_value(Beats.FULL_ROW, true)
	var room: FinaleRoom = await _load(3, true, false)
	room.desire.health.hp = 1
	room.desire.begin_spent()
	var i: int = 0
	while i < 108:
		await _phys(6)
		i += 6
		await _grab("c4_%03d" % i)
	room.call(&"_begin_freeze")
	while i < 228:
		await _phys(6)
		i += 6
		await _grab("c4_%03d" % i)
	room.call(&"_choose", &"killed")
	while i < 600:
		await _phys(6)
		i += 6
		await _grab("c4_%03d" % i)
	await _close(room)


## The landing room and the opening fall with their backdrops (item 5).
func _intro() -> void:
	for row: Array in [["res://rooms/showcase/landing.tscn", "landing"], ["res://rooms/finale/opening.tscn", "opening"]]:
		GameState.door_arrival = &""
		var room: Node = (load(String(row[0])) as PackedScene).instantiate()
		room.name = "World"
		get_tree().root.add_child(room)
		await _phys(40)
		var hero: Node2D = room.get_node_or_null(^"Hero") as Node2D
		for k: int in 4:
			if String(row[1]) == "landing" and hero != null:
				hero.global_position = Vector2(60.0 + 380.0 * float(k), 320.0)
			await _phys(120 if String(row[1]) == "opening" else 30)
			await _grab("%s_%d" % [String(row[1]), k])
		Beats.clear()
		room.get_parent().remove_child(room)
		room.queue_free()
		await _phys(6)


## The Fall's depth timeline and its turn at half health, with the art on (the r16 shot ran it with the grey plates).
func _turn() -> void:
	var room: FinaleRoom = await _load(3, true)
	room.desire.process_mode = Node.PROCESS_MODE_DISABLED
	room.hero.set_physics_process(false)
	room.hero.global_position = Vector2(2900.0, 1150.0)  # near the cliff, so its 96 px are in shot before the turn ...
	room.desire.set(&"_fx", 3040.0)  # ... with Desire close by: the view holds both, and stays on its left limit
	room.desire.set(&"_fy", 1230.0)
	room.desire.global_position = Vector2(3040.0, 1230.0)
	await _phys(60)
	await _grab("turn_p00_top")
	for step: Array in [[0.85, "p15"], [0.7, "p30"], [0.58, "p42"]]:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * float(step[0])))
		await _phys(300)
		await _grab("turn_%s" % String(step[1]))
	Events.boss_stage_changed.emit(room.desire, &"fall", 1)
	room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * 0.5))
	await _phys(2)
	room.timeline.turn(90)
	for t: int in [15, 30, 30, 30]:
		await _phys(t)
		await _grab("turn_turn_u%03d" % int(room.timeline.turn_u * 100.0))
		print("R17C turn turned=", room.timeline.turned, " u=", room.timeline.turn_u, " art=", ArenaStack.art_on(), " blockout=", ArenaStack.blockout_on())
	room.hero.global_position = Vector2(3200.0, 1150.0)
	for step: Array in [[0.33, "p67", 2], [0.12, "p88", -1], [0.02, "p98", -1]]:
		room.desire.health.hp = maxi(1, int(float(room.desire.health.max_hp) * float(step[0])))
		if int(step[2]) >= 0:
			Events.boss_stage_changed.emit(room.desire, &"fall", int(step[2]))
		await _phys(300)
		await _grab("turn_%s" % String(step[1]))
	await _close(room)


