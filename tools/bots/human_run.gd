extends Node
## Run 16 lane A: one run of the finale played by the HumanBot (tools/bots/human_bot.gd), headless, as fast as the machine goes. Prints one
## line `HUMAN_RESULT {json}`: the result, the phase lengths, and for every move how often it started and how often it hit him.
##
##   python tools/godot_slot.py --timeout 280 -- --headless --fixed-fps 60 --path . res://tools/bots/human_run.tscn -- --style=parry --seed=3 [--knows] [--from=1] [--max=240] [--hp=5]
##
## A test tool: nothing is drawn or written but the one line. Many runs: tools/bots/human_runs.py.

var bot: HumanBot = null
var room: FinaleRoom = null
var max_ticks: int = 240 * 60
var seed_v: int = 1
var _t: int = 0
var log_path: String = ""  ## --log=: one row a tick (the camera, it, him) in the shape tools/bots/move_strip.py reads, for strips of real play
var _rows: Array = []


func _ready() -> void:
	var style: String = "parry"
	var knows: bool = false
	var from: int = 1
	var hp: int = -1
	var stage: String = "chamber"  # the phase the run ends with (ledge: start it with --from=2)
	var bot_kind: String = "screen"
	var boss_share: float = 1.0  # Run 18 A: start its health at this share (strips of the late attacks)  # Run 17 A: the screen-reading bot is the balance bot; --bot=human is Run 16's (it is told which move started)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--style="):
			style = a.trim_prefix("--style=")
		elif a.begins_with("--seed="):
			seed_v = int(a.trim_prefix("--seed="))
		elif a == "--knows":
			knows = true
		elif a.begins_with("--from="):
			from = int(a.trim_prefix("--from="))
		elif a.begins_with("--max="):
			max_ticks = int(float(a.trim_prefix("--max=")) * 60.0)
		elif a.begins_with("--hp="):
			hp = int(a.trim_prefix("--hp="))
		elif a.begins_with("--log="):
			log_path = a.trim_prefix("--log=")
		elif a.begins_with("--bot="):
			bot_kind = a.trim_prefix("--bot=")
		elif a.begins_with("--stage="):
			stage = a.trim_prefix("--stage=")
		elif a.begins_with("--boss_share="):
			boss_share = float(a.trim_prefix("--boss_share="))
		elif a.begins_with("--level="):
			level = int(a.trim_prefix("--level="))  # Run 24 B: the chain's arrival level
		# R63Z begin
		elif a.begins_with("--door_hp="):
			door_hp = int(a.trim_prefix("--door_hp="))  # Run 63 Z (Z1): the last fight from the door at this HP (STORY > R63 LAST FIGHT ON, no heal between phases)
		# R63Z end
	HeroHud.card_seen = true
	GameState.reset()
	# R63Z begin
	if door_hp > 0:  # Run 63 Z: the row ON, the chain under way, he came through the door with door_hp (the finale's keeper sets it, the kit forced)
		F2Tunables.set_value(R63Scope.ROW_LAST_FIGHT, true)
		Chain.chain_path = "user://tests/r63z_human_chain.cfg"  # the phases' checkpoints never touch a real chain.cfg
		Chain.active = true
		R63ZLast.reset()
		R63ZLast.door_hp = door_hp
		R63ZLast.phase = from
		R63ZLast.phase_hp = door_hp
	# R63Z end
	if level > 1:  # Run 24 B: BEGIN's chain arriving at the Hall at this level: its stats on him, Desire's level multiplier, the three weapons
		Loadout.xp_in_headless = true
		Chain.active = true
		for k: StringName in [&"grapple", &"arcanum", &"sagitta"]:
			Chain.grant(k)
		Loadout.xp = Levels.xp_at(level)
	FinaleRoom.start_checkpoint = from
	FinaleRoom.skip_beats = true
	room = (load("res://rooms/finale/finale.tscn") as PackedScene).instantiate() as FinaleRoom
	add_child(room)
	room.desire.rng.seed = seed_v * 31 + 7
	_boss_share = boss_share
	if hp > 0:
		room.hero.max_hp = hp
		room.hero.hp = hp
	bot = ScreenBot.new() if bot_kind == "screen" else HumanBot.new()
	bot.name = "HumanBot"
	add_child(bot)
	bot.target_stage = StringName(stage)
	bot.setup(room.hero, room.desire, room, StringName(style), seed_v, knows)


var _boss_share: float = 1.0
var level: int = 1  ## Run 24 B: --level=N
var door_hp: int = -1  ## Run 63 Z: --door_hp=N (the last fight with STORY > R63 LAST FIGHT ON)


func _physics_process(_delta: float) -> void:
	_t += 1
	if _boss_share < 1.0 and room.desire.state == &"tall" and room.desire.health.hp == room.desire.health.max_hp:
		room.desire.health.hp = maxi(1, roundi(float(room.desire.health.max_hp) * _boss_share))
	if log_path != "" and bot == null:
		_rows.append({})
	if bot == null:
		return
	if log_path != "":
		var cam: Camera2D = get_viewport().get_camera_2d()
		_rows.append({"Camera": {"x": cam.get_screen_center_position().x if cam != null else 320.0}, "Desire": {"x": room.desire.global_position.x, "move": String(room.desire.move_id), "f": room.desire.runner.frame, "to": (room.desire.mv.get("to", Vector2.ZERO) as Vector2).x},
				"Hero": {"x": room.hero.global_position.x, "y": room.hero.global_position.y, "floor": room.hero.is_on_floor(), "dodge": bot._dodge_x if not is_nan(bot._dodge_x) else 0.0, "hp": room.hero.hp, "hits": bot.hits_taken, "answer": String(bot._threat.get("answer", ""))}})
	if bot.finished() or _t >= max_ticks:
		var res: Dictionary = bot.result()
		res["seed"] = seed_v
		res["hero_max_hp"] = room.hero.max_hp
		res["level"] = level
		res["boss_max_hp"] = room.desire.health.max_hp
		# R63Z begin
		res["door_hp"] = door_hp
		res["died_in"] = String(room.stage) if bot.died_tick >= 0 else ""
		res["kit"] = {"double_jump": Kit.has(&"double_jump"), "dash2": Kit.has(&"dash2"), "float": Kit.has(&"float"), "grapple": Kit.has(&"grapple")}
		res["weapons"] = [Chain.owns(&"ferrum"), Chain.owns(&"arcanum"), Chain.owns(&"sagitta")]
		res["r63_combat"] = R63Scope.combat()
		# R63Z end
		res["brain"] = {"aggr": snappedf(room.desire.brain.aggr, 0.01), "breaths": room.desire.brain.breaths, "feints": room.desire.brain.feints, "veils": room.desire.veils, "picks": room.desire.brain.picks}
		print("HUMAN_RESULT " + JSON.stringify(res))
		if log_path != "":
			var fa: FileAccess = FileAccess.open(log_path, FileAccess.WRITE)
			if fa != null:
				fa.store_string(JSON.stringify({"rows": _rows}))
				fa.close()
		bot.release_all()
		get_tree().quit(0)
