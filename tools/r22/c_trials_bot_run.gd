extends Node
## Run 22 lane C: one Trials room played by tools/r22/c_trials_bot.gd at real damage (no god mode). Prints one RESULT line (json) and writes it to --out.
##   python tools/godot_slot.py --timeout 280 -- --headless --path . res://tools/r22/c_trials_bot_run.tscn -- --room=1 --seconds=150 --seed=3 [--out=<json>]

const ROOM: String = "res://rooms/trials/trials_room.tscn"
## Run 24 C (--loadout=chain): the room as the chain plays it (lane B's Chain: rooms/showcase/chain.gd). The room index is the chain's (every room in
## data/trials.json order: 0 yard, 1 gallery, 2 cistern, 3 loft, then the chain_only rooms); the hero owns the chain's start set (sword, jump, dash,
## parry, double jump, float: data/chain.json "start") plus the steps the shrines before this room gave ("grants" of every earlier room); a death
## restarts the room after restart_after_s (the chain's own rule), the clock running on. The checkpoint goes to a test path (never chain.cfg).
static func apply_chain_loadout(room_i: int) -> Array:
	Chain.chain_path = "user://tests/chain_bot.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Chain.active = true
	Chain.where = &"room"
	Chain.granted = {}
	Trials.chain = true
	var gives: Array = []
	for j: int in room_i:
		var k: StringName = Chain.grant_of(j)
		if k != &"":
			Chain.granted[k] = true
			gives.append(String(k))
	Loadout.set_value("weapon", &"ferrum")
	Loadout.xp_in_headless = true  # the chain's hero arrives levelled: the Ichor of every earlier room (all of it: a person picks up most of it)
	Loadout.xp = chain_xp(room_i)
	return gives


## The Ichor the enemies of the chain's rooms before `room_i` drop (data/enemies/*.json ichor_drop; a swarm is 6 moths).
static func chain_xp(room_i: int) -> int:
	var n: int = 0
	var rooms: Array = Trials.rooms()
	for j: int in mini(room_i, rooms.size()):
		for w: Variant in ((rooms[j] as Dictionary).get("waves", []) as Array):
			var scale: float = float((w as Dictionary).get("ichor", 1.0))  # a wave's Ichor scale (TrialsRoom.spawn_wave)
			for row: Variant in ((w as Dictionary).get("spawn", []) as Array):
				var id: String = String((row as Array)[0])
				var k: int = 6 if id == "mote_swarm" else 1
				if id == "mote_swarm":
					id = "mote_moth"
				var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/%s.json" % id))
				var drop: int = int((d as Dictionary).get("ichor_drop", 1)) if d is Dictionary else 0
				if (row as Array).size() > 3 and String((row as Array)[3]) == "elite":
					drop *= 3
				n += k * (maxi(0, roundi(float(drop) * scale)) if (w as Dictionary).has("ichor") else drop)
	return n


func _left(r: TrialsRoom) -> Array:
	var out: Array = []
	for e: IchorEnemy in r.spawned:
		if is_instance_valid(e) and not e.dead:
			out.append("%s@%d,%d hp %d state %s ward %s hero@%d,%d" % [e.enemy_id, int(e.global_position.x), int(e.global_position.y), e.health.hp, e.state, str(e.get(&"ward_up")), int(r.hero.global_position.x), int(r.hero.global_position.y)])
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	SkillNodes.persist = false
	Beats.persist = false
	HeroHud.card_seen = true
	var room_i: int = 0
	var seconds: int = 150
	var rng_seed: int = 1
	var out: String = ""
	var room4: bool = false
	var solo: String = ""
	var dbg: bool = false
	var loadout: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--room="):
			room_i = int(a.substr(7))
		elif a.begins_with("--seconds="):
			seconds = int(a.substr(10))
		elif a.begins_with("--seed="):
			rng_seed = int(a.substr(7))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--room4":
			room4 = true
		elif a.begins_with("--loadout="):
			loadout = a.substr(10)
		elif a == "--dbg":
			dbg = true
		elif a.begins_with("--solo="):
			solo = a.substr(7)
	await get_tree().process_frame
	F2Tunables.set_value(Trials.ROOM4_ROW, room4)
	Trials.active = true
	Trials.room_index = room_i
	Trials.scene_handler = func(_p: String) -> void: pass  # the room's way on is the end of the run: no scene change
	var gives: Array = []
	if loadout == "chain":
		gives = apply_chain_loadout(room_i)
	TrialsRoom.spawn_seed = rng_seed  # Run 24 C: the seed moves the ground spawns a little (Run 23's critic: seeds 1-3 played identically)
	var r: TrialsRoom = _make_room()
	await get_tree().physics_frame
	if solo != "":  # one enemy type alone, 260 px ahead of him: does the bot beat it? (the way to find what a type needs)
		r.wave = 99
		for sid: String in solo.split(",", false):  # id, or id@x,y written id@x:y (a balcony)
			if sid.contains("@"):
				var q: PackedStringArray = sid.split("@")[1].split(":")
				r.spawn(StringName(sid.split("@")[0]), float(q[0]), float(q[1]))
			else:
				r.spawn(StringName(sid), r.hero.global_position.x + 220.0 + 60.0 * float(r.spawned.size()))
	var bot: Node = (load("res://tools/r22/c_trials_bot.gd") as GDScript).new() as Node
	bot.name = "TrialsBot"
	add_child(bot)
	bot.call(&"setup", r, rng_seed)
	bot.set(&"ranged", loadout == "chain")
	var limit: int = seconds * 60
	var peak_alive: int = 0
	var seen_deaths: int = 0
	var restarts: int = 0
	while int(bot.get(&"t")) < limit and int(bot.get(&"finished_tick")) < 0:
		await get_tree().physics_frame
		if loadout == "chain" and int(bot.get(&"deaths")) > seen_deaths:  # the chain's rule: a death restarts the room (the clock runs on)
			seen_deaths = int(bot.get(&"deaths"))
			for _k: int in int(Chain.restart_after_s() * 60.0):
				await get_tree().physics_frame
			bot.call(&"_release")
			get_tree().root.remove_child(r)
			r.queue_free()
			Trials.room_index = room_i  # (the chain's own restart timer and the door can race the rebuild: always this room)
			r = _make_room()
			await get_tree().physics_frame
			bot.call(&"rebind", r)
			restarts += 1
			continue
		if solo != "" and r.alive() == 0:
			bot.set(&"finished_tick", int(bot.get(&"t")))
		peak_alive = maxi(peak_alive, r.alive())
		_watch(r)
		if dbg and int(bot.get(&"t")) % 10 == 0 and int(bot.get(&"t")) < 900 and r.alive() > 0:
			print("R22C DBG t=%d hero %s f%d atk %s par %s inp %s pos %d mana %s | %s" % [int(bot.get(&"t")), r.hero.state, r.hero.facing, str(Input.is_action_pressed(&"attack_a")), str(Input.is_action_pressed(&"parry")), str(r.hero.input.enabled), int(r.hero.global_position.x), str(r.hero.get(&"mana")), str(_left(r))])
		if int(bot.get(&"t")) % 600 == 0:
			print("R22C BOT t=%ds wave %d/%d alive %d hp %d/%d lv %d deaths %d hero %s@%d,%d inp %s  %s" % [int(bot.get(&"t")) / 60, r.wave, r.waves.size(), r.alive(), r.hero.hp, r.hero.max_hp, Loadout.level(), int(bot.get(&"deaths")), r.hero.state, int(r.hero.global_position.x), int(r.hero.global_position.y), str(r.hero.input.enabled), str(_left(r))])
			if dbg:
				print("R22C DBG2 mr %s locks %s gap %s flank %s fin %s room_ok %s same %s tree %s" % [str(Input.is_action_pressed(&"move_right")), str(r.hero.input.get(&"_locks")), str(bot.get(&"_gap_f")), str(bot.get(&"_flank_f")), str(bot.get(&"finished_tick")), str(is_instance_valid(bot.get(&"room"))), str(bot.get(&"room") == r), str(get_tree().paused)])
				print("R22C DBG3 canproc %s vel %s hs %s dh %s tick %d mx %s statef %d rooms %d" % [str(r.hero.can_process()), str(r.hero.velocity), str(r.hero.get(&"hitstop_f")), str(r.hero.get(&"death_hold")), r.hero.input.tick, str(r.hero.input.move_x), r.hero.state_f, get_tree().get_nodes_in_group(&"hero").size()])
	bot.call(&"_release")
	var fin: int = int(bot.get(&"finished_tick"))
	var res: Dictionary = {"room": room_i, "id": String(r.rd.get("id", "")), "seed": rng_seed, "result": "finished" if fin >= 0 else "timeout",
		"seconds": snappedf(float(fin if fin >= 0 else int(bot.get(&"t"))) / 60.0, 0.1), "deaths": int(bot.get(&"deaths")), "hits_taken": int(bot.get(&"hits_taken")),
		"parries": int(bot.get(&"parries")), "dodges": int(bot.get(&"dodges")), "kills": int(bot.get(&"kills")), "wave": r.wave, "waves": r.waves.size(),
		"alive": r.alive(), "peak_alive": peak_alive, "hits_by": bot.get(&"hits_by"), "left_alive": _left(r), "grapple": [r.hero.grapple.throws, r.hero.grapple.latches, r.hero.grapple.misses, r.hero.grapple.enabled()]}
	res["holds"] = _holds
	res["restarts"] = restarts
	res["level"] = Loadout.level()
	res["loadout"] = gives if loadout == "chain" else "all (free mode)"
	res["ranged_shots"] = bot.get(&"ranged_shots")
	res["idle_far"] = _idle_far_max
	print("R22C BOT RESULT ", JSON.stringify(res))
	if out != "":
		var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(res))
			f.close()
	get_tree().quit()


func _make_room() -> TrialsRoom:
	var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	r.name = "World"
	get_tree().root.add_child(r)
	get_tree().current_scene = r
	if Chain.active:
		r.hero.relics.set_on(&"line", true)  # the hook is ON for a person (RelicSet.live_default) but off headless; the chain's gate decides the rest
	return r


## i23c: the enemy side, capture-free: a drawing held > 12 ticks (state / clip -> the longest hold, hit-stop included) and the longest an enemy
## stood idle and still with the hero more than 100 px away (enemies standing about).
var _tex: Dictionary = {}  ## instance id -> [texture, ticks shown]
var _idle: Dictionary = {}  ## instance id -> idle-and-far ticks
var _holds: Dictionary = {}  ## "id state clip" -> longest hold
var _idle_far_max: Dictionary = {}  ## id -> longest idle-far run


func _watch(r: TrialsRoom) -> void:
	for e: IchorEnemy in r.spawned:
		if not is_instance_valid(e) or e.dead:
			continue
		var k: int = e.get_instance_id()
		var tx: Texture2D = e.body_sprite.texture
		var rec: Array = _tex.get(k, [null, 0])
		if e.hitstop_f > 0:  # a hit-stop freeze is not a held drawing
			continue
		if rec[0] == tx:
			rec[1] = int(rec[1]) + 1
			if int(rec[1]) > 12:
				var key: String = "%s %s %s" % [e.enemy_id, e.state, e.clip]
				_holds[key] = maxi(int(_holds.get(key, 0)), int(rec[1]))
		else:
			rec = [tx, 1]
		_tex[k] = rec
		var far: bool = absf(e.global_position.x - r.hero.global_position.x) > 100.0 and e.state == &"idle" and absf(e.velocity.x) < 1.0
		var n: int = int(_idle.get(k, 0)) + 1 if far else 0
		_idle[k] = n
		_idle_far_max[String(e.enemy_id)] = maxi(int(_idle_far_max.get(String(e.enemy_id), 0)), n)
