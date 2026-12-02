extends GdUnitTestSuite
## Run 37 lane E (rules S1-S8): Rimefang in her shaft. The room is loaded, the hero stands on the hall floor (unhurtable), every move is forced one at a time.
##   * a move is announced (move_started), its tell runs with nothing hurting, and it ends in a pant of at least pant_min_f ticks, then a gap of at least gap_min_f;
##   * the ember roll keeps its colour tick by tick (red never turns gold, gold never turns red) and a parried gold roll stops, hurts her and earns the longest pant;
##   * at half health phase 2 begins (an ignition moment), the gaps shorten, the tells do not; at 1 HP she lies beaten: ATTACK kills, HOLD INTERACT near her spares.

const SCENE: String = "res://rooms/snow/boss/rimefang_arena.tscn"

var _room: Node2D = null
var _boss: Rimefang = null
var _hero: Hero = null
var _bridge_was: bool = false
var _approach_was: bool = false


func before_test() -> void:
	_bridge_was = Bridge.playing  # a suite that ran before may have left a tape 'playing': the room skips its approach then (main's gate shard, 03:25)
	_approach_was = R35Move.approach_seen
	Bridge.playing = false
	R35Move.approach_seen = true  # every case but the approach one starts the fight at once (R35 FORGIVING); the approach case calls new_road()
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	Rimefang.register_f2()
	Rimefang.result_memory = &""
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_boss = null
	_hero = null
	ForestHazards.clear(get_tree())
	Input.action_release(&"interact")
	HeroHud.enabled = true
	GameState.reset()
	Rimefang.result_memory = &""
	Bridge.playing = _bridge_was
	R35Move.approach_seen = _approach_was
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "RimefangR37ETest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as Rimefang
	_hero = _room.get(&"hero") as Hero
	_hero.invulnerable = true
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(8)
	_boss.gap_f = 9999
	_hero.global_position = Vector2(330.0, 860.0)
	_hero.velocity = Vector2.ZERO


## Force one move and run it to the end of its pant; returns {tell_f, pant_ticks, gap_ticks, poses, events}.
func _run_move(id: StringName, max_ticks: int = 1200) -> Dictionary:
	_boss.gap_f = 0
	_boss.forced_queue.append(id)
	_boss.log_ev.clear()
	var poses: Array[String] = []
	var pant: int = 0
	var gap: int = 0
	var seen_attack: bool = false
	var seen_pant: bool = false
	var f: int = 0
	var tell_hits: int = 0
	var hp0: int = _hero.get_node(^"Health").get(&"hp") if _hero.has_node(^"Health") else 0
	while f < max_ticks:
		await get_tree().physics_frame
		_hero.global_position = Vector2(330.0, 860.0)
		_hero.velocity = Vector2.ZERO
		f += 1
		if _boss.state == &"attack":
			seen_attack = true
			if poses.is_empty() or poses[poses.size() - 1] != _boss.pose:
				poses.append(_boss.pose)
		elif _boss.state == &"pant":
			seen_pant = true
			pant += 1
		elif _boss.state == &"idle" and seen_pant:
			gap += 1
			if gap >= 4:
				break
	return {"attack": seen_attack, "pant": pant, "poses": poses, "events": _boss.log_ev.duplicate(), "ticks": f, "tell_hits": tell_hits, "hp0": hp0}


func test_every_move_runs_and_ends_in_a_pant_of_at_least_the_floor() -> void:
	await _load()
	var pant_min: int = int(Rimefang.data()["pant_min_f"])
	for id: StringName in [&"claw_rake", &"ember_roll_red", &"ember_roll_gold", &"frost_breath", &"icicle_shake", &"flame_pounce", &"wall_leap"]:
		# a fresh start for each: back to a calm idle on the floor
		_boss.set_state(&"idle")
		_boss.state_f = 0
		_boss.mv = {"on_wall": false}
		_boss._pos = Vector2(800.0, 860.0)
		_boss.gap_f = 0
		var r: Dictionary = await _run_move(id)
		assert_bool(bool(r["attack"])).override_failure_message("%s never started" % String(id)).is_true()
		assert_int(int(r["pant"])).override_failure_message("%s pant %d < %d" % [String(id), int(r["pant"]), pant_min]).is_greater_equal(pant_min)
		print("R37E MOVE %s ticks %d pant %d poses %s events %s" % [String(id), int(r["ticks"]), int(r["pant"]), str(r["poses"]), str(r["events"])])
	assert_int(_boss.move_log.size()).is_greater_equal(7)


func test_the_roll_keeps_its_colour_and_a_parried_gold_roll_stops_and_hurts_her() -> void:
	await _load()
	for id: StringName in [&"ember_roll_red", &"ember_roll_gold"]:
		_boss.set_state(&"idle")
		_boss.mv = {"on_wall": false}
		_boss._pos = Vector2(800.0, 860.0)
		var want: String = "ball_red" if id == &"ember_roll_red" else "ball_gold"
		var other: String = "ball_gold" if id == &"ember_roll_red" else "ball_red"
		_boss.gap_f = 0
		_boss.forced_queue.append(id)
		var rolling: int = 0
		var f: int = 0
		while f < 700 and _boss.state != &"pant":
			await get_tree().physics_frame
			_hero.global_position = Vector2(330.0, 860.0)
			f += 1
			if _boss.pose.begins_with("ball_"):
				assert_bool(_boss.pose.begins_with(want) or _boss.pose.begins_with("ball_amber")).override_failure_message("%s showed %s" % [String(id), _boss.pose]).is_true()
				assert_bool(_boss.pose.begins_with(other)).is_false()
				if _boss.pose.begins_with(want):
					rolling += 1
		assert_int(rolling).is_greater(60)
		assert_int(_boss.pant_left).is_greater(0)
		await _wait(200)  # out of the pant, into the gap
	# the parry: the gold roll, parried mid-roll: she stops where she is, takes the parry damage, and pants the long pant
	_boss.set_state(&"idle")
	_boss.mv = {"on_wall": false}
	_boss._pos = Vector2(800.0, 860.0)
	_boss.gap_f = 0
	_boss.log_ev.clear()
	_boss.forced_queue.append(&"ember_roll_gold")
	var hp0: int = _boss.health.hp
	var f2: int = 0
	while f2 < 700 and not _boss.log_ev.has("roll_gold"):
		await get_tree().physics_frame
		_hero.global_position = Vector2(330.0, 860.0)
		f2 += 1
	await _wait(30)
	_boss.on_parried(_hero)
	await _wait(3)
	assert_bool(_boss.log_ev.has("parry_hit")).is_true()
	assert_int(_boss.health.hp).is_less(hp0)
	assert_str(String(_boss.state)).is_equal("pant")
	assert_int(_boss.pant_total).is_equal(int(Rimefang.data()["pant_parried_f"]))
	assert_int(_boss.parries).is_equal(1)


func test_phase_two_shortens_the_gaps_never_the_tells_and_the_end_is_a_choice() -> void:
	await _load()
	var g1: int = _boss.breath()
	var tell0: int = int(Rimefang.move(&"claw_rake")["tell_f"])
	_boss.health.hp = int(float(_boss.health.max_hp) * 0.52)
	_boss.set_state(&"idle")
	_boss.mv = {"on_wall": false}
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 20
	info.contact = _boss.global_position
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("ignite")
	await _wait(130)
	assert_int(_boss.phase).is_equal(2)
	assert_bool(_boss.moment_log.size() > 0 and String(_boss.moment_log[0]["kind"]) == "ignite").is_true()
	var g2: int = _boss.breath()
	assert_int(g2).is_less(g1)
	assert_int(g2).is_greater_equal(int(Rimefang.data()["gap_min_f"]))
	assert_int(int(Rimefang.move(&"claw_rake")["tell_f"])).is_equal(tell0)
	# the end: at 1 HP she lies beaten; a blow kills
	_boss.health.hp = 2
	_boss.set_state(&"idle")
	_boss.mv = {"on_wall": false}
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("plea")
	await _wait(80)
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("kill")
	assert_str(String(_boss.result)).is_equal("killed")


func test_holding_interact_near_her_spares_her() -> void:
	await _load()
	_boss.health.hp = 2
	_boss.set_state(&"idle")
	_boss.mv = {"on_wall": false}
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 20
	info.contact = _boss.global_position
	_boss.hurtbox.receive(info)
	assert_str(String(_boss.state)).is_equal("plea")
	await _wait(60)
	Input.action_press(&"interact")
	var f: int = 0
	while f < 200 and _boss.state == &"plea":
		await get_tree().physics_frame
		_hero.global_position = _boss.global_position + Vector2(-60.0, 0.0)
		f += 1
	Input.action_release(&"interact")
	assert_str(String(_boss.state)).is_equal("spare")
	assert_str(String(_boss.result)).is_equal("spared")


func test_the_approach_holds_him_pans_along_the_tracks_she_howls_and_the_fight_starts_within_4_seconds() -> void:
	R35Move.new_road()
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "RimefangApproachTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as Rimefang
	_hero = _room.get(&"hero") as Hero
	_hero.invulnerable = true
	await _wait(3)
	var log: Array = _room.get(&"approach_log") as Array
	assert_bool(_boss.started).is_false()
	assert_bool(log.has("hold")).is_true()
	var ticks: int = 0
	while not _boss.started and ticks < 400:
		await get_tree().physics_frame
		ticks += 1
	assert_bool(_boss.started).is_true()
	assert_int(ticks).override_failure_message("the approach took %d ticks (> 4 s)" % ticks).is_less_equal(240)
	assert_array(log).contains(["hold", "pan", "howl", "home", "go"])
	assert_bool(_boss.log_ev.has("howl")).is_true()


func test_the_walks_hook_wins_the_fight_takes_the_kill_and_keeps_walking_to_the_exit() -> void:
	F2Tunables.set_value(Rimefang.HP_ROW, 40.0)  # a short fight: this checks the hook, not the balance
	await _load()
	assert_bool(_room.has_method(&"bot_tick")).is_true()
	_boss.gap_f = 30
	var ticks: int = 0
	while ticks < 60 * 120 and _boss.state != &"kill":
		await get_tree().physics_frame
		_room.call(&"bot_tick", _hero, 0.016)
		_hero.hp = _hero.max_hp  # god mode: the walk is
		ticks += 1
	assert_str(String(_boss.state)).override_failure_message("the walk's bot did not reach the kill in 120 s (state %s, boss hp %d)" % [String(_boss.state), _boss.health.hp]).is_equal("kill")
	assert_str(String(_boss.result)).is_equal("killed")
	var x0: float = _hero.global_position.x
	var moved: float = 0.0
	for _i: int in 180:
		await get_tree().physics_frame
		_room.call(&"bot_tick", _hero, 0.016)
		moved = maxf(moved, absf(_hero.global_position.x - x0))
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	assert_float(moved).override_failure_message("after the kill the hero stood still (the walk fails on 3 s standing)").is_greater(20.0)


func test_the_way_in_shows_no_plate_or_prompt_during_the_fight_and_opens_after_the_choice() -> void:
	await _load()
	var door: RoomDoor = _room.get(&"door") as RoomDoor
	assert_object(door).is_not_null()
	assert_bool(door.visible).override_failure_message("the entry door (LAB plate, ENTER prompt) is drawn during the fight").is_false()
	assert_bool(door.can_process()).is_false()
	_hero.global_position = door.global_position  # standing in front of it: no prompt, no way through
	await _wait(20)
	assert_bool(door.near).is_false()
	assert_int(door.entered).is_equal(0)
	_boss.fight_over.emit(&"killed")
	await _wait(100)
	assert_bool(door.visible).override_failure_message("the exit never opened after the choice").is_true()


func test_re_entering_a_finished_arena_opens_the_way_back() -> void:
	Rimefang.result_memory = &"killed"
	await _load()
	var door: RoomDoor = _room.get(&"door") as RoomDoor
	assert_str(String(_boss.state)).is_equal("done")
	await _wait(40)
	assert_bool(door.visible).is_true()


func test_the_walks_hook_never_stands_still_for_3_seconds_from_the_first_tick_to_after_the_kill() -> void:
	F2Tunables.set_value(Rimefang.HP_ROW, 40.0)
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "RimefangR37ETest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as Rimefang
	_hero = _room.get(&"hero") as Hero
	_hero.invulnerable = true
	var last: Vector2 = _hero.global_position
	var still: int = 0
	var worst: int = 0
	var after_kill: int = 0
	for _i: int in 60 * 150:  # the real intro (150 ticks) and ignition (100) and gaps: nothing hurried
		await get_tree().physics_frame
		_room.call(&"bot_tick", _hero, 0.016)
		_hero.hp = _hero.max_hp
		if _boss.state == &"kill":  # Run 45 B: the boss's death (BossDeath) holds the hero on purpose (freeze, slow-mo, the dissolve): he has no control there, the walk's stuck check reads control
			last = _hero.global_position
			still = 0
		elif _hero.global_position.distance_to(last) > 6.0:
			last = _hero.global_position
			still = 0
		else:
			still += 1
		worst = maxi(worst, still)
		if _boss.state == &"kill" or _boss.state == &"done":
			after_kill += 1
			if after_kill > 240:
				break
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	assert_str(String(_boss.result)).is_equal("killed")
	assert_int(worst).override_failure_message("the hero stood within 6 px for %d ticks (the walk fails at 180)" % worst).is_less(150)


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false
