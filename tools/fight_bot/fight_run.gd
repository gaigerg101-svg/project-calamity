extends Node
## Night 02 B5 (lane B): one boss fight played by the FightBot (tests/bot/fight_bot.gd) in the REAL arena, headless, as fast as the
## machine goes (--fixed-fps 60 turns off the real-time wait: a 2-minute fight takes seconds). Prints one line `FIGHT_RESULT {json}`.
##
##   godot --headless --fixed-fps 60 --path . res://tools/fight_bot/fight_run.tscn -- --boss=desire --seed=3 [--max=200] [--hp=300]
##
## A test tool, not a capture: no frames are drawn, nothing is written but the one line (tools/fight_bot/run_fights.py runs many).

const ARENAS: Dictionary[String, String] = {
	"desire": "res://rooms/boss/desire_arena.tscn",
	"worm": "res://rooms/boss/worm_arena.tscn",
	"finale": "res://rooms/finale/finale.tscn",
}

var bot: FightBot = null
var boss: Node2D = null
var arena: Node = null
var kind: String = "desire"  # Run 28 B: the Golem is gone (GG 16 Nov)
var seed_v: int = 1
var max_ticks: int = 200 * 60
var _t: int = 0


func _ready() -> void:
	var hp_override: float = -1.0
	var trace: Vector2i = Vector2i(-1, -1)
	var god: bool = false
	var style: String = "hug"
	var finale_from: int = 1
	var finale_to: int = 3
	var finale_choice: String = "kill"
	var no_parry: bool = false
	var stand: bool = false
	var parry_shards: bool = false
	var gear: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--boss="):
			kind = a.trim_prefix("--boss=")
		elif a.begins_with("--seed="):
			seed_v = int(a.trim_prefix("--seed="))
		elif a.begins_with("--max="):
			max_ticks = int(float(a.trim_prefix("--max=")) * 60.0)
		elif a.begins_with("--style="):
			style = a.trim_prefix("--style=")
		elif a == "--god":
			god = true
		elif a.begins_with("--from="):
			finale_from = int(a.trim_prefix("--from="))
		elif a.begins_with("--to="):
			finale_to = int(a.trim_prefix("--to="))
		elif a.begins_with("--choice="):
			finale_choice = a.trim_prefix("--choice=")
		elif a == "--no_parry":
			no_parry = true
		elif a == "--stand":
			stand = true
		elif a == "--parry_shards":
			parry_shards = true
		elif a.begins_with("--gear="):
			gear = a.trim_prefix("--gear=")
		elif a.begins_with("--trace="):
			var parts: PackedStringArray = a.trim_prefix("--trace=").split(",")
			trace = Vector2i(int(parts[0]), int(parts[1]))
		elif a.begins_with("--hp="):
			hp_override = float(a.trim_prefix("--hp="))
	HeroHud.card_seen = true  # no key card in a bot run
	GameState.reset()
	if hp_override > 0.0:
		F2Tunables.set_value(&"worm_hp" if kind == "worm" else &"desire_hp", hp_override)
	if kind == "finale":
		FinaleRoom.start_checkpoint = finale_from
		FinaleRoom.skip_beats = true
		if gear != "":
			Loadout.test_mode = true
			for id: String in gear.split(","):
				Inventory.buy(StringName(id))
				Inventory.equip(StringName(id))
	arena = (load(ARENAS[kind]) as PackedScene).instantiate()
	add_child(arena)
	boss = arena.get(kind if kind != "finale" else "desire") as Node2D
	(boss.get("rng") as RandomNumberGenerator).seed = seed_v * 31 + 7
	if kind == "desire":
		# the air phase asks for the hook and the second jump (a headless run starts with every relic off)
		var h0: Hero = arena.get("hero") as Hero
		h0.relics.set_on(&"line", true)
		h0.relics.set_on(&"sigh", true)
	elif kind == "worm":
		# Run 03 B4: the worm asks for the second jump and the hook (rings high up)
		var hw: Hero = arena.get("hero") as Hero
		hw.relics.set_on(&"line", true)
		hw.relics.set_on(&"sigh", true)
	bot = FightBot.new()
	bot.name = "FightBot"
	add_child(bot)
	bot.god = god
	bot.style = StringName(style)
	bot.trace_from = trace.x
	bot.trace_to = trace.y
	bot.setup(arena.get("hero") as Hero, boss, StringName(kind), seed_v)
	if kind == "finale":
		bot.room = arena as FinaleRoom
		bot.finale_target = finale_to
		bot.finale_choice = StringName(finale_choice)
		bot.no_parry = no_parry
		bot.stand = stand
		bot.parry_shards = parry_shards


func _physics_process(_delta: float) -> void:
	_t += 1
	if bot == null:
		return
	if bot.finished() or _t >= max_ticks:
		_report()
		get_tree().quit(0)


func _report() -> void:
	var b: FightBot = bot
	var hero: Hero = b.hero
	var started: int = maxi(b.fight_start, 0)
	var res: Dictionary = {
		"boss": kind,
		"style": String(b.style),
		"seed": seed_v,
		"timed_out": not b.finished(),
		"died": b.died_tick >= 0,
		"god": b.god,
		"hero_deaths": b.deaths,
		"intro_s": float(started) / 60.0,
		"to_plea_s": -1.0 if b.plea_tick < 0 else float(b.plea_tick - started) / 60.0,
		"to_end_s": -1.0 if b.end_tick < 0 else float(b.end_tick - started) / 60.0,
		"end": String(b.end_result),
		"died_at_s": -1.0 if b.died_tick < 0 else float(b.died_tick - started) / 60.0,
		"hits_taken": b.hits_taken,
		"hero_hp": hero.hp,
		"parries_tried": b.parries_tried,
		"parries_landed": hero.combat.parries,
		"parries_perfect": b.parry_perfect,
		"parries_late": b.parry_late,
		"misses_on_purpose": b.missed,
		"jumps": b.jumps,
		"dashes": b.dashes,
		"mana_spent": snappedf(hero.combat.mana_spent, 0.1),
		"min_mana": snappedf(b.min_mana, 0.1),
		"tap_mode_ticks": b.taps_mode_ticks,
		"attack_ticks": b.attack_ticks,
		"boss_hp_end": int((boss.get("health") as Health).hp),
		"boss_hp_max": int((boss.get("health") as Health).max_hp),
		"boss_hits_taken": int(boss.get("hits_taken")),
		"hp_log": b.hp_log,
		"hurt_log": b.hurt_log,
	}
	if kind == "finale":
		var fr: FinaleRoom = arena as FinaleRoom
		var d: DesireFinale = boss as DesireFinale
		res["stage"] = String(fr.stage)
		res["stage_s"] = {}
		for k: StringName in fr.stage_ticks:
			(res["stage_s"] as Dictionary)[String(k)] = snappedf(float(fr.stage_ticks[k]) / 60.0, 0.1)
		res["verbs"] = {}
		for k2: StringName in fr.frame.counts:
			(res["verbs"] as Dictionary)[String(k2)] = fr.frame.counts[k2]
		res["fall_melee_hits"] = d.fall_melee_hits
		res["fall_ranged_hits"] = d.fall_ranged_hits
		res["reflects"] = d.reflects_taken
		res["shield_breaks"] = d.shield_breaks
		res["shield_cracks"] = d.shield_cracks
		res["clashes"] = d.clashes
		res["starts"] = {}  # Run 15 A: attacks started, so hits per attack can be read as a share (DESIRE_FIGHT.md section 10)
		for k3: StringName in d.attacks_started:
			(res["starts"] as Dictionary)[String(k3)] = d.attacks_started[k3]
		res["streak_heals"] = d.streak_heals
		res["parry_opens"] = d.parry_opens
		res["latches"] = hero.grapple.latches
		res["on_her_hooks"] = b.on_her_hooks
		res["pits"] = b.pits
		res["shard_parry_presses"] = b.shard_parries
		res["pit_falls_room"] = fr.pit_falls
		res["pit_log"] = b.pit_log
		res["her"] = [String(d.state), int(d.global_position.x), int(d.global_position.y), d.chest_ring.visible, d.cracked_f, String(d.attack_id)]
		res["him"] = [String(hero.state), int(hero.global_position.x), int(hero.global_position.y), String(hero.grapple.phase), b.hook_cd]
		var by: Dictionary = {}
		for row: Array in b.hurt_log:
			var key: String = "%s/%s" % [row[1], row[2]]
			by[key] = int(by.get(key, 0)) + 1
		res["hurt_by"] = by
		res["debris_hooks"] = b.grapple_hits
		res["throws"] = hero.grapple.throws
		res["attacks"] = {}
		for k3: StringName in d.attacks_started:
			(res["attacks"] as Dictionary)[String(k3)] = d.attacks_started[k3]
		res["depth_m"] = fr.depth_m
		res["hero_y_max"] = b.finale_y_max
	var started_attacks: Dictionary = boss.get("attacks_started")
	var atk: Dictionary = {}
	for k: Variant in started_attacks.keys():
		atk[String(k)] = started_attacks[k]
	res["boss_attacks"] = atk
	if kind == "desire":
		res["stops_done"] = int(boss.get("stops_done"))
		res["reflects_taken"] = int(boss.get("reflects_taken"))
		res["teleports"] = int(boss.get("teleports"))
		res["phase"] = int(boss.get("phase"))
		res["shield_breaks"] = int(boss.get("shield_breaks"))
		res["shield_blocks"] = int(boss.get("shield_blocks"))
		res["staggers"] = int(boss.get("staggers"))
		res["ranged_hits"] = int(boss.get("ranged_hits"))
		res["transitions"] = int(boss.get("transitions"))
		res["hooks"] = b.hooks
		res["air_swings"] = b.air_hits
		res["phase2_at_s"] = -1.0 if int(boss.get("transitions")) == 0 else snappedf(float(int(boss.get("p2_f")) - int(boss.get("started_f"))) / 60.0, 0.1)
	print("FIGHT_RESULT " + JSON.stringify(res))
