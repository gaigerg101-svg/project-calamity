extends Node
## Run 23 lead (leftover 2): one whole Trials run (rooms 1-3 in a row, one hero) played with a person's input rhythm (tools/r23/lead_human_bot.gd)
## at REAL damage, no god mode. Numbers only: per room the time, hits taken, deaths, kills, swings; and the feel stalls a person would feel:
##   - "no swing": the attack key tapped for 60+ ticks and the hero never in his attack state (a re-chain or a lock eating the input);
##   - "stall": enemies alive, no kill, no hit either way and the hero moving < 8 px for 5 s.
##   python tools/godot_slot.py --timeout 500 -- --headless --path . res://tools/r23/lead_human_run.tscn -- [--seed=1] [--seconds=150] [--out=<json>]

const ROOM: String = "res://rooms/trials/trials_room.tscn"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var rng_seed: int = 1
	var seconds: int = 150
	var out: String = ""
	var chain: bool = false  ## Run 24 lead (the minute map): the chain's rooms with the chain's loadout per room (sword first; each room's step given at its door)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			rng_seed = int(a.substr(7))
		elif a.begins_with("--seconds="):
			seconds = int(a.substr(10))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--chain":
			chain = true
	await get_tree().process_frame
	Trials.active = true
	if chain:
		Chain.chain_path = "user://tests/r24_minute_map_chain.cfg"
		Chain.active = true
		Chain.granted.clear()
		Chain.scene_handler = func(_p: String) -> void: pass  # the Processional's door would change the scene to the finale (B)
		Trials.chain = true
		Loadout.xp = 0
		Loadout.xp_in_headless = true  # B: headless drops xp unless opted in (Run 22 gate)
		Chain._restart_pending = true  # the tool keeps one room per pass (no scene change): a death respawns him in place (A's 4 s cap), never a reload
	Trials.scene_handler = func(_p: String) -> void: pass
	var rooms: Array = []
	var bot: Node = (load("res://tools/r23/lead_human_bot.gd") as GDScript).new() as Node
	bot.name = "HumanBot"
	add_child(bot)
	for room_i: int in Trials.room_count():
		Trials.room_index = room_i
		if chain and room_i > 0:
			Chain.room_left(room_i - 1)  # the previous room's step (grapple, magic, bow), as its door gives it
		var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
		r.name = "World"
		get_tree().root.add_child(r)
		get_tree().current_scene = r
		await get_tree().physics_frame
		if room_i == 0:
			bot.call(&"setup", r, rng_seed)
		else:
			bot.set(&"room", r)
			bot.set(&"hero", r.hero)
			bot.set(&"finished_tick", -1)
		var t0: int = int(bot.get(&"t"))
		var h0: int = int(bot.get(&"hits_taken"))
		var d0: int = int(bot.get(&"deaths"))
		var k0: int = int(bot.get(&"kills"))
		var no_swing: int = 0
		var no_swing_max: int = 0
		var no_swing_events: int = 0
		var still: int = 0
		var stalls: int = 0
		var last_x: float = r.hero.global_position.x
		var last_k: int = k0
		var last_h: int = h0
		var swings: int = 0
		var was_attack: bool = false
		while int(bot.get(&"t")) - t0 < seconds * 60 and int(bot.get(&"finished_tick")) < 0:
			await get_tree().physics_frame
			var h: Hero = r.hero
			var atk: bool = h.state == &"attack"
			if atk and not was_attack:
				swings += 1
			was_attack = atk
			if Input.is_action_pressed(&"attack_a") or no_swing > 0:
				if atk:
					if no_swing >= 60:
						no_swing_events += 1
					no_swing = 0
				elif Input.is_action_pressed(&"attack_a"):
					no_swing += 1
					no_swing_max = maxi(no_swing_max, no_swing)
			var k: int = int(bot.get(&"kills"))
			var ht: int = int(bot.get(&"hits_taken"))
			if r.alive() > 0 and k == last_k and ht == last_h and absf(h.global_position.x - last_x) < 8.0:
				still += 1
				if still == 300:
					stalls += 1
					print("R23H STALL room %d t=%ds hero %s state %s alive %d" % [room_i + 1, (int(bot.get(&"t")) - t0) / 60, str(h.global_position.round()), String(h.state), r.alive()])
			else:
				still = 0
				last_x = h.global_position.x
				last_k = k
				last_h = ht
		bot.call(&"_release")
		var fin: int = int(bot.get(&"finished_tick"))
		var row: Dictionary = {"room": room_i + 1, "id": String(Trials.room(room_i).get("id", "")), "level": Loadout.level(), "steps": Chain.granted.keys().map(func(k: Variant) -> String: return String(k)) if chain else [], "finished": fin >= 0, "seconds": snappedf(float(int(bot.get(&"t")) - t0) / 60.0, 0.1),
			"hits_taken": int(bot.get(&"hits_taken")) - h0, "deaths": int(bot.get(&"deaths")) - d0, "kills": int(bot.get(&"kills")) - k0,
			"swings": swings, "no_swing_max_ticks": no_swing_max, "no_swing_60_events": no_swing_events, "stalls_5s": stalls, "hits_by_so_far": (bot.get(&"hits_by") as Dictionary).duplicate()}
		rooms.append(row)
		print("R23H ROOM " + JSON.stringify(row))
		r.queue_free()
		await get_tree().physics_frame
		await get_tree().physics_frame
	var res: Dictionary = {"seed": rng_seed, "rooms": rooms}
	print("R23H RESULT " + JSON.stringify(res))
	if out != "":
		var fa: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(res, " "))
	get_tree().quit(0)
