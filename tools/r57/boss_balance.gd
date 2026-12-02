extends Node
## Run 57 lead (tools): THE BALANCE STAGE for the new Wasteland boss (docs/goal57/BOSS_DESIGN.md sections 7, 8). One fight at a time at REAL damage (the
## cheat's DAMAGE x at 1 and GOD MODE off: asserted and printed), a person bot (tools/r57/boss_bot.gd) that reads only what is drawn (tools/r57/boss_reader.gd).
## Talks to the boss only through has_method / call / get (R57Boss / R57Arena are never named: this parses on a tree without lane W's code).
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path C:/Users/gaige/calamity-demo-3 res://tools/r57/boss_balance.tscn -- --fights=6
##     [--seed=1] [--hp=5] [--boss=real|fake] [--probe=tells] [--film=<abs dir>] [--max_s=300] [--choice=kill|spare] [--tells=<json path>] [--debug=1]
## --boss=real (the default) falls back to the FAKE boss (tools/r57/fake_arena.gd + fake_boss.gd) while rooms/boss/wasteland_r57.tscn does not exist.
## Prints one "R57 BOSS <i> {...}" line per fight and one "R57 BOSSES ..." summary; --probe=tells prints "R57 PROBE ..." lines and exits 1 when a move's
## tell was never named or named wrong; --film writes a JPEG of the viewport per tick (windowed only; capped at 4.5 min of wall time).

const REAL_SCENE: String = "res://rooms/boss/wasteland_r57.tscn"
const ARENA_SCRIPT: String = "res://game/world/wasteland/r57_arena.gd"
const BOT: String = "res://tools/r57/boss_bot.gd"
const READER: String = "res://tools/r57/boss_reader.gd"
const FAKE_ARENA: String = "res://tools/r57/fake_arena.gd"
const KIT_KEYS: Array[StringName] = [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]
const HERO_SPAWN: Vector2 = Vector2(600.0, 296.0)
const FILM_WALL_MS: int = 270000

var fights: int = 6
var seed0: int = 1
var hero_hp: int = 5
var hp_given: bool = false
var boss_kind: String = "real"
var probe: String = ""
var film: String = ""
var max_s: float = 300.0  ## the contract's 5-minute cap a fight
var choice: String = "kill"
var debug: bool = false
var trace: String = ""  ## --trace=<move id>: one line a tick while that move runs (diagnosis)
var carry: bool = true  ## --carry=0: wipe what the bot has met before every fight (default: it carries over the fights of this run: a person retries)
var carry_met: Dictionary = {}  ## tell -> times met, shared by every fight's bot of this run
var carry_warn: Dictionary = {}  ## tell -> the warn length it has seen
var tells_path: String = "res://data/bosses/r57_boss.json"  ## --tells=<path>: another tells table (a probe of the reader itself)
var use_real: bool = false
var exit_code: int = 0
var autorun: bool = true  ## tests set false before add_child (no fights, no quit)

var arena: Node = null
var hero: Hero = null
var boss: Node2D = null
var reader: RefCounted = null
var bot: RefCounted = null
var died: bool = false
var ended: StringName = &""
var hits: Array[Dictionary] = []
var uses: Dictionary = {}  ## move -> starts (labels: the boss's own events)
var starts: Array[Dictionary] = []  ## {move, start (reader tick), tell, at}
var parts_broken: Array[String] = []
var named_log: Array[Dictionary] = []  ## {tick, tell}: every tell the reader first named (reader ticks)
var mana_pin: float = 0.0
var weapon_pin: String = ""
var rows_line: String = ""
var off_rows: PackedStringArray = PackedStringArray()  ## --rows_off=a,b: F2 rows forced OFF for this run (the lead, 30 Nov 04:50: a row that is ON by default read with it OFF)
var extra_rows: PackedStringArray = PackedStringArray()  ## --rows=a,b: extra F2 rows ON for this run (the lead, 30 Nov 03:57: the moonshot's reading); a run without the flag is unchanged
# R63H begin
var r63h_bot: String = ""  ## --bot=<path>; "" = Run 57's person bot
var r63h_xp: int = -1  ## --xp=<n>: the arrival's level (-1 = the stage's old level 1)
var r63h_weapon: String = ""  ## --weapon=<id>: the weapon in hand ("" = the class default)
var r63h_cheese: String = ""  ## --cheese=<name>: handed to the bot (tools/r63h/cheese_bot.gd)
var r63h_nums: Dictionary = {}  ## --num=id:value,...: F2 numbers pinned each fight
# R63H end


func _ready() -> void:
	if not autorun:
		return
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	HeroHud.enabled = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--hp="):
			hero_hp = int(a.substr(5))
			hp_given = true
		elif a.begins_with("--boss="):
			boss_kind = a.substr(7)
		elif a.begins_with("--probe="):
			probe = a.substr(8)
		elif a.begins_with("--film="):
			film = a.substr(7)
		elif a.begins_with("--max_s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--choice="):
			choice = a.substr(9)
		elif a.begins_with("--tells="):
			tells_path = a.substr(8)
		elif a.begins_with("--trace="):
			trace = a.substr(8)
		elif a == "--debug=1":
			debug = true
		elif a == "--carry=0":
			carry = false
		elif a.begins_with("--rows="):
			extra_rows = a.substr(7).split(",", false)
		elif a.begins_with("--rows_off="):
			off_rows = a.substr(11).split(",", false)
		# R63H begin
		elif a.begins_with("--bot="):
			r63h_bot = a.substr(6)  # Run 63 H: another bot by path (tools/r63h/cheese_bot.gd: the cheese probes)
		elif a.begins_with("--xp="):
			r63h_xp = int(a.substr(5))  # Run 63 H: the arrival's level (Loadout.xp), printed first
		elif a.begins_with("--weapon="):
			r63h_weapon = a.substr(9)  # Run 63 H: ferrum | arcanum | sagitta in hand
		elif a.begins_with("--cheese="):
			r63h_cheese = a.substr(9)
		elif a.begins_with("--num="):
			for kv: String in a.substr(6).split(",", false):  # Run 63 H: an F2 NUMBER pinned for the reading (K's r63k_attack_pace=0.94, the shipped default)
				var p: PackedStringArray = kv.split(":")
				if p.size() == 2:
					r63h_nums[StringName(p[0])] = float(p[1])
		# R63H end
	use_real = boss_kind != "fake" and ResourceLoader.exists(REAL_SCENE) and ResourceLoader.exists(ARENA_SCRIPT)
	if boss_kind != "fake" and not use_real:
		print("R57 BOSS NOTE the real arena (%s) is not in this tree: the FAKE boss plays (tools/r57/fake_boss.gd)" % REAL_SCENE)
	if probe != "" or film != "":
		fights = 1
	if probe != "" and not hp_given:
		hero_hp = 99  # the probe wants every move, not a balance number
	await get_tree().process_frame
	var res: Array[Dictionary] = []
	for i: int in fights:
		var r: Dictionary = await _fight(seed0 + i, i)
		res.append(r)
		if probe == "":
			print("R57 BOSS %d %s" % [i + 1, JSON.stringify(r)])
	if probe != "":
		_print_probe()
	else:
		_summary(res)
	R57Scope.force_arena = -1
	get_tree().quit(exit_code)


func _pins() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	for r: String in extra_rows:
		F2Tunables.set_value(StringName(r), true)
	for r: String in off_rows:
		F2Tunables.set_value(StringName(r), false)
	R57Scope.force_arena = 1 if use_real else -1
	F2Tunables.set_value(BossDeath.ROW, true)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in KIT_KEYS:
		Kit.unlock(k)
	WalkFirst.force = -1
	R35Move.approach_seen = true
	# R63H begin
	for nk: Variant in r63h_nums.keys():
		F2Tunables.set_value(StringName(String(nk)), float(r63h_nums[nk]))
	if r63h_xp >= 0:
		F2Tunables.set_value(Loadout.F2_LEVELS, true)  # the pinned arrival level applies (as tools/r60b/boss_balance.gd: clear_for_test turned R22 LEVELS off)
		Loadout.xp_in_headless = true
		Loadout.xp = r63h_xp
	# R63H end
	var dx: int = CheatsPage.damage_x()
	var god: bool = F2Tunables.get_b(CheatsPage.GOD, false)
	assert(dx == 1, "R57 BOSS: the damage cheat must be 1")
	assert(not god, "R57 BOSS: god mode must be off")
	if dx != 1 or god:
		push_error("R57 BOSS: not real damage (damage_x=%d god=%s)" % [dx, str(god)])
		exit_code = 2
	rows_line = "r57_boss=%s force_arena=%d damage_x=%d god=%s boss=%s extra_on=%s" % [str(F2Tunables.get_b(R57Scope.ROW_BOSS, false)), R57Scope.force_arena, dx, str(god), "real" if use_real else "fake", (",".join(extra_rows) if extra_rows.size() > 0 else "-") + (" off=" + ",".join(off_rows) if off_rows.size() > 0 else "")]


func _build(seed_v: int) -> bool:
	if use_real:
		var sc: GDScript = load(ARENA_SCRIPT) as GDScript
		sc.set(&"skip_entrance", true)
		sc.set(&"seed", seed_v)
		sc.set(&"hero_spawn", HERO_SPAWN)
		sc.set(&"no_auto_reload", true)
		var old: Node = get_tree().root.get_node_or_null("World")
		if old != null:
			get_tree().root.remove_child(old)
			old.free()
		var w: Node = (load(REAL_SCENE) as PackedScene).instantiate()
		w.name = "World"
		get_tree().root.add_child(w)
		get_tree().current_scene = w
		arena = w
	else:
		arena = (load(FAKE_ARENA) as GDScript).call(&"build", get_tree(), seed_v, HERO_SPAWN) as Node
	await get_tree().physics_frame
	hero = arena.get(&"hero") as Hero
	boss = arena.get(&"boss") as Node2D
	return hero != null and boss != null


func _fight(seed_v: int, idx: int) -> Dictionary:
	_pins()
	if not await _build(seed_v):
		exit_code = 3
		return {"result": "error", "why": "no hero or boss on the arena"}
	if Beats.is_playing():
		Beats.skip()
	hero.max_hp = hero_hp
	hero.hp = hero_hp
	# R63H begin
	if r63h_weapon != "":
		hero.combat.set_slot(&"a", StringName(r63h_weapon))
	# R63H end
	hero.combat.mana = hero.combat.mana_max
	mana_pin = hero.combat.mana_max
	weapon_pin = String(hero.combat.weapon)
	reader = (load(READER) as GDScript).new(tells_path) as RefCounted
	# R63H begin
	bot = (load(r63h_bot if r63h_bot != "" else BOT) as GDScript).new() as RefCounted
	if r63h_cheese != "" and &"cheese" in bot:
		bot.set(&"cheese", r63h_cheese)
	if idx == 0:
		print("R63H ARRIVAL level=%d xp=%d hp=%d weapon=%s bot=%s cheese=%s kit_story=%s" % [Loadout.level(), Loadout.xp, hero_hp, String(hero.combat.weapon), r63h_bot if r63h_bot != "" else BOT, r63h_cheese if r63h_cheese != "" else "-", str(Kit.story())])
	# R63H end
	var tr: Vector2 = arena.get(&"trench") as Vector2 if arena.get(&"trench") != null else Vector2(232.0, 1512.0)
	bot.call(&"setup", hero, boss, reader, seed_v, tr)
	bot.set(&"choice", choice)
	if carry:  # the same dictionaries for every fight of this run (GDScript dictionaries are shared by reference)
		bot.set(&"met", carry_met)
		bot.set(&"warn_len", carry_warn)
	died = false
	ended = &""
	hits.clear()
	starts.clear()
	named_log.clear()
	parts_broken.clear()
	var on_died: Callable = func(_p: Vector2) -> void: died = true
	var on_hurt: Callable = _on_hurt
	var on_move: Callable = func(b: Node, id: StringName) -> void:
		if b == boss:
			uses[String(id)] = int(uses.get(String(id), 0)) + 1
			starts.append({"move": String(id), "start": int(reader.get(&"tick")), "tell": "", "at": -1, "phase": _phase()})
	Events.hero_died.connect(on_died)
	Events.hero_hurt.connect(on_hurt)
	Events.boss_move_started.connect(on_move)
	if boss.has_signal(&"part_broken"):
		boss.connect(&"part_broken", func(id: StringName) -> void: parts_broken.append(String(id)))
	if boss.has_signal(&"fight_ended"):
		boss.connect(&"fight_ended", func(r: StringName) -> void: ended = r)
	await get_tree().physics_frame
	if StringName(boss.get(&"state")) == &"dormant" and boss.has_method(&"begin_fight"):
		boss.call(&"begin_fight")
	var f: int = 0
	var max_f: int = int(max_s * 60.0)
	var phase_f: Dictionary = {1: 0, 2: 0, 3: 0}
	var reach_f: int = 0
	var hp0: int = _boss_hp()
	var plea_f: int = -1
	var result: String = "timeout"
	var wall0: int = Time.get_ticks_msec()
	if film != "":
		DirAccess.make_dir_recursive_absolute(film)
	while f < max_f:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(boss) or not is_instance_valid(hero):
			result = "error"
			break
		var fresh: Array[String] = reader.call(&"read", boss, _view()) as Array[String]
		for tn: String in fresh:
			_assign_tell(tn)
			named_log.append({"tick": int(reader.get(&"tick")), "tell": tn})
		bot.call(&"tick", fresh)
		var st: StringName = StringName(boss.get(&"state"))
		var ph: int = _phase()
		if plea_f < 0 and st in [&"plea", &"kill", &"spare", &"done"]:
			plea_f = f
		if plea_f < 0 and phase_f.has(ph):
			phase_f[ph] = int(phase_f[ph]) + 1
			if absf(hero.global_position.x - boss.global_position.x) < 110.0:
				reach_f += 1
		if trace != "" and String(boss.get(&"move_id")) == trace:
			var mk: Array[String] = []
			for m: Dictionary in (reader.get(&"marks") as Array):
				var r: Rect2 = m["rect"] as Rect2
				mk.append("%s/%s/%s@%d..%d" % [String(m["shape"]), String(m["kind"]).left(1), String(m["stage"]).left(1), int(r.position.x), int(r.end.x)])
			print("R57 TRACE rt=%d hero=(%d,%d) floor=%s boss=%d face=%d pose=%s act=%s marks=%s" % [int(reader.get(&"tick")), int(hero.global_position.x), int(hero.global_position.y), str(hero.is_on_floor()), int(boss.global_position.x), int(boss.get(&"facing")), String(reader.get(&"pose")), String(bot.get(&"last_act")), " ".join(mk)])
		if debug and f % 60 == 0:
			print("R57 DBG f=%d hero=(%d,%d) hp=%d boss=(%d) st=%s ph=%d bhp=%d pose=%s act=%s" % [f, int(hero.global_position.x), int(hero.global_position.y), hero.hp, int(boss.global_position.x), String(st), ph, _boss_hp(), String(reader.get(&"pose")), String(bot.get(&"last_act"))])
		if film != "":
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			img.save_jpg("%s/f%05d.jpg" % [film, f], 0.9)
			if Time.get_ticks_msec() - wall0 > FILM_WALL_MS:
				print("R57 FILM wall cap reached")
				break
		if died or hero.hp <= 0:
			result = "died"
			break
		if ended != &"" or st in [&"kill", &"spare", &"done"]:
			result = "won"
			break
	if film != "":
		print("R57 FILM frames=%d dir=%s" % [f, film])
	var secs_fight: float = float(plea_f if plea_f > 0 else f) / 60.0
	var hurt_by: Dictionary = {}
	for h: Dictionary in hits:
		hurt_by[h["move"]] = int(hurt_by.get(h["move"], 0)) + 1
	var death: Dictionary = death_row(hits) if result == "died" else {}
	var bl: Array = boss.get(&"hits_log") as Array if boss.get(&"hits_log") != null else []
	var disagree: int = absi(bl.size() - hits.size())
	for i: int in mini(bl.size(), hits.size()):
		if bool((bl[i] as Dictionary).get("marked", true)) != bool(hits[i]["marked"]):
			disagree += 1
	var out: Dictionary = {"result": result, "seconds": snappedf(secs_fight, 0.1),
		"seconds_p1": snappedf(float(phase_f[1]) / 60.0, 0.1), "seconds_p2": snappedf(float(phase_f[2]) / 60.0, 0.1), "seconds_p3": snappedf(float(phase_f[3]) / 60.0, 0.1),
		"uptime": snappedf(float(reach_f) / float(maxi(1, plea_f if plea_f > 0 else f)), 0.01), "dps": snappedf(float(hp0 - _boss_hp()) / maxf(0.1, secs_fight), 0.1), "hits_taken": hits.size(), "parries": _parries(), "parts_broken": parts_broken.size(), "parts": parts_broken.duplicate(), "hero_hp_left": 0 if result == "died" else hero.hp, "boss_hp_left": _boss_hp(),
		"hurt_by": hurt_by, "death": death, "hits_log_disagree": disagree, "moves": starts.size(), "seed": seed_v,
		"_hits": hits.duplicate(true), "_starts": starts.duplicate(true), "bot": bot.call(&"report"), "unknown_marks": (reader.get(&"unknown") as Dictionary).duplicate()}
	# R63H begin
	out["hero_hp_left"] = hero.hp if result == "won" else 0
	out["plates"] = int(boss.get(&"r63_plates")) if boss != null and is_instance_valid(boss) and &"r63_plates" in boss else -1
	# R63H end
	# R64H begin
	if boss != null and is_instance_valid(boss) and &"r64_contact" in boss:
		var rc: R64Contact = boss.get(&"r64_contact") as R64Contact
		out["r64_contact"] = {"on": R64Contact.on(), "touches": rc.touches, "refused": rc.refused, "overlap_f": rc.overlap_f, "boss_max_hp": int((boss.get(&"health") as Health).max_hp)}
	# R64H end
	bot.call(&"release_all")
	Events.hero_died.disconnect(on_died)
	Events.hero_hurt.disconnect(on_hurt)
	Events.boss_move_started.disconnect(on_move)
	MoveKit.drop(hero)
	var w: Node = get_tree().root.get_node_or_null("World")
	if w != null:
		get_tree().root.remove_child(w)
		w.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var shown: Dictionary = out.duplicate()
	shown.erase("_hits")
	shown.erase("_starts")
	if idx >= 0 and probe == "":
		_all.append(out)
	return shown if probe == "" else out


var _all: Array[Dictionary] = []


func _phase() -> int:
	return int(boss.get(&"phase")) if boss != null and boss.get(&"phase") != null else 1


func _boss_hp() -> int:
	var h: Node = boss.get(&"health") as Node if boss != null else null
	return int(h.get(&"hp")) if h != null else -1


func _parries() -> int:
	return int(hero.combat.get(&"perfect_parries")) if hero.combat.get(&"perfect_parries") != null else 0


## The camera's view: 640 x 360 round the viewport camera's screen centre (else round the hero).
func _view() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var c: Vector2 = cam.get_screen_center_position() if cam != null else hero.global_position + Vector2(0.0, -120.0)
	return Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


## The first tell named after a move began labels that move (the cross-check; never what the bot acts on).
func _assign_tell(tn: String) -> void:
	var now: int = int(reader.get(&"tick"))
	for i: int in range(starts.size() - 1, -1, -1):
		var s: Dictionary = starts[i]
		if String(s["tell"]) != "":
			break
		if now - int(s["start"]) <= 120:
			s["tell"] = tn
			s["at"] = now - int(s["start"])
		break


func _hero_hurt_rect() -> Rect2:
	for n: Node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hb: Hurtbox = n as Hurtbox
		if hb != null and hb.team == &"hero":
			return hb.global_rect()
	return Rect2(hero.global_position + Vector2(-10.0, -48.0), Vector2(20.0, 48.0))


## A hit on him: the stage decides "marked" from what is drawn THIS tick (a live mark over his hurt rect); the boss's move id only labels it.
func _on_hurt(_p: Vector2, _d: int) -> void:
	var hr: Rect2 = _hero_hurt_rect()
	var ms: Array = boss.call(&"danger_marks") as Array if boss.has_method(&"danger_marks") else []
	var marked: bool = bool(reader.call(&"live_mark_over", ms, hr))
	var mid: String = String(boss.get(&"move_id"))
	if mid == "":
		mid = String(boss.get(&"state"))
	var lt: String = String(reader.get(&"last_named"))
	var lnt: int = int(reader.get(&"last_named_tick"))
	var now: int = int(reader.get(&"tick"))
	var named: String = lt if lnt >= 0 and now - lnt <= 300 else ""
	# Claim (c): the KILLING move's own tell: the first tell the reader named between that move's start (its boss_move_started) and this hit
	var s0: int = -1
	var smove: String = ""
	for i: int in range(starts.size() - 1, -1, -1):
		if int(starts[i]["start"]) <= now:
			s0 = int(starts[i]["start"])
			smove = String(starts[i]["move"])
			break
	var own: String = ""
	var own_t: int = -1
	for e: Dictionary in named_log:
		if s0 >= 0 and int(e["tick"]) >= s0 and int(e["tick"]) <= now:
			own = String(e["tell"])
			own_t = int(e["tick"])
			break
	# R64H begin
	if boss.get(&"r64_touch_f") != null and int(boss.get(&"r64_touch_f")) == Engine.get_physics_frames():
		mid = "contact"  # BOSSES > R64 CONTACT: the body's touch (the drawn body with its rim is its own tell and mark)
		own = "body"
		own_t = now
		marked = true
	# R64H end
	hits.append({"tick": now, "move": mid, "tell": own, "ticks_tell_to_hit": (now - own_t) if own != "" else -1, "marked": marked,
		"last_tell_any": named, "ticks_any_to_hit": (now - lnt) if named != "" else -1, "move_start": s0, "start_move": smove})
	if debug:
		var mk: Array[String] = []
		for v: Variant in ms:
			var m: Dictionary = v as Dictionary
			mk.append("%s/%s/%s@%d..%d,%d..%d" % [String(m.get("shape", "")), String(m.get("kind", "")), String(m.get("stage", "")), int((m["rect"] as Rect2).position.x), int((m["rect"] as Rect2).end.x), int((m["rect"] as Rect2).position.y), int((m["rect"] as Rect2).end.y)])
		print("R57 HURT t=%d move=%s start=%d(%s) own_tell=%s@%d any=%s marked=%s hero=%s floor=%s boss_x=%d face=%d plan=%s act=%s marks=%s" % [now, mid, s0, smove, own, own_t, named, str(marked), str(hr), str(hero.is_on_floor()), int(boss.global_position.x), int(boss.get(&"facing")), JSON.stringify(bot.call(&"plan_of", own)) if bot.has_method(&"plan_of") else "-", String(bot.get(&"last_act")), " ".join(mk)])


## The death row: the killing hit (the last one) with the tell the reader named before it.
static func death_row(hs: Array[Dictionary]) -> Dictionary:
	if hs.is_empty():
		return {}
	var last: Dictionary = hs[hs.size() - 1]
	return {"move": last["move"], "tell_of_killing_move": last["tell"], "ticks_tell_to_hit": last["ticks_tell_to_hit"], "hit_had_live_mark": last["marked"],
		"last_tell_any": last.get("last_tell_any", ""), "ticks_any_to_hit": last.get("ticks_any_to_hit", -1)}


static func count_unmarked(hs: Array[Dictionary]) -> int:
	var n: int = 0
	for h: Dictionary in hs:
		if not bool(h["marked"]):
			n += 1
	return n


func _median(a: Array[float]) -> float:
	if a.is_empty():
		return -1.0
	a.sort()
	return a[a.size() / 2] if a.size() % 2 == 1 else (a[a.size() / 2 - 1] + a[a.size() / 2]) * 0.5


func _summary(_shown: Array[Dictionary]) -> void:
	var wins: int = 0
	var ttk: Array[float] = []
	var share: Array[float] = [0.0, 0.0, 0.0]
	var nshare: int = 0
	var nhits: int = 0
	var deaths: Dictionary = {}
	var ndeaths: int = 0
	var no_tell: int = 0
	var no_tell_hits: int = 0
	var where: Dictionary = {}
	var no_mark: int = 0
	var hits_by: Dictionary = {}
	var conf: Dictionary = {}
	var disagree: int = 0
	for r: Dictionary in _all:
		if String(r["result"]) == "won":
			wins += 1
			ttk.append(float(r["seconds"]))
			var tot: float = float(r["seconds_p1"]) + float(r["seconds_p2"]) + float(r["seconds_p3"])
			if tot > 0.0:
				for k: int in 3:
					share[k] += float(r["seconds_p%d" % (k + 1)]) / tot
				nshare += 1
		disagree += int(r["hits_log_disagree"])
		var bw: Dictionary = ((r["bot"] as Dictionary).get("where", {}) as Dictionary)
		for k: Variant in bw.keys():
			where[k] = int(where.get(k, 0)) + int(bw[k])
		for h: Dictionary in (r["_hits"] as Array):
			nhits += 1
			hits_by[h["move"]] = int(hits_by.get(h["move"], 0)) + 1
			if not bool(h["marked"]):
				no_mark += 1
			if String(h["tell"]) == "":
				no_tell_hits += 1
		var d: Dictionary = r["death"] as Dictionary
		if not d.is_empty():
			ndeaths += 1
			deaths[d["move"]] = int(deaths.get(d["move"], 0)) + 1
			if String(d["tell_of_killing_move"]) == "":
				no_tell += 1
		for s: Dictionary in (r["_starts"] as Array):
			var tn: String = String(s["tell"])
			var want: String = String(s["move"])
			if tn == "" or String(reader.call(&"move_of", tn)) != want:
				var key: String = "%s->%s" % [want, tn if tn != "" else "(none)"]
				conf[key] = int(conf.get(key, 0)) + 1
	var maxd: float = 0.0
	for k: Variant in deaths.keys():
		maxd = maxf(maxd, float(deaths[k]) / float(maxi(1, ndeaths)))
	var maxh: float = 0.0
	for k: Variant in hits_by.keys():
		maxh = maxf(maxh, float(hits_by[k]) / float(maxi(1, nhits)))
	var lands: Dictionary = {}
	for k: Variant in uses.keys():
		lands[k] = "%d/%d" % [int(hits_by.get(k, 0)), int(uses[k])]
	var ps: Array[float] = []
	for k: int in 3:
		ps.append(snappedf(share[k] / float(maxi(1, nshare)), 0.01))
	print("R57 BOSSES wins=%d/%d ttk_median_s=%.1f phase_share=%s hits_per_fight=%.1f deaths_by_move=%s max_move_share_of_deaths=%.2f hits_by_move=%s max_move_share_of_hits=%.2f deaths_with_no_named_tell=%d hits_with_no_named_tell=%d hits_with_no_live_mark=%d where=%s lands_per_move=%s reader_confusions=%s hits_log_disagree=%d hero_hp=%d mana=%.0f loadout=%s kit=%s damage_x=%d god=%s rows=[%s] tells=%s person=[react 22-30 new / 16-20 learned; misread 0.35 new / 0.12 learned; carry=%s]" % [
		wins, _all.size(), _median(ttk), JSON.stringify(ps), float(nhits) / float(maxi(1, _all.size())), JSON.stringify(deaths), maxd, JSON.stringify(hits_by), maxh, no_tell, no_tell_hits, no_mark, JSON.stringify(where),
		JSON.stringify(lands), JSON.stringify(conf), disagree, hero_hp, mana_pin, weapon_pin, ",".join(KIT_KEYS), CheatsPage.damage_x(), str(F2Tunables.get_b(CheatsPage.GOD, false)), rows_line, String(reader.get(&"source")), str(carry)])


func _print_probe() -> void:
	var bad: int = 0
	var seen: Dictionary = {}
	for s: Dictionary in starts:
		var tn: String = String(s["tell"])
		var right: bool = tn != "" and String(reader.call(&"move_of", tn)) == String(s["move"])
		if not right:
			bad += 1
		seen[s["move"]] = true
		print("R57 PROBE move=%s phase=%d tell=%s named_at=%d right=%s" % [String(s["move"]), int(s["phase"]), tn if tn != "" else "(none)", int(s["at"]), str(right)])
	print("R57 PROBE SUMMARY moves=%d kinds=%s bad=%d unknown_marks=%s rows=[%s] tells=%s" % [starts.size(), JSON.stringify(seen.keys()), bad, JSON.stringify(reader.get(&"unknown")), rows_line, String(reader.get(&"source"))])
	if bad > 0 or starts.is_empty():
		exit_code = 1
