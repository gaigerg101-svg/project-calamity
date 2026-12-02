extends Node
## Run 43 lane E (the lead's order: "the Lurker in Forest s3 is the number I want first"): the Sap Lurker played in its REAL room. The real Forest (rooms/forest/forest.tscn) with the kit he has at the
## climbing tree (weapon, parry, ichor, tab), real damage, no god mode. The Forest's own walk bot (ForestRoom.bot_tick: run right, climb the tree's shelves) walks the route; whenever a hostile is within
## reach the first-timer bot of Run 37 (tools/r37/e_pairs.gd by path, never a copy: 22-34 tick reaction the first time a kind is met, 8-16 after, a 35 % / 12 % misread) takes the controls.
## Hits are counted while he stands in the counted window [--x0, --x1] (s3: 1900-2330); a run ends when he leaves it to the right, dies, or runs out of seconds. --mash=1: the route bot alone.
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r43e/forest_room.tscn -- --runs=3 --secs=90
##   windowed + --shots=<dir>: a still on each lurker state change and every --every ticks.
## Prints "R43E FOREST run=<i> {...}" per run and "R43E FORESTS ..." at the end.

const PAIRS: GDScript = preload("res://tools/r37/e_pairs.gd")
const FOREST: String = "res://rooms/forest/forest.tscn"
const LURKER: String = "res://game/enemies/forest/sap_lurker.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down", &"grapple"]

var start_x: float = 1800.0
var x0: float = 1900.0
var x1: float = 2330.0
var runs: int = 3
var secs: float = 90.0
var mash: bool = false
var shots_dir: String = ""
var every: int = 0
var warm: bool = false
var f2_pins: Dictionary = {}
var _room: ForestRoom = null
var _helper: Node = null
var _t: int = 0
var _hits: int = 0
var _hurt_by: Dictionary = {}
var _in_window: bool = false
var _result: String = ""
var _died: bool = false
var _engaged_ticks: int = 0
var _release_until: int = 0
var _events: Dictionary = {}
var _last_state: Dictionary = {}
var _shot_n: int = 0
var _floor_y: float = INF
var _handed: bool = false
var _all_hits: Array[int] = []
# R63K begin
var r63k_weapon: StringName = &""
var _r63k_first: Dictionary = {}
# R63K end


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--x0="):
			x0 = float(a.substr(5))
		elif a.begins_with("--x1="):
			x1 = float(a.substr(5))
		elif a.begins_with("--start="):
			start_x = float(a.substr(8))
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a == "--mash=1":
			mash = true
		elif a == "--warm=1":
			warm = true
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_pins[StringName(kv[0])] = kv[1] == "true"
		# R63K begin
		elif a.begins_with("--weapon="):
			r63k_weapon = StringName(a.substr(9))
		# R63K end
	# R63K begin: Run 63 K (C1's table): every kill's blows (its hits_taken) and seconds from its first blow
	Events.hit_landed.connect(func(att: Node, victim: Node, _p: Vector2, _dm: int) -> void:
		if att is Hero and victim is IchorEnemy and not _r63k_first.has(victim.get_instance_id()):
			_r63k_first[victim.get_instance_id()] = _t)
	Events.enemy_died.connect(func(en: Node2D, _p: Vector2, _i: int) -> void:
		var ie: IchorEnemy = en as IchorEnemy
		if ie == null:
			return
		var f0: int = int(_r63k_first.get(ie.get_instance_id(), -1))
		print("R63K KILL kind=%s blows=%d secs=%.2f hp=%d x=%d t=%.1f" % [String(ie.enemy_id), ie.hits_taken, float(_t - f0) / 60.0 if f0 >= 0 else -1.0,
			ie.health.max_hp, int(ie.global_position.x), float(_t) / 60.0]))
	# R63K end
	await get_tree().process_frame
	HeroHud.card_seen = true
	CombatConfig.section("r35m")["double_tap_ticks"] = 2
	var cleared: int = 0
	for i: int in runs:
		var res: Dictionary = await _run(i + 1)
		print("R43E FOREST run=%d %s" % [i + 1, JSON.stringify(res)])
		_all_hits.append(int(res["hits"]))
		if String(res["result"]) == "left":
			cleared += 1
	var tot: int = 0
	for h: int in _all_hits:
		tot += h
	print("R43E FORESTS window=%d-%d mode=%s runs=%d left_alive=%d hits=%s mean_hits=%.2f hurt_by=%s" % [int(x0), int(x1), ("mash" if mash else "person") + ("_warm" if warm else ""), runs, cleared, str(_all_hits), float(tot) / float(maxi(1, runs)), JSON.stringify(_hurt_by)])
	get_tree().quit(0)


func _setup_world(seed_v: int) -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	ForestRoom.register_f2()
	for k: StringName in f2_pins.keys():
		F2Tunables.set_value(k, bool(f2_pins[k]))
	Kit.force_active = 1
	Kit.reset_story()
	for k2: StringName in [&"weapon", &"parry", &"ichor", &"tab"]:
		Kit.unlock(k2)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	ForestRoom.killed.clear()
	if not OS.get_cmdline_user_args().has("--no_seed=1"):  # until rooms/forest/forest.gd lists the Lurker in ENEMY_SCENES (Run 43 finding) the chunk spawner skips it: seed the cache here
		ForestRoom.enemy_cache[LURKER] = load(LURKER) as PackedScene
	var sc: Node = (load(FOREST) as PackedScene).instantiate()
	sc.name = "World"
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as ForestRoom
	# R63K begin
	if r63k_weapon != &"":
		_room.hero.combat.set_slot(&"a", r63k_weapon)
	print("R63K ARRIVAL level=%d max_hp=%d weapon=%s combat=%s" % [Loadout.level(), _room.hero.max_hp, String(_room.hero.combat.weapon), str(R63Scope.combat())])
	# R63K end
	_helper = PAIRS.new() as Node
	_helper.set(&"helper_mode", true)
	add_child(_helper)
	_helper.set(&"rng", RandomNumberGenerator.new())
	(_helper.get(&"rng") as RandomNumberGenerator).seed = seed_v * 7 + 3
	_helper.set(&"hero", _room.hero)
	_helper.set(&"person", true)
	if warm:
		_helper.set(&"seen", {"forest_sap_lurker": 1} as Dictionary[String, int])


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _run(i: int) -> Dictionary:
	_setup_world(i)
	_t = 0
	_hits = 0
	_in_window = false
	_result = ""
	_died = false
	_engaged_ticks = 0
	_release_until = 0
	_events.clear()
	_last_state.clear()
	_shot_n = 0
	_floor_y = INF
	_handed = false
	await _phys(150)  # the landing beat
	JumpPlacer.place(_room, {"x": start_x, "clear_chunks": 3})  # the screens behind him are done (the same placer JUMP TO uses); the Lurker's chunk (3) is not
	await _phys(40)
	var hurt_cb: Callable = _on_hurt
	Events.hero_hurt.connect(hurt_cb)
	var died_cb: Callable = func(_p: Vector2) -> void: _died = true
	Events.hero_died.connect(died_cb)
	var max_f: int = int(secs * 60.0)
	while _t < max_f and _result == "":
		await get_tree().physics_frame
		_t += 1
		_tick()
		if shots_dir != "" and _shot_wanted():
			await _shoot()
	if _result == "":
		_result = "timeout"
	var h: Hero = _room.hero if is_instance_valid(_room) else null
	var res: Dictionary = {"result": _result, "hits": _hits, "seconds": snappedf(float(_t) / 60.0, 0.1), "x": int(h.global_position.x) if h != null else -1, "hp": h.hp if h != null else -1,
		"engaged_s": snappedf(float(_engaged_ticks) / 60.0, 0.1), "events": _events.duplicate(), "alive": _alive_kinds()}
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if Events.hero_hurt.is_connected(hurt_cb):
		Events.hero_hurt.disconnect(hurt_cb)
	if Events.hero_died.is_connected(died_cb):
		Events.hero_died.disconnect(died_cb)
	if is_instance_valid(_helper):
		_helper.free()
	var r: Node = _room
	_room = null
	if is_instance_valid(r):
		r.free()
	await _phys(2)
	return res


func _tick() -> void:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		_result = "gone"
		return
	var h: Hero = _room.hero
	var x: float = h.global_position.x
	if x >= x0 and x <= x1:
		_in_window = true
	if _in_window and x > x1:
		_result = "left"
		return
	if _died or h.hp <= 0:
		_result = "died"
		return
	if h.is_on_floor():
		_floor_y = h.global_position.y
	_watch()
	if _t % 90 == 0 and OS.get_cmdline_user_args().has("--debug=1"):
		var ds: PackedStringArray = PackedStringArray()
		for n: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e: IchorEnemy = n as IchorEnemy
			if e != null:
				ds.append("%s@%d,%d:%s%s" % [String(e.enemy_id).trim_prefix("forest_"), int(e.global_position.x), int(e.global_position.y), String(e.state), "" if e.visible else "(hidden)"])
		print("R43E DBG t=%d hero=(%d,%d) st=%s foes=%s" % [_t, int(x), int(h.global_position.y), String(h.state), ds])
	if mash:
		_room.bot_tick()
		return
	var foes: Array[IchorEnemy] = _engaged(h)
	if foes.is_empty() or _t < _release_until:
		if _handed:  # the fight is over: the helper's last presses must not stay held (a stuck attack_a pinned the hero in place)
			_handed = false
			for a0: StringName in ACTIONS:
				Input.action_release(a0)
			(_helper.get(&"hold") as Dictionary).clear()
		_room.bot_tick()
		return
	_handed = true
	_engaged_ticks += 1
	for fk: IchorEnemy in foes:
		_events["met_" + String(fk.enemy_id).trim_prefix("forest_")] = 1
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash"]:  # the route bot lets go; the helper presses what it wants
		if _room._bot_keys.has(a):
			_room._bot_hold(a, false)
	_helper.set(&"foes", foes)
	_helper.set(&"hero", h)
	_helper.call(&"_play")


func _engaged(h: Hero) -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead or not e.is_inside_tree() or not e.visible:
			continue
		var d: Vector2 = e.global_position - h.global_position
		if _floor_y != INF and not h.is_on_floor():
			d.y = e.global_position.y - _floor_y
		if absf(d.x) < 300.0 and absf(d.y) < 40.0:
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(h.global_position + Vector2(0.0, -20.0), e.global_position + Vector2(0.0, -20.0), Actor.L_WORLD)
			if _room.get_world_2d().direct_space_state.intersect_ray(q).is_empty():
				out.append(e)
	return out


func _alive_kinds() -> Array[String]:
	var out: Array[String] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and not e.dead:
			out.append("%s@%d,%d" % [String(e.enemy_id).trim_prefix("forest_"), int(e.global_position.x), int(e.global_position.y)])
	return out


func _watch() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null:
			continue
		var id: int = e.get_instance_id()
		var prev: StringName = _last_state.get(id, &"") as StringName
		if e.state != prev:
			_last_state[id] = e.state
			if e.state in [&"tell", &"attack", &"recover", &"stagger"] or e.dead:
				var k: String = "%s:%s" % [String(e.enemy_id).trim_prefix("forest_"), "dead" if e.dead else String(e.state)]
				_events[k] = int(_events.get(k, 0)) + 1


func _on_hurt(_p: Vector2, _d: int) -> void:
	if _room == null or not is_instance_valid(_room) or not _in_window:
		return
	_hits += 1
	var who: String = "other"
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and not e.dead and e.state in [&"tell", &"attack", &"recover"] and absf(e.global_position.x - _room.hero.global_position.x) < 260.0:
			who = "%s:%s" % [String(e.enemy_id).trim_prefix("forest_"), String(e.state)]
	if who == "other":
		who = "other@%d,%d" % [int(_p.x / 40.0) * 40, int(_p.y / 40.0) * 40]
	_hurt_by[who] = int(_hurt_by.get(who, 0)) + 1


func _shot_wanted() -> bool:
	if _room == null or not is_instance_valid(_room):
		return false
	if every > 0 and _t % every == 0:
		return true
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e is SapLurker and not e.dead and ((e.state == &"tell" and e.state_f in [20, 36]) or (e.state == &"attack" and e.state_f == 6) or (e.state == &"recover" and e.state_f == 20)):
			return true
	return false


func _shoot() -> void:
	await RenderingServer.frame_post_draw
	var dir: String = shots_dir if shots_dir.is_absolute_path() else ProjectSettings.globalize_path("res://" + shots_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(dir.path_join("forest_s3_%02d_t%05d_x%d.png" % [_shot_n, _t, int(_room.hero.global_position.x)]))
	_shot_n += 1
