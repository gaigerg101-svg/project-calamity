extends Node
## Run 41 lane E: the Wasteland's rooms played at person pace (the Trooper, the Grenadier, the Mule on B's place41, hits per sub-area w1..w4). A Snow piece (trail = S1 + S2, falls = S3, ridge = S4 + S5, mountain = S6) is loaded at real damage with
## F2 R38 SNOW STUMP and R38 SNOW RAM pinned ON; the SnowBot walks the layout's own route (person style) and, whenever a hostile is within reach, hands the controls to the Run 37 first-timer bot
## (tools/r37/e_pairs.gd by path, never a copy: 22-34 tick reaction the first time a kind is met, 8-16 after, a 35 % / 12 % misread, one attack press in three hesitates).
## Hits taken are counted while he stands in the counted sub-area (--sub=s1); a run ends when he leaves it, dies, or runs out of seconds.
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r38/e_room.tscn -- --scene=trail --sub=s1 --x=200 --y=320 --runs=3 --secs=240
##   windowed + --shots=<dir> writes stills (the ram's tell, its full reach, the hang, the stump's gold tell, and one every --every ticks)
##   --mash=1: the "hand" style: the bare SnowBot (no dodging, it attacks what is in its way) for --secs seconds
## Prints "R39E ROOM <scene> <sub> run=<i> {...}" per run and "R39E ROOMS ..." at the end.
## Run 44 E (for D's tables, docs/goal44/LADDERS.md):
##   --scene=<res path> (place44) or a key of SCENES ("w" place41, "w44" place44);
##   --f2.<row>=on|off|true|false|1|0 (the other tools' on|off spelling);
##   --retry=1: a death does not end the run: he gets up at the last checkpoint (the hero's own death path), the route bot is rewound to the first step past it, and the run goes on
##     until he passes the window's far edge, --max_deaths (default 6) or --secs; per room it counts hits, deaths, attempts (1 + deaths), walk-back seconds (death -> back at the x he died)
##     and the read time (first foe on screen -> its first tell's end = the first possible damage);
##   --rooms=<rooms44.json> (D's [{id, area, x0, x1, beat, band, slot}]) gives one row per room ("R44E ROOM <id> run=<i> {...}", then "R44E ROOMS <id> ..." with the 5-seed medians);
##   --room=<id> sets --xlo/--xhi from that file;
##   --warm=1 on a Wasteland place: the kinds placed before the window's left edge (its spawns, "wl_<kind>") are read as learnt (8-16 ticks, 12 % misread); --known=w1..w5 picks the static
##     place41 row instead (KNOWN_BEFORE_WL). Teach rooms run cold, twist/exam rooms warm (the lead, 01:00).
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r38/e_wl_room.tscn -- --scene=res://rooms/wasteland/place44.tscn --f2.r44_hard_wasteland=on
##     --rooms=res://data/wasteland/rooms44.json --room=w4_exam --retry=1 --warm=1 --runs=5 --secs=240

const SCENES: Dictionary = {"w": "res://rooms/wasteland/place41.tscn", "w44": "res://rooms/wasteland/place44.tscn"}
## Run 44 E: the kinds a person has fought before each sub-area of place41 (W1 Troopers; W2 + the Grenadier; W3 + the Kite; W4 + the Mule). place44 derives its own from its spawns.
const KNOWN_BEFORE_WL: Dictionary = {"w1": [], "w2": ["wl_trooper"], "w3": ["wl_trooper", "wl_grenadier"], "w4": ["wl_trooper", "wl_grenadier", "wl_kite"],
	"w5": ["wl_trooper", "wl_grenadier", "wl_kite", "wl_mule"]}
var retry: bool = false
var max_deaths: int = 6
var rooms_path: String = ""
var room_id: String = ""
var _rooms: Array[Dictionary] = []
var _rstat: Dictionary = {}  ## room id -> {hits, deaths, attempts, walkback_t, ticks, seen_t, read_t, hit_t}
var _room_runs: Dictionary = {}  ## room id -> Array of per-run rows
var _deaths: int = 0
var _death_x: float = INF
var _death_room: String = ""
var _death_t: int = -1
var _known_txt: String = ""
var hp_pin: int = 0
var ranged: bool = false
## Run 40 E (--warm=1): the kinds a person has already fought when he reaches each sub-area in the Snow's order (S1 stump + pilgrims, S2 wardens + the ram, S3 bells,
## S5 the wisp + cubs). Cold (the default, Run 39's method) treats every kind as first met in every room.
const KNOWN_BEFORE: Dictionary = {"s1": [], "s2": ["stump", "pilgrim"], "s3": ["stump", "pilgrim", "warden", "ram"], "s5": ["stump", "pilgrim", "warden", "ram", "bell"],
	"s6": ["stump", "pilgrim", "warden", "ram", "bell", "wisp", "cub"]}
var warm: bool = false
const PAIRS: GDScript = preload("res://tools/r37/e_pairs.gd")

var scene_name: String = "w"
var sub_name: String = "w1"
var x_lo: float = -INF  ## --xlo/--xhi: hits are counted while he stands in this x window (B's room ids do not follow the sub-area boundaries)
var x_hi: float = INF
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
var extra: String = ""
var r63k_weapon: StringName = &""  ## R63K: --weapon=
var _r63k_first: Dictionary = {}  ## R63K: enemy instance id -> the tick of its first blow
var _room: WastelandRoom = null
var _bot: WastelandBot = null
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
		elif a.begins_with("--xlo="):
			x_lo = float(a.substr(6))
		elif a.begins_with("--xhi="):
			x_hi = float(a.substr(6))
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
			f2_pins[StringName(kv[0])] = kv[1].to_lower() in ["true", "on", "1"]  # Run 44 E: on|off as the other tools spell it
		elif a == "--retry=1":
			retry = true
		elif a.begins_with("--max_deaths="):
			max_deaths = int(a.substr(13))
		elif a.begins_with("--rooms="):
			rooms_path = a.substr(8)
		elif a.begins_with("--room="):
			room_id = a.substr(7)
		elif a == "--style=ranged":  # Run 44 E (item 5): the camper: the bow only, kept 150-260 px from the nearest foe, the same dodges
			ranged = true
		elif a.begins_with("--hp="):  # Run 44 E: his max hp for this probe (a tool check of the retry path; real runs leave it)
			hp_pin = int(a.substr(5))
		elif a.begins_with("--extra="):  # Run 42 E: enemies the layout does not place yet: <scene path>@x,y[,wake];<scene path>@x,y ... (world px; y = the floor under it)
			extra = a.substr(8)
		# R63K begin
		elif a.begins_with("--weapon="):
			r63k_weapon = StringName(a.substr(9))
		# R63K end
	# R63K begin: Run 63 K (C1): every kill's blows (its hits_taken) and seconds from its first blow, with the room it died in
	Events.hit_landed.connect(func(att: Node, victim: Node, _p: Vector2, _d: int) -> void:
		if att is Hero and victim is IchorEnemy and not _r63k_first.has(victim.get_instance_id()):
			_r63k_first[victim.get_instance_id()] = _t)
	Events.enemy_died.connect(func(en: Node2D, _p: Vector2, _i: int) -> void:
		var ie: IchorEnemy = en as IchorEnemy
		if ie == null:
			return
		var f0: int = int(_r63k_first.get(ie.get_instance_id(), -1))
		var rid: String = _room.sub if is_instance_valid(_room) else "?"
		for rv: Variant in _rooms:
			var rd: Dictionary = rv as Dictionary
			if ie.global_position.x >= float(rd.get("x0", 0.0)) and ie.global_position.x < float(rd.get("x1", 0.0)):
				rid = String(rd.get("id", rid))
		print("R63K KILL kind=%s blows=%d secs=%.2f hp=%d blocked=%d room=%s t=%.1f" % [String(ie.enemy_id), ie.hits_taken, float(_t - f0) / 60.0 if f0 >= 0 else -1.0,
			ie.health.max_hp, ie.blocked_hits, rid, float(_t) / 60.0]))
	# R63K end
	await get_tree().process_frame
	HeroHud.card_seen = true
	CombatConfig.section("r35m")["double_tap_ticks"] = 2  # as the snow probe: the bot's turn-and-press is a dash otherwise
	_load_rooms()
	var all_hits: Array[int] = []
	var all_deaths: Array[int] = []
	var cleared: int = 0
	for i: int in runs:
		var res: Dictionary = await _run(i + 1)
		print("R39E ROOM %s %s run=%d %s" % [scene_name, sub_name, i + 1, JSON.stringify(res)])
		all_hits.append(int(res["hits"]))
		all_deaths.append(int(res.get("deaths", 0)))
		if String(res["result"]) == "left":
			cleared += 1
	var tot: int = 0
	for h: int in all_hits:
		tot += h
	print("R39E ROOMS %s %s mode=%s runs=%d left_alive=%d hits=%s mean_hits=%.2f hurt_by=%s" % [scene_name, sub_name, ("mash" if mash else ("ranged" if ranged else "person")) + ("_warm" if warm else ""), runs, cleared, str(all_hits), float(tot) / float(maxi(1, runs)), JSON.stringify(_hurt_by)])
	if retry or not _rooms.is_empty():
		print("R44E RUNS %s mode=%s%s retry=%s deaths=%s hits=%s known=%s" % [scene_name, "person", "_warm" if warm else "_cold", str(retry), str(all_deaths), str(all_hits), _known_txt])
		for rid: String in _room_runs.keys():
			var rows: Array = _room_runs[rid] as Array
			var hs: Array[float] = []
			var ds: Array[float] = []
			var ats: Array[float] = []
			var wbs: Array[float] = []
			var rds: Array[float] = []
			for rv: Variant in rows:
				var r: Dictionary = rv as Dictionary
				hs.append(float(r["hits"]))
				ds.append(float(r["deaths"]))
				ats.append(float(r["attempts"]))
				wbs.append(float(r["walkback_s"]))
				if float(r["read_s"]) >= 0.0:
					rds.append(float(r["read_s"]))
			print("R44E ROOMS %s runs=%d hits=%s med_hits=%.1f mean_hits=%.2f deaths=%s med_deaths=%.1f attempts=%s med_failed=%.1f walkback_s=%s read_s_min=%s" % [rid, rows.size(), str(hs), _median(hs), _mean(hs),
				str(ds), _median(ds), str(ats), _median(ds), str(wbs), str(rds.min()) if not rds.is_empty() else "-"])
	get_tree().quit(0)


static func _median(a: Array[float]) -> float:
	if a.is_empty():
		return 0.0
	var s: Array[float] = a.duplicate()
	s.sort()
	var n: int = s.size()
	return s[n / 2] if n % 2 == 1 else (s[n / 2 - 1] + s[n / 2]) * 0.5


static func _mean(a: Array[float]) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / float(maxi(1, a.size()))


## Run 44 E: D's rooms44.json ([{id, area, x0, x1, ...}] or {"rooms": [...]}); --room=<id> narrows the window to one of them.
func _load_rooms() -> void:
	_rooms.clear()
	if rooms_path == "":
		return
	var p: String = rooms_path
	if not FileAccess.file_exists(p):
		push_error("R44E no rooms file %s" % p)
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	var arr: Array = []
	if v is Array:
		arr = v as Array
	elif v is Dictionary:
		arr = (v as Dictionary).get("rooms", []) as Array
	for rv: Variant in arr:
		if rv is Dictionary and (rv as Dictionary).has("x0") and (rv as Dictionary).has("x1"):
			_rooms.append(rv as Dictionary)
	if room_id != "":
		for r: Dictionary in _rooms:
			if String(r.get("id", "")) == room_id:
				x_lo = float(r["x0"])
				x_hi = float(r["x1"])
	print("R44E ROOMS_FILE %s rooms=%d window=[%s,%s]" % [p, _rooms.size(), str(x_lo), str(x_hi)])


func _room_at(x: float) -> String:
	for r: Dictionary in _rooms:
		if x >= float(r["x0"]) and x < float(r["x1"]):
			return String(r.get("id", ""))
	return "window" if _rooms.is_empty() else ""


func _rs(rid: String) -> Dictionary:
	if not _rstat.has(rid):
		_rstat[rid] = {"hits": 0, "deaths": 0, "attempts": 1, "walkback_t": 0, "ticks": 0, "seen_t": -1, "read_t": -1, "hit_t": -1}
	return _rstat[rid] as Dictionary


## The kinds placed before x (the place's own spawns: "wl_" + kind): what a person has fought on the way in.
func _kinds_before(x: float) -> Array[String]:
	var out: Array[String] = []
	for iv: Variant in (_room.rd.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if String(it.get("k", "")) == "spawn" and float(it.get("x", 0.0)) < x:
			var kid: String = "wl_" + String(it.get("kind", ""))
			if not out.has(kid):
				out.append(kid)
	return out


## After a death he stands at the last checkpoint: carry the route on from the first step at or past it.
func _on_respawned(pos: Vector2) -> void:
	if _bot == null or not is_instance_valid(_bot):
		return
	if _bot.has_method(&"_on_respawned"):  # Run 44 D's bot rewinds itself (its own hero_respawned handler): only hand it the controls back
		if not _bot.is_physics_processing():
			_bot.set_physics_process(true)
		return
	var j: int = 0
	while j < _bot.route.size():
		var st: Dictionary = _bot.route[j] as Dictionary
		if float(st.get("x", st.get("x0", 0.0))) >= pos.x - 4.0:
			break
		j += 1
	_bot.ri = j - 1
	_bot._next()
	if not _bot.is_physics_processing():
		_bot.set_physics_process(true)


func _setup_world(seed_v: int) -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")  # GG's body in any window (Run 41 P0: "why is it old sprite")
	for k: StringName in f2_pins.keys():
		F2Tunables.set_value(k, bool(f2_pins[k]))
	SnowEnemies.busy_until = 0
	SnowEnemies.register_f2()
	WastelandRoom.killed.clear()
	HotVent.ridden_once = false
	WastelandRoom.entry = start if start != Vector2.INF else Vector2.INF
	Kit.force_active = 1
	Kit.reset_story()
	for k2: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:
		Kit.unlock(k2)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	WastelandRoom.scene_handler = func(p: String) -> void: print("R39E LEFT ", p)
	var scene_path: String = scene_name if scene_name.begins_with("res://") else String(SCENES.get(scene_name, ""))  # Run 44 E: --scene=<res path> (place44)
	var sc: Node = (load(scene_path) as PackedScene).instantiate()
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_room = sc as WastelandRoom
	if start != Vector2.INF and retry:  # Run 44 E: a probe that starts mid-place: every checkpoint behind the start is taken and the start is the checkpoint (a death never goes back further)
		for cv: Variant in (_room.rd.get("checkpoints", []) as Array):
			var cd: Dictionary = cv as Dictionary
			if float(cd.get("x", 0.0)) <= start.x + 1.0 and not _room.cps_taken.has(String(cd.get("id", ""))):
				_room.cps_taken.append(String(cd.get("id", "")))
		_room.set_checkpoint(start, "e_start")
	if ranged:
		_room.hero.combat.set_slot(&"a", &"sagitta")  # the bow in hand whatever the chain says (a probe)
	# R63K begin: Run 63 K (C1's table): --weapon=ferrum|arcanum|sagitta in hand (a probe), printed with the arrival
	if r63k_weapon != &"":
		_room.hero.combat.set_slot(&"a", r63k_weapon)
	print("R63K ARRIVAL level=%d max_hp=%d weapon=%s combat=%s" % [Loadout.level(), _room.hero.max_hp, String(_room.hero.combat.weapon), str(R63Scope.combat())])
	# R63K end
	if hp_pin > 0:
		_room.hero.max_hp = hp_pin
		_room.hero.hp = hp_pin
	for part: String in extra.split(";", false):  # Run 42 E (--extra): enemies placed by the probe
		var at: PackedStringArray = part.split("@")
		var xy: PackedStringArray = at[1].split(",")
		var ex: Node2D = (load(at[0]) as PackedScene).instantiate() as Node2D
		ex.position = Vector2(float(xy[0]), float(xy[1]))
		if xy.size() > 2:
			ex.set(&"wake_px", float(xy[2]))
		sc.add_child(ex)
	_helper = PAIRS.new() as Node
	_helper.set(&"helper_mode", true)
	add_child(_helper)  # in the tree: the wisp and bell answers read the shots' groups
	_helper.set(&"rng", RandomNumberGenerator.new())
	(_helper.get(&"rng") as RandomNumberGenerator).seed = seed_v * 7 + 3
	_helper.set(&"hero", _room.hero)
	_helper.set(&"person", true)
	if retry and x_hi == INF:  # Run 44 E: a retry run needs an x window (leaving it backwards after a death is not "left"): the sub-area's own span
		for sv: Variant in (_room.rd.get("subs", []) as Array):
			if String((sv as Dictionary).get("id", "")) == sub_name:
				x_lo = float((sv as Dictionary)["x0"])
				x_hi = float((sv as Dictionary)["x1"])
	if warm:  # Run 40 E: a person reaches this sub-area having met the kinds of the earlier ones (the Snow's order): those tells are read as learnt (8-16 ticks, 12 % misread)
		var known: Dictionary[String, int] = {}
		if KNOWN_BEFORE_WL.has(known_key):  # Run 44 E: place41's static rows
			for k1: String in KNOWN_BEFORE_WL[known_key] as Array:
				known[k1] = 1
		elif _room.rd.has("items") and known_key == "":  # Run 44 E: a Wasteland place: the kinds its spawns put before the window
			var x0: float = x_lo
			if x0 == -INF:
				for sv2: Variant in (_room.rd.get("subs", []) as Array):
					if String((sv2 as Dictionary).get("id", "")) == sub_name:
						x0 = float((sv2 as Dictionary)["x0"])
			for k3: String in _kinds_before(x0):
				known[k3] = 1
		else:
			for k: String in KNOWN_BEFORE.get(known_key if known_key != "" else sub_name, []) as Array:
				known["snow_" + k] = 1
		_helper.set(&"seen", known)
		_known_txt = ",".join(PackedStringArray(known.keys()))
		if seed_v == 1:
			print("R44E WARM known=[%s]" % _known_txt)
	_bot = WastelandBot.new()
	_bot.name = "WastelandBot"
	_bot.room = _room
	_bot.style = &"human"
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
	_rstat.clear()
	_deaths = 0
	_death_x = INF
	_death_room = ""
	_death_t = -1
	var hurt_cb: Callable = _on_hurt
	Events.hero_hurt.connect(hurt_cb)
	var died_cb: Callable = func(_p: Vector2) -> void: _died = true
	Events.hero_died.connect(died_cb)
	var resp_cb: Callable = _on_respawned
	if retry:
		Events.hero_respawned.connect(resp_cb)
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
		"hp": _room.hero.hp if is_instance_valid(_room) and is_instance_valid(_room.hero) else -1, "route": "%d/%d" % [_bot.ri, _bot.route.size()] if _bot != null else "-", "assists": _bot.assists if _bot != null else -1, "events": _events.duplicate(), "alive": _alive_kinds(),
		"deaths": _deaths}
	if Events.hero_respawned.is_connected(resp_cb):
		Events.hero_respawned.disconnect(resp_cb)
	if _death_t >= 0 and _death_room != "":  # died and never got back to that x: the walk-back runs to the end of the run
		_rs(_death_room)["walkback_t"] = int(_rs(_death_room)["walkback_t"]) + (_t - _death_t)
	for rid: String in _rstat.keys():
		var s: Dictionary = _rstat[rid] as Dictionary
		var row: Dictionary = {"hits": s["hits"], "deaths": s["deaths"], "attempts": s["attempts"], "walkback_s": snappedf(float(s["walkback_t"]) / 60.0, 0.1), "secs": snappedf(float(s["ticks"]) / 60.0, 0.1),
			"read_s": snappedf(float(int(s["read_t"]) - int(s["seen_t"])) / 60.0, 0.01) if int(s["read_t"]) >= 0 and int(s["seen_t"]) >= 0 else -1.0,
			"first_hit_s": snappedf(float(int(s["hit_t"]) - int(s["seen_t"])) / 60.0, 0.01) if int(s["hit_t"]) >= 0 and int(s["seen_t"]) >= 0 else -1.0,
			"seen_by": s.get("seen_by", ""), "read_by": s.get("read_by", "")}
		if retry or not _rooms.is_empty():
			print("R44E ROOM %s run=%d %s" % [rid, i, JSON.stringify(row)])
		if not _room_runs.has(rid):
			_room_runs[rid] = []
		(_room_runs[rid] as Array).append(row)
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
	if _in_window():
		_in_sub = true
		_track_room(h)
	elif _in_sub and (not retry or h.global_position.x > x_hi):  # Run 44 E: with --retry only the far edge ends it (a death puts him back before the window)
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
	if _death_t >= 0 and h.global_position.x >= _death_x - 8.0 and h.state != &"hurt":  # Run 44 E: back where he died: the walk-back is over
		if _death_room != "":
			_rs(_death_room)["walkback_t"] = int(_rs(_death_room)["walkback_t"]) + (_t - _death_t)
		_death_t = -1
	if _died or h.hp <= 0:
		if retry and _deaths < max_deaths:  # Run 44 E: he gets up at the checkpoint and tries again
			_died = false
			_deaths += 1
			var drm: String = _room_at(h.global_position.x)
			if drm != "":
				_rs(drm)["deaths"] = int(_rs(drm)["deaths"]) + 1
				_rs(drm)["attempts"] = int(_rs(drm)["attempts"]) + 1
			if _death_t >= 0 and _death_room != "":
				_rs(_death_room)["walkback_t"] = int(_rs(_death_room)["walkback_t"]) + (_t - _death_t)
			_death_x = h.global_position.x
			_death_room = drm
			_death_t = _t
			print("R44E DEATH t=%d x=%d room=%s deaths=%d cp=%s@%s" % [_t, int(h.global_position.x), drm, _deaths, _room.cp_id, str(_room.cp_pos)])
			for act2: StringName in [&"move_left", &"move_right", &"jump", &"dash", &"attack_a", &"parry", &"move_down", &"grapple"]:
				Input.action_release(act2)
			return
		_result = "died"
		return
	if _bot != null and _bot.done:
		_result = "left"
		return
	if _t in [30, 120, 240] and OS.get_cmdline_user_args().has("--debug=1"):
		print("R39E ALIVE t=%d hero=(%d,%d) %s" % [_t, int(h.global_position.x), int(h.global_position.y), str(_alive_kinds())])
	if h.is_on_floor():
		_floor_y = h.global_position.y
	if OS.get_cmdline_user_args().has("--trace=1"):  # Run 44 E: every tick a foe tells or strikes: his state and height, its state and tick (why a dodge failed)
		for tn: Node in get_tree().get_nodes_in_group(&"enemies"):
			var te: IchorEnemy = tn as IchorEnemy
			if te != null and not te.dead and te.state in [&"tell", &"attack"] and absf(te.global_position.x - h.global_position.x) < 200.0:
				print("R44E TRACE t=%d %s:%s f=%d at %d | hero x=%d y=%d st=%s floor=%s held=%s" % [_t, String(te.enemy_id), String(te.state), te.state_f, int(te.global_position.x), int(h.global_position.x), int(h.global_position.y), String(h.state), str(h.is_on_floor()), str(_helper.get(&"hold")) + " ra=" + str(_helper.get(&"react_at")) + " wr=" + str(_helper.get(&"wrong")) + " tick=" + str(te.tick)])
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
				for act0: StringName in WastelandBot.ACTIONS:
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
		for act: StringName in WastelandBot.ACTIONS:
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
	if ranged:
		_play_ranged(h, foes)
	else:
		_helper.call(&"_play")


## Run 44 E: per room, the ticks he spends in it, the first tick a live foe stands on screen while he is in it, and the end of the first tell begun after that (the first possible damage).
func _track_room(h: Hero) -> void:
	var rid: String = _room_at(h.global_position.x)
	if rid == "":
		return
	var s: Dictionary = _rs(rid)
	s["ticks"] = int(s["ticks"]) + 1
	if int(s["read_t"]) >= 0:
		return
	var c: Vector2 = _room.cam.get_screen_center_position()
	var view: Rect2 = Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: IchorEnemy = n as IchorEnemy
		if e == null or e.dead or not e.visible:
			continue
		if int(s["seen_t"]) < 0 and view.has_point(e.global_position + Vector2(0.0, -16.0)):
			s["seen_t"] = _t
			s["seen_by"] = "%s@%d" % [String(e.enemy_id), int(e.global_position.x)]
		if int(s["seen_t"]) >= 0 and e.state == &"tell":
			s["read_t"] = _t - e.state_f + int(e.atk.get("tell_f", 0))  # the tell's last tick = the first tick it can hurt
			s["read_by"] = "%s:%s@%d" % [String(e.enemy_id), String(e.atk_id), int(e.global_position.x)]
			return


## Run 44 E (item 5, room_design rule 9): the ranged-only player. He answers every tell as the person bot does (its _dodge), otherwise keeps 150-260 px from the nearest foe,
## aims at it and looses arrows (the bow held: hold-to-repeat). A room this player clears at 0 damage is flagged to D.
func _play_ranged(h: Hero, foes: Array[IchorEnemy]) -> void:
	var target: IchorEnemy = null
	var td: float = INF
	for e: IchorEnemy in foes:
		if not is_instance_valid(e) or e.dead:
			continue
		if bool(_helper.call(&"_dodge", e)):
			_helper.call(&"_apply")
			return
		var d: float = absf(e.global_position.x - h.global_position.x)
		if d < td:
			td = d
			target = e
	if target != null:
		var away: StringName = &"move_left" if target.global_position.x > h.global_position.x else &"move_right"
		var toward: StringName = &"move_right" if away == &"move_left" else &"move_left"
		if td < 150.0:
			_helper.call(&"_press", away, 2)
		elif td > 260.0:
			_helper.call(&"_press", toward, 2)
		h.input.mouse_override = target.global_position + Vector2(0.0, -20.0)
		_helper.call(&"_press", &"attack_a", 2)
	_helper.call(&"_apply")


func _in_window() -> bool:
	if _room == null or not is_instance_valid(_room) or _room.hero == null:
		return false
	if x_hi < INF or x_lo > -INF:
		var hx: float = _room.hero.global_position.x
		return hx >= x_lo and hx <= x_hi
	return _room.sub == sub_name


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
	if not _in_window():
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
	if _room == null or not is_instance_valid(_room) or not _in_window():
		return
	_hits += 1
	var hrm: String = _room_at(_room.hero.global_position.x)  # Run 44 E: per room
	if hrm != "":
		var hs: Dictionary = _rs(hrm)
		hs["hits"] = int(hs["hits"]) + 1
		if int(hs["hit_t"]) < 0:
			hs["hit_t"] = _t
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
		elif e is WlMule:  # Run 44 E: the redone rear at 1x: the dip, the climb, the peak, the drop (tell 1-37), the impact (attack 2, 6)
			if e.state == &"tell" and e.state_f in [2, 11, 20, 29, 38]:
				key = "mule_tell%02d_%d" % [e.state_f, e.get_instance_id()]
			elif e.state == &"attack" and e.state_f in [2, 6]:
				key = "mule_slam%d_%d" % [e.state_f, e.get_instance_id()]
		elif e is WlGrenadier:  # Run 44 E: the spit's tell at 1x: the cocked flask held (0, 8, 16), the swing (24, 28), the throw (attack 2)
			if e.state == &"tell" and e.state_f in [1, 9, 17, 25, 29]:
				key = "gren_tell%02d_%d" % [e.state_f, e.get_instance_id()]
			elif e.state == &"attack" and e.state_f == 2:
				key = "gren_throw_%d" % e.get_instance_id()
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
	var path: String = (shots_dir if shots_dir.is_absolute_path() else ProjectSettings.globalize_path("res://" + shots_dir)).path_join("%s_%s_%02d_%s_x%d.png" % [scene_name.get_file().get_basename(), sub_name, _shot_n, _pending_tag if _pending_tag != "t" else "t%05d" % _t, int(_room.hero.global_position.x)])
	img.save_png(path)
	_shot_n += 1
	_pending_tag = "t"
