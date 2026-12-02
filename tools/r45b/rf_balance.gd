extends Node
## Run 45 lane B: the Run 37 balance runner (real damage, never god mode) on the NEW BODY: F2 R45 RIMEFANG NEW BODY + R45 BOSS DEATH pinned ON, the Run 37 bot (by path) taught the two new moves (tools/r45b/rf_bot.gd).
## One line per fight and a summary: "R45B BALANCE wins=<w>/<n> median_s=<s> hurt_by=<move: hits ...>".
##   python tools/godot_slot.py --timeout 590 -- --headless --fixed-fps 60 --path . res://tools/r45b/rf_balance.tscn -- --fights=6 [--hp=320] [--hero_hp=5] [--weapon=ferrum|sagitta|arcanum] [--new=0]

const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"
const MAX_F: int = 60 * 240

var fights: int = 6
var boss_hp: int = 0
var hero_hp: int = 0
var hero_hp_now: int = 0  ## Run 40 E: --hero_hp_now=<n>: he arrives with n of his max (the health a real run through S6 leaves)
var person: bool = true
var weapon: StringName = &""
var story: bool = true
var debug_bot: bool = false
var shots_dir: String = ""  ## --shots=<dir>: windowed, a still every --every ticks (the person-pace look)
var every: int = 180
var edge: float = 0.0  ## --edge=<px>: the bot fights from the boss's drawn edge (for the body-block runs)
var new_body: bool = true  ## --new=0: the same bot on Run 44's Rimefang (the comparison)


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
		elif a.begins_with("--hp="):
			boss_hp = int(a.substr(5))
		elif a.begins_with("--weapon="):
			weapon = StringName(a.substr(9))
		elif a.begins_with("--person="):
			person = a.substr(9) == "1"
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--every="):
			every = int(a.substr(8))
		elif a.begins_with("--edge="):
			edge = float(a.substr(7))
		elif a.begins_with("--new="):
			new_body = a.substr(6) != "0"
		elif a == "--debug":
			debug_bot = true
		elif a.begins_with("--story="):
			story = a.substr(8) != "0"
		elif a.begins_with("--hero_hp="):
			hero_hp = int(a.substr(10))
		elif a.begins_with("--hero_hp_now="):
			hero_hp_now = int(a.substr(14))
	await get_tree().process_frame
	var wins: int = 0
	var times: Array[float] = []
	var hurt_total: Dictionary[String, int] = {}
	var dealt_total: int = 0
	var parries: int = 0
	for i: int in fights:
		var res: Dictionary = await _fight(i + 1)
		print("R45B FIGHT %d %s" % [i + 1, JSON.stringify(res)])
		if String(res["result"]) == "won":
			wins += 1
			times.append(float(res["seconds"]))
		for k: String in (res["hurt_by"] as Dictionary).keys():
			hurt_total[k] = int(hurt_total.get(k, 0)) + int((res["hurt_by"] as Dictionary)[k])
		dealt_total += int(res["dealt"])
		parries += int(res["parries"])
	times.sort()
	var med: float = times[times.size() / 2] if not times.is_empty() else -1.0
	print("R45B BALANCE wins=%d/%d median_s=%.1f dealt=%d parries=%d weapon=%s hurt_by=%s" % [wins, fights, med, dealt_total, parries, String(weapon), JSON.stringify(hurt_total)])
	get_tree().quit(0)


func _fight(seed_v: int) -> Dictionary:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")  # GG's body in any window (Run 41 P0: "why is it old sprite")
	Rimefang.register_f2()
	Rimefang.result_memory = &""
	RimefangR45.register_r45()
	F2Tunables.set_value(RimefangR45.NEW_ROW, new_body)
	F2Tunables.set_value(BossDeath.ROW, new_body)
	if boss_hp > 0:
		F2Tunables.set_value(Rimefang.HP_ROW, float(boss_hp))
	if story:
		Kit.force_active = 1
		Kit.reset_story()
		for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash", &"double_jump", &"grapple"]:  # what he has earned by the Snow's end: the Sapheart's double jump and the hook shrine
			Kit.unlock(k)
		WalkFirst.force = -1
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: Rimefang = r.get(&"boss") as Rimefang
	boss.rng.seed = seed_v * 13 + 5
	boss.intro_f = 60
	if hero_hp > 0:
		hero.max_hp = hero_hp
		hero.hp = hero_hp
	if hero_hp_now > 0:
		hero.hp = mini(hero_hp_now, hero.max_hp)
	if weapon != &"":
		hero.combat.set_slot(&"a", weapon)
	if new_body and edge > 0.0:
		(Rimefang.data() as Dictionary)["solid_body"] = true  # --edge: her body is solid to him and the bot fights from her drawn edge
	var bot: Node = (load("res://tools/r45b/rf_bot.gd") as GDScript).new()
	bot.name = "Bot"
	r.add_child(bot)
	bot.set(&"person", person)
	bot.set(&"edge_stand", edge)
	bot.set(&"debug", debug_bot)
	bot.call(&"setup", hero, boss, seed_v)
	var start: int = -1
	var f: int = 0
	var hp0: int = boss.health.max_hp
	var ov: Dictionary = {}
	var ov_run: int = 0
	var ov_worst: int = 0
	var ov_worst_lab: String = ""
	var holds: Dictionary = {}  # the Run 17 bar: no drawing held more than 12 ticks: the longest run of each (clip:frame) over 12, by what the boss was doing
	var hold_key: String = ""
	var hold_run: int = 0
	var ov_deep: int = 0  # ticks with 200+ shared pixels (most of his body inside the boss's)
	while f < MAX_F:
		await get_tree().physics_frame
		f += 1
		if boss.started and start < 0:
			start = f
		if shots_dir != "" and boss.started and (f - start) % every == 0:
			var img: Image = ColliderDump.to_srgb8(get_viewport().get_texture().get_image())
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + shots_dir))
			img.save_png(ProjectSettings.globalize_path("res://%s/f%05d_%s.png" % [shots_dir, f - start, String(boss.attack_id) if boss.state == &"attack" else String(boss.state)]))
		if boss.started and start >= 0:
			var hk: String = "%s:%s:%d" % [String(boss.attack_id) if boss.state == &"attack" else String(boss.state), String(boss.get(&"_cur_clip")), int(boss.get(&"_cur_frame"))]
			if hk == hold_key:
				hold_run += 1
				if hold_run > 12:
					holds[hk] = maxi(int(holds.get(hk, 0)), hold_run)
			else:
				hold_key = hk
				hold_run = 1
		if boss.started and start >= 0 and boss.state not in [&"kill", &"spare", &"done"]:
			# the walkthrough's own reader: his drawn pixels on the boss's drawn pixels (40+ for more than 2 ticks fails a walk): by what the boss was doing
			var shared: int = DrawnOverlap.shared(boss, hero)
			var lab: String = String(boss.attack_id) if boss.state == &"attack" else String(boss.state)
			if shared >= 200:
				ov_deep += 1
			if shared >= 40:
				ov[lab] = int(ov.get(lab, 0)) + 1
				ov_run += 1
				if ov_run > ov_worst:
					ov_worst = ov_run
					ov_worst_lab = lab
			else:
				ov_run = 0
		if bool(bot.get(&"died")):
			break
		if boss.state in [&"kill", &"spare", &"done"]:
			break
	var res: Dictionary = {"holds_over_12": holds, "overlap_deep_ticks": ov_deep, "overlap_ticks": ov, "overlap_worst_run": ov_worst, "overlap_worst_in": ov_worst_lab,"result": "won" if boss.state in [&"kill", &"spare", &"done"] else ("died" if bool(bot.get(&"died")) else "timeout"),
		"seconds": snappedf(float(f - maxi(start, 0)) / 60.0, 0.1), "phase": boss.phase, "boss_hp_left_pct": roundi(100.0 * float(boss.health.hp) / float(hp0)),
		"dealt": hp0 - boss.health.hp, "hurt_by": bot.get(&"hurt_by"), "moves": boss.move_log.size(), "parries": boss.parries, "tried": bot.get(&"parries_tried"), "hero_parries": hero.combat.parries, "hero_perfect": hero.combat.perfect_parries, "whiffs": hero.combat.whiffs}
	bot.call(&"release_all")
	r.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return res
