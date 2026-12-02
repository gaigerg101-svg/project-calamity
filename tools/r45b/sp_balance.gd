extends Node
## Run 45 B: the Run 36 serpent balance runner (real damage, never god mode) with F2 R45 SERPENT NEW BODY + R45 BOSS DEATH pinned by --new (1 = the redesign, 0 = Run 44), the Run 36 bot (by path) taught the lances (tools/r45b/sp_bot.gd). Run 36 B's header:: N fights of the rough human bot (tools/r36/b_bot.gd), headless at
## fixed fps. Prints one line per fight and a summary: "R45B BALANCE wins=<w>/<n> median_s=<s> hurt_by=<move: hits ...>".
##   python tools/godot_slot.py --timeout 500 -- --headless --fixed-fps 60 --path . res://tools/r45b/sp_balance.tscn -- --fights=6 [--hp=320] [--hero_hp=5]

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const MAX_F: int = 60 * 240

var fights: int = 6
var boss_hp: int = 0
var hero_hp: int = 0
var person: bool = false  ## Run 31 B: --person=1: the bot at a first-timer's pace (the person's minutes)
var weapon: StringName = &""  ## Run 35 C item 7: --weapon=ferrum|sagitta|arcanum puts that weapon in slot A (empty = the default, the sword)
var new_body: bool = true  ## --new=0: Run 44's serpent (the comparison)
var story: bool = true  ## Run 31 B: --story=0 = Run 30's harness (the full kit, the tuned mana)


## Run 31 B: lane S's walk first (WalkFirst.force) when its script is in the tree; a person meets the Sapheart with it ON.
func _walk_first(on: bool) -> void:
	WalkFirst.force = 1 if on else -1  # lane S (Run 31): a person meets the Sapheart walking first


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
		elif a.begins_with("--new="):
			new_body = a.substr(6) != "0"
		elif a.begins_with("--story="):
			story = a.substr(8) != "0"
		elif a.begins_with("--hero_hp="):
			hero_hp = int(a.substr(10))
	await get_tree().process_frame
	var wins: int = 0
	var times: Array[float] = []
	var hurt_total: Dictionary[String, int] = {}
	var dealt_total: int = 0
	for i: int in fights:
		var res: Dictionary = await _fight(i + 1)
		print("R45B FIGHT %d %s" % [i + 1, JSON.stringify(res)])
		if String(res["result"]) == "won":
			wins += 1
			times.append(float(res["seconds"]))
		for k: String in (res["hurt_by"] as Dictionary).keys():
			hurt_total[k] = int(hurt_total.get(k, 0)) + int((res["hurt_by"] as Dictionary)[k])
		dealt_total += int(res["dealt"])
	times.sort()
	var med: float = times[times.size() / 2] if not times.is_empty() else -1.0
	print("R45B BALANCE wins=%d/%d median_s=%.1f dealt=%d hurt_by=%s" % [wins, fights, med, dealt_total, JSON.stringify(hurt_total)])
	get_tree().quit(0)


func _fight(seed_v: int) -> Dictionary:
	GameState.reset()
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"hero_body_new", DisplayServer.get_name() != "headless")  # GG's body in any window (Run 41 P0: "why is it old sprite")
	RotSerpent.register_r36()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	F2Tunables.set_value(RotSerpent.TUBE_ROW, new_body)
	F2Tunables.set_value(BossDeath.ROW, new_body)
	RotSerpent._d45 = {}
	if boss_hp > 0:
		RotSerpent._d36 = {}
		RotSerpent.cfg()["hp"] = boss_hp
	if story:
		# Run 31 B: as a person meets it: a BEGIN story run before the card (scarce mana ON through Kit.active()), with what he has
		# earned by then (the weapon + mana, parry, Ichor, Tab + level, the dash; NOT the double jump: that is its reward)
		Kit.force_active = 1
		Kit.reset_story()
		for k: StringName in [&"weapon", &"parry", &"ichor", &"tab", &"dash"]:
			Kit.unlock(k)
		_walk_first(false)  # Run 32 L: GG 18 Nov, walk first OFF (Run 30 movement): a person meets it running
	var r: Node2D = (load(SCENE) as PackedScene).instantiate() as Node2D
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	var hero: Hero = r.get(&"hero") as Hero
	var boss: RotSerpent = r.get(&"boss") as RotSerpent
	boss.rng.seed = seed_v * 13 + 5
	if hero_hp > 0:
		hero.max_hp = hero_hp
		hero.hp = hero_hp
	if weapon != &"":
		hero.combat.set_slot(&"a", weapon)  # Run 35 C item 7: the awakening's pick: sword, bow or magic at tier 1
	var bot: Node = (load("res://tools/r45b/sp_bot.gd") as GDScript).new()
	bot.name = "Bot"
	r.add_child(bot)
	bot.set(&"person", person)
	bot.call(&"setup", hero, boss, seed_v)
	var start: int = -1
	var f: int = 0
	var hp0: int = boss.health.max_hp
	var ov: Dictionary = {}
	var ov_run: int = 0
	var ov_worst: int = 0
	var ov_worst_lab: String = ""
	var ov_deep: int = 0
	while f < MAX_F:
		await get_tree().physics_frame
		f += 1
		if boss.started and start < 0:
			start = f
		if boss.started and start >= 0 and boss.state not in [&"kill", &"spare", &"done"]:
			# the walkthrough's own reader: his drawn pixels on the boss's drawn pixels (the whole tube), by what the boss was doing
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
	var res: Dictionary = {"overlap_deep_ticks": ov_deep, "overlap_ticks": ov, "overlap_worst_run": ov_worst, "overlap_worst_in": ov_worst_lab,"result": "won" if boss.state in [&"kill", &"spare", &"done"] else ("died" if bool(bot.get(&"died")) else "timeout"),
		"seconds": snappedf(float(f - maxi(start, 0)) / 60.0, 0.1), "phase": boss.phase, "boss_hp_left_pct": roundi(100.0 * float(boss.health.hp) / float(hp0)),
		"dealt": hp0 - boss.health.hp, "hurt_by": bot.get(&"hurt_by"), "moves": boss.table_log.size()}
	bot.call(&"release_all")
	r.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	return res
