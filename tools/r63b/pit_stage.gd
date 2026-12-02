extends Node
## Run 63 lane B (B2): the den's spiked pit, probed (MOMENTS_rimefang.md R1 / R6; the lead's R2). One headless process, fixed 60 fps, real damage.
##   python tools/r63b/run.py pit cheese --probe=R1 --hp=1|2|3 [--iframes=1] --row=0|1
##       phase 3, the crown broken, he is dropped into the pit once: RED today = he lives at 1 HP (the 1-HP floor); GREEN = at <= 2 HP he dies of it,
##       at 3 he comes back with 1, inside hurt / dash i-frames too (god mode only never dies)
##   python tools/r63b/run.py pit cheese --probe=R6 --hp=7 --row=0|1
##       he walks into the pit again and again (Rimefang awake): GREEN = 0 hits from Rimefang within 60 ticks of any respawn, and the death (if any)
##       is the pit's
## Prints "R63B CHEESE <probe> RED|GREEN {numbers}".

const ARENA49: String = "res://rooms/snow/boss49/arena49.tscn"
var probe: String = "R1"
var row: int = 1
var hp_at: int = 1
var iframes: bool = false
var _died: bool = false
var _hurt_log: Array[int] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--probe="):
			probe = a.substr(8)
		elif a.begins_with("--row="):
			row = int(a.substr(6))
		elif a.begins_with("--hp="):
			hp_at = int(a.substr(5))
		elif a == "--iframes=1":
			iframes = true
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	Engine.max_fps = 0
	await get_tree().process_frame
	await _run()
	get_tree().quit(0)


func _pins() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	Rimefang.register_f2()
	RimefangR46.register_r46()
	F2Tunables.set_value(RimefangR46.NEW_FIGHT_ROW, true)
	F2Tunables.set_value(RimefangR45.NEW_ROW, true)
	F2Tunables.register_r49()
	F2Tunables.set_value(F2Tunables.R49_DEN, true)
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)
	F2Tunables.set_value(R61Scope.ROW_FEEL, true)
	F2Tunables.set_value(BossDeath.ROW, true)
	R63BBoss.force = row
	R63BBoss._d = {}
	Rimefang.result_memory = &""
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)


func _run() -> void:
	_pins()
	var sc: GDScript = load("res://rooms/snow/boss46/arena46.gd") as GDScript
	sc.call(&"fresh_visit")
	var r: Node2D = (load(ARENA49) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	if Beats.is_playing():
		Beats.skip()
	var hero: Hero = r.get(&"hero") as Hero
	var boss: RimefangR46 = r.get(&"boss") as RimefangR46
	hero.relics.set_on(&"line", true)  # the hook (a person's game turns it on; headless runs start with no relic, as Run 46's stage does)
	Events.hero_died.connect(func(_p: Vector2) -> void: _died = true)
	Events.hero_hurt.connect(func(_p: Vector2, _d: int) -> void: _hurt_log.append(int(r.get(&"_t"))))
	for _k: int in 240:
		await get_tree().physics_frame
	# phase 3 and the crown open (the collapse's own break, instant)
	r.call(&"set_phase", 3)
	r.call(&"_break", "crown", true)
	if boss != null:
		boss.health.hp = maxi(1, roundi(float(boss.health.max_hp) * 0.3))
	for _k: int in 10:
		await get_tree().physics_frame
	var pit: Rect2 = r.call(&"r63_pit_rect") as Rect2 if r.has_method(&"r63_pit_rect") else Rect2()
	if pit.size.x <= 0.0:
		# row OFF (no R63 method use) or no pit: read the crown's floors from the arena's bodies directly
		for id: String in ["floor_c", "floor_cx"]:
			var b: StaticBody2D = (r.get(&"bodies") as Dictionary).get(id) as StaticBody2D
			if b != null and b.has_meta(&"rect"):
				var rr: Rect2 = b.get_meta(&"rect") as Rect2
				pit = rr if pit.size == Vector2.ZERO else pit.merge(rr)
	var res: Dictionary = {"row": R63BBoss.on(), "pit": [pit.position.x, pit.position.y, pit.end.x, pit.end.y]}
	match probe:
		"LEDGE":
			if boss != null:
				boss.set_physics_process(false)
			hero.max_hp = 99
			hero.hp = 99
			for _w0: int in 30:
				await get_tree().physics_frame
			var lg0: Array = r.get(&"r63_ledges") as Array if r.get(&"r63_ledges") is Array else []
			if not lg0.is_empty():
				var lr0: Rect2 = lg0[0] as Rect2
				hero.global_position = Vector2(lr0.get_center().x, lr0.position.y - 30.0)
				hero.velocity = Vector2.ZERO
			for _w1: int in 60:
				await get_tree().physics_frame
			res["ledges"] = lg0.size()
			res["hero"] = [hero.global_position.x, hero.global_position.y]
			res["on_floor"] = hero.is_on_floor()
			res["falls"] = (r.get(&"r63_pit_log") as Array).size() if r.get(&"r63_pit_log") is Array else -1
			print("R63B CHEESE LEDGE %s %s" % ["GREEN" if hero.is_on_floor() and res["falls"] == 0 else "RED", JSON.stringify(res)])
		"R8":
			# the crossing with the ice ledges (data rimefang.pit.ledges): 10 run-and-jump crossings left rim -> right rim at a person's pace (a 14-tick
			# jump at each lip, the double jump 16 ticks later), Rimefang held still. GREEN = at most 2 of 10 fall.
			if boss != null:
				boss.set_physics_process(false)
				boss.set_process(false)
			hero.max_hp = 99
			for _w0: int in 30:
				await get_tree().physics_frame  # the ledges are built on the pit's first open tick
			var lg: Array = r.get(&"r63_ledges") as Array if r.get(&"r63_ledges") is Array else []
			var floors: Array[Vector2] = [Vector2(-99999.0, pit.position.x), Vector2(pit.end.x, 99999.0)]
			for v: Variant in lg:
				floors.append(Vector2((v as Rect2).position.x, (v as Rect2).end.x))
			var ok8: int = 0
			var fell8: int = 0
			var tries8: Array[String] = []
			for k: int in 10:
				hero.hp = 99
				hero.global_position = Vector2(pit.position.x - 140.0 - float(k % 3) * 12.0, pit.position.y - 1.0)
				hero.velocity = Vector2.ZERO
				for _w: int in 20:
					await get_tree().physics_frame
				var falls0: int = (r.get(&"r63_pit_log") as Array).size() if r.get(&"r63_pit_log") is Array else 0
				var jt: int = -1
				var g: int = 0
				var outcome: String = "timeout"
				while g < 60 * 8:
					await get_tree().physics_frame
					g += 1
					var fl: int = (r.get(&"r63_pit_log") as Array).size() if r.get(&"r63_pit_log") is Array else 0
					if fl > falls0 or (row == 0 and hero.global_position.y > pit.end.y + 20.0):
						outcome = "fell"
						break
					if hero.is_on_floor() and hero.global_position.x > pit.end.x + 4.0:
						outcome = "over"
						break
					Input.action_press(&"move_right")  # held (never released and pressed again in one tick: that is a new press)
					var hx: float = hero.global_position.x
					if hero.is_on_floor() and jt < 0:
						var under_next: bool = false
						for fr: Vector2 in floors:
							if hx + 14.0 >= fr.x and hx + 14.0 <= fr.y:
								under_next = true
						if not under_next:
							jt = 0  # the lip: jump
					if jt >= 0:
						jt += 1
						if jt == 1 or jt == 30:
							Input.action_press(&"jump")  # the jump, then the double jump: ONE press each, held 14 / 12 ticks
						elif jt == 15 or jt == 43:
							Input.action_release(&"jump")
						if jt > 44 and hero.is_on_floor():
							jt = -1
				tries8.append(outcome)
				if outcome == "over":
					ok8 += 1
				elif outcome == "fell":
					fell8 += 1
				for _w2: int in 90:
					await get_tree().physics_frame
			for a: StringName in [&"move_left", &"move_right", &"jump"]:
				Input.action_release(a)
			res["ledges"] = lg.size()
			res["over"] = ok8
			res["fell"] = fell8
			res["tries"] = tries8
			print("R63B CHEESE R8 %s %s" % ["RED" if fell8 > 2 else "GREEN", JSON.stringify(res)])
		"SHOT":
			# a still of the open pit and its spikes for the lead's and lane A's eye (windowed runs only): him on the left rim, 60 ticks settled
			if boss != null:
				boss.set_physics_process(false)
			hero.global_position = Vector2(pit.position.x - 30.0, pit.position.y - 1.0)
			hero.velocity = Vector2.ZERO
			for _s: int in 60:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			var out: String = ProjectSettings.globalize_path("res://proofs/r63/b/pit_spikes_%s.png" % ("on" if row == 1 else "off"))
			img.save_png(out)
			print("R63B SHOT %s" % out)
		"R1":
			hero.max_hp = maxi(hero.max_hp, hp_at)
			hero.hp = hp_at
			hero.global_position = Vector2(pit.get_center().x, pit.position.y - 40.0)
			hero.velocity = Vector2.ZERO
			if iframes:
				hero.hurt_iframes = true
			var f: int = 0
			while f < 240 and not _died:
				await get_tree().physics_frame
				f += 1
			res["hp_start"] = hp_at
			res["hp_end"] = hero.hp if not _died else 0
			res["died"] = _died
			res["iframes"] = iframes
			res["pit_log"] = r.get(&"r63_pit_log") if r.get(&"r63_pit_log") != null else []
			var red: bool = (hp_at <= 2 and not _died) or (hp_at >= 3 and (_died or hero.hp != hp_at - 2))
			print("R63B CHEESE R1 %s %s" % ["RED" if red else "GREEN", JSON.stringify(res)])
		"R6":
			hero.max_hp = hp_at
			hero.hp = hp_at
			var falls: int = 0
			var respawn_t: Array[int] = []
			var hits_near: int = 0
			var f2: int = 0
			var prev_log: int = 0
			while f2 < 60 * 60 and not _died:
				await get_tree().physics_frame
				f2 += 1
				var pl: Array = r.get(&"r63_pit_log") as Array if r.get(&"r63_pit_log") != null else []
				if pl.size() > prev_log:
					prev_log = pl.size()
					falls += 1
					respawn_t.append(int(r.get(&"_t")))
				# walk him back in; 80 ticks after a respawn (past the blink, the 60 i-frames, Rimefang's 40 quiet ticks) he is put over the pit again:
				# the loop at the rim is what is measured, not his walk
				for a: StringName in [&"move_left", &"move_right"]:
					Input.action_release(a)
				if is_instance_valid(hero) and not _died:
					if not respawn_t.is_empty() and int(r.get(&"_t")) - respawn_t[respawn_t.size() - 1] == 80:
						hero.global_position = Vector2(pit.get_center().x, pit.position.y - 40.0)
						hero.velocity = Vector2.ZERO
					elif hero.is_on_floor():
						Input.action_press(&"move_right" if hero.global_position.x < pit.get_center().x else &"move_left")
			for a: StringName in [&"move_left", &"move_right"]:
				Input.action_release(a)
			for h: int in _hurt_log:
				if respawn_t.has(h):
					continue  # the pit's own lethal blow (its hero_hurt), not Rimefang's
				for rt: int in respawn_t:
					if h > rt and h <= rt + 60 + 12:
						hits_near += 1
			res["falls"] = falls
			res["died"] = _died
			res["hurt_ticks"] = _hurt_log.size()
			res["hits_within_60_of_respawn"] = hits_near
			res["pit_log"] = r.get(&"r63_pit_log") if r.get(&"r63_pit_log") != null else []
			print("R63B CHEESE R6 %s %s" % ["RED" if hits_near > 0 else "GREEN", JSON.stringify(res)])
		"R7":
			# the lead (04:00): is the phase-3 crossing fair for a person? 10 crossings left rim -> right rim on the rings (Rimefang held still), at a
			# person's pace: a 14-tick jump from the lip, the hook thrown 10 ticks into the jump at the nearest ring ahead, 14 ticks hanging before the
			# next throw, a jump (the sling) toward the far rim from the last ring. GREEN = at most 2 of 10 fall.
			if boss != null:
				boss.set_physics_process(false)
				boss.set_process(false)
			hero.max_hp = 99
			var ok: int = 0
			var fell: int = 0
			var tries: Array[String] = []
			for k: int in 10:
				hero.hp = 99
				hero.global_position = Vector2(pit.position.x - 40.0 - float(k % 3) * 12.0, pit.position.y - 1.0)
				hero.velocity = Vector2.ZERO
				for _w: int in 20:
					await get_tree().physics_frame
				var falls0: int = (r.get(&"r63_pit_log") as Array).size() if r.get(&"r63_pit_log") is Array else 0
				var step: int = 0
				var wait: int = 0
				var g: int = 0
				var outcome: String = "timeout"
				while g < 60 * 9:
					await get_tree().physics_frame
					g += 1
					for a: StringName in [&"move_left", &"move_right", &"jump", &"grapple"]:
						Input.action_release(a)
					var fl: int = (r.get(&"r63_pit_log") as Array).size() if r.get(&"r63_pit_log") is Array else 0
					if fl > falls0 or (row == 0 and hero.global_position.y > pit.end.y + 20.0):
						outcome = "fell"
						break
					if hero.is_on_floor() and hero.global_position.x > pit.end.x + 4.0:
						outcome = "over"
						break
					var hx: Vector2 = hero.global_position
					var ahead: Vector2 = Vector2.INF
					for n: Node in get_tree().get_nodes_in_group(&"grapple_ring"):
						var rg: Node2D = n as Node2D
						if rg == null or not rg.is_visible_in_tree():
							continue
						var rp: Vector2 = rg.global_position
						if rp.x > hx.x + 40.0 and rp.x < pit.end.x + 40.0 and rp.distance_to(hx + Vector2(0.0, -30.0)) <= 280.0 and (ahead == Vector2.INF or rp.x < ahead.x):
							ahead = rp
					match step:
						0:  # run to the lip and jump
							Input.action_press(&"move_right")
							if hx.x > pit.position.x - 14.0:
								step = 1
								wait = 0
						1:
							wait += 1
							if wait <= 14:
								Input.action_press(&"jump")
							Input.action_press(&"move_right")
							if wait == 10 and ahead != Vector2.INF:
								hero.grapple.aim_point = ahead
								Input.action_press(&"grapple")
								step = 2
								wait = 0
						2:  # pulled in; hang a person's 14 ticks, then the next ring or the sling
							wait += 1
							if hero.grapple.phase == Grapple.PHASE_HOLD and wait > 14:
								if ahead != Vector2.INF and ahead.x < pit.end.x - 20.0:
									hero.grapple.aim_point = ahead
									Input.action_press(&"grapple")
									wait = 0
								else:
									Input.action_press(&"jump")
									Input.action_press(&"move_right")
									step = 3
									wait = 0
						3:
							wait += 1
							Input.action_press(&"move_right")
							if wait <= 14:
								Input.action_press(&"jump")
				tries.append(outcome)
				if outcome == "over":
					ok += 1
				elif outcome == "fell":
					fell += 1
				for _w2: int in 90:
					await get_tree().physics_frame  # the blink back and its i-frames
			for a: StringName in [&"move_left", &"move_right", &"jump", &"grapple"]:
				Input.action_release(a)
			res["over"] = ok
			res["fell"] = fell
			res["tries"] = tries
			print("R63B CHEESE R7 %s %s" % ["RED" if fell > 2 else "GREEN", JSON.stringify(res)])
	r.queue_free()
	await get_tree().physics_frame
