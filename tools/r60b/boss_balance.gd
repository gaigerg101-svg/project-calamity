extends Node
## Run 60 lane B: THE BALANCE STAGE for the final boss at Cairnspire (X7; Run 57's stage, forked with R59 names: the critic's H4). One fight at a time
## at REAL damage (DAMAGE x1 and GOD MODE off: asserted and printed), joypad bindings dropped, a person bot (tools/r60b/person_bot.gd) that reads only
## what is drawn (tools/r60b/reader.gd). Hits are labelled from the boss's ONE hit log (C2) and "marked" is read here from the drawn marks that tick.
##   python tools/r60b/balance.py --fights=6 --seed=1 [--hp=5] [--xp=0] [--boss_hp=N] [--choice=kill|spare] [--rows_off=r59_final_boss] [--max_s=300]
## Prints one "R60B BOSS <i> {...}" line a fight and one "R60B BOSSES ..." summary (tools/r60b/sum24.py adds four seeds up).

const SCENE: String = "res://rooms/boss/cairnspire_r59.tscn"
const BOT: String = "res://tools/r60b/person_bot.gd"
const READER: String = "res://tools/r60b/reader.gd"
const KIT_KEYS: Array[StringName] = [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]
const HERO_SPAWN: Vector2 = Vector2(1100.0, 296.0)

var fights: int = 6
var seed0: int = 1
var hero_hp: int = 5
var xp: int = -1
var boss_hp: int = -1
var max_s: float = 300.0
var choice: String = "kill"
var debug: bool = false
var trace: String = ""  ## --trace=<move id>: one line a tick while that move runs (diagnosis only)
var carry: bool = true
var carry_met: Dictionary = {}
var carry_warn: Dictionary = {}
var off_rows: PackedStringArray = PackedStringArray()
var extra_rows: PackedStringArray = PackedStringArray()
var exit_code: int = 0
var rows_line: String = ""
var pads_dropped: int = 0
var weapon_pin: String = ""
# R61B begin
var r62b_bot: String = ""  ## R62B: --bot=<path>; "" = Run 60's person bot
var r63h_cheese: String = ""  ## R63H: --cheese=<name> for tools/r63h/cheese_bot.gd
var r63h_arrival_said: bool = false  ## R63H: the arrival line is printed once
var r63h_hex_force: StringName = &""  ## R63H: --hex_force=double_jump|grapple|special (hex.py)
var r63h_nums: Dictionary = {}  ## R63H: --num=id:value,...: F2 numbers pinned each fight
var r61b_weapon: String = ""  ## --weapon=ferrum|arcanum|sagitta (Run 61 B: the bow and magic readings)
# R61B end

var arena: R59Arena = null
var hero: Hero = null
var boss: R59Boss = null
var reader: RefCounted = null
var bot: RefCounted = null
var died: bool = false
var hits: Array[Dictionary] = []  ## the stage's own hurt log: {tick, marked}
var starts: Array[Dictionary] = []  ## {move, start (reader tick)} (labels only)
var named_log: Array[Dictionary] = []  ## {tick, tell}
var uses: Dictionary = {}
var _all: Array[Dictionary] = []


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--fights="):
			fights = int(a.substr(9))
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
		elif a.begins_with("--hp="):
			hero_hp = int(a.substr(5))
		elif a.begins_with("--xp="):
			xp = int(a.substr(5))
		elif a.begins_with("--boss_hp="):
			boss_hp = int(a.substr(10))
		elif a.begins_with("--max_s="):
			max_s = float(a.substr(8))
		elif a.begins_with("--choice="):
			choice = a.substr(9)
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
		# R61B begin
		elif a.begins_with("--weapon="):
			r61b_weapon = a.substr(9)
		# R62B begin
		elif a.begins_with("--bot="):
			r62b_bot = a.substr(6)  # Run 62 B: another person bot by path (tools/r62b/staff_bot.gd)
		# R62B end
		# R63H begin
		elif a.begins_with("--cheese="):
			r63h_cheese = a.substr(9)  # Run 63 H: handed to the bot (tools/r63h/cheese_bot.gd: the cheese probes)
		elif a.begins_with("--hex_force="):
			r63h_hex_force = StringName(a.substr(12))  # Run 63 H (the critic's H2, tools/r63h/hex.py): this seal held the whole fight
		elif a.begins_with("--num="):
			for kv: String in a.substr(6).split(",", false):  # Run 63 H: an F2 NUMBER pinned for the reading (K's r63k_attack_pace=0.94, the shipped default)
				var p: PackedStringArray = kv.split(":")
				if p.size() == 2:
					r63h_nums[StringName(p[0])] = float(p[1])
		# R63H end
		# R61B end
	_mute_pads()
	await get_tree().process_frame
	for i: int in fights:
		var r: Dictionary = await _fight(seed0 + i)
		var shown: Dictionary = r.duplicate()
		shown.erase("_hits")
		shown.erase("_starts")
		print("R60B BOSS %d %s" % [i + 1, JSON.stringify(shown)])
	_summary()
	get_tree().quit(exit_code)


## A real gamepad's drift releases scripted keys (Run 59 rule 3): every joypad binding leaves this process's InputMap (never saved).
func _mute_pads() -> void:
	for a: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(a, e)
				pads_dropped += 1


func _pins() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R59Scope.register_f2()
	F2Tunables.set_value(R59Scope.ROW_FINAL_BOSS, true)
	F2Tunables.set_value(BossDeath.ROW, true)
	# R61B begin
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)  # F's death card pauses the tree for a press: a reading counts the death and moves on
	# R61B end
	# R63H begin
	for nk: Variant in r63h_nums.keys():
		F2Tunables.set_value(StringName(String(nk)), float(r63h_nums[nk]))
	# R63H end
	for r: String in extra_rows:
		F2Tunables.set_value(StringName(r), true)
	for r: String in off_rows:
		F2Tunables.set_value(StringName(r), false)
	Kit.force_active = 0  # the arrival at Cairnspire: the card gave the rest (Kit.unlock_rest): the full kit, the tuned mana
	Kit.force_story = 1  # R63H (the kit bug): ... and the story's own kit holds past the card: the Sapheart's air jump, this run's nodes, tier 1
	Kit.reset_story()
	for k: StringName in KIT_KEYS:
		Kit.unlock(k)
	if xp >= 0:
		F2Tunables.set_value(Loadout.F2_LEVELS, true)  # the lead (02:52): the pinned arrival level must apply (clear_for_test had turned R22 LEVELS off)
		Loadout.xp_in_headless = true  # ... and Loadout.levels_on() is false in ANY headless run unless this is set (reading 2 still printed level 1)
		Loadout.xp = xp
	WalkFirst.force = -1
	var dx: int = CheatsPage.damage_x()
	var god: bool = F2Tunables.get_b(CheatsPage.GOD, false)
	if dx != 1 or god:
		push_error("R60B BOSS: not real damage (damage_x=%d god=%s)" % [dx, str(god)])
		exit_code = 2
	rows_line = "r59_final_boss=%s damage_x=%d god=%s pads_dropped=%d extra_on=%s off=%s" % [str(F2Tunables.get_b(R59Scope.ROW_FINAL_BOSS, false)), dx, str(god), pads_dropped, ",".join(extra_rows) if extra_rows.size() > 0 else "-", ",".join(off_rows) if off_rows.size() > 0 else "-"]


func _fight(seed_v: int) -> Dictionary:
	_pins()
	R59Arena.reset_for_test()
	R59Boss.reset_for_test()
	R59Route.reset_for_test()
	R59Arena.skip_entrance = true
	R59Arena.no_auto_reload = true
	R59Arena.seed = seed_v
	R59Arena.hero_spawn = HERO_SPAWN
	R59Route.scene_handler = func(_p: String) -> void: pass
	WastelandRoom.entry = Vector2.INF
	R59Boss.max_hp_override = boss_hp
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.free()
	var w: Node = (load(SCENE) as PackedScene).instantiate()
	w.name = "World"
	get_tree().root.add_child(w)
	get_tree().current_scene = w
	arena = w as R59Arena
	await get_tree().physics_frame
	hero = arena.hero
	boss = arena.boss
	hero.max_hp = hero_hp
	hero.hp = hero_hp
	# R61B begin
	if r61b_weapon != "":
		hero.combat.set_slot(&"a", StringName(r61b_weapon))  # Run 61 B: --weapon=arcanum|sagitta: the class's weapon in hand (the bot presses the same keys)
	# R61B end
	hero.combat.mana = hero.combat.mana_max
	weapon_pin = String(hero.combat.weapon)
	reader = (load(READER) as GDScript).new() as RefCounted
	bot = (load(r62b_bot if r62b_bot != "" else BOT) as GDScript).new() as RefCounted  # R62B: --bot=<path> (the staff person bot)
	# R63H begin
	if r63h_cheese != "" and &"cheese" in bot:
		bot.set(&"cheese", r63h_cheese)
	if r63h_hex_force != &"":
		R63Hex.seal(boss, r63h_hex_force, 1 << 30)  # held the whole fight (its caster is this fight's boss)
	if not r63h_arrival_said:
		r63h_arrival_said = true
		print("R63H ARRIVAL level=%d xp=%d hp=%d weapon=%s bot=%s cheese=%s kit_story=%s air_jumps=%d" % [Loadout.level(), Loadout.xp, hero_hp, String(hero.combat.weapon), r62b_bot if r62b_bot != "" else BOT, r63h_cheese if r63h_cheese != "" else "-", str(Kit.story()), hero.air_jump_max()])
	# R63H end
	bot.call(&"setup", hero, boss, reader, seed_v, arena.hall)
	bot.set(&"choice", choice)
	if carry:
		bot.set(&"met", carry_met)
		bot.set(&"warn_len", carry_warn)
	died = false
	hits.clear()
	starts.clear()
	named_log.clear()
	var on_died: Callable = func(_p: Vector2) -> void: died = true
	var on_hurt: Callable = _on_hurt
	var on_move: Callable = func(b: Node, id: StringName) -> void:
		if b == boss:
			uses[String(id)] = int(uses.get(String(id), 0)) + 1
			starts.append({"move": String(id), "start": int(reader.get(&"tick")), "phase": boss.phase})
	Events.hero_died.connect(on_died)
	Events.hero_hurt.connect(on_hurt)
	Events.boss_move_started.connect(on_move)
	var f: int = 0
	var max_f: int = int(max_s * 60.0)
	var phase_f: Dictionary = {1: 0, 2: 0}
	var reach_f: int = 0
	var hp0: int = boss.health.max_hp
	var hp_line: int = -1
	var plea_f: int = -1
	var result: String = "timeout"
	while f < max_f:
		await get_tree().physics_frame
		f += 1
		if not is_instance_valid(boss) or not is_instance_valid(hero):
			result = "error"
			break
		var fresh: Array[String] = reader.call(&"read", boss, _view()) as Array[String]
		for tn: String in fresh:
			named_log.append({"tick": int(reader.get(&"tick")), "tell": tn})
		bot.call(&"tick", fresh)
		var st: StringName = boss.state
		if plea_f < 0 and st in [&"plea", &"kill", &"spare", &"done"]:
			plea_f = f
			hp_line = boss.health.hp
		if plea_f < 0:
			phase_f[boss.phase] = int(phase_f.get(boss.phase, 0)) + 1
			if absf(hero.global_position.x - boss.global_position.x) < 64.0:
				reach_f += 1
		if trace != "" and String(boss.move_id) == trace:
			var mk: Array[String] = []
			for m: Dictionary in (reader.get(&"marks") as Array):
				var r: Rect2 = m["rect"] as Rect2
				mk.append("%s/%s/%s@%d..%d" % [String(m["shape"]), String(m["kind"]).left(1), String(m["stage"]).left(1), int(r.position.x), int(r.end.x)])
			print("R60B TRACE mt=%d hero=(%d,%d) floor=%s hp=%d boss=%d face=%d pose=%s act=%s plan=%s marks=%s" % [boss.move_t, int(hero.global_position.x), int(hero.global_position.y), str(hero.is_on_floor()), hero.hp, int(boss.global_position.x), boss.facing, String(reader.get(&"pose")), String(bot.get(&"last_act")), str(bot.get(&"plan")), " ".join(mk)])
		if debug and f % 60 == 0:
			print("R60B DBG f=%d hero=(%d,%d) hp=%d boss=%d st=%s ph=%d bhp=%d pose=%s act=%s" % [f, int(hero.global_position.x), int(hero.global_position.y), hero.hp, int(boss.global_position.x), String(st), boss.phase, boss.health.hp, String(reader.get(&"pose")), String(bot.get(&"last_act"))])
		if died or hero.hp <= 0:
			result = "died"
			break
		if st in [&"plea", &"kill", &"spare", &"done"]:
			result = "won"
			break
	var secs: float = float(plea_f if plea_f > 0 else f) / 60.0
	var bl: Array[Dictionary] = boss.hits_log.duplicate(true) if is_instance_valid(boss) else []
	var labelled: Array[Dictionary] = []
	for i: int in hits.size():
		var h: Dictionary = hits[i].duplicate()
		var lab: Dictionary = bl[i] if i < bl.size() else {}
		h["move"] = String(lab.get("move", "?"))
		h["boss_marked"] = bool(lab.get("marked", false))
		h["tell"] = _own_tell(String(h["move"]), int(h["tick"]))
		# R64H begin
		if String(h["move"]) == "contact":
			h["tell"] = "body"  # BOSSES > R64 CONTACT: the body's touch (the drawn body with its rim is its own tell and mark)
			h["marked"] = true
		# R64H end
		labelled.append(h)
	var hurt_by: Dictionary = {}
	for h: Dictionary in labelled:
		hurt_by[h["move"]] = int(hurt_by.get(h["move"], 0)) + 1
	var death: Dictionary = {}
	if result == "died" and not labelled.is_empty():
		var last: Dictionary = labelled[labelled.size() - 1]
		death = {"move": last["move"], "tell_of_killing_move": last["tell"], "hit_had_live_mark": last["marked"]}
	var hp_end: int = hp_line if hp_line >= 0 else (boss.health.hp if is_instance_valid(boss) else -1)
	var out: Dictionary = {"result": result, "seconds": snappedf(secs, 0.1), "seconds_p1": snappedf(float(phase_f[1]) / 60.0, 0.1), "seconds_p2": snappedf(float(phase_f[2]) / 60.0, 0.1),
		"uptime": snappedf(float(reach_f) / float(maxi(1, plea_f if plea_f > 0 else f)), 0.01), "dps": snappedf(float(hp0 - hp_end) / maxf(0.1, secs), 0.2),
		"boss_hp": hp0, "boss_hp_left": hp_end, "hits_taken": labelled.size(), "hurt_by": hurt_by, "death": death, "parries": boss.parries if is_instance_valid(boss) else -1,
		"blinks": boss.blinks if is_instance_valid(boss) else -1, "hits_log_disagree": absi(bl.size() - hits.size()), "moves": starts.size(), "seed": seed_v,
		"unmarked": labelled.filter(func(h: Dictionary) -> bool: return not bool(h["marked"])),
		"_hits": labelled, "_starts": starts.duplicate(true), "bot": bot.call(&"report"), "unknown_marks": (reader.get(&"unknown") as Dictionary).duplicate()}
	# R63H begin
	out["hero_hp_left"] = hero.hp if result == "won" else 0  # the lead (02:10): the winners' END HP (lane Z: the door HP of the last fight)
	out["hexes"] = R63Hex.log.filter(func(s: String) -> bool: return s.begins_with("seal:")).size()
	R63Hex.log.clear()
	# R63H end
	# R64H begin
	if is_instance_valid(boss) and &"r64_contact" in boss:
		var rc: R64Contact = boss.get(&"r64_contact") as R64Contact
		out["r64_contact"] = {"on": R64Contact.on(), "touches": rc.touches, "refused": rc.refused, "overlap_f": rc.overlap_f, "boss_max_hp": boss.health.max_hp}
	# R64H end
	bot.call(&"release_all")
	Events.hero_died.disconnect(on_died)
	Events.hero_hurt.disconnect(on_hurt)
	Events.boss_move_started.disconnect(on_move)
	MoveKit.drop(hero)
	var wn: Node = get_tree().root.get_node_or_null("World")
	if wn != null:
		get_tree().root.remove_child(wn)
		wn.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_all.append(out)
	return out


## The killing move's own tell: the first tell the reader named whose move is `mv`, at or after that move's last start before `at`, and at or before `at`.
func _own_tell(mv: String, at: int) -> String:
	var s0: int = -1
	for i: int in range(starts.size() - 1, -1, -1):
		if String(starts[i]["move"]) == mv and int(starts[i]["start"]) <= at:
			s0 = int(starts[i]["start"])
			break
	if s0 < 0:
		return ""
	# R63H begin
	for e: Dictionary in named_log:
		var tk: int = int(e["tick"])
		var mvs: Array = reader.call(&"moves_of", String(e["tell"])) as Array if reader.has_method(&"moves_of") else [String(reader.call(&"move_of", String(e["tell"])))]
		if tk >= s0 and tk <= at and mvs.has(mv):  # Run 63 H: a tell drawn for a second move ("also") is that move's tell too
			return String(e["tell"])
	return ""
	# R63H end


func _view() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	var c: Vector2 = cam.get_screen_center_position() if cam != null else hero.global_position + Vector2(0.0, -120.0)
	return Rect2(c - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


## A hit on him: "marked" from what is drawn THIS tick (a live mark over his hurt rect); the move comes later from the boss's one log (a label).
func _on_hurt(_p: Vector2, _d: int) -> void:
	var hr: Rect2 = boss.hero_hurt_rect() if is_instance_valid(boss) else Rect2()
	var ms: Array = boss.danger_marks() if is_instance_valid(boss) else []
	var marked: bool = bool((load(READER) as GDScript).call(&"live_mark_over", ms, hr.grow(2.0)))
	hits.append({"tick": int(reader.get(&"tick")), "marked": marked})


func _median(a: Array[float]) -> float:
	if a.is_empty():
		return -1.0
	a.sort()
	return a[a.size() / 2] if a.size() % 2 == 1 else (a[a.size() / 2 - 1] + a[a.size() / 2]) * 0.5


func _summary() -> void:
	var wins: int = 0
	var ttk: Array[float] = []
	var share: Array[float] = [0.0, 0.0]
	var nshare: int = 0
	var nhits: int = 0
	var hits_by: Dictionary = {}
	var deaths: Dictionary = {}
	var no_tell: int = 0
	var no_mark: int = 0
	var dps: Array[float] = []
	var up: Array[float] = []
	for r: Dictionary in _all:
		dps.append(float(r["dps"]))
		up.append(float(r["uptime"]))
		if String(r["result"]) == "won":
			wins += 1
			ttk.append(float(r["seconds"]))
			var tot: float = float(r["seconds_p1"]) + float(r["seconds_p2"])
			if tot > 0.0:
				share[0] += float(r["seconds_p1"]) / tot
				share[1] += float(r["seconds_p2"]) / tot
				nshare += 1
		for h: Dictionary in (r["_hits"] as Array):
			nhits += 1
			hits_by[h["move"]] = int(hits_by.get(h["move"], 0)) + 1
			if not bool(h["marked"]):
				no_mark += 1
		var d: Dictionary = r["death"] as Dictionary
		if not d.is_empty():
			deaths[d["move"]] = int(deaths.get(d["move"], 0)) + 1
			if String(d["tell_of_killing_move"]) == "":
				no_tell += 1
	var maxh: float = 0.0
	for k: Variant in hits_by.keys():
		maxh = maxf(maxh, float(hits_by[k]) / float(maxi(1, nhits)))
	var lands: Dictionary = {}
	for k: Variant in uses.keys():
		lands[k] = "%d/%d" % [int(hits_by.get(k, 0)), int(uses[k])]
	var ps: Array[float] = [snappedf(share[0] / float(maxi(1, nshare)), 0.01), snappedf(share[1] / float(maxi(1, nshare)), 0.01)]
	print("R60B BOSSES hero_level=%d hero_max_hp=%d damage_mult=%.2f wins=%d/%d ttk_median_s=%.1f phase_share=%s dps_median=%.2f uptime_median=%.2f hits_per_fight=%.1f hits_by_move=%s max_move_share_of_hits=%.2f deaths_by_move=%s deaths_with_no_named_tell=%d hits_with_no_live_mark=%d lands_per_move=%s boss_hp=%d hero_hp=%d xp=%d level=%d weapon=%s damage_x=%d god=%s rows=[%s] person=[react 22-30 new / 16-20 learned; misread 0.35 / 0.12; parry mistime 1 in 3; carry=%s]" % [
		Loadout.level(), hero_hp, Loadout.level_damage_mult(), wins, _all.size(), _median(ttk), JSON.stringify(ps), _median(dps), _median(up), float(nhits) / float(maxi(1, _all.size())), JSON.stringify(hits_by), maxh, JSON.stringify(deaths), no_tell, no_mark,
		JSON.stringify(lands), int((_all[0] if not _all.is_empty() else {"boss_hp": -1})["boss_hp"]), hero_hp, Loadout.xp, Loadout.level(), weapon_pin, CheatsPage.damage_x(), str(F2Tunables.get_b(CheatsPage.GOD, false)), rows_line, str(carry)])
