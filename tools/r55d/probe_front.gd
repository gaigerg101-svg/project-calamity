extends Node
## Run 55 lane D (the lead, 23:52: "nothing has yet read the drive from the FRONT"): a deterministic probe, no bot. The hero stands in front of a set at REAL damage
## (hp raised to 99 so every hit of the 600 ticks is counted) and one of three scripted players plays it:
##   a = stands still and does nothing; b = steps back out of reach (45 ticks, away from the threat) right after the first blow that lands, then stands;
##   c = presses F only on a GOLD tell, 4 ticks before its blow (the parry lands and the reward opens).
##   --set=pilgrim: one Frozen Pilgrim 34 px in front of him on flat ground (MoveKit.arena; the Snow's place).
##   --set=pair: W2 c of place44 (the Trooper and the Grenadier; every other enemy removed), the hero at x 6620.
##   --set=tortoise: one Glacier Tortoise 40 px in front on flat ground.
##   --set=exam: W4's exam of place44 (the Kite, the Mule, two Troopers), the hero at x 17080 (the Mule is the threat it measures).
##   python tools/godot_slot.py --timeout 120 -- --headless --fixed-fps 60 --path . res://tools/r55d/probe_front.tscn -- --set=pilgrim --player=a --f2.r55_attack_sets=on
## Prints "R55D PROBE <set> <player> <on|off> {...}": hits, dmg, by (hits per source), driven_px (how far he was pushed from where he stood), strings (started),
## finishers (a string's last step reached), breaks (a string stopped early), gold (gold tells seen), parried, opened (ticks an enemy was open after a parry).

var set_name: String = "pilgrim"
var player: String = "a"
var ticks: int = 600
var pins: Dictionary = {}
var hero: Hero = null
var foes: Array[IchorEnemy] = []
var threat: IchorEnemy = null
var _hits: int = 0
var _dmg: int = 0
var _by: Dictionary = {}
var _hurt_now: bool = false
var verbose: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			set_name = a.substr(6)
		elif a.begins_with("--player="):
			player = a.substr(9)
		elif a == "--verbose=1":
			verbose = true
		elif a.begins_with("--ticks="):
			ticks = int(a.substr(8))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			pins[StringName(kv[0])] = kv[1] in ["true", "on", "1"]
	seed(1)
	await get_tree().process_frame
	HeroHud.card_seen = true
	HeroHud.enabled = false
	GameState.reset()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	for k: StringName in pins.keys():
		F2Tunables.set_value(k, bool(pins[k]))
	SnowEnemies.busy_until = 0
	SnowEnemies.register_f2()
	R55AttackSets.clear()
	Kit.force_active = 1
	Kit.reset_story()
	for k2: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k2)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	Events.hero_hurt.connect(_on_hurt)
	if set_name == "pair" or set_name == "exam":
		WastelandRoom.killed.clear()
		var spot: Vector2 = Vector2(6620.0, 300.0) if set_name == "pair" else Vector2(17080.0, 420.0)
		var kinds_in: Array = ["wl_trooper", "wl_grenadier"] if set_name == "pair" else ["wl_kite", "wl_mule", "wl_trooper"]
		WastelandRoom.entry = spot
		var sc: Node = (load("res://rooms/wasteland/place44.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(sc)
		get_tree().current_scene = sc
		await _phys(40)
		hero = (sc as WastelandRoom).hero
		for e: Node in get_tree().get_nodes_in_group(&"enemies"):
			var ie: IchorEnemy = e as IchorEnemy
			if ie == null:
				continue
			if absf(ie.global_position.x - spot.x) > 600.0 or not (String(ie.enemy_id) in kinds_in):
				ie.queue_free()
			else:
				ie.wake_px = 0.0
				foes.append(ie)
				var threat_kind: String = "wl_trooper" if set_name == "pair" else "wl_mule"
				if String(ie.enemy_id) == threat_kind and (threat == null or absf(ie.global_position.x - spot.x) < absf(threat.global_position.x - spot.x)):
					threat = ie
	else:
		R54Scope.force = 1
		R55Scope.force = 1
		hero = MoveKit.arena(get_tree(), Vector2(0.0, MoveKit.FLOOR_Y), "crisp")
		var path: String = "res://game/enemies/snow/frozen_pilgrim.tscn" if set_name == "pilgrim" else "res://game/enemies/snow/glacier_tortoise.tscn"
		var f: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
		f.position = Vector2(34.0 if set_name == "pilgrim" else 40.0, MoveKit.FLOOR_Y)
		hero.get_parent().add_child(f)
		await _phys(2)
		f.facing = -1
		foes.append(f)
		threat = f
	await _phys(2)
	hero.max_hp = 99
	hero.hp = 99
	hero.invulnerable = false
	hero.facing = 1 if threat != null and threat.global_position.x > hero.global_position.x else -1
	var x0: float = hero.global_position.x
	var away: float = -signf(threat.global_position.x - x0) if threat != null else -1.0
	var driven: float = 0.0
	var strings: int = 0
	var finishers: int = 0
	var breaks: int = 0
	var gold: int = 0
	var opened: int = 0
	var parried0: int = 0
	for e: IchorEnemy in foes:
		parried0 += e.parried_count
	var step_seen: Dictionary = {}  ## enemy -> last r55_step seen in a tell
	var gold_seen: Dictionary = {}
	var back_left: int = -1
	var pressed: bool = false
	var worst_us: int = 0
	var worst_at: String = ""
	var gold_first_us: int = -1
	for t: int in ticks:
		_hurt_now = false
		var t0: int = Time.get_ticks_usec()
		await _phys(1)
		var dt: int = Time.get_ticks_usec() - t0
		var ctx: String = "t%d %s %s" % [t, String(threat.state) if is_instance_valid(threat) else "-", String(threat.tell_kind_now()) if is_instance_valid(threat) else "-"]
		if t > 5 and dt > worst_us:
			worst_us = dt
			worst_at = ctx
		if gold_first_us < 0 and is_instance_valid(threat) and threat.tell_kind_now() == &"gold":
			gold_first_us = dt
		if verbose and dt > 12000:
			print("R55D SLOW %d us at %s" % [dt, ctx])
		# the scripted player
		if player == "b":
			if back_left < 0 and _hits > 0:
				back_left = 45
			if back_left > 0:
				back_left -= 1
				Input.action_press(&"move_right" if away > 0.0 else &"move_left")
			else:
				Input.action_release(&"move_right")
				Input.action_release(&"move_left")
		if pressed:
			Input.action_release(&"parry")
			pressed = false
		for e: IchorEnemy in foes:
			if not is_instance_valid(e) or e.dead:
				continue
			if e.state == &"tell":
				var key: int = e.get_instance_id()
				var st: int = int(e.atk.get("r55_step", -1))
				var tag: String = "%d:%d:%d" % [key, st, t - e.state_f]  # one press per tell (its start tick)
				if e.state_f == 1:
					if st == 0:
						strings += 1
					if bool(e.atk.get("r55_string", false)) and not bool(e.atk.get("r55_next", false)):
						finishers += 1
					if e.tell_kind_now() == &"gold":
						gold += 1
				step_seen[key] = st
				if player == "c" and e.tell_kind_now() == &"gold" and not gold_seen.has(tag) and e.state_f >= maxi(int(e.atk.get("tell_f", 30)), e.min_tell()) - 4:
					gold_seen[tag] = true
					Input.action_press(&"parry")
					pressed = true
					if verbose:
						print("R55D PRESS t=%d dx=%d hero_state=%s step=%d" % [t, int(e.global_position.x - hero.global_position.x), String(hero.state), int(e.atk.get("r55_step", -1))])
			if R54EnemyGold.is_open(e):
				opened += 1
			if (e.state == &"idle" or e.state == &"move") and int(step_seen.get(e.get_instance_id(), -1)) >= 0:
				var last_st: int = int(step_seen[e.get_instance_id()])
				var s: Dictionary = R55AttackSets.set_of(e, StringName(String((R55AttackSets.sets().get("kinds", {}) as Dictionary).get(String(e.enemy_id), {}).get("attack", ""))))
				var n_steps: int = (s.get("string", []) as Array).size()
				if n_steps > 0 and last_st < n_steps - 1 and last_st >= 0:
					breaks += 1
				step_seen[e.get_instance_id()] = -1
		driven = maxf(driven, (hero.global_position.x - x0) * away)
		if hero.hp <= 0:
			break
	Input.action_release(&"parry")
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	var parried: int = -parried0
	for e: IchorEnemy in foes:
		if is_instance_valid(e):
			parried += e.parried_count
	var res: Dictionary = {"hits": _hits, "dmg": _dmg, "by": _by, "driven_px": int(driven), "strings": strings, "finishers": finishers, "breaks": breaks, "gold": gold,
		"parried": parried, "opened_f": opened, "hp": hero.hp, "ticks": ticks,
		"worst_frame_us": worst_us, "worst_at": worst_at, "first_gold_frame_us": gold_first_us}
	print("R55D PROBE %s %s %s %s" % [set_name, player, "on" if bool(pins.get(&"r55_attack_sets", false)) else "off", JSON.stringify(res)])
	get_tree().quit()


func _on_hurt(_pos: Vector2, damage: int) -> void:
	_hits += 1
	_dmg += damage
	var src: String = "other"
	for e: IchorEnemy in foes:
		if is_instance_valid(e) and not e.dead and e.state == &"attack" and e.hitbox.active:
			src = String(e.enemy_id)
	if src == "other":
		for s: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			if is_instance_valid(s):
				src = "shot"
	_by[src] = int(_by.get(src, 0)) + 1
	if verbose:
		for e2: IchorEnemy in foes:
			if is_instance_valid(e2):
				print("R55D HURT f=%d by=%s state=%s step=%d tell=%s dx=%d" % [Engine.get_physics_frames(), src, String(e2.state), int(e2.atk.get("r55_step", -1)), String(e2.atk.get("tell", "-")), int(e2.global_position.x - hero.global_position.x)])


func _phys(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame
