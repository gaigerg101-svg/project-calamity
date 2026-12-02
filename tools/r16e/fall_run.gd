extends Node
## Run 16 lane E: one run of the Fall played by the human-like bot (FallPilot = lane A's HumanBot + the fall's height), watched by FallProbe.
## Headless, as fast as the machine goes. Prints one line `FALL_RESULT {json}`: the bot's result (win or death, hits per move) and the probe's
## fairness numbers (hits by source, off-screen hits and deaths, time with nothing in reach, the safe lanes, the fall's length).
##
##   python tools/godot_slot.py --timeout 280 -- --headless --fixed-fps 60 --path . res://tools/r16e/fall_run.tscn -- --style=parry --seed=3
##        [--knows] [--max=200] [--hp=5] [--god] [--nodive] [--f2:fall_rest_line=0] [--f2:fall_accel_f=12]
##
## A test tool: nothing is drawn or written but the one line. Many runs: tools/r16e/fall_numbers.py.

var bot: FallPilot = null
var probe: FallProbe = null
var room: FinaleRoom = null
var max_ticks: int = 200 * 60
var seed_v: int = 1
var god: bool = false
var _t: int = 0
var _f2: Dictionary[String, String] = {}


func _ready() -> void:
	var style: String = "parry"
	var knows: bool = false
	var hp: int = -1
	var nodive: bool = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--style="):
			style = a.trim_prefix("--style=")
		elif a.begins_with("--seed="):
			seed_v = int(a.trim_prefix("--seed="))
		elif a == "--knows":
			knows = true
		elif a == "--god":
			god = true
		elif a == "--nodive":
			nodive = true
		elif a.begins_with("--max="):
			max_ticks = int(float(a.trim_prefix("--max=")) * 60.0)
		elif a.begins_with("--hp="):
			hp = int(a.trim_prefix("--hp="))
		elif a.begins_with("--f2:") and a.contains("="):
			_f2[a.substr(5, a.find("=") - 5)] = a.substr(a.find("=") + 1)
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	GameState.reset()
	FallFrame.register_f2()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	for k: String in _f2.keys():
		if F2Tunables.has(StringName(k)):
			var cur: Variant = F2Tunables.value(StringName(k))
			F2Tunables.set_value(StringName(k), (_f2[k] == "1" or _f2[k] == "true") if cur is bool else float(_f2[k]))
		else:
			push_warning("fall_run: no F2 row " + k)
	room.desire.rng.seed = seed_v * 31 + 7
	room.field.rng.seed = seed_v * 17 + 3
	if hp > 0:
		room.hero.max_hp = hp
		room.hero.hp = hp
	bot = FallPilot.new()
	bot.name = "FallPilot"
	bot.no_dive = nodive
	add_child(bot)
	bot.setup(room.hero, room.desire, room, StringName(style), seed_v, knows)
	probe = FallProbe.new()
	probe.name = "FallProbe"
	add_child(probe)
	probe.setup(room)


func _physics_process(_delta: float) -> void:
	_t += 1
	if bot == null:
		return
	if god and is_instance_valid(room.hero):
		room.hero.hp = room.hero.max_hp
	if bot.finished() or _t >= max_ticks:
		var res: Dictionary = bot.result()
		res["seed"] = seed_v
		res["god"] = god
		res["no_dive"] = bot.no_dive
		res["dives"] = bot.dives
		res["flares"] = bot.flares
		res["hero_max_hp"] = room.hero.max_hp
		res["stage"] = String(room.stage)
		res["f2"] = _f2
		res["probe"] = probe.result()
		print("FALL_RESULT " + JSON.stringify(res))
		bot.release_all()
		get_tree().quit(0)
