extends Node
## Run 61 lane B, N5: the Forest boss (the Rot Serpent: the route's boss with R36 / R45 / R58 on) read at REAL damage with the story's scarce bar,
## FEEL > R61 FEEL pinned by --feel (0 = Run 60's refill, 1 = N5's). Forked from tools/r45b/sp_balance.gd (Run 45's stage); the bot is Run 36's by
## path (tools/r45b/sp_bot.gd, frozen: person pace). The arrival is PINNED and printed first: --xp (the level the route gives by here), --hero_hp.
## Per fight: won / died / timeout, seconds, hits taken by move, bare-handed swings (EmptyHands, his "base attack"), the bar's low ticks.
##   python tools/r61b/read.py forest --fights=12 --feel=0|1 [--xp=N] [--hero_hp=N] [--weapon=ferrum|arcanum|sagitta]
## Prints "R61B ARRIVAL {...}" first, "R61B FIGHT <i> {...}" per fight, "R61B READ {...}" last.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const MAX_F: int = 60 * 240

var fights: int = 12
var hero_hp: int = 0
var xp: int = -1
var weapon: StringName = &""
var feel: bool = false
var seed0: int = 1
var pads_dropped: int = 0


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
		elif a.begins_with("--weapon="):
			weapon = StringName(a.substr(9))
		elif a.begins_with("--hero_hp="):
			hero_hp = int(a.substr(10))
		elif a.begins_with("--xp="):
			xp = int(a.substr(5))
		elif a.begins_with("--feel="):
			feel = a.substr(7) == "1"
		elif a.begins_with("--seed="):
			seed0 = int(a.substr(7))
	for act: StringName in InputMap.get_actions():
		for e: InputEvent in InputMap.action_get_events(act):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				InputMap.action_erase_event(act, e)
				pads_dropped += 1
	Engine.max_fps = 0  # with --fixed-fps the game clock stays exact; the fights run as fast as the machine does
	await get_tree().process_frame
	var wins: int = 0
	var times: Array[float] = []
	var deaths: int = 0
	var hurt_total: Dictionary = {}
	var bare_total: int = 0
	var low_total: int = 0
	for i: int in fights:
		var res: Dictionary = await _fight(seed0 + i, i == 0)
		print("R61B FIGHT %d %s" % [i + 1, JSON.stringify(res)])
		if String(res["result"]) == "won":
			wins += 1
			times.append(float(res["seconds"]))
		elif String(res["result"]) == "died":
			deaths += 1
		for k: Variant in (res["hurt_by"] as Dictionary).keys():
			hurt_total[String(k)] = int(hurt_total.get(String(k), 0)) + int((res["hurt_by"] as Dictionary)[k])
		bare_total += int(res["bare_swings"])
		low_total += int(res["low_bar_ticks"])
	times.sort()
	var med: float = times[times.size() / 2] if not times.is_empty() else -1.0
	print("R61B READ %s" % JSON.stringify({"boss": "rot_serpent", "feel": feel, "fights": fights, "wins": wins, "deaths": deaths,
		"median_win_s": med, "win_s_min": times[0] if not times.is_empty() else -1.0, "win_s_max": times[times.size() - 1] if not times.is_empty() else -1.0,
		"hurt_by": hurt_total, "bare_swings": bare_total, "low_bar_ticks": low_total, "seed0": seed0}))
	get_tree().quit(0)


func _pins() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 1.0)
	F2Tunables.set_value(CheatsPage.GOD, false)
	R61Scope.register_f2()
	F2Tunables.set_value(R61Scope.ROW_FEEL, feel)
	F2Tunables.set_value(R61Scope.ROW_DEATH, false)  # F's death card waits for a press with the tree paused: a reading counts the death and moves on
	RotSerpent.register_r36()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	F2Tunables.set_value(RotSerpent.TUBE_ROW, true)
	F2Tunables.set_value(BossDeath.ROW, true)
	RotSerpent._d45 = {}
	# a BEGIN story run before the card (scarce mana through Kit.active()), with what he has earned by the Forest's boss (the yard gave dash and parry)
	Kit.force_active = 1
	Kit.reset_story()
	for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
		Kit.unlock(k)
	if xp >= 0:
		F2Tunables.set_value(Loadout.F2_LEVELS, true)
		Loadout.xp_in_headless = true
		Loadout.xp = xp
	WalkFirst.force = -1


func _fight(seed_v: int, first: bool) -> Dictionary:
	_pins()
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: RotSerpent = r.get(&"boss") as RotSerpent
	boss.rng.seed = seed_v * 13 + 5
	for _k: int in 30:
		await get_tree().physics_frame  # the hero's bar is read on his own ticks (the story's 30 + the level's)
	if hero_hp > 0:
		hero.max_hp = hero_hp
		hero.hp = hero_hp
	if weapon != &"":
		hero.combat.set_slot(&"a", weapon)
	if first:
		print("R61B ARRIVAL %s" % JSON.stringify({"level": Loadout.level(), "xp": Loadout.xp, "max_hp": hero.max_hp, "damage_x": F2Tunables.get_f(CheatsPage.DAMAGE_X, 1.0),
			"god": F2Tunables.get_b(CheatsPage.GOD, false), "level_damage_mult": snappedf(Loadout.level_damage_mult(), 0.01), "weapon": String(hero.combat.weapon),
			"scarce": ManaMomentum.scarce(), "mana_max": hero.combat.mana_max, "feel": R61Scope.feel(), "story_hit": ManaMomentum.story_hit(),
			"story_still": ManaMomentum.story_still(), "boss_hp": boss.health.max_hp, "pads_dropped": pads_dropped}))
	var bot: Node = (load("res://tools/r45b/sp_bot.gd") as GDScript).new()
	bot.name = "Bot"
	r.add_child(bot)
	bot.set(&"person", true)
	bot.call(&"setup", hero, boss, seed_v)
	var start: int = -1
	var f: int = 0
	var hp0: int = boss.health.max_hp
	var hands0: int = EmptyHands.log.size()
	var bare: int = 0
	var low: int = 0
	while f < MAX_F:
		await get_tree().physics_frame
		f += 1
		if boss.started and start < 0:
			start = f
		if EmptyHands.log.size() != hands0:
			bare += maxi(0, EmptyHands.log.size() - hands0)
			hands0 = EmptyHands.log.size()
		if is_instance_valid(hero) and hero.combat != null and hero.combat.mana < 4.0:
			low += 1
		if bool(bot.get(&"died")):
			break
		if boss.state in [&"kill", &"spare", &"done"]:
			break
	var res: Dictionary = {"result": "won" if boss.state in [&"kill", &"spare", &"done"] else ("died" if bool(bot.get(&"died")) else "timeout"),
		"seconds": snappedf(float(f - maxi(start, 0)) / 60.0, 0.1), "phase": boss.phase, "boss_hp_left_pct": roundi(100.0 * float(boss.health.hp) / float(hp0)),
		"dealt": hp0 - boss.health.hp, "hurt_by": bot.get(&"hurt_by"), "bare_swings": bare, "low_bar_ticks": low, "seed": seed_v,
		"story_hits": hero.combat.momentum.scarce_hits if is_instance_valid(hero) else -1,
		"hits_per_s": snappedf(float(hero.combat.momentum.scarce_hits) / maxf(1.0, float(f - maxi(start, 0)) / 60.0), 0.01) if is_instance_valid(hero) else -1.0}
	bot.call(&"release_all")
	r.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return res
