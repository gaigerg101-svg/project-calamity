extends Node
## Run 24 lane A (item 3): what a whole playthrough finds on the HERO's side. The Run 23 human-rhythm run (tools/r23/lead_human_bot.gd: a
## person's tapping, C's bot for the rest, REAL damage, no god mode) over the chain's rooms with the chain's loadout per room (--loadout=chain:
## the Yard sword only, the Gallery + grapple, the Cistern + magic in hand, the Loft and on + the bow in hand; or --weapon=<w> for every room).
## Numbers only, per room:
##   no_swing   attack held/tapped 60+ ticks and no attack state (a lock eating the input)       max ticks, events
##   hold       his body drawing (clip + frame + flip) unchanged while he MOVES (> 0.6 px a tick) max ticks, events > 12 (a slide)
##   snap       his position jumps more than his own velocity explains (> 3 px off in one tick)  count, worst px
##   freeze     consecutive ticks frozen by hit-stop (Actor.hitstop_f > 0)                       max, % of the room
##   reel       ticks without control (stagger / hurt)                                           total, longest
##   unseen     hits taken from a source outside the 640 px view round him                       count
##   stalls     enemies alive, nothing happens, he moves < 8 px for 5 s                          count
##   python tools/godot_slot.py --timeout 500 -- --headless --path . res://tools/r24/a_play_probe.tscn -- [--seed=1] [--seconds=150] [--loadout=chain|--weapon=arcanum] [--out=<json>]

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const CHAIN_WEAPON: Array[StringName] = [&"ferrum", &"ferrum", &"arcanum", &"sagitta", &"sagitta", &"sagitta", &"sagitta"]

var _hero: Hero
var _last_pos: Vector2
var _sig: String = ""
var _sig_n: int = 0
var _m: Dictionary = {}
var _unseen: int = 0
var _respawned: bool = false  ## this tick he was put back at the last safe ground (a pit, a death): not a snap of the drawing, counted apart
var _hazards: int = 0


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
	var weapon: StringName = &""
	var chain_lo: bool = false
	var only: int = -1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			rng_seed = int(a.substr(7))
		elif a.begins_with("--seconds="):
			seconds = int(a.substr(10))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--weapon="):
			weapon = StringName(a.substr(9))
		elif a == "--loadout=chain":
			chain_lo = true
		elif a.begins_with("--room="):
			only = int(a.substr(7))
	await get_tree().process_frame
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body GG plays (headless defaults to the old rig)
	Trials.active = true
	Trials.chain = false  # not the chain itself (its restarts would reload the scene under the probe): the rooms in order, the Cistern on
	F2Tunables.set_value(Trials.ROOM4_ROW, true)
	Trials.scene_handler = func(_p: String) -> void: pass
	Events.hero_hurt.connect(_on_hurt)
	Events.hero_respawned.connect(func(_p: Vector2) -> void: _respawned = true)
	Events.hero_hazard.connect(func(_p: Vector2, _d: int) -> void: _hazards += 1)
	var rooms: Array = []
	var bot: Node = (load("res://tools/r23/lead_human_bot.gd") as GDScript).new() as Node
	bot.name = "HumanBot"
	add_child(bot)
	var first: bool = true
	for room_i: int in Trials.room_count():
		if only >= 0 and room_i != only:
			continue
		Trials.room_index = room_i
		var r: TrialsRoom = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
		r.name = "World"
		get_tree().root.add_child(r)
		get_tree().current_scene = r
		await get_tree().physics_frame
		_hero = r.hero
		var w: StringName = weapon if weapon != &"" else (CHAIN_WEAPON[mini(room_i, CHAIN_WEAPON.size() - 1)] if chain_lo else &"ferrum")
		_hero.combat.select_weapon(w)
		if first:
			bot.call(&"setup", r, rng_seed)
			first = false
		else:
			bot.set(&"room", r)
			bot.set(&"hero", r.hero)
			bot.set(&"finished_tick", -1)
		var t0: int = int(bot.get(&"t"))
		var h0: int = int(bot.get(&"hits_taken"))
		var d0: int = int(bot.get(&"deaths"))
		var k0: int = int(bot.get(&"kills"))
		_m = {"no_swing_max": 0, "no_swing_60": 0, "hold_max": 0, "hold_over12": 0, "hold_worst": "", "snaps": 0, "snap_worst_px": 0.0, "snap_where": "",
			"freeze_max": 0, "freeze_ticks": 0, "reel_ticks": 0, "reel_max": 0, "ticks": 0}
		_unseen = 0
		_hazards = 0
		_respawned = false
		var no_swing: int = 0
		var freeze_run: int = 0
		var reel_run: int = 0
		var still: int = 0
		var stalls: int = 0
		var last_x: float = _hero.global_position.x
		var last_k: int = k0
		var last_h: int = h0
		_last_pos = _hero.global_position
		_sig = ""
		_sig_n = 0
		while int(bot.get(&"t")) - t0 < seconds * 60 and int(bot.get(&"finished_tick")) < 0:
			var pre_v: Vector2 = _hero.velocity
			await get_tree().physics_frame
			var h: Hero = r.hero
			_m["ticks"] = int(_m["ticks"]) + 1
			var atk: bool = h.state == &"attack"
			if Input.is_action_pressed(&"attack_a") or no_swing > 0:
				if atk:
					if no_swing >= 60:
						_m["no_swing_60"] = int(_m["no_swing_60"]) + 1
					no_swing = 0
				elif Input.is_action_pressed(&"attack_a") and h.state != &"stagger" and h.state != &"hurt":
					no_swing += 1
					_m["no_swing_max"] = maxi(int(_m["no_swing_max"]), no_swing)
			# hit-stop
			if h.hitstop_f > 0:
				freeze_run += 1
				_m["freeze_ticks"] = int(_m["freeze_ticks"]) + 1
				_m["freeze_max"] = maxi(int(_m["freeze_max"]), freeze_run)
			else:
				freeze_run = 0
			# no control
			if h.state == &"stagger" or h.state == &"hurt":
				reel_run += 1
				_m["reel_ticks"] = int(_m["reel_ticks"]) + 1
				_m["reel_max"] = maxi(int(_m["reel_max"]), reel_run)
			else:
				reel_run = 0
			# snaps: the move this tick against the velocity he had (before or after it)
			var dp: Vector2 = h.global_position - _last_pos
			var expect: float = maxf(pre_v.length(), h.velocity.length()) / 60.0
			var off: float = dp.length() - expect
			if _respawned:
				_m["respawns"] = int(_m.get("respawns", 0)) + 1
				_m["respawn_px_max"] = maxf(float(_m.get("respawn_px_max", 0.0)), snappedf(dp.length(), 0.1))
			elif off > 3.0 and h.hitstop_f <= 0 and h.state != &"hurt":
				_m["snaps"] = int(_m["snaps"]) + 1
				var near: Array[String] = []
				for n: Node in get_tree().get_nodes_in_group(&"enemies"):
					var e: Node2D = n as Node2D
					if e != null and e.global_position.distance_to(h.global_position) < 60.0:
						near.append("%s:%s@%s" % [String(e.get(&"enemy_id")), String(e.get(&"state")), str((e.global_position - h.global_position).round())])
				print("R24P SNAP room %d t%d off %.1f state %s prev_v %s v %s d %s move %s f%s near %s" % [room_i + 1, int(bot.get(&"t")) - t0, off, String(h.state), str(pre_v.round()), str(h.velocity.round()), str(dp.round()), String(h.combat.runner.data.id) if h.combat.runner.running and h.combat.runner.data != null else "-", str(h.combat.runner.frame) if h.combat.runner.running else "-", str(near)])
				if off > float(_m["snap_worst_px"]):
					_m["snap_worst_px"] = snappedf(off, 0.1)
					_m["snap_where"] = "%s %s v%s d%s t%d" % [str(h.state), str(h.visual.get(&"_shown_clip")), str(pre_v.round()), str(dp.round()), int(bot.get(&"t")) - t0]
			# a drawing held while he moves
			var sig: String = ""  # every sprite that draws his body this tick (a layered move: the legs run under the upper drawing)
			var parts: Array = h.visual.call(&"body_sprites") if h.visual.has_method(&"body_sprites") else [h.visual.sprite]
			for ci: Variant in parts:
				var spr: AnimatedSprite2D = ci as AnimatedSprite2D
				if spr != null and spr.visible:
					sig += "%s#%d%s " % [String(spr.animation), spr.frame, "L" if spr.flip_h else "R"]
			var moving: bool = dp.length() > 0.6 and h.hitstop_f <= 0
			if sig == _sig and moving:
				_sig_n += 1
				if _sig_n > int(_m["hold_max"]):
					_m["hold_max"] = _sig_n
					_m["hold_worst"] = "%s (%s) t%d" % [sig, String(h.state), int(bot.get(&"t")) - t0]
				if _sig_n == 13:
					_m["hold_over12"] = int(_m["hold_over12"]) + 1
					print("R24P HOLD room %d t%d %s state %s v %s floor %s dir %d hitstop %d" % [room_i + 1, int(bot.get(&"t")) - t0, sig, String(h.state), str(h.velocity.round()), str(h.is_on_floor()), h.input.dir_x(), h.hitstop_f])
			elif sig != _sig:
				_sig = sig
				_sig_n = 1
			_last_pos = h.global_position
			_respawned = false
			# stalls
			var k: int = int(bot.get(&"kills"))
			var ht: int = int(bot.get(&"hits_taken"))
			if r.alive() > 0 and k == last_k and ht == last_h and absf(h.global_position.x - last_x) < 8.0:
				still += 1
				if still == 300:
					stalls += 1
			else:
				still = 0
				last_x = h.global_position.x
				last_k = k
				last_h = ht
		bot.call(&"_release")
		var fin: int = int(bot.get(&"finished_tick"))
		var row: Dictionary = {"room": room_i + 1, "id": String(Trials.room(room_i).get("id", "")), "weapon": String(w), "finished": fin >= 0,
			"seconds": snappedf(float(int(bot.get(&"t")) - t0) / 60.0, 0.1), "hits_taken": int(bot.get(&"hits_taken")) - h0,
			"deaths": int(bot.get(&"deaths")) - d0, "kills": int(bot.get(&"kills")) - k0, "unseen_hits": _unseen, "hazards": _hazards, "stalls_5s": stalls,
			"freeze_pct": snappedf(100.0 * float(_m["freeze_ticks"]) / maxf(1.0, float(_m["ticks"])), 0.1)}
		row.merge(_m)
		rooms.append(row)
		print("R24P ROOM " + JSON.stringify(row))
		r.queue_free()
		await get_tree().physics_frame
		await get_tree().physics_frame
	var res: Dictionary = {"seed": rng_seed, "rooms": rooms}
	print("R24P RESULT " + JSON.stringify(res))
	if out != "":
		var fa: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(res, " "))
	get_tree().quit(0)


## A hit from a source he could not see: no enemy in an attack state inside the 640 x 360 view round him (a shot from off screen).
func _on_hurt(_p: Vector2, _d: int) -> void:
	if _hero == null or not is_instance_valid(_hero):
		return
	var seen: bool = false
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		var e: Node2D = n as Node2D
		if e == null:
			continue
		var d: Vector2 = e.global_position - _hero.global_position
		if absf(d.x) < 320.0 and absf(d.y) < 180.0:
			seen = true
			break
	if not seen:
		_unseen += 1
