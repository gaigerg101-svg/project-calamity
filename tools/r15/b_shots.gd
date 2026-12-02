extends Node
## Run 15 lane B (copy of tools/r14/b_shots.gd plus `stills`): every capture the critic needs, one windowed run per shot set (tools/r14/capture_b.py drives it):
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r15/b_shots.tscn -- --shot=laser --out=<abs dir>
## Shots: laser (frames -1..4 of the bow laser and the mage beam in the Pitch room, the sunset and the Chamber), kit (one strip per camera kit piece),
## trans (the five finale transitions). Frames are written as <out>/<name>/f000.png ...; tools/r14/b_sheet.py builds the sheets.
## Nothing here ever writes GG's user:// files.

var shot: String = "laser"
var out_dir: String = ""
var flags: Array[String] = []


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
		elif a.begins_with("--flag="):
			flags.append(a.substr(7))
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://proofs/r14/b/_frames")
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	for w: StringName in WeaponTiers.WEAPONS:
		WeaponTiers.forced[w] = 1
	match shot:
		"laser":
			await _laser()
		"kit":
			await _kit()
		"trans":
			await _trans()
		"stills":
			await _stills()
		"kit2":
			await _kit2()
		"t2":
			await _t2_only()
		"t4":
			await _t4_only()
		"t1":
			await _t1_only()
		"t3":
			await _t3_only()
		"t5":
			await _t5_only()
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	get_tree().quit(0)


# ------------------------------------------------------------------ helpers
func _room(path: String, settle: int = 20) -> Node:
	var room: Node = (load(path) as PackedScene).instantiate()
	add_child(room)
	get_tree().current_scene = room if room.get_parent() == get_tree().root else get_tree().current_scene
	await _frames(settle)
	var hero: Hero = room.get_node_or_null(^"Hero") as Hero
	if hero != null:
		var hud: Node = hero.get_node_or_null(^"HeroHud")
		if hud != null and hud.has_method(&"dismiss_card"):
			hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	return room


func _close(room: Node) -> void:
	Beats.clear()
	Input.action_release(&"attack_b")
	Input.action_release(&"attack_a")
	room.queue_free()
	await _frames(6)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear (see post_grade)
	img.convert(Image.FORMAT_RGB8)
	return img


func _write(img: Image, name_: String, i: int) -> void:
	var d: String = out_dir.path_join(name_)
	DirAccess.make_dir_recursive_absolute(d)
	img.save_png(d.path_join("f%03d.png" % i))


## Saves a frame every `every` physics ticks for `ticks` ticks; hero screen positions go to the log (the sheet tool marks a frame where he is off screen).
func _strip(name_: String, ticks: int, every: int = 5) -> void:
	var k: int = 0
	var lost: int = 0
	for t: int in ticks:
		await get_tree().physics_frame
		if t % every != 0:
			continue
		var img: Image = await _grab()
		_write(img, name_, k)
		var h: Node2D = get_tree().get_first_node_in_group(&"hero") as Node2D
		if h != null:
			var sp: Vector2 = get_viewport().get_canvas_transform() * (h.global_position + Vector2(0.0, -24.0))
			if not Rect2(0, 0, 640, 360).has_point(sp) or not h.is_visible_in_tree():
				lost += 1
				print("[r15b] %s f%03d (tick %d): HERO OUT OF FRAME at %s" % [name_, k, t, sp.round()])
		k += 1
	print("[r15b] strip %s: %d frames, hero out of frame in %d" % [name_, k, lost])


# ------------------------------------------------------------------ the laser
func _laser() -> void:
	var rooms: Array = [["pitch", "res://rooms/light/pitch_room.tscn", 0], ["sunset", "res://rooms/light/mood_room.tscn", 0], ["chamber", "res://rooms/finale/finale.tscn", 1]]
	for r: Variant in rooms:
		var row: Array = r as Array
		for weapon: StringName in [&"sagitta", &"arcanum"]:
			MoodRoom.start_mood = 0
			FinaleRoom.start_checkpoint = 1
			FinaleRoom.skip_beats = true
			var room: Node = await _room(String(row[1]))
			var hero: Hero = room.get_node(^"Hero") as Hero
			if int(row[2]) == 1:
				var d: Node = room.get(&"desire") as Node
				if d != null:
					d.process_mode = Node.PROCESS_MODE_DISABLED  # she must not interrupt the shot
			await _phys(90)
			hero.combat.set_slot(&"a", weapon)
			hero.combat.select_weapon(weapon)
			Loadout._rmb[String(weapon)] = ""  # in memory only: the base special (the charged laser / the beam)
			await _phys(10)
			hero.combat.gain_mana(100.0)
			hero.input.mouse_override = hero.global_position + Vector2(240.0, -60.0)
			Juice._last_impact = -100000
			var name_: String = "laser_%s_%s" % [String(row[0]), String(weapon)]
			var pre: Image = await _grab()
			Input.action_press(&"attack_b")
			var ring: Array[Image] = [pre]
			var got: int = -1
			var t: int = 0
			var seen: Dictionary = {}
			for b0: Beam in Beam.live(get_tree()):
				seen[b0.get_instance_id()] = true
			while t < 110 and got < 6:
				await get_tree().physics_frame
				if t == 45:
					Input.action_release(&"attack_b")
				var img: Image = await _grab()
				var fresh: bool = false
				for b1: Beam in Beam.live(get_tree()):
					if b1.spec != null and b1.spec.attack != null and not seen.has(b1.get_instance_id()):
						fresh = true
						print("[r15b] %s: damage beam %s on tick %d (beam ticks %d), power %.2f, impact showing %d" % [name_, b1.look_id, t, b1.ticks, b1.spec.power, Juice.showing()])
					seen[b1.get_instance_id()] = true
				if got < 0 and (fresh or Juice.showing() > 0):
					got = 0
					for k: int in ring.size():
						_write(ring[k], name_, k)  # the frames before it
					got = ring.size()
					print("[r15b] %s: first frame is f%03d" % [name_, got])
					got = 0
				if got >= 0:
					_write(img, name_, ring.size() + got)
					got += 1
				else:
					ring.append(img)
					if ring.size() > 2:
						ring.pop_front()
				t += 1
			Input.action_release(&"attack_b")
			if got < 0:
				print("[r15b] %s: NO BEAM in 110 ticks" % name_)
			await _phys(20)
			await _close(room)


const KIT: Array[String] = ["kit_shake_blow", "kit_shake_quake", "kit_impact", "kit_letterbox", "kit_pan_hold_cut", "kit_dual_frame", "kit_slow", "kit_smash", "kit_ring", "kit_vignette", "kit_cloud"]


## One strip per camera kit piece, in the sunset room (platforms and dummies give the ring and the shake something to move).
func _kit() -> void:
	MoodRoom.start_mood = 0
	var room: Node = await _room("res://rooms/light/mood_room.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	hero.global_position = Vector2(260.0, hero.global_position.y)
	await _phys(60)
	for id: String in KIT:
		Beats.reset_for_test()
		var ctx: Dictionary = {"sampler": true, "boss": hero.global_position + Vector2(230.0, -30.0)}
		var ok: bool = Beats.play(StringName(id), ctx)
		print("[r15b] kit %s played %s (%s)" % [id, ok, str(Beats.log.back()) if not Beats.log.is_empty() else ""])
		var each: bool = id in ["kit_shake_blow", "kit_impact", "kit_ring"]  # judged tick by tick (critic: nothing showed at 12 fps)
		await _strip(id, (30 if each else BeatBook.length_of(Beats.book[StringName(id)]["steps"] as Array) + 12), 1 if each else 5)
		Beats.clear()
		await _phys(20)
	# look-ahead while aiming: hold the special and aim up and ahead
	hero.combat.set_slot(&"a", &"sagitta")
	hero.combat.select_weapon(&"sagitta")
	hero.input.mouse_override = hero.global_position + Vector2(260.0, -160.0)
	Input.action_press(&"attack_b")
	await _strip("kit_aim_look", 60, 5)
	var cam: PixelCamera = get_viewport().get_camera_2d() as PixelCamera
	print("[r15b] kit_aim_look: lean %s" % (str(cam.aim_px) if cam != null else "no camera"))
	Input.action_release(&"attack_b")
	hero.input.mouse_override = null
	await _close(room)


func _finale(cp: int, skip: bool, settle: int) -> Node:
	Beats.reset_for_test()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = skip
	var room: Node = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate()
	add_child(room)
	await _phys(settle)
	return room


## The five finale transitions, each as the room really plays it.
func _trans() -> void:
	if not Beats.finished.is_connected(_dbg_finished):
		Beats.finished.connect(_dbg_finished)
	var room: Node = await _finale(1, false, 1)
	await _strip("t1_enter", 235, 5)
	print("[r15b] t1 log: %s" % str(Beats.log))
	await _close(room)

	room = await _finale(1, true, 120)
	Beats.reset_for_test()
	room.call(&"_on_last_gift_parried")
	await _strip("t2_wall", 120, 5)
	await _close(room)

	room = await _finale(2, true, 120)
	Beats.reset_for_test()
	FinaleMarks.ramp_top(room as FinaleRoom)
	print("[r15b] t3 playing %s" % Beats.current())
	await _strip("t3_ledge", 140, 5)
	await _close(room)

	room = await _finale(2, true, 120)
	Beats.reset_for_test()
	room.call(&"_start_t2")
	await _strip("t4_over", 150, 5)
	await _close(room)

	room = await _finale(3, true, 160)
	Beats.reset_for_test()
	room.call(&"_begin_freeze")
	await _strip("t5_choice", 100, 5)
	room.call(&"_choose", &"killed")
	await _strip("t5_kill", 160, 5)
	await _close(room)


func _dbg_finished(id: StringName, skipped: bool) -> void:
	print("[r15b] beat %s finished, skipped %s, beat clock %d, bars %d, jump %s, pause %s, paused %s" % [id, skipped, Beats._t, Beats.overlay.bars_px, Input.is_action_pressed(&"jump"), Input.is_action_pressed(&"pause"), get_tree().paused])


## Run 15 Step 0: one still of each space (Chamber, Ledge, Fall, the opening) at a few moments, to hunt debug leftovers and painted scenery at 3x.
func _stills() -> void:
	var room: Node = await _finale(1, true, 90)
	for i: int in 3:
		_write(await _grab(), "still_chamber", i)
		await _phys(40)
	await _close(room)
	room = await _finale(2, true, 90)
	for i: int in 3:
		_write(await _grab(), "still_ledge", i)
		await _phys(40)
	await _close(room)
	room = await _finale(3, true, 120)
	for i: int in 3:
		_write(await _grab(), "still_fall", i)
		await _phys(40)
	await _close(room)
	room = await _room("res://rooms/finale/opening.tscn", 60)
	for i: int in 4:
		_write(await _grab(), "still_opening", i)
		await _phys(90)
	await _close(room)


## Run 15: a strip whose every frame also logs the camera's screen centre and shake (the measure next to the picture).
func _cam_strip(name_: String, ticks: int, every: int) -> void:
	var k: int = 0
	for t: int in ticks:
		await get_tree().physics_frame
		if t % every != 0:
			continue
		var img: Image = await _grab()
		_write(img, name_, k)
		var cam: PixelCamera = get_viewport().get_camera_2d() as PixelCamera
		if cam != null:
			var fr: FinaleRoom = get_tree().get_first_node_in_group(&"hero").get_parent() as FinaleRoom if get_tree().get_first_node_in_group(&"hero") != null else null
			var extra: String = ""
			if fr != null:
				var fm: FinaleMarks = FinaleMarks.of(fr)
				extra = " cover %.2f ck %.2f cd %d beat %s stage %s bt %d" % [fr.cover.k, fm._cloud_k, fm._cloud_dir, Beats.current(), fr.stage, Beats._t]
			print("[r15b] cam %s f%03d t%d center %s shake %s trauma %.2f%s" % [name_, k, t, cam.get_screen_center_position().round(), cam.shake_now, cam.trauma, extra])
		k += 1


## Run 15: the camera kit firing for real in the finale: the shake in the Chamber (every tick), the two-target frame and the pan on the Ledge (12 fps).
func _kit2() -> void:
	var room: Node = await _finale(1, true, 90)
	var d: Node = room.get(&"desire") as Node
	d.process_mode = Node.PROCESS_MODE_DISABLED
	await _phys(10)
	_clear_hazards()
	for id: String in ["kit_shake_blow", "kit_shake_quake"]:
		Beats.reset_for_test()
		var ok: bool = Beats.play(StringName(id), {"sampler": true, "boss": d})
		print("[r15b] %s played %s %s" % [id, ok, str(Beats.log.back())])
		await _cam_strip("chamber_" + id, 40, 1)
		Beats.clear()
		await _phys(30)
	await _close(room)
	# the real thing: the last parry, the wall, every tick
	room = await _finale(1, true, 120)
	Beats.reset_for_test()
	room.call(&"_on_last_gift_parried")
	await _cam_strip("chamber_t2_every_tick", 150, 1)
	await _close(room)
	room = await _finale(2, true, 120)
	d = room.get(&"desire") as Node
	d.process_mode = Node.PROCESS_MODE_DISABLED
	await _phys(10)
	for id: String in ["kit_dual_frame", "kit_pan_hold_cut"]:
		_clear_hazards()
		Beats.reset_for_test()
		var ok: bool = Beats.play(StringName(id), {"sampler": true, "boss": d})
		print("[r15b] %s played %s %s" % [id, ok, str(Beats.log.back())])
		await _cam_strip("ledge_" + id, BeatBook.length_of(Beats.book[StringName(id)]["steps"] as Array) + 12, 5)
		Beats.clear()
		await _phys(20)
	await _close(room)


## Her live hazards (feathers, tells) would make the kit scenes wait (Beats rule 8, "hostile"): a capture of the camera clears them.
func _clear_hazards() -> void:
	for g: StringName in Beats.HAZARD_GROUPS:
		for n: Node in get_tree().get_nodes_in_group(g):
			n.queue_free()
	for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		n.queue_free()


## Run 15: T2 alone, every tick (the sheet takes every 5th: 12 fps).
func _t2_only() -> void:
	var room: Node = await _finale(1, true, 120)
	Beats.reset_for_test()
	room.call(&"_on_last_gift_parried")
	await _cam_strip("t2_every_tick", 160, 1)
	await _close(room)


## Run 15: T4 alone (over the edge), every tick.
func _t4_only() -> void:
	var room: Node = await _finale(2, true, 120)
	Beats.reset_for_test()
	Events.hero_died.connect(func(p: Vector2) -> void: print("[r15b] HERO DIED at %s tick %d" % [p, Beats._t]))
	Beats.finished.connect(func(id: StringName, sk: bool) -> void: print("[r15b] finished %s skipped %s jump %s pause %s t %d" % [id, sk, Input.is_action_pressed(&"jump"), Input.is_action_pressed(&"pause"), Beats._t]))
	room.call(&"_start_t2")
	await _cam_strip("t4_every_tick", 170, 1)
	await _close(room)


## Run 15: T3 alone (the Ledge revealed), every tick.
func _t3_only() -> void:
	var room: Node = await _finale(2, true, 120)
	Beats.reset_for_test()
	FinaleMarks.ramp_top(room as FinaleRoom)
	await _cam_strip("t3_every_tick", 150, 1)
	await _close(room)


## Run 15: T5 alone (the ground, the choice, the kill), every tick.
func _t5_only() -> void:
	var room: Node = await _finale(3, true, 160)
	Beats.reset_for_test()
	room.call(&"_begin_freeze")
	await _cam_strip("t5_choice_every_tick", 100, 1)
	room.call(&"_choose", &"killed")
	await _cam_strip("t5_kill_every_tick", 160, 1)
	await _close(room)


## Run 15: T1 alone (entering the Chamber, her turn), every tick.
func _t1_only() -> void:
	var room: Node = await _finale(1, false, 1)
	await _cam_strip("t1_every_tick", 240, 1)
	await _close(room)
