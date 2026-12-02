extends Node
## Run 39 lane E item 1 (rule P10): the Rime Stump and the Votive Ram played in their REAL rooms. A Snow piece (trail = S1 + S2, falls = S3, ridge = S4 + S5, mountain = S6) is loaded at real damage with
## F2 R38 SNOW STUMP and R38 SNOW RAM pinned ON; the SnowBot walks the layout's own route (person style) and, whenever a hostile is within reach, hands the controls to the Run 37 first-timer bot
## (tools/r37/e_pairs.gd by path, never a copy: 22-34 tick reaction the first time a kind is met, 8-16 after, a 35 % / 12 % misread, one attack press in three hesitates).
## Hits taken are counted while he stands in the counted sub-area (--sub=s1); a run ends when he leaves it, dies, or runs out of seconds.
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r38/e_room.tscn -- --scene=trail --sub=s1 --x=200 --y=320 --runs=3 --secs=240
##   windowed + --shots=<dir> writes stills (the ram's tell, its full reach, the hang, the stump's gold tell, and one every --every ticks)
##   --mash=1: the "hand" style: the bare SnowBot (no dodging, it attacks what is in its way) for --secs seconds
## Prints "R39E ROOM <scene> <sub> run=<i> {...}" per run and "R39E ROOMS ..." at the end.

const SCENES: Dictionary = {"trail": "res://rooms/snow/trail.tscn", "falls": "res://rooms/snow/falls.tscn", "ridge": "res://rooms/snow/ridge.tscn", "mountain": "res://rooms/snow/mountain.tscn"}
## Run 40 E (--warm=1): the kinds a person has already fought when he reaches each sub-area in the Snow's order (S1 stump + pilgrims, S2 wardens + the ram, S3 bells,
## S5 the wisp + cubs). Cold (the default, Run 39's method) treats every kind as first met in every room.
const KNOWN_BEFORE: Dictionary = {"s1": [], "s2": ["stump", "pilgrim"], "s3": ["stump", "pilgrim", "warden", "ram"], "s5": ["stump", "pilgrim", "warden", "ram", "bell"],
	"s6": ["stump", "pilgrim", "warden", "ram", "bell", "wisp", "cub"]}
var warm: bool = false
const PAIRS: GDScript = preload("res://tools/r37/e_pairs.gd")

var scene_name: String = "trail"
var sub_name: String = "s1"
var start: Vector2 = Vector2.INF
var runs: int = 3
var secs: float = 240.0
var mash: bool = false
var shots_dir: String = ""
var every: int = 0
var god: bool = false
var known_key: String = ""
var _ex_last_x: float = -9999.0
var _ex_still: int = 0
var _exam_hops: int = 0
var _ex_hop_t: int = 0
var exam_stop: bool = false  ## --exam_stop=1: the run ends when the exam is cleared
var end_x: float = INF  ## --end_x=<px>: the run is over (left alive) once he is past it: the foes of interest are behind him
var f2_pins: Dictionary = {}
var _room: SnowRoom = null
var _bot: SnowBot = null
var _helper: Node = null
var _t: int = 0
var _hits: int = 0
var _hurt_by: Dictionary = {}
var _hurt_all: Array[String] = []
var _in_sub: bool = false
var _result: String = ""
var _died: bool = false
var _shot_n: int = 0
var _shot_gate: Dictionary = {}
var _engaged_ticks: int = 0
var _release_until: int = 0
var _eng_x: float = -9999.0
var _eng_t: int = 0
var _kills: int = 0
var _all_hits: Array = []
var _all_results: Array = []
var _floor_y: float = INF  ## Run 40 E: where he last stood: "on his level" is judged from his feet on the ground, not from the top of a dodge jump


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_name = a.substr(8)
		elif a.begins_with("--sub="):
			sub_name = a.substr(6)
		elif a.begins_with("--x="):
			start.x = float(a.substr(4))
		elif a.begins_with("--y="):
			start.y = float(a.substr(4))
		elif a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a == "--mash=1":
			mash = true
		elif a.begins_with("--end_x="):
			end_x = float(a.substr(8))
		elif a.begins_with("--known="):  # Run 41 E: which sub-area's learnt kinds --warm=1 uses (the exam stands at the end of s5: --known=s6)
			known_key = a.substr(8)
		elif a == "--exam_stop=1":
			exam_stop = true
		elif a == "--god=1":
			god = true
		elif a == "--warm=1":
			warm = true
		elif a.begins_with("--overlay="):  # Run 40 E: a spawn overlay to try ({"spawns": {...}, "add": [...]}, the shape of data/snow/enemies.json "_overlay") instead of the file's
			var ov: Variant = JSON.parse_string(FileAccess.get_file_as_string(a.substr(10)))
			SnowEnemies.overlay_override = ov as Dictionary if ov is Dictionary else {}
			print("R40E OVERLAY ", JSON.stringify(SnowEnemies.overlay_override))
		elif a.begins_with("--f2."):
			var kv: PackedStringArray = a.substr(5).split("=")
			f2_pins[StringName(kv[0])] = kv[1] == "true"
	await get_tree().process_frame
	HeroHud.card_seen = true
	CombatConfig.section("r35m")["double_tap_ticks"] = 2  # as the snow probe: the bot's turn-and-press is a dash otherwise
	var all_hits: Array[int] = []
	var cleared: int = 0
	for i: int in runs:
		var res: Dictionary = await _run(i + 1)
		print("R39E ROOM %s %s run=%d %s" % [scene_name, sub_name, i + 1, JSON.stringify(res)])
		all_hits.append(int(res["hits"]))
		if String(res["result"]) == "left":
			cleared += 1
	var tot: int = 0
	for h: int in all_hits:
		tot += h
	print("R39E ROOMS %s %s mode=%s runs=%d left_alive=%d hits=%s mean_hits=%.2f hurt_by=%s" % [scene_name, sub_name, ("mash" if mash else "person") + ("_warm" if warm else ""), runs, cleared, str(all_hits), float(tot) / float(maxi(1, runs)), JSON.stringify(_hurt_by)])
	get_tree().quit(0)


func _setup_world(seed_v: int) -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")  # GG's body in any window (Run 41 P0: "why is it old sprite")
	F2Tunables.set_value(VotiveRam.ROW, true)  # pins AFTER clear_for_test (it wipes every row)
	F2Tunables.set_value(RimeStump.ROW, true)
	for k: StringName in f2_pins.keys():
		F2Tunables.set_value(k, bool(f2_pins[k]))
	if not F2Tunables.has(SnowRoom.WHOLE_ROW):
		SnowRoom.register_f2()
	Rimefang.register_f2()
	LockTrunk.register_f2()  # Run 45 W: the arena locks' row (default ON; tools/r45w/lock_fight.gd plays the Snow lock through this harness)
	SnowEnemies.busy_until = 0
	SnowRoom.killed.clear()
	SnowRoom.entry = start if start != Vector2.INF else Vector2.INF
	Kit.force_active = 1
	Kit.reset_story()
	for k2: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k2)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	SnowRoom.scene_handler = func(p: String) -> void: print("R39E LEFT ", p)
	var sc: Node = (load(String(SCENES[scene_name])) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as SnowRoom
	_helper = PAIRS.new() as Node
	_helper.set(&"helper_mode", true)
	add_child(_helper)  # in the tree: the wisp and bell answers read the shots' groups
	_helper.set(&"rng", RandomNumberGenerator.new())
	(_helper.get(&"rng") as RandomNumberGenerator).seed = seed_v * 7 + 3
	_helper.set(&"hero", _room.hero)
	_helper.set(&"person", true)
	if warm:  # Run 40 E: a person reaches this sub-area having met the kinds of the earlier ones (the Snow's order): those tells are read as learnt (8-16 ticks, 12 % misread)
		var known: Dictionary[String, int] = {}
		for k: String in KNOWN_BEFORE.get(known_key if known_key != "" else sub_name, []) as Array:
			known["snow_" + k] = 1
		_helper.set(&"seen", known)
	_bot = SnowBot.new()
	_bot.name = "SnowBot"
	_bot.room = _room
	_bot.style = &"person"
	_room.add_child(_bot)


func _run(i: int) -> Dictionary:
	_setup_world(i)
	_t = 0
	_hits = 0
	_in_sub = false
	_result = ""
	_died = false
	_engaged_ticks = 0
	_release_until = 0
	_eng_x = -9999.0
	_eng_t = 0
	_last_state.clear()
	_seen_dead.clear()
	_events.clear()
	_shot_gate.clear()
	_shot_n = 0
	_floor_y = INF
	var hurt_cb: Callable = _on_hurt
	Events.hero_hurt.connect(hurt_cb)
	var died_cb: Callable = func(_p: Vector2) -> void: _died = true
	Events.hero_died.connect(died_cb)
	var max_f: int = int(secs * 60.0)
	while _t < max_f and _result == "":
		await get_tree().physics_frame
		_t += 1
		_tick()
		if _shots_wanted():
			await _shoot_events()
	if _result == "":
		_result = "timeout"
	var sub_now: String = _room.sub if is_instance_valid(_room) else ""
	var hero_x: int = int(_room.hero.global_position.x) if is_instance_valid(_room) and is_instance_valid(_room.hero) else -1
	var exam_txt: String = ""
	for xn: Node in get_tree().get_nodes_in_group(&"snow_exam"):
		var xe: SnowExam = xn as SnowExam
		if xe != null:
			exam_txt = "wave=%d cleared=%s peak_awake=%d len_s=%.1f" % [xe.wave_i, str(xe.cleared), xe._awake_peak, (float(xe.clear_tick - xe.first_tick) / 60.0) if xe.clear_tick >= 0 and xe.first_tick >= 0 else -1.0]
	if exam_txt != "":
		print("R41E EXAM run=%d hits=%d %s" % [i, _hits, exam_txt])
	var res: Dictionary = {"result": _result, "hits": _hits, "seconds": snappedf(float(_t) / 60.0, 0.1), "sub_end": sub_now, "x": hero_x, "engaged_s": snappedf(float(_engaged_ticks) / 60.0, 0.1),
		"hp": _room.hero.hp if is_instance_valid(_room) and is_instance_valid(_room.hero) else -1, "route": "%d/%d" % [_bot.ri, _bot.route.size()] if _bot != null else "-", "assists": _bot.assists if _bot != null else -1, "events": _events.duplicate(), "alive": _alive_kinds()}
	for a: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down", &"grapple"]:
		Input.action_release(a)
	if Events.hero_hurt.is_connected(hurt_cb):
		Events.hero_hurt.disconnect(hurt_cb)
	if Events.hero_died.is_connected(died_cb):
		Events.hero_died.disconnect(died_cb)
	if is_instance_valid(_helper):
		_helper.free()
	_bot = null
	var r: Node = _room
	_room = null
	if is_instance_valid(r):
		r.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return res


func _tick() -> void:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		_result = "gone"
		return
	var h: Hero = _room.hero
	if god:
		h.invulnerable = true
	var sub_now: String = _room.sub
	if sub_now == sub_name:
		_in_sub = true
	elif _in_sub:
		_result = "left"  # he walked out of the counted sub-area alive
		return
	if _room.left or h.global_position.x > end_x:
		_result = "left"
		return
	if exam_stop:
		for xn: Node in get_tree().get_nodes_in_group(&"snow_exam"):
			if (xn as SnowExam).cleared:
				_result = "left"  # the exam is down: the run is over (Run 41 E, --exam_stop=1)
				return
	if _died or h.hp <= 0:
		_result = "died"
		return
	if _bot != null and _bot.done:
		_result = "left"
		return
	if _t in [30, 120, 240] and OS.get_cmdline_user_args().has("--debug=1"):
		print("R39E ALIVE t=%d hero=(%d,%d) %s" % [_t, int(h.global_position.x), int(h.global_position.y), str(_alive_kinds())])
	if h.is_on_floor():
		_floor_y = h.global_position.y
	_watch_states()
	if mash:
		return  # the bare SnowBot plays it
	var foes: Array[IchorEnemy] = _engaged(h)
	var exm: SnowExam = _live_exam()
	var in_exam: bool = exm != null and exm.first_tick >= 0 and not exm.cleared
	if in_exam:  # Run 41 E: once the exam has begun he stays and fights it (every awake member, wherever it stands); between waves he waits
		foes = exm.awake_members()
		var hx: float = h.global_position.x
		if absf(hx - _ex_last_x) < 2.0 and h.is_on_floor() and not foes.is_empty():
			_ex_still += 1
		else:
			_ex_still = 0
		_ex_last_x = hx
		if _ex_still > 40 and _ex_hop_t <= 0:  # blocked by a lee: a person climbs it (a jump, then a double jump) toward the nearest foe
			_ex_hop_t = 44
			_exam_hops += 1
		if _ex_hop_t > 0:
			if _ex_hop_t == 44 or _ex_hop_t == 26:
				_helper.call(&"_press", &"jump", 12)
			_ex_hop_t -= 1
		if foes.is_empty():
			if _bot.is_physics_processing():
				_bot.set_physics_process(false)
				for act0: StringName in SnowBot.ACTIONS:
					_bot._hold(act0, false)
			for act1: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry"]:
				Input.action_release(act1)
			return
	if foes.is_empty():
		if not _bot.is_physics_processing():
			_bot.set_physics_process(true)
		return
	if _t < _release_until and not in_exam:
		if not _bot.is_physics_processing():
			_bot.set_physics_process(true)
		return
	if absf(h.global_position.x - _eng_x) > 6.0 or h.state in [&"hurt", &"stagger"]:
		_eng_x = h.global_position.x
		_eng_t = _t
	elif _t - _eng_t > 240 and not in_exam and not (foes[0].state in [&"tell", &"attack"]):
		_release_until = _t + 150  # he has stood still 4 s answering nothing: the route walks on
		_eng_t = _t
		return
	_engaged_ticks += 1
	for fk: IchorEnemy in foes:
		_events["met_" + String(fk.enemy_id).trim_prefix("snow_")] = 1
	if _bot.is_physics_processing():
		_bot.set_physics_process(false)
		for act: StringName in SnowBot.ACTIONS:
			_bot._hold(act, false)
	if _t % 120 == 0 and OS.get_cmdline_user_args().has("--debug=1"):
		var col_txt: String = ""
		for ci: int in h.get_slide_collision_count():
			var cc: KinematicCollision2D = h.get_slide_collision(ci)
			col_txt += " %s@%s n=%s" % [str(cc.get_collider().get_class()) + ":" + str(cc.get_collider().name), str(cc.get_position().round()), str(cc.get_normal())]
		print("R41E HEROCOL floor=%s %s" % [str(h.is_on_floor()), col_txt])
	if _t % 120 == 0 and OS.get_cmdline_user_args().has("--debug=1"):
		var ds: PackedStringArray = PackedStringArray()
		for fe: IchorEnemy in foes:
			ds.append("%s@%d,%d:%s" % [String(fe.enemy_id), int(fe.global_position.x), int(fe.global_position.y), String(fe.state)])
		print("R39E DBG t=%d hero=(%d,%d) st=%s vx=%d foes=%s hold=%s" % [_t, int(h.global_position.x), int(h.global_position.y), String(h.state), int(h.velocity.x), ds, str(_helper.get(&"hold"))])
	_helper.set(&"foes", foes)
	_helper.set(&"hero", h)
	_helper.call(&"_play")


func _live_exam() -> SnowExam:
	for xn: Node in get_tree().get_nodes_in_group(&"snow_exam"):
		return xn as SnowExam
	return null


func _alive_kinds() -> Array[String]:
	var out: Array[String] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and not e.dead:
			out.append("%s@%d,%d" % [String(e.enemy_id).trim_prefix("snow_"), int(e.global_position.x), int(e.global_position.y)])
	return out


var _last_state: Dictionary = {}
var _seen_dead: Dictionary = {}
var _events: Dictionary = {}


## Counts what each kind did (tells, staggers, deaths) while he stands in the counted sub-area: the proof the stump's tell was met and the ram was fought.
func _watch_states() -> void:
	if _room.sub != sub_name:
		return
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null:
			continue
		var id: int = e.get_instance_id()
		var kind: String = String(e.enemy_id).trim_prefix("snow_")
		if e.dead and not _seen_dead.has(id):
			_seen_dead[id] = true
			_events[kind + ":killed"] = int(_events.get(kind + ":killed", 0)) + 1
		var prev: StringName = _last_state.get(id, &"") as StringName
		if e.state != prev:
			_last_state[id] = e.state
			if e.state in [&"tell", &"stagger", &"recover"] and kind in ["stump", "ram"]:
				var k: String = "%s:%s" % [kind, String(e.state)]
				_events[k] = int(_events.get(k, 0)) + 1


## The hostiles he would answer: within 300 px across, 110 px up or down, alive, not a hanging spawn the room has not woken.
func _engaged(h: Hero) -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead or not e.is_inside_tree() or not e.visible:
			continue
		if e.wake_px == SnowExam.ASLEEP_PX:  # Run 41 E: an exam member standing asleep is not a foe he answers yet (it stirs when its wave comes)
			continue
		var d: Vector2 = e.global_position - h.global_position
		if _floor_y != INF and not h.is_on_floor():
			d.y = e.global_position.y - _floor_y  # Run 40 E: mid-jump he is still on the level he jumped from (the probe used to hand a dodge jump back to the route bot, which walked on into the beam)
		var level_dy: float = 96.0 if e is RimeWisp else 32.0  # Run 40 E: a wisp hovers 40-60 px over its ground: a person under it fights it (the probe ignored it and took its needles)
		var reach_x: float = 760.0 if String(e.get_meta(&"snow_key", "")).contains("exam:m") else 300.0  # Run 41 E: a person in the exam stays and fights the whole yard
		if absf(d.x) < reach_x and absf(d.y) < level_dy:  # on his level: a foe on a ledge above is the route's (the SnowBot climbs, then he answers it)
			var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(h.global_position + Vector2(0.0, -20.0), e.global_position + Vector2(0.0, -20.0), Actor.L_WORLD)
			if _room.get_world_2d().direct_space_state.intersect_ray(q).is_empty():  # nothing solid between them (a wall is the route's too)
				out.append(e)
	return out


func _on_hurt(_p: Vector2, _d: int) -> void:
	if _room == null or not is_instance_valid(_room) or _room.sub != sub_name:
		return
	_hits += 1
	var who: String = "other"
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e != null and not e.dead and e.state in [&"tell", &"attack", &"recover"] and absf(e.global_position.x - _room.hero.global_position.x) < 260.0:
			who = "%s:%s" % [String(e.enemy_id).trim_prefix("snow_"), String(e.state)]
	if who == "other":
		who = "other@%d,%d" % [int(_p.x / 40.0) * 40, int(_p.y / 40.0) * 40]
	_hurt_by[who] = int(_hurt_by.get(who, 0)) + 1
	if OS.get_cmdline_user_args().has("--hurtlog=1"):  # Run 40 E: every hit with who stood near and what each was doing (the encounter a fix must name)
		var near: PackedStringArray = PackedStringArray()
		for n2: Node in get_tree().get_nodes_in_group(&"enemies"):
			var e2: IchorEnemy = n2 as IchorEnemy
			if e2 != null and not e2.dead and e2.global_position.distance_to(_room.hero.global_position) < 420.0:
				near.append("%s@%d,%d:%s" % [String(e2.enemy_id).trim_prefix("snow_"), int(e2.global_position.x), int(e2.global_position.y), String(e2.state)])
		var shots: int = get_tree().get_nodes_in_group(WarnedShot.GROUP).size()
		print("R40E HURT t=%d hero=(%d,%d) st=%s dmg=%d who=%s near=%s shots=%d" % [_t, int(_room.hero.global_position.x), int(_room.hero.global_position.y), String(_room.hero.state), _d, who, ",".join(near), shots])


# ---- stills (windowed runs only) --------------------------------------------------------------

func _shots_wanted() -> bool:
	if shots_dir == "" or _room == null or not is_instance_valid(_room):
		return false
	if every > 0 and _t % every == 0:
		return true
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead:
			continue
		var key: String = ""
		if e is VotiveRam:
			var r: VotiveRam = e as VotiveRam
			if e.state == &"tell" and e.state_f == 30:
				key = "ram_tell_%d" % r.get_instance_id()
			elif e.state == &"attack" and (absf(e.global_position.x - r.stake_x) >= r.leash() - 6.0):
				key = "ram_reach_%d" % r.get_instance_id()
			elif e.state == &"recover" and e.state_f == 14:
				key = "ram_hang_%d" % r.get_instance_id()
		elif e is PrayerBell:  # Run 41 E: the bell's tell (the rim glowing, 20 ticks in), one still per bell
			if e.state == &"tell" and e.state_f == 20:
				key = "bell_tell_%d" % e.get_instance_id()
		elif e is RimeStump:
			if (e as RimeStump).gold_now() and e.state_f == 30:
				key = "stump_gold_%d" % e.get_instance_id()
			elif e.state == &"tell" and e.state_f == 12:
				key = "stump_rear_%d" % e.get_instance_id()
		if key != "" and not _shot_gate.has(key):
			_shot_gate[key] = true
			_pending_tag = key.rsplit("_", true, 1)[0]
			return true
	return false


var _pending_tag: String = "t"


func _shoot_events() -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shots_dir) if not shots_dir.is_absolute_path() else shots_dir)
	var img: Image = get_viewport().get_texture().get_image()
	ColliderDump.to_srgb8(img)
	var path: String = (shots_dir if shots_dir.is_absolute_path() else ProjectSettings.globalize_path("res://" + shots_dir)).path_join("%s_%s_%02d_%s_x%d.png" % [scene_name, sub_name, _shot_n, _pending_tag if _pending_tag != "t" else "t%05d" % _t, int(_room.hero.global_position.x)])
	img.save_png(path)
	_shot_n += 1
	_pending_tag = "t"
