extends Node
## Run 64 lane B: Rimefang under BOSSES > R64 CONTACT (the den, arena49, its own user://, headless, fixed 60 fps, real damage, 99 HP).
##   --probe=N --spot=mid|wall|near   no input at all for 90 s: every HP loss with its source; GREEN = >= 1 body touch, two touches never closer than the
##                                    grace, two losses of any source never closer than the shorter grace, then 120 ticks of walking away move him >= 60 px
##   --probe=STATES                   the state table: whenever he is not invulnerable he is STEPPED into her drawn body (the first spot of her drawing
##                                    that shares >= drawn_px with his); phases 2 and 3 forced at 60 s and 120 s; per state key (state:fsm:move): ticks,
##                                    steps, touches; GREEN = every key stepped >= 6 ticks is touched, no loss inside a grace
##   --r64=0|1                        pins the row (R64Contact.force)
## Prints "R64B PROBE <probe> GREEN|RED {numbers}" (and "R64B STATE ..." lines).

const ARENA49: String = "res://rooms/snow/boss49/arena49.tscn"
var probe: String = "N"
var spot: String = "mid"
var r64: int = 1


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
		elif a.begins_with("--spot="):
			spot = a.substr(7)
		elif a.begins_with("--r64="):
			r64 = int(a.substr(6))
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
	R63BBoss.force = 1
	R63BBoss._d = {}
	R64Contact.force = r64
	R64Contact._d = {}
	Rimefang.result_memory = &""
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)


func _key(boss: RimefangR46) -> String:
	var k: String = String(boss.state)
	if boss.fsm != null:
		k += ":" + String(boss.fsm.name_now())
	var id: String = String(boss.cur.get("id", ""))
	if id != "":
		k += ":" + id
	return k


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
	hero.relics.set_on(&"line", true)
	var f: int = 0
	while (boss == null or not boss.started) and f < 1200:
		await get_tree().physics_frame
		f += 1
		if Beats.is_playing():
			Beats.skip()
	hero.max_hp = 99
	hero.hp = 99
	if probe == "STATES":
		await _states(r, hero, boss)
	else:
		await _noinput(r, hero, boss)
	r.queue_free()


func _noinput(_r: Node2D, hero: Hero, boss: RimefangR46) -> void:
	match spot:
		"near":
			hero.global_position.x = boss.global_position.x + 90.0
		"wall":
			hero.global_position.x = boss.floor_rect_left() + 30.0 if boss.has_method(&"floor_rect_left") else hero.global_position.x
	var hp_prev: int = hero.hp
	var losses: Array[Dictionary] = []
	var n_log: int = boss.r64.log.size()
	var f: int = 0
	while f < 90 * 60:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(hero) or not is_instance_valid(boss):
			break
		if hero.hp < hp_prev:
			losses.append({"f": f, "src": "contact" if boss.r64.log.size() > n_log else "move:" + String(boss.cur.get("id", boss.state))})
		n_log = boss.r64.log.size()
		hp_prev = hero.hp
		if hero.hp < 30:
			hero.hp = 99
			hp_prev = 99
		if boss.state in [&"plea", &"kill", &"done"]:
			break
	var gap_c: int = 99999
	var gap_any: int = 99999
	var last_c: int = -1
	var n_c: int = 0
	for i: int in losses.size():
		if i > 0:
			gap_any = mini(gap_any, int(losses[i]["f"]) - int(losses[i - 1]["f"]))
		if String(losses[i]["src"]) == "contact":
			n_c += 1
			if last_c >= 0:
				gap_c = mini(gap_c, int(losses[i]["f"]) - last_c)
			last_c = int(losses[i]["f"])
	var x0: float = hero.global_position.x
	var away: StringName = &"move_left" if boss.global_position.x > x0 else &"move_right"
	for _k: int in 120:
		Input.action_press(away)
		await get_tree().physics_frame
	Input.action_release(away)
	var moved: float = absf(hero.global_position.x - x0)
	var grace: int = int(R64Contact.cfg(&"rimefang").get("iframes_f", 60))
	var green: bool = n_c >= 1 and gap_c >= grace and gap_any >= mini(grace, HeroFeel.hurt_iframes_f()) and moved >= 60.0
	print("R64B PROBE N %s %s" % ["GREEN" if green else "RED", JSON.stringify({"boss": "rimefang", "r64": R64Contact.on(), "spot": spot, "losses": losses.size(),
		"contact_touches": n_c, "min_gap_contact_f": gap_c, "min_gap_any_f": gap_any, "grace_f": grace, "refused_f": boss.r64.refused,
		"escape_px": roundi(moved), "by": losses.map(func(d: Dictionary) -> String: return String(d["src"]))})])


func _states(r: Node2D, hero: Hero, boss: RimefangR46) -> void:
	var table: Dictionary = {}
	var touched: Dictionary = {}
	var n_log: int = boss.r64.log.size()
	var hp_prev: int = hero.hp
	var last_touch: int = -99999
	var inside: int = 0
	var gap_min: int = 99999
	var forced: int = 0
	var forced_since: bool = false
	var steps: int = 0
	var min_px: int = int(R64Contact.cfg(&"rimefang").get("drawn_px", 12))
	var grace: int = int(R64Contact.cfg(&"rimefang").get("iframes_f", 60))
	var f: int = 0
	var key_prev: String = ""
	while f < 180 * 60:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(hero) or not is_instance_valid(boss):
			break
		if (f == 60 * 60 and boss.phase < 2) or (f == 120 * 60 and boss.phase < 3):
			# the phase change as a blow lands it: health under the threshold, then one blow through the boss's own hit
			boss.health.hp = roundi(float(boss.health.max_hp) * (0.6 if f < 100 * 60 else 0.3))
			var info: HitInfo = HitInfo.new()
			info.damage = 1
			info.team = &"hero"
			boss.call(&"_on_hit", info)
			if r.has_method(&"set_phase"):
				r.call(&"set_phase", 2 if f < 100 * 60 else 3)
		var key: String = _key(boss)
		var row: Dictionary = table.get(key, {"ticks": 0, "steps": 0}) as Dictionary
		row["ticks"] = int(row["ticks"]) + 1
		if boss.r64.log.size() > n_log:
			touched[key_prev] = int(touched.get(key_prev, 0)) + 1  # the step was made in the previous tick's key
		if hero.hp < hp_prev:
			if boss.r64.log.size() > n_log:
				if last_touch > -99999 and not forced_since:
					gap_min = mini(gap_min, f - last_touch)
				last_touch = f
				forced_since = false
			elif f - last_touch < grace and not forced_since:
				inside += 1
		n_log = boss.r64.log.size()
		hp_prev = hero.hp
		if hero.hp < 30:
			hero.hp = 99
			hp_prev = 99
		var live: bool = boss.r64_live()
		if live and not touched.has(key) and hero.hurt_iframes and not hero.dash_iframes and hero.state != &"hurt":
			hero.hurt_iframes = false  # coverage only: this state has not been touched yet (kept out of the gap number)
			hero._hurt_safe_until = -1
			forced += 1
			forced_since = true
		if live and not hero.invulnerable and hero.state != &"hurt":
			var dr: Rect2 = DrawnOverlap.drawn_rect(boss.visual)
			if dr.has_area():
				var hr: Rect2 = R64Contact.hero_rect(hero)
				var p0: Vector2 = hero.global_position
				var ok: bool = false
				for off: Vector2 in [Vector2.ZERO, Vector2(-20, 0), Vector2(20, 0), Vector2(0, 16), Vector2(-36, 10), Vector2(36, 10), Vector2(0, -16)]:
					hero.global_position = p0 + (dr.get_center() + off - hr.get_center())
					if DrawnOverlap.shared(boss.visual, hero) >= min_px:
						ok = true
						break
				if ok:
					hero.velocity = Vector2.ZERO
					steps += 1
					row["steps"] = int(row["steps"]) + 1
				else:
					hero.global_position = p0
		table[key] = row
		key_prev = key
		if boss.state in [&"plea", &"kill", &"done"]:
			break
	var missing: Array[String] = []
	var keys: Array = table.keys()
	keys.sort()
	for k: Variant in keys:
		var rw: Dictionary = table[k] as Dictionary
		var tc: int = int(touched.get(String(k), 0))
		print("R64B STATE %s ticks=%d steps=%d touches=%d" % [String(k), int(rw["ticks"]), int(rw["steps"]), tc])
		if int(rw["steps"]) >= 6 and tc == 0:
			missing.append(String(k))
	var green: bool = missing.is_empty() and inside == 0 and gap_min >= grace
	print("R64B PROBE STATES %s %s" % ["GREEN" if green else "RED", JSON.stringify({"boss": "rimefang", "r64": R64Contact.on(), "seconds": snappedf(float(f) / 60.0, 0.1),
		"touches": boss.r64.touches, "steps": steps, "min_gap_touch_f": gap_min, "losses_inside_grace": inside, "keys": table.size(),
		"stepped_but_untouched": missing, "phase": boss.phase, "coverage_grace_ends": forced, "refused_f": boss.r64.refused})])
