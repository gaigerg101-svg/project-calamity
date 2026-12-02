extends Node
## Run 37 lane E: the PAIRS at person pace (docs/goal37/ENEMIES.md: "pairs cover each other's weakness"). A pair is dropped into Rimefang's hall (a 900 px floor and three planks), the Rimefang
## herself held still and harmless; a rough first-timer bot (22-34 tick reaction the first time a thing is met, 8-16 after, a 35 % / 12 % misread, one attack press in three hesitates) fights it at
## real damage with the sword, the Sapheart's kit + the double jump. Prints hits taken, time to clear and the result per fight.
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r37/e_pairs.tscn -- --pair=wisp+pilgrim --fights=6

const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"
const PATHS: Dictionary = {
	"pilgrim": "res://game/enemies/snow/frozen_pilgrim.tscn", "warden": "res://game/enemies/snow/cairn_warden.tscn", "bell": "res://game/enemies/snow/prayer_bell.tscn",
	"wisp": "res://game/enemies/snow/rime_wisp.tscn", "cub": "res://game/enemies/snow/ichor_cub.tscn",
	"ram": "res://game/enemies/snow/votive_ram.tscn", "stump": "res://game/enemies/snow/rime_stump.tscn",
	"tort": "res://game/enemies/snow/glacier_tortoise.tscn", "lurker": "res://game/enemies/forest/sap_lurker.tscn", "kite": "res://game/enemies/wasteland/flare_kite.tscn",  # Run 42 E
}
const MAX_F: int = 60 * 90

var pair: String = "wisp+pilgrim"
var fights: int = 6
var hero_hp: int = 5
var person: bool = true
var shots_dir: String = ""
var every: int = 90
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hero: Hero = null
var foes: Array[IchorEnemy] = []
var gap_px: float = 140.0
var hold: Dictionary[StringName, int] = {}
var seen: Dictionary[String, int] = {}
var react_at: Dictionary[int, int] = {}
var wrong: Dictionary[int, bool] = {}
var att_start: Dictionary[int, int] = {}  ## Run 40 E: the tick the foe's current attack began (its tell)
var jump_cd: int = 0
var dash_cd: int = 0
var hits: int = 0
var died: bool = false


var helper_mode: bool = false  ## Run 39 E: tools/r38/e_room.gd uses this script as the room bot's fighting brain (its _play); a helper never runs the stage fights


func _ready() -> void:
	if helper_mode:
		return
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--pair="):
			pair = a.substr(7)
		elif a.begins_with("--gap="):
			gap_px = float(a.substr(6))
		elif a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--f2."):  # Run 38 E: pins a row before its enemy registers it (--f2.r38e_snow_ram=true)
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_pins[StringName(kv[0])] = kv[1] == "true"
	await get_tree().process_frame
	var wins: int = 0
	var total_hits: int = 0
	var times: Array[float] = []
	for i: int in fights:
		var res: Dictionary = await _fight(i + 1)
		print("R37E PAIR %s %d %s" % [pair, i + 1, JSON.stringify(res)])
		total_hits += int(res["hits"])
		if String(res["result"]) == "cleared":
			wins += 1
			times.append(float(res["seconds"]))
	times.sort()
	print("R37E PAIRS %s cleared=%d/%d hits_per_fight=%.1f median_s=%.1f hurt_by=%s" % [pair, wins, fights, float(total_hits) / float(fights), times[times.size() / 2] if not times.is_empty() else -1.0, JSON.stringify(hurt_by)])
	get_tree().quit(0)


func _fight(seed_v: int) -> Dictionary:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")  # GG's body in any window (Run 41 P0: "why is it old sprite")
	for k: StringName in f2_pins.keys():  # Run 38 E: the pins go in AFTER clear_for_test (it wipes every row)
		F2Tunables.set_value(k, bool(f2_pins[k]))
	Rimefang.register_f2()
	Rimefang.result_memory = &""
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	rng.seed = seed_v * 7 + 3
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	hero = r.get(&"hero") as Hero
	var boss: Rimefang = r.get(&"boss") as Rimefang
	boss.health.invulnerable = true
	boss.gap_f = 99999
	boss.intro_f = 99999
	boss.visible = false
	boss.hurtbox.enabled = false
	boss._pos = Vector2(-500.0, 860.0)  # parked far off the arena
	hero.max_hp = hero_hp
	hero.hp = hero_hp
	hero.position = Vector2(120.0, 860.0)
	hits = 0
	died = false
	foes.clear()
	react_at.clear()
	wrong.clear()
	seen.clear()
	for k2: String in pair.split("+"):
		seen["snow_" + k2] = 2  # each kind was met alone first (the route teaches every enemy alone before it is paired): a learned tell is read fast, misread 12 %
	jump_cd = 0
	dash_cd = 0
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_died.connect(func(_p: Vector2) -> void: died = true)
	var xs: Array[float] = [560.0, 560.0 + gap_px, 560.0 + 2.0 * gap_px]  # --gap=<px> (W's S6 spacings: cub+cub 100, bell+wisp 70, warden+warden 160)
	var kinds: PackedStringArray = pair.split("+")
	for i: int in kinds.size():
		var e: IchorEnemy = (load(String(PATHS[kinds[i]])) as PackedScene).instantiate() as IchorEnemy
		e.position = Vector2(xs[i] if kinds[i] != "wisp" else 620.0, 860.0)
		r.add_child(e)
		foes.append(e)
	if kinds.has("cub"):
		# a second cub makes the pair when the pair is cub + warden: one cub, one warden; a bare "cub+cub" is two cubs
		pass
	var f: int = 0
	var t_start: int = 0
	var shot_n: int = 0
	while f < MAX_F:
		await get_tree().physics_frame
		f += 1
		_play()
		if shots_dir != "" and f % every == 0:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shots_dir))
			ColliderDump.to_srgb8(get_viewport().get_texture().get_image()).save_png(ProjectSettings.globalize_path("res://%s/%s_%03d.png" % [shots_dir, pair.replace("+", "_"), shot_n]))
			shot_n += 1
		var alive: int = 0
		for e: IchorEnemy in foes:
			if is_instance_valid(e) and not e.dead:
				alive += 1
		if died:
			break
		if alive == 0:
			break
	var alive_end: int = 0
	for e2: IchorEnemy in foes:
		if is_instance_valid(e2) and not e2.dead:
			alive_end += 1
	var res: Dictionary = {"result": "cleared" if alive_end == 0 else ("died" if died else "timeout"), "hits": hits, "seconds": snappedf(float(f - t_start) / 60.0, 0.1), "left": alive_end}
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down"]:
		Input.action_release(a)
	hold.clear()
	if Events.hero_hurt.is_connected(_on_hurt):
		Events.hero_hurt.disconnect(_on_hurt)
	r.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return res


var hurt_by: Dictionary = {}
var f2_pins: Dictionary = {}


func _on_hurt(_p: Vector2, _d: int) -> void:
	hits += 1
	var who: String = "?"
	for e: IchorEnemy in foes:
		if is_instance_valid(e) and not e.dead and e.state in [&"tell", &"attack", &"recover"]:
			who = "%s:%s" % [String(e.enemy_id).trim_prefix("snow_"), String(e.state)]
	hurt_by[who] = int(hurt_by.get(who, 0)) + 1


func _press(a: StringName, frames: int = 1) -> void:
	if person and a == &"attack_a" and rng.randi() % 3 == 0:
		return
	hold[a] = maxi(int(hold.get(a, 0)), frames)


func _walk_to(x: float) -> void:
	var dx: float = x - hero.global_position.x
	if absf(dx) > 6.0:
		_press(&"move_right" if dx > 0.0 else &"move_left", 2)


## Has this foe's current attack been "read" yet (a person's reaction time; a learned tell is read faster)?
func _read(e: IchorEnemy) -> bool:
	var id: int = e.get_instance_id()
	if e.state != &"tell" and e.state != &"attack":
		react_at.erase(id)
		return false
	# Run 40 E: one read per ATTACK. The callers ask only during a tell or a strike, so the erase above never ran between two attacks of one foe: a first misread (35 %)
	# stuck to that foe for life and he never answered it again (a Warden beamed him every cycle). An attack is known by the tick its tell began.
	var start: int = e.tick - e.state_f if e.state == &"tell" else int(att_start.get(id, e.tick - e.state_f))
	if start > int(att_start.get(id, -999999)) + 60:  # Run 44 E: a NEW attack (hit-stop pauses state_f while tick runs on, so one tell's start drifts a few ticks per blow he lands: that drift re-rolled the read, with a fresh misread chance, on every hit)
		att_start[id] = start
		react_at.erase(id)
	if not react_at.has(id):
		var key: String = String(e.enemy_id)
		var n: int = int(seen.get(key, 0))
		seen[key] = n + 1
		react_at[id] = start + (rng.randi_range(22, 34) if n == 0 else rng.randi_range(8, 16))  # Run 44 E: a person starts reading when the TELL starts, not when a dodge first asks (the Mule's dodge asks 30 ticks in: its read came at 52-64 of a 44 tell)
		wrong[id] = rng.randf() < (0.35 if n == 0 else 0.12)
	return e.tick >= int(react_at[id]) and not bool(wrong.get(id, false))


func _play() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	jump_cd = maxi(0, jump_cd - 1)
	dash_cd = maxi(0, dash_cd - 1)
	var hx: float = hero.global_position.x
	var target: IchorEnemy = null
	var td: float = INF
	for e: IchorEnemy in foes:
		if not is_instance_valid(e) or e.dead:
			continue
		# the bot dodges before it fights
		if _dodge(e):
			_apply()
			return
		var d: float = absf(e.global_position.x - hx)
		if d < td:
			td = d
			target = e
	if target != null:
		hero.input.mouse_override = target.global_position + Vector2(0.0, -26.0)
		_attack_foe(target, td)
	_apply()


func _apply() -> void:
	for a: StringName in hold.keys():
		var left: int = hold[a]
		if left > 0:
			Input.action_press(a)
			hold[a] = left - 1
		else:
			Input.action_release(a)


## True when the bot spent this tick answering something other than fighting.
func _dodge(e: IchorEnemy) -> bool:
	var hx: float = hero.global_position.x
	var dist: float = absf(e.global_position.x - hx)
	var base: String = String(e.enemy_id)
	if base == "snow_warden":
		var front: bool = signf(hx - e.global_position.x) == float(e.facing) and dist < 300.0
		if front and e.state == &"tell" and _read(e):
			# the beam comes along the floor row: jump it so he is in the air for its 24 ticks (the jump takes ~38 ticks: go in the tell's last 20)
			var tf: int = int(e.atk.get("tell_f", 60))
			var lead: int = 20
			if SnowEnemies.fair_on() and e.has_method(&"sweeping") and bool(e.call(&"sweeping")):
				lead = 8  # Run 40 E: the R40 band is live 16 ticks low over the floor: a reader jumps as it is about to fire (20 ticks early he lands back into it)
			if e.state_f >= tf - lead and hero.is_on_floor() and jump_cd == 0:
				_press(&"jump", 22)
				jump_cd = 44
				return true
		if front and e.state == &"attack" and not hero.is_on_floor():
			return true  # over it: hold his ground in the air
	elif base == "snow_bell":
		for n: Node in get_tree().get_nodes_in_group(&"forest_hazard"):
			if n is PrayerBell.BellShock:
				var s: PrayerBell.BellShock = n as PrayerBell.BellShock
				var dx: float = s.global_position.x - hx
				if absf(dx) < 70.0 and signf(dx) == float(s.dir) * -1.0 and hero.is_on_floor() and jump_cd == 0 and absf(s.global_position.y - hero.global_position.y) < 30.0:
					_press(&"jump", 16)
					jump_cd = 34
					return true
	elif base == "snow_cub":
		if (e.state == &"attack" or (e.state == &"tell" and e.state_f > 20)) and _read(e) and dist < 130.0 and dash_cd == 0:
			_press(&"dash", 2)
			_press(&"move_right" if e.global_position.x < hx else &"move_left", 6)
			dash_cd = 50
			return true
	elif base == "snow_wisp":
		for n2: Node in get_tree().get_nodes_in_group(WarnedShot.GROUP):
			var sh: WarnedShot = n2 as WarnedShot
			if sh != null and sh.impact != Vector2.ZERO and absf(sh.impact.x - hx) < 36.0:
				_press(&"move_right" if hx >= sh.impact.x else &"move_left", 4)
				return true
	elif base == "snow_ram":
		# Run 39 E: the charge is a path to the END of the chain: jump it as it reaches him (a first-timer reads the stamp after 22-34 ticks, a learned one after 8-16)
		if e.state == &"attack" and _read(e) and dist < 120.0 and hero.is_on_floor() and jump_cd == 0:
			_press(&"jump", 22)
			_press(&"move_right" if e.global_position.x < hx else &"move_left", 8)
			jump_cd = 40
			return true
		if e.state == &"attack" and not hero.is_on_floor():
			return true
		if e.state == &"tell" and _read(e) and dist < 70.0:
			_press(&"move_right" if e.global_position.x < hx else &"move_left", 4)  # too close to its horns: a step back
			return true
	elif base == "snow_stump":
		# Run 39 E: the throat glints gold in the last third of its tell: F in the window (a parry works from ~9 to ~2 ticks before the bite)
		if e.state == &"tell" and dist < 90.0:
			var tf2: int = int(e.atk.get("tell_f", 36))
			if _read(e) and e.state_f >= tf2 - 7 and e.state_f <= tf2 - 2:
				_press(&"parry", 2)
				return true
		if e.state == &"attack" and dist < 50.0 and hero.is_on_floor() and jump_cd == 0:
			_press(&"move_right" if e.global_position.x < hx else &"move_left", 6)  # a missed parry: back out of the bite
			jump_cd = 30
			return true
	elif base == "wl_trooper":  # Run 41 E: the Lancer's answer is JUMP the low blade; Rise Stab: step off the column's top line
		var away: StringName = &"move_left" if hx < e.global_position.x else &"move_right"
		if e.state == &"tell" and e.atk_id == &"rise_stab":
			if _read(e) and dist < 70.0:
				_press(away, 8)
				return true
		elif (e.state == &"tell" or e.state == &"attack") and e.atk_id != &"rise_stab" and _read(e) and dist < 130.0:
			if hero.is_on_floor() and jump_cd == 0:
				_press(&"jump", 20)
				_press(away, 12)
				jump_cd = 36
			elif not hero.is_on_floor():
				_press(away, 2)
			return true
	elif base == "wl_grenadier":  # Run 41 E: step out of a gout's / a glob's landing
		for n3: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			var lx: float = INF
			if n3 is HeatLob:
				lx = (n3 as HeatLob).landing.x
			elif n3 is AcidGlob and (n3 as AcidGlob).global_position.y < hero.global_position.y + 10.0:
				lx = (n3 as AcidGlob).global_position.x
			if lx != INF and absf(lx - hx) < 44.0:
				_press(&"move_left" if hx < lx else &"move_right", 5)
				return true
	elif base == "wl_mule":  # Run 41 E: jump the shockwave as it goes (the slam is red, no parry)
		var mtell: int = int(e.atk.get("tell_f", 30))
		if ((e.state == &"tell" and e.state_f >= mtell - 14) or e.state == &"attack") and _read(e) and dist < 110.0 and hero.is_on_floor() and jump_cd == 0:
			_press(&"jump", 22)  # the slam's rect is live from its first tick: he must already be in the air (the jump takes ~12 ticks to leave the floor)
			jump_cd = 40
			return true
		if (e.state == &"attack" or e.state == &"tell") and not hero.is_on_floor():
			return true
	elif base == "snow_tortoise":  # Run 42 E: the head snaps 22-64 px in front: a step back out of it once the tell is read
		var tfront: bool = signf(hx - e.global_position.x) == float(e.facing)
		if tfront and (e.state == &"tell" or e.state == &"attack") and _read(e) and dist < 78.0:
			_press(&"move_right" if e.global_position.x < hx else &"move_left", 9)
			return true
	elif base == "forest_sap_lurker":  # Run 42 E: the pool erupts across +-30 px: out of its column once the tell is read
		if (e.state == &"tell" or e.state == &"attack") and _read(e) and dist < 44.0:
			_press(&"move_right" if e.global_position.x < hx else &"move_left", 8)
			return true
	elif base == "wl_kite":  # Run 42 E: the flare falls on the line shown from its tell; the burning patch hurts: a step out of either
		var aim: float = float(e.get(&"aim_x"))
		if (e.state == &"tell" or e.state == &"attack") and _read(e) and absf(aim - hx) < 30.0:
			_press(&"move_right" if aim < hx else &"move_left", 9)
			return true
		for n4: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			if n4 is KiteFlare and (n4 as KiteFlare).burning and absf((n4 as KiteFlare).global_position.x - hx) < 24.0 and absf((n4 as KiteFlare).global_position.y - hero.global_position.y) < 24.0:
				_press(&"move_right" if hx >= (n4 as KiteFlare).global_position.x else &"move_left", 6)
				return true
	elif base == "snow_pilgrim":
		# the answer is JUMP: over the slab and past him (he turns slowly), or out of the shove's reach
		if (e.state == &"tell" or e.state == &"attack") and _read(e) and dist < 100.0:
			if hero.is_on_floor() and jump_cd == 0:
				_press(&"jump", 20)
				_press(&"move_left" if hx < e.global_position.x else &"move_right", 12)
				jump_cd = 36
			elif not hero.is_on_floor():
				_press(&"move_left" if hx < e.global_position.x else &"move_right", 2)
			return true
	return false


func _attack_foe(e: IchorEnemy, dist: float) -> void:
	var hx: float = hero.global_position.x
	var base: String = String(e.enemy_id)
	var side: float = signf(hx - e.global_position.x + 0.01)
	if base != "snow_ram" and base != "snow_wisp" and hero.global_position.y < e.global_position.y - 40.0:  # Run 41 E: he stands well above it (a lee, a ledge): walk out over it and drop onto it (a Pilgrim's answer is the hood), never spam attacks from the ledge
		_walk_to(e.global_position.x + side * 4.0)
		if dist < 36.0:
			_press(&"attack_a", 2)
		return
	if base == "snow_pilgrim":
		# the slab blocks the front: get above it (jump + strike down) from close, or round his back
		var stand: float = e.global_position.x + side * 44.0
		_walk_to(stand)
		if dist < 70.0:
			if hero.is_on_floor() and jump_cd == 0:
				_press(&"jump", 16)
				jump_cd = 30
			_press(&"attack_a", 2)
		return
	if base == "snow_warden":
		# the heart is open in its recovery: rush in; else keep clear of its row (stay off the floor row in front of it)
		if e.state == &"recover":
			_walk_to(e.global_position.x + side * 40.0)
			if dist < 80.0:
				_press(&"attack_a", 2)
		else:
			var front: float = float(e.facing)
			if signf(hx - e.global_position.x) == front and dist < 330.0:
				_walk_to(e.global_position.x - front * 70.0 if dist < 330.0 else hx)  # behind it: it turns, but its beam waits for a tell
			elif dist > 90.0:
				_walk_to(e.global_position.x + side * 60.0)
			if dist < 100.0:
				_press(&"attack_a", 2)
		return
	if base == "snow_tortoise" and e.state == &"recover" and signf(hx - e.global_position.x) == float(e.facing):  # Run 42 E: the head hangs out (x2): cut it
		_walk_to(e.global_position.x + side * 34.0)
		if dist < 76.0:
			_press(&"attack_a", 2)
		return
	if base == "forest_sap_lurker":  # Run 42 E: stand just outside the pool's column and cut the tendril (its reach reaches the pool's edge)
		_walk_to(e.global_position.x + side * 40.0)
		if dist < 64.0:
			_press(&"attack_a", 2)
		return
	if base == "wl_kite":  # Run 42 E: it hangs over him: walk under it (the flare's line is dodged in _dodge), jump and cut the lantern
		_walk_to(e.global_position.x + side * 18.0)
		if dist < 60.0 and hero.is_on_floor() and jump_cd == 0 and e.global_position.y > hero.global_position.y - 110.0:
			_press(&"jump", 16)
			jump_cd = 34
		if dist < 70.0:
			_press(&"attack_a", 2)
		return
	if base == "wl_mule" or base == "snow_tortoise":  # Run 41 E: its front is armoured (x0.1; the tortoise's shell takes nothing): get round behind it (it turns slowly) and cut the sac / the rump
		var behind: float = e.global_position.x - float(e.facing) * 46.0
		if signf(hx - e.global_position.x) == float(e.facing) and dist < 120.0:
			_walk_to(behind)  # round the back: it is a solid body (56 x 44): he jumps over it
			if dist < 80.0 and hero.is_on_floor() and jump_cd == 0 and e.state != &"tell" and e.state != &"attack":
				_press(&"jump", 26)
				jump_cd = 30
		else:
			_walk_to(behind)
			if absf(hx - e.global_position.x) < 80.0:
				_press(&"attack_a", 2)
		return
	if base == "wl_grenadier" and dist > 100.0 and dash_cd == 0:
		_press(&"dash", 2)
		_press(&"move_right" if e.global_position.x > hx else &"move_left", 6)
		dash_cd = 50
		return
	if base == "snow_ram":
		# Run 39 E: bait the charge from just inside the chain's reach, cut it while it hangs (x2); never walk into the horns
		if e.state == &"recover":
			_walk_to(e.global_position.x + side * 34.0)
			if dist < 76.0:
				_press(&"attack_a", 2)
		elif e.state == &"idle" or e.state == &"move" or e.state == &"tell":
			var stake: float = float(e.get(&"stake_x"))
			_walk_to(stake + side * 128.0)
		return
	if base == "snow_stump":
		# the parry opens the maw (x3): cut it then; otherwise keep out of its reach (it bites 8-38 px in front)
		if e.state == &"stagger" or e.state == &"recover":  # the parried maw (x3), or its crown stuck in the ground after the bite
			_walk_to(e.global_position.x + side * 34.0)
			if dist < 76.0:
				_press(&"attack_a", 2)
		elif dist > 62.0 or e.state == &"tell":
			_walk_to(e.global_position.x + side * 52.0)
		return
	var stand2: float = e.global_position.x + side * 38.0
	_walk_to(stand2)
	if dist < 76.0:
		if e.global_position.y < hero.global_position.y - 50.0 and hero.is_on_floor() and jump_cd == 0:
			_press(&"jump", 16)
			jump_cd = 30
		_press(&"attack_a", 2)
