extends Node
## Run 63 lane B: the Rot Serpent's stage (one headless process, fixed 60 fps, REAL damage, joypads dropped). Two modes:
##   --mode=read  --fights=24 --seed=1 --xp=30 --hero_hp=6 [--weapon=ferrum|arcanum|sagitta] --row=0|1
##       the person bot (tools/r63b/serpent_bot.gd: Run 36 / 45's bot by path + the body's answer) on the route's boss, the three claims' numbers per fight:
##       won / died / timeout, seconds, phase ticks, hits by move, the killing source and its tell ticks. Prints R63B ARRIVAL first, R63B FIGHT, R63B READ last.
##   --mode=cheese --probe=S1|S2|S3|S4 --row=0|1
##       MOMENTS_serpent.md's cheese list as scripted inputs (no brain): prints "R63B CHEESE <probe> RED|GREEN {numbers}".
## Forked from tools/r61b/forest_read.gd (Run 61's stage); the bot is read by path.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const BOT: String = "res://tools/r63b/serpent_bot.gd"
const MAX_F: int = 60 * 300

var mode: String = "read"
var probe: String = "S1"
var fights: int = 24
var hero_hp: int = 6
var xp: int = 30
var weapon: StringName = &""
var row: int = 1
var seed0: int = 1
var pads_dropped: int = 0
var bot_path: String = BOT
var shipping: bool = false  ## --shipping=1: R63 COMBAT + R63 THREE WEAPONS ON (the rows the flip ships)
var r64: int = -1  ## Run 64 B: --r64=0|1 pins BOSSES > R64 CONTACT (R64Contact.force); -1 = the row
var spot: String = "mid"  ## Run 64 B: the no-input probe's spot (--spot=mid|wall|rise)


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--probe="):
			probe = a.substr(8)
		elif a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--weapon="):
			weapon = StringName(a.substr(9))
		elif a.begins_with("--hero_hp="):
			hero_hp = int(a.substr(10))
		elif a.begins_with("--xp="):
			xp = int(a.substr(5))
		elif a.begins_with("--row="):
			row = int(a.substr(6))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a == "--bot=r64":
			bot_path = "res://tools/r64b/serpent_bot64.gd"  # Run 64 B: the person's answer to a body that always hurts
		elif a == "--bot=sp":
			bot_path = "res://tools/r45b/sp_bot.gd"  # diagnosis only: Run 45's bot without the body's answer
		elif a == "--shipping=1":
			shipping = true
		elif a.begins_with("--r64="):
			r64 = int(a.substr(6))
		elif a.begins_with("--spot="):
			spot = a.substr(7)
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
				pads_dropped += 1
	Engine.max_fps = 0
	await get_tree().process_frame
	if mode == "cheese" and probe == "N":
		await _noinput()
	elif mode == "cheese" and probe == "STATES":
		await _states()
	elif mode == "cheese" and probe == "TOUCHFILM":
		await _touchfilm()
	elif mode == "cheese":
		await _cheese()
	else:
		await _read()
	get_tree().quit(0)


func _pins() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R61Scope.register_f2()
	R62Scope.register_f2()
	F2Tunables.set_value(R62Scope.ROW_DASH_KEY, true)  # the SHIPPED rows (the lead's CONCESSIONS.md: Run 61's stage read with --feel=0)
	F2Tunables.set_value(R62Scope.ROW_SLING, true)
	F2Tunables.set_value(R62Scope.ROW_BOSS_ENDS, true)
	F2Tunables.set_value(R61Scope.ROW_FEEL, true)
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)  # the death card waits for a press with the tree paused: a reading counts the death and moves on
	RotSerpent.register_r36()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	F2Tunables.set_value(RotSerpent.TUBE_ROW, true)
	F2Tunables.set_value(BossDeath.ROW, true)
	RotSerpent._d45 = {}
	R63BBoss.force = row
	R63BBoss.serpent_force = row  # the serpent's half pinned with the row (data serpent.on is the ship switch)
	R63BBoss._d = {}
	R64Contact.force = r64  # Run 64 B: BOSSES > R64 CONTACT pinned by --r64 (else the row)
	R64Contact._d = {}
	if shipping:  # the lead (05:13): the reading at the SHIPPING rows: K's R63 COMBAT (pace 0.94, enemy HP) and R63 THREE WEAPONS ON
		R63Scope.register_f2()
		F2Tunables.set_value(R63Scope.ROW_COMBAT, true)
		F2Tunables.set_value(R63Scope.ROW_THREE_WEAPONS, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	if xp >= 0:
		F2Tunables.set_value(Loadout.F2_LEVELS, true)
		Loadout.xp_in_headless = true
		Loadout.xp = xp
	WalkFirst.force = -1


func _stage(seed_v: int) -> Array:
	_pins()
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: RotSerpent = r.get(&"boss") as RotSerpent
	boss.rng.seed = seed_v * 13 + 5
	for _k: int in 30:
		await get_tree().physics_frame
	if weapon != &"":
		hero.combat.set_slot(&"a", weapon)
	return [r, hero, boss]


func _end(r: Variant) -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down"]:
		Input.action_release(a)
	if is_instance_valid(get_tree().current_scene) and get_tree().current_scene != r:
		get_tree().current_scene.queue_free()  # a death may have reloaded the room
	if is_instance_valid(r):
		r.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


# ------------------------------------------------------------------ the reading
func _read() -> void:
	var wins: int = 0
	var deaths: int = 0
	var times: Array[float] = []
	var hurt_total: Dictionary = {}
	var kill_total: Dictionary = {}
	var no_tell: int = 0
	var p_min: float = 1.0
	for i: int in fights:
		var res: Dictionary = await _fight(seed0 + i * 6 if fights >= 24 else seed0 + i, i == 0)
		print("R63B FIGHT %d %s" % [i + 1, JSON.stringify(res)])
		if String(res["result"]) == "won":
			wins += 1
			times.append(float(res["seconds"]))
			p_min = minf(p_min, float(res["phase_min"]))
		elif String(res["result"]) == "died":
			deaths += 1
			kill_total[String(res["killed_by"])] = int(kill_total.get(String(res["killed_by"]), 0)) + 1
			if not bool(res["kill_told"]):
				no_tell += 1
		for k: Variant in (res["hurt_by"] as Dictionary).keys():
			hurt_total[String(k)] = int(hurt_total.get(String(k), 0)) + int((res["hurt_by"] as Dictionary)[k])
	times.sort()
	var med: float = times[times.size() / 2] if not times.is_empty() else -1.0
	print("R63B READ %s" % JSON.stringify({"boss": "rot_serpent", "row": row, "fights": fights, "wins": wins, "deaths": deaths, "median_win_s": med,
		"win_s_min": times[0] if not times.is_empty() else -1.0, "win_s_max": times[times.size() - 1] if not times.is_empty() else -1.0,
		"phase_min": p_min, "no_tell_deaths": no_tell, "deaths_by": kill_total, "hurt_by": hurt_total, "seed0": seed0,
		"claims": {"wins_6_12": wins >= 6 and wins <= 12, "time_100_180": not times.is_empty() and times[0] >= 100.0 and times[times.size() - 1] <= 180.0,
			"phase_20": p_min >= 0.2, "no_tell_0": no_tell == 0}}))


func _fight(seed_v: int, first: bool) -> Dictionary:
	var st: Array = await _stage(seed_v)
	var r: Node2D = st[0]
	var hero: Hero = st[1]
	var boss: RotSerpent = st[2]
	if hero_hp > 0:
		hero.max_hp = hero_hp
		hero.hp = hero_hp
	if first:
		print("R63B ARRIVAL %s" % JSON.stringify({"level": Loadout.level(), "xp": Loadout.xp, "max_hp": hero.max_hp, "damage_x": F2Tunables.get_f(CheatsPage.DAMAGE_X, 1.0),
			"god": F2Tunables.get_b(CheatsPage.GOD, false), "level_damage_mult": snappedf(Loadout.level_damage_mult(), 0.01), "weapon": String(hero.combat.weapon),
			"scarce": ManaMomentum.scarce(), "mana_max": hero.combat.mana_max, "boss_hp": boss.health.max_hp, "row_r63_boss_fs": R63BBoss.on(),
			"r61_feel": R61Scope.feel(), "r62_dash_key": R62Scope.dash_key(), "r63_combat": R63Scope.combat(),
			"bot": bot_path, "pads_dropped": pads_dropped}))
	var bot: Node = (load(bot_path) as GDScript).new()
	bot.name = "Bot"
	r.add_child(bot)
	bot.set(&"person", true)
	bot.call(&"setup", hero, boss, seed_v)
	var last_src: String = ""
	var last_told: bool = true
	var hp_seen: int = hero.hp
	var start: int = -1
	var f: int = 0
	var ph: Array[int] = [0, 0, 0]
	var hp0: int = boss.health.max_hp
	var n_contact: int = 0
	while f < MAX_F:
		await get_tree().physics_frame
		f += 1
		if boss.started and start < 0:
			start = f
		if start >= 0 and boss.state in [&"idle", &"attack", &"ignite"]:
			ph[clampi(boss.phase, 1, 2)] += 1
		if is_instance_valid(hero) and hero.hp < hp_seen:
			# who took the HP: the body (contact log grew) or a move (its tell from the data)
			if boss.r63_contact_log.size() > n_contact:
				var c: Dictionary = boss.r63_contact_log[boss.r63_contact_log.size() - 1]
				last_src = "contact"
				last_told = int(c["edge_f"]) >= 30  # the edge was drawn >= 30 ticks before the touch (the first-met rule)
			else:
				var id: StringName = boss.attack_id if boss.state == &"attack" else boss.last_attack
				last_src = String(id) if boss.state == &"attack" else "after_" + String(id)
				last_told = int(RotSerpent.mv(id).get("tell_f", 0)) >= 30
		if is_instance_valid(hero):
			hp_seen = hero.hp
		n_contact = boss.r63_contact_log.size()
		if bool(bot.get(&"died")):
			break
		if boss.state in [&"kill", &"spare", &"done", &"plea"]:
			break
	var won: bool = boss.state in [&"kill", &"spare", &"done", &"plea"]
	var tot: float = float(maxi(1, ph[1] + ph[2]))
	var cby: Dictionary = {}
	for c: Dictionary in boss.r63_contact_log:
		var key: String = String(c["state"]) + ":" + String(c["move"]) + (":s%d" % int(c.get("sub", -1)) if String(c["state"]) == "attack" else ":after_%s:f%d" % [String(c.get("last", "")), int(c.get("state_f", 0)) / 30 * 30]) + ":b" + str(int(c["bead"]))
		cby[key] = int(cby.get(key, 0)) + 1
	var res: Dictionary = {"result": "won" if won else ("died" if bool(bot.get(&"died")) else "timeout"),
		"seconds": snappedf(float(f - maxi(start, 0)) / 60.0, 0.1), "phase": boss.phase, "boss_hp_left_pct": roundi(100.0 * float(boss.health.hp) / float(hp0)),
		"phase_share": [snappedf(float(ph[1]) / tot, 0.01), snappedf(float(ph[2]) / tot, 0.01)], "phase_min": snappedf(minf(float(ph[1]), float(ph[2])) / tot, 0.01),
		"hurt_by": bot.get(&"hurt_by"), "contact_hits": boss.r63_contact_log.size(), "contact_by": cby, "contacts": boss.r63_contact_log.map(func(c: Dictionary) -> String: return "%s/%s/s%d/f%d/b%d/%s/vx%d/dy%d" % [String(c["state"]), String(c.get("move", "")) if String(c["state"]) == "attack" else String(c.get("last", "")), int(c.get("sub", -1)), int(c.get("state_f", 0)), int(c["bead"]), "air" if bool(c.get("air", false)) else "floor", int(c.get("vx", 0)), int(c.get("dy", 0))]), "killed_by": last_src if not won else "", "kill_told": last_told, "seed": seed_v}
	await _end(r)
	return res


# ------------------------------------------------------------------ the cheese probes (MOMENTS_serpent.md section 1)
func _hero_rect(hero: Hero) -> Rect2:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero" and hb.is_inside_tree():
			return hb.global_rect()
	return Rect2(hero.global_position - Vector2(8, 40), Vector2(16, 40))


## ticks this tick where his body overlaps a bead that shows above the floor
func _touching(hero: Hero, boss: RotSerpent) -> bool:
	var hr: Rect2 = _hero_rect(hero)
	for i: int in boss.n_seg:
		var p: Vector2 = boss.seg_pos[i]
		if p.y >= boss.floor_y - 2.0:
			continue
		var rr: float = boss.seg_r[i] * 0.82
		var rect: Rect2 = Rect2(p - Vector2(rr, rr), Vector2(rr, rr) * 2.0)
		if rect.end.y > boss.floor_y:
			rect.size.y = maxf(0.0, boss.floor_y - rect.position.y)
		if rect.size.y > 0.0 and rect.intersects(hr):
			return true
	return false


func _cheese() -> void:
	var st: Array = await _stage(seed0)
	var r: Node2D = st[0]
	var hero: Hero = st[1]
	var boss: RotSerpent = st[2]
	if probe == "KILLFILM":
		# B6's kill beat on the serpent, filmed (windowed runs only): the fight starts, its own kill start, a still every 4 ticks
		var f0: int = 0
		while not boss.started and f0 < 600:
			await get_tree().physics_frame
			f0 += 1
		for _w: int in 30:
			await get_tree().physics_frame
		boss.call(&"_begin_kill")
		var dir: String = ProjectSettings.globalize_path("res://proofs/r63/b/serpent_kill")
		DirAccess.make_dir_recursive_absolute(dir)
		for k: int in 30:
			for _t: int in 4:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png("%s/k%03d.png" % [dir, k * 4])
		print("R63B KILLFILM %s beat_log=%s" % [dir, JSON.stringify(R63BKillBeat.log)])
		await _end(r)
		return
	var big: bool = probe in ["S1", "S2", "S3", "S6", "S7"]
	var s6_up: bool = false
	var dealt_at_6: int = -1
	var ledge: Rect2 = Rect2()
	if probe == "S7":
		# the critic's S5: a root ledge (rooms/boss/forest_boss.gd WIDE_PLATFORMS[--ledge]); he is placed ON it (a stance probe, not a route: said in ITER_B)
		var li: int = 6
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--ledge="):
				li = int(a.substr(8))
		ledge = (r.get_script().get_script_constant_map()["WIDE_PLATFORMS"] as Array)[li] as Rect2
		hero.global_position = Vector2(ledge.get_center().x, ledge.position.y - 1.0)
		hero.velocity = Vector2.ZERO
	var hp_boss0: int = boss.health.hp
	hero.max_hp = 99 if big else hero_hp
	hero.hp = hero.max_hp
	var f: int = 0
	var touch_f: int = 0
	var episodes: int = 0
	var was_touch: bool = false
	var lost: int = 0
	var hp_prev: int = hero.hp
	var dur: int = {"S1": 60 * 60, "S2": 60 * 60, "S3": 90 * 60, "S4": 240 * 60, "S6": 60 * 60, "S7": 120 * 60}.get(probe, 3600)
	var dir: float = 1.0
	var stand_x: float = (boss.bounds.x + boss.bounds.y) * 0.5
	if probe == "S3":
		stand_x = boss.bounds.x + 24.0
	var died: bool = false
	Events.hero_died.connect(func(_p: Vector2) -> void: died = true)
	while not boss.started and f < 600:
		await get_tree().physics_frame
		f += 1
	f = 0
	while f < dur:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(hero) or not is_instance_valid(boss):
			died = true
			break
		if probe in ["S1", "S2", "S6"]:
			boss.gap_f = maxi(boss.gap_f, 30)  # it only SWIMS: the walk-through, not a move, is what is measured
		for a: StringName in [&"move_left", &"move_right", &"jump", &"attack_a"]:
			Input.action_release(a)
		match probe:
			"S1":
				if hero.global_position.x > boss.bounds.y - 30.0:
					dir = -1.0
				elif hero.global_position.x < boss.bounds.x + 30.0:
					dir = 1.0
				Input.action_press(&"move_right" if dir > 0.0 else &"move_left")
			"S2", "S3":
				var dx: float = stand_x - hero.global_position.x
				if absf(dx) > 6.0:
					Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
			"S4":
				var dx2: float = stand_x - hero.global_position.x
				if absf(dx2) > 6.0:
					Input.action_press(&"move_right" if dx2 > 0.0 else &"move_left")
				hero.input.mouse_override = boss.head + boss.hdir * RotSerpent.HEAD_AHEAD
				if f % 3 != 0:
					Input.action_press(&"attack_a")
				if f % 40 < 14:
					Input.action_press(&"jump")
			"S6":
				# the critic's S1: stand at a hump's RISING foot (where the head last rose) and swing at the beads coming up
				var up_now: bool = boss.head.y < boss.floor_y - 2.0
				if up_now and not s6_up:
					stand_x = boss.head.x
				s6_up = up_now
				var d6: float = stand_x - hero.global_position.x
				if absf(d6) > 6.0:
					Input.action_press(&"move_right" if d6 > 0.0 else &"move_left")
				hero.input.mouse_override = Vector2(stand_x, boss.floor_y - 20.0)
				if f % 2 == 0:
					Input.action_press(&"attack_a")
			"S7":
				var lx: float = ledge.get_center().x - hero.global_position.x
				if absf(lx) > 20.0 and hero.is_on_floor():
					Input.action_press(&"move_right" if lx > 0.0 else &"move_left")
				if boss.head.y < boss.floor_y - 4.0:
					hero.input.mouse_override = boss.head + boss.hdir * RotSerpent.HEAD_AHEAD
					if f % 2 == 0:
						Input.action_press(&"attack_a")
		var t: bool = _touching(hero, boss)
		if t:
			touch_f += 1
			if not was_touch:
				episodes += 1
		was_touch = t
		if hero.hp < hp_prev:
			lost += hp_prev - hero.hp
			if lost >= 6 and dealt_at_6 < 0:
				dealt_at_6 = roundi(100.0 * float(hp_boss0 - boss.health.hp) / float(boss.health.max_hp))  # a 6-HP hero (the arrival) would be dead here
		hp_prev = hero.hp
		if hero.hp < 20 and big:
			hero.hp = 99
			hp_prev = 99
		if died or boss.state in [&"kill", &"plea", &"done"]:
			break
	var bv: bool = is_instance_valid(boss)
	var won: bool = bv and boss.state in [&"kill", &"plea", &"done"]
	var res: Dictionary = {"row": R63BBoss.on(), "seconds": snappedf(float(f) / 60.0, 0.1), "touch_ticks": touch_f, "touch_episodes": episodes, "hp_lost": lost,
		"contact_hits": boss.r63_contact_log.size() if bv else -1, "camp_log": boss.camp_log if bv else [], "boss_state": String(boss.state) if bv else "freed",
		"boss_hp_left_pct": roundi(100.0 * float(boss.health.hp) / float(boss.health.max_hp)) if bv else -1, "died": died,
		"dealt_pct": roundi(100.0 * float(hp_boss0 - boss.health.hp) / float(boss.health.max_hp)) if bv else -1, "weapon": String(hero.combat.weapon) if is_instance_valid(hero) else "",
		"dealt_pct_when_6_lost": dealt_at_6, "on_ledge_end": is_instance_valid(hero) and probe == "S7" and absf(hero.global_position.y - ledge.position.y) < 4.0}
	var red: bool = false
	match probe:
		"S1", "S2":
			red = episodes > 0 and bv and boss.r63_contact_log.size() == 0  # he touched the body and it cost nothing
		"S6":
			red = lost == 0
		"S3":
			red = lost < 2
		"S4":
			red = won
		"S7":
			red = won and dealt_at_6 < 0  # the boss died before a 6-HP hero (the arrival) standing there would have
	print("R63B CHEESE %s %s %s" % [probe, "RED" if red else "GREEN", JSON.stringify(res)])
	await _end(r)


# ------------------------------------------------------------------ Run 64 B: the no-input probe (BOSSES > R64 CONTACT)
## He stands still (NO input at all) at a spot for 90 s with 99 HP: every HP loss is logged with its tick and source (contact = R64Contact's log grew).
## GREEN: the body hurts (>= 1 contact touch), two contact touches never closer than the grace (iframes_f), two losses of ANY source never closer than
## the shortest grace (the hero's own hurt grace), and he is never held: afterwards 120 ticks of walking away moves him >= 60 px.
func _noinput() -> void:
	var st: Array = await _stage(seed0)
	var r: Node2D = st[0]
	var hero: Hero = st[1]
	var boss: RotSerpent = st[2]
	var f: int = 0
	while not boss.started and f < 900:
		await get_tree().physics_frame
		f += 1
	match spot:
		"wall":
			hero.global_position.x = boss.bounds.x + 24.0
		"rise":
			hero.global_position.x = boss.head.x
		_:
			hero.global_position.x = (boss.bounds.x + boss.bounds.y) * 0.5
	hero.velocity = Vector2.ZERO
	hero.max_hp = 99
	hero.hp = 99
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down"]:
		Input.action_release(a)
	var hp_prev: int = hero.hp
	var losses: Array[Dictionary] = []
	var n_log: int = boss.r64.log.size()
	var overlap_run: int = 0
	var overlap_max: int = 0
	var n_c: int = 0
	f = 0
	while f < 90 * 60:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(hero) or not is_instance_valid(boss):
			break
		var t: bool = _touching(hero, boss)
		overlap_run = overlap_run + 1 if t else 0
		overlap_max = maxi(overlap_max, overlap_run)
		if hero.hp < hp_prev:
			var src: String = "contact" if boss.r64.log.size() > n_log else (String(boss.attack_id) if boss.state == &"attack" else "after_" + String(boss.last_attack))
			losses.append({"f": f, "lost": hp_prev - hero.hp, "src": src})
			if src == "contact":
				n_c += 1
		n_log = boss.r64.log.size()
		hp_prev = hero.hp
		if hero.hp < 30:
			hero.hp = 99
			hp_prev = 99
		if boss.state in [&"kill", &"plea", &"done"]:
			break
	var gap_c: int = 99999
	var gap_any: int = 99999
	var last_c: int = -1
	for i: int in losses.size():
		if i > 0:
			gap_any = mini(gap_any, int(losses[i]["f"]) - int(losses[i - 1]["f"]))
		if String(losses[i]["src"]) == "contact":
			if last_c >= 0:
				gap_c = mini(gap_c, int(losses[i]["f"]) - last_c)
			last_c = int(losses[i]["f"])
	# can he leave? walk away from the head for 120 ticks
	var x0: float = hero.global_position.x
	var away: StringName = &"move_left" if boss.head.x > x0 else &"move_right"
	for _k: int in 120:
		Input.action_press(away)
		await get_tree().physics_frame
	Input.action_release(away)
	var moved: float = absf(hero.global_position.x - x0)
	var grace: int = int(R64Contact.cfg(&"rot_serpent").get("iframes_f", 60))
	var hurt_grace: int = HeroFeel.hurt_iframes_f()
	var green: bool = n_c >= 1 and gap_c >= grace and gap_any >= mini(grace, hurt_grace) and moved >= 60.0
	var res: Dictionary = {"r64": R64Contact.on(), "spot": spot, "seconds": snappedf(float(f) / 60.0, 0.1), "losses": losses.size(), "contact_touches": n_c,
		"min_gap_contact_f": gap_c, "min_gap_any_f": gap_any, "grace_f": grace, "hero_hurt_grace_f": hurt_grace, "overlap_max_f": overlap_max,
		"refused_f": boss.r64.refused, "escape_px": roundi(moved), "by": losses.map(func(d: Dictionary) -> String: return String(d["src"]))}
	print("R64B PROBE N %s %s" % ["GREEN" if green else "RED", JSON.stringify(res)])
	await _end(r)


## Run 64 B: a touch filmed (windowed, silent): no input in the arena's middle, the frames every 2 ticks kept in a ring; at the first touch that costs
## HP the 12 frames before it and 24 after it (every 3 ticks: the push and the grace's blink) go to proofs/<run>/b/serpent_touch/.
func _touchfilm() -> void:
	var st: Array = await _stage(seed0)
	var r: Node2D = st[0]
	var hero: Hero = st[1]
	var boss: RotSerpent = st[2]
	var f: int = 0
	while not boss.started and f < 900:
		await get_tree().physics_frame
		f += 1
	hero.global_position.x = (boss.bounds.x + boss.bounds.y) * 0.5
	hero.max_hp = 99
	hero.hp = 99
	var dir: String = ProjectSettings.globalize_path("res://proofs/%s/b/serpent_touch" % OS.get_environment("CALAMITY_RUN_DIR"))
	DirAccess.make_dir_recursive_absolute(dir)
	var ring: Array[Image] = []
	var ring_c: Array[Vector2] = []
	var n0: int = boss.r64.log.size()
	f = 0
	while f < 60 * 60:
		await get_tree().physics_frame
		f += 1
		hero.hp = maxi(hero.hp, 50)
		if f % 2 == 0:
			await RenderingServer.frame_post_draw
			ring.append(get_viewport().get_texture().get_image())
			ring_c.append(get_viewport().get_canvas_transform() * hero.global_position)
			if ring.size() > 12:
				ring.pop_front()
				ring_c.pop_front()
		if boss.r64.log.size() > n0:
			break
	var at: Dictionary = boss.r64.log[boss.r64.log.size() - 1] if boss.r64.log.size() > n0 else {}
	for i: int in ring.size():
		ColliderDump.to_srgb8(ring[i]).save_png("%s/a%02d.png" % [dir, i])
	var cs: Array = []
	for k: int in 24:
		for _t: int in 3:
			await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png("%s/b%02d.png" % [dir, k])
		cs.append([roundi((get_viewport().get_canvas_transform() * hero.global_position).x), roundi((get_viewport().get_canvas_transform() * hero.global_position).y), hero.hurt_iframes])
	print("R64B TOUCHFILM %s %s" % [dir, JSON.stringify({"touch": at, "ring_hero_screen": ring_c.map(func(v: Vector2) -> Array: return [roundi(v.x), roundi(v.y)]), "after": cs})])
	await _end(r)


## Run 64 B (GG live 09:0x: "all the bosses need a constant active hitbox make sure it works"): the STATE TABLE. The fight runs with no bot; whenever
## he is not invulnerable the probe STEPS him into a body part (rotating over the parts: beads and the head), so every state the serpent passes through
## is tried. At 70 s its health is set to 45 % (the ignite, phase 2). Per state key (state:move:sub): ticks, ticks with a body above the floor, step-ins,
## touches that cost, and the closest two touches (>= the grace). GREEN: every key with a body above the floor has >= 1 touch, no two losses of any
## source inside the grace after a touch.
func _states() -> void:
	var st: Array = await _stage(seed0)
	var r: Node2D = st[0]
	var hero: Hero = st[1]
	var boss: RotSerpent = st[2]
	var f: int = 0
	while not boss.started and f < 900:
		await get_tree().physics_frame
		f += 1
	hero.max_hp = 99
	hero.hp = 99
	var table: Dictionary = {}
	var n_log: int = boss.r64.log.size()
	var hp_prev: int = hero.hp
	var last_touch: int = -99999
	var inside_grace_losses: int = 0
	var gap_min: int = 99999
	var steps: int = 0
	var grace: int = int(R64Contact.cfg(&"rot_serpent").get("iframes_f", 60))
	var touched_now: Dictionary = {}  ## keys touched so far (from the boss's own log)
	var forced: int = 0  ## coverage: a key not yet touched ends his grace early (those touches are kept out of the gap measure)
	var forced_since: bool = false
	f = 0
	while f < 140 * 60:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(hero) or not is_instance_valid(boss):
			break
		if f == 70 * 60 and boss.phase < 2:
			boss.health.hp = roundi(float(boss.health.max_hp) * 0.45)
			while boss.state == &"attack":
				await get_tree().physics_frame
				f += 1
			boss.call(&"_begin_ignite")
		var key: String = String(boss.state) + (":" + String(boss.attack_id) + ":s%d" % boss.sub if boss.state == &"attack" else "")
		var row: Dictionary = table.get(key, {"ticks": 0, "body": 0, "steps": 0, "touches": 0}) as Dictionary
		row["ticks"] = int(row["ticks"]) + 1
		var parts: Array[Rect2] = boss.r64_parts()
		if not parts.is_empty():
			row["body"] = int(row["body"]) + 1
		if boss.r63_contact_log.size() > 0:
			var lc: Dictionary = boss.r63_contact_log[boss.r63_contact_log.size() - 1]
			touched_now[String(lc["state"]) + (":" + String(lc["move"]) + ":s%d" % int(lc.get("sub", -1)) if String(lc["state"]) == "attack" else "")] = true
		if hero.hp < hp_prev:
			if boss.r64.log.size() > n_log:
				if last_touch > -99999 and not forced_since:
					gap_min = mini(gap_min, f - last_touch)
				last_touch = f
				forced_since = false
			elif f - last_touch < grace and not forced_since:
				inside_grace_losses += 1
		n_log = boss.r64.log.size()
		hp_prev = hero.hp
		if hero.hp < 30:
			hero.hp = 99
			hp_prev = 99
		if not parts.is_empty() and not touched_now.has(key) and hero.hurt_iframes and not hero.dash_iframes and hero.state != &"hurt":
			hero.hurt_iframes = false  # coverage only: this state has not been touched yet
			hero._hurt_safe_until = -1
			forced += 1
			forced_since = true
		if not parts.is_empty() and not hero.invulnerable and hero.state != &"hurt":
			var pr: Rect2 = parts[steps % parts.size()]
			var hr: Rect2 = R64Contact.hero_rect(hero)
			hero.global_position += pr.get_center() - hr.get_center()
			hero.velocity = Vector2.ZERO
			steps += 1
			row["steps"] = int(row["steps"]) + 1
			row["touch_t"] = f
		table[key] = row
		if boss.state in [&"kill", &"plea", &"done"]:
			break
	# a touch is counted in the key where the step was made (the rule acts on the boss's next tick)
	var touched_keys: Dictionary = {}
	for c: Dictionary in boss.r63_contact_log:
		if not bool(c.get("r64", false)):
			continue
		var k: String = String(c["state"]) + (":" + String(c["move"]) + ":s%d" % int(c.get("sub", -1)) if String(c["state"]) == "attack" else "")
		touched_keys[k] = int(touched_keys.get(k, 0)) + 1
	var missing: Array[String] = []
	var lines: Array[String] = []
	var keys: Array = table.keys()
	keys.sort()
	for k: Variant in keys:
		var rw: Dictionary = table[k] as Dictionary
		var tc: int = int(touched_keys.get(String(k), 0))
		lines.append("%s ticks=%d body=%d steps=%d touches=%d" % [String(k), int(rw["ticks"]), int(rw["body"]), int(rw["steps"]), tc])
		if int(rw["body"]) >= 6 and tc == 0:  # a state shorter than 6 ticks is below the probe's resolution (its touch lands in the next key): listed, not judged
			missing.append(String(k))
	var green: bool = missing.is_empty() and inside_grace_losses == 0 and gap_min >= grace  # missing: a state with a body above the floor never touched
	for l: String in lines:
		print("R64B STATE " + l)
	print("R64B PROBE STATES %s %s" % ["GREEN" if green else "RED", JSON.stringify({"r64": R64Contact.on(), "seconds": snappedf(float(f) / 60.0, 0.1),
		"touches": boss.r64.touches, "steps": steps, "min_gap_touch_f": gap_min, "losses_inside_grace": inside_grace_losses, "keys": table.size(),
		"stepped_but_untouched": missing, "phase": boss.phase, "coverage_grace_ends": forced})])
	await _end(r)
