extends Node
## Run 64 lane B: Desire's three forms under BOSSES > R64 CONTACT (the finale by checkpoint: 1 the Hall's tall form, 2 the Cloister's crawl, 3 the Fall's
## winged form; beats skipped; its AI on; headless, fixed 60 fps, 99 HP, its own user://). Per form: N = 45 s with NO input (every loss and its source;
## GREEN = >= 1 touch or none possible, touches never closer than the grace, then 120 ticks of walking away move him >= 40 px), then STATES = 45 s where
## he is stepped into its drawn body whenever he is not invulnerable (per state: steps, touches). Prints "R64B DESIRE <form> N|STATES GREEN|RED {...}".

const FINALE: String = "res://rooms/finale/finale.tscn"
var r64: int = 1


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r64="):
			r64 = int(a.substr(6))
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
	Engine.max_fps = 0
	await get_tree().process_frame
	for cp: int in [1, 2, 3]:
		await _form(cp)
	get_tree().quit(0)


func _form(cp: int) -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R63Scope.register_f2()
	R64Contact.force = r64
	R64Contact._d = {}
	R63ZLast.reset_for_test()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	var room: FinaleRoom = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	get_tree().root.add_child(room)
	get_tree().current_scene = room
	for _k: int in 60:
		await get_tree().physics_frame
		if Beats.is_playing():
			Beats.skip()
	var hero: Hero = room.hero
	var d: DesireFinale = room.desire as DesireFinale
	var form: String = ["", "tall", "crawl", "sky"][cp]
	if hero == null or d == null:
		print("R64B DESIRE %s N RED {\"error\": \"no hero or desire\"}" % form)
		room.free()
		return
	hero.max_hp = 99
	hero.hp = 99
	var grace: int = int(R64Contact.cfg(&"desire").get("iframes_f", 60))
	# N: no input
	var hp_prev: int = hero.hp
	var losses: Array[Dictionary] = []
	var n_log: int = d.r64.log.size()
	var states_seen: Dictionary = {}
	for f: int in 45 * 60:
		await get_tree().physics_frame
		if not is_instance_valid(hero) or not is_instance_valid(d):
			break
		states_seen[String(d.state)] = true
		if hero.hp < hp_prev:
			losses.append({"f": f, "src": "contact" if d.r64.log.size() > n_log else "move:" + String(d.state)})
		n_log = d.r64.log.size()
		hp_prev = hero.hp
		if hero.hp < 30:
			hero.hp = 99
			hp_prev = 99
	var gap_c: int = 99999
	var last_c: int = -1
	var n_c: int = 0
	for e: Dictionary in losses:
		if String(e["src"]) == "contact":
			n_c += 1
			if last_c >= 0:
				gap_c = mini(gap_c, int(e["f"]) - last_c)
			last_c = int(e["f"])
	var x0: float = hero.global_position.x
	var away: StringName = &"move_left" if d.global_position.x > x0 else &"move_right"
	for _k: int in 120:
		Input.action_press(away)
		await get_tree().physics_frame
	Input.action_release(away)
	var moved: float = absf(hero.global_position.x - x0)
	if moved < 40.0:  # a wall on that side: the other way (he is held only if neither way moves him)
		var x1: float = hero.global_position.x
		var back: StringName = &"move_right" if away == &"move_left" else &"move_left"
		for _k2: int in 120:
			Input.action_press(back)
			await get_tree().physics_frame
		Input.action_release(back)
		moved = maxf(moved, absf(hero.global_position.x - x1))
	var green_n: bool = gap_c >= grace and moved >= 40.0
	print("R64B DESIRE %s N %s %s" % [form, "GREEN" if green_n else "RED", JSON.stringify({"r64": R64Contact.on(), "losses": losses.size(), "contact_touches": n_c,
		"min_gap_contact_f": gap_c, "grace_f": grace, "escape_px": roundi(moved), "states": states_seen.keys(), "refused_f": d.r64.refused})])
	# STATES: stepped into the drawn body
	var table: Dictionary = {}
	var touched: Dictionary = {}
	var key_prev: String = ""
	var last_t: int = -99999
	var gap_s: int = 99999
	var inside: int = 0
	n_log = d.r64.log.size()
	hp_prev = hero.hp
	var forced: int = 0
	var forced_since: bool = false
	for f: int in 45 * 60:
		await get_tree().physics_frame
		if not is_instance_valid(hero) or not is_instance_valid(d):
			break
		var key: String = String(d.state)
		var row: Dictionary = table.get(key, {"ticks": 0, "steps": 0}) as Dictionary
		row["ticks"] = int(row["ticks"]) + 1
		if d.r64.log.size() > n_log:
			touched[key_prev] = int(touched.get(key_prev, 0)) + 1
		if hero.hp < hp_prev:
			if d.r64.log.size() > n_log:
				if last_t > -99999 and not forced_since:
					gap_s = mini(gap_s, f - last_t)
				last_t = f
				forced_since = false
			elif f - last_t < grace and not forced_since:
				inside += 1
		n_log = d.r64.log.size()
		hp_prev = hero.hp
		if hero.hp < 30:
			hero.hp = 99
			hp_prev = 99
		if not touched.has(key) and hero.hurt_iframes and not hero.dash_iframes and hero.state != &"hurt":
			hero.hurt_iframes = false  # coverage only (kept out of the gap number)
			hero._hurt_safe_until = -1
			forced += 1
			forced_since = true
		if not hero.invulnerable and hero.state != &"hurt":
			var dr: Rect2 = DrawnOverlap.drawn_rect(d)
			if dr.has_area():
				var hr: Rect2 = R64Contact.hero_rect(hero)
				var p0: Vector2 = hero.global_position
				var ok: bool = false
				for off: Vector2 in [Vector2.ZERO, Vector2(-20, 0), Vector2(20, 0), Vector2(0, 16), Vector2(0, -16), Vector2(-36, 10), Vector2(36, 10)]:
					hero.global_position = p0 + (dr.get_center() + off - hr.get_center())
					if DrawnOverlap.shared(d, hero) >= 12:
						ok = true
						break
				if ok:
					hero.velocity = Vector2.ZERO
					row["steps"] = int(row["steps"]) + 1
				else:
					hero.global_position = p0
		table[key] = row
		key_prev = key
	var missing: Array[String] = []
	for k: Variant in table.keys():
		var rw: Dictionary = table[k] as Dictionary
		var tc: int = int(touched.get(String(k), 0))
		print("R64B DESIRE %s STATE %s ticks=%d steps=%d touches=%d" % [form, String(k), int(rw["ticks"]), int(rw["steps"]), tc])
		if int(rw["steps"]) >= 6 and tc == 0:
			missing.append(String(k))
	var green_s: bool = missing.is_empty() and inside == 0 and gap_s >= grace and d.r64.touches > 0
	print("R64B DESIRE %s STATES %s %s" % [form, "GREEN" if green_s else "RED", JSON.stringify({"touches": d.r64.touches, "min_gap_touch_f": gap_s,
		"losses_inside_grace": inside, "stepped_but_untouched": missing, "coverage_grace_ends": forced})])
	room.free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	await get_tree().physics_frame
