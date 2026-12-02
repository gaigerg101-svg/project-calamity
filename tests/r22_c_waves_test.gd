extends GdUnitTestSuite
## Run 22 lane C (item 2): the Trials' waves. Every one of the 10 enemy types is in the run, every spawn row makes the enemies it names (no null
## spawn), every room can be finished (each wave starts, is killed, the way on opens), the layout is reachable, and the second run's
## shuffle keeps the same enemies.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const TYPES: Array[StringName] = [&"bloat_hound", &"gilt_duelist", &"gullet_miner", &"hollow_acolyte", &"ichor_thrall", &"lens_warden", &"mote_moth",
	&"ox_carrier", &"thrall_lancer", &"warded_pilgrim"]

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(Trials.ROOM4_ROW, true)  # the tests cover all four rooms (the cistern is a switch, default OFF)
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = false
	Trials.room_index = 0
	Trials.run_no = 0


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	Trials.active = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load(i: int) -> void:
	Trials.room_index = i
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	await get_tree().physics_frame


## Plays the room: for each wave the hero stands at its `at`, the wave comes, everything in it is killed. Returns the types seen.
func _clear_room(guard_f: int = 3000) -> Dictionary[StringName, int]:
	var seen: Dictionary[StringName, int] = {}
	var counted: int = 0
	var guard: int = 0
	while not _room.exit_open and guard < guard_f:
		var w: int = _room.wave
		if w < _room.waves.size():
			_room.hero.global_position.x = maxf(_room.hero.global_position.x, float((_room.waves[w] as Dictionary).get("at", 0)))
		await get_tree().physics_frame
		guard += 1
		for e: IchorEnemy in _room.spawned:
			if is_instance_valid(e) and not e.dead:
				seen[e.enemy_id] = int(seen.get(e.enemy_id, 0)) + 1
				e.die()
				counted += 1
	return seen


func test_every_enemy_type_is_in_the_run() -> void:
	var found: Dictionary[StringName, int] = {}
	for r: Variant in Trials.rooms():
		for w: Variant in ((r as Dictionary)["waves"] as Array):
			for row: Variant in ((w as Dictionary)["spawn"] as Array):
				var id: StringName = StringName(String((row as Array)[0]))
				if id == &"mote_swarm":
					id = &"mote_moth"
				found[id] = int(found.get(id, 0)) + 1
	for t: StringName in TYPES:
		assert_bool(found.has(t)).override_failure_message("the run never spawns %s" % t).is_true()
	print("R22C TYPES: %s" % str(found))
	assert_int(found.size()).is_equal(TYPES.size())


func test_every_spawn_row_makes_its_enemies() -> void:
	for i: int in Trials.room_count():
		await _load(i)
		for w: Variant in _room.waves:
			var want: int = 0
			for row: Variant in ((w as Dictionary)["spawn"] as Array):
				want += TrialsRoom.SWARM_SIZE if String((row as Array)[0]) == "mote_swarm" else 1
			var got: int = _room.spawn_wave(w as Dictionary)
			assert_int(got).override_failure_message("room %d: a spawn row made %d of %d enemies" % [i, got, want]).is_equal(want)
		for e: IchorEnemy in _room.spawned:
			assert_bool(is_instance_valid(e) and e.is_inside_tree()).is_true()
			assert_bool(e.global_position.x >= 40.0 and e.global_position.x <= _room.room_w - 40.0).override_failure_message("%s at %f" % [e.enemy_id, e.global_position.x]).is_true()
		_room.get_parent().remove_child(_room)
		_room.queue_free()
		await get_tree().physics_frame


func test_every_room_can_be_finished() -> void:
	for i: int in Trials.room_count():
		await _load(i)
		var seen: Dictionary[StringName, int] = await _clear_room()
		assert_bool(_room.exit_open).override_failure_message("room %d never opened its way on (wave %d of %d, %d alive)" % [i, _room.wave, _room.waves.size(), _room.alive()]).is_true()
		assert_int(_room.wave).is_equal(_room.waves.size())
		var expect: Dictionary[StringName, bool] = {}
		for w: Variant in _room.waves:
			for row: Variant in ((w as Dictionary)["spawn"] as Array):
				var id: StringName = StringName(String((row as Array)[0]))
				expect[&"mote_moth" if id == &"mote_swarm" else id] = true
		for id2: StringName in expect:
			assert_bool(seen.has(id2)).override_failure_message("room %d: %s never showed up" % [i, id2]).is_true()
		_room.get_parent().remove_child(_room)
		_room.queue_free()
		await get_tree().physics_frame


func test_the_layout_is_reachable_and_the_spawns_stand_on_something() -> void:
	for i: int in Trials.room_count():
		await _load(i)
		var rd: Dictionary = Trials.room(i)
		var fy: float = float(rd["floor_y"])
		var tops: Array[float] = [fy]
		var plats: Array[Rect2] = _room.platform_rects
		for p: Rect2 in plats:
			var best: float = INF
			for t: float in tops:
				best = minf(best, t - p.position.y)
			# a platform is a jump from the floor or from another platform: at most 64 px above the nearest top below it (the lab's planks: 64, 120 from a plank)
			assert_bool(p.position.y >= 100.0 and p.end.x <= _room.room_w).is_true()
			tops.append(p.position.y)
		var okay: int = 0
		for p2: Rect2 in plats:
			var near_below: float = fy
			for q: Rect2 in plats:
				if q != p2 and q.position.y > p2.position.y and q.end.x > p2.position.x - 120.0 and q.position.x < p2.end.x + 120.0:
					near_below = minf(near_below, q.position.y)
			assert_bool(near_below - p2.position.y <= 64.0).override_failure_message("room %d: the platform at %s is %f above its nearest step" % [i, str(p2.position), near_below - p2.position.y]).is_true()
			okay += 1
		assert_int(okay).is_equal(plats.size())
		# a spawn with a y stands on a platform
		for w: Variant in _room.waves:
			for row: Variant in ((w as Dictionary)["spawn"] as Array):
				var a: Array = row
				if a.size() > 2:
					var on: bool = false
					for p3: Rect2 in plats:
						if absf(p3.position.y - float(a[2])) < 1.0 and float(a[1]) >= p3.position.x and float(a[1]) <= p3.end.x:
							on = true
					assert_bool(on).override_failure_message("room %d: %s at (%s, %s) is not on a platform" % [i, a[0], a[1], a[2]]).is_true()
		_room.get_parent().remove_child(_room)
		_room.queue_free()
		await get_tree().physics_frame


func test_a_later_run_shuffles_the_waves_and_keeps_the_enemies() -> void:
	var differs: int = 0
	for i: int in Trials.room_count():
		var base: Array = Trials.waves_for(i, 0)
		var later: Array = Trials.waves_for(i, 1)
		assert_int(later.size()).is_equal(base.size())
		assert_str(str((later[0] as Dictionary)["spawn"])).is_equal(str((base[0] as Dictionary)["spawn"]))  # the first wave stays first
		var a: Array[String] = []
		var b: Array[String] = []
		# (R23-C1: a shuffled wave's ground spawns now move with its new trigger, so the same enemies are compared by type, and a perched one by its spot)
		for w: Variant in base:
			var rows0: Array = []
			for r0: Variant in ((w as Dictionary)["spawn"] as Array):
				rows0.append([(r0 as Array)[0], (r0 as Array).slice(2)])
			a.append(str(rows0))
		for w2: Variant in later:
			var rows: Array = []
			for r2: Variant in ((w2 as Dictionary)["spawn"] as Array):
				if (r2 as Array).size() < 4:  # (the elite of a later run is a fourth element: its own test)
					rows.append([(r2 as Array)[0], (r2 as Array).slice(2)])
			b.append(str(rows))
		if str(a) != str(b):
			differs += 1  # another order
		a.sort()
		b.sort()
		assert_array(b).is_equal(a)  # the same enemies
		for k: int in base.size():  # the trigger positions keep their order
			assert_float(float((later[k] as Dictionary)["at"])).is_equal(float((base[k] as Dictionary)["at"]))
	assert_int(differs).is_greater(0)
	F2Tunables.set_value(Trials.VARY_ROW, false)
	for i2: int in Trials.room_count():
		assert_array(Trials.waves_for(i2, 1)).is_equal(Trials.waves_for(i2, 0))


## Item 4 (the second visit): from the second run on, one room a run has an elite in its last wave (twice the health, three times the Ichor);
## the first run and the switch OFF have none.
func test_an_elite_joins_one_room_a_run_from_the_second_run_on() -> void:
	for room_i: int in Trials.room_count():
		for w: Variant in Trials.waves_for(room_i, 0):
			for row: Variant in ((w as Dictionary)["spawn"] as Array):
				assert_int((row as Array).size()).is_less(4)  # run 0: no elite
	var with_elite: Array[int] = []
	for room_i2: int in Trials.room_count():
		var ws: Array = Trials.waves_for(room_i2, 1)
		var n: int = 0
		for w2: Variant in ws:
			for row2: Variant in ((w2 as Dictionary)["spawn"] as Array):
				if (row2 as Array).size() > 3 and String((row2 as Array)[3]) == "elite":
					n += 1
					assert_dict(w2 as Dictionary).is_equal(ws[ws.size() - 1] as Dictionary)  # in the last wave
		assert_int(n).is_less_equal(1)
		if n == 1:
			with_elite.append(room_i2)
	assert_array(with_elite).is_equal([0])  # run 1: the yard
	await _load(0)
	var base_hp: int = 0
	var e1: IchorEnemy = _room.spawn(&"warded_pilgrim", 600.0)
	base_hp = e1.health.max_hp
	_room.spawn_wave({"spawn": [["warded_pilgrim", 700.0, -1, "elite"]]})
	var e2: IchorEnemy = _room.spawned[_room.spawned.size() - 1]
	assert_int(e2.health.max_hp).is_equal(base_hp * 2)
	assert_int(e2.ichor_drop).is_equal(e1.ichor_drop * 3)
	assert_bool(e2.has_node(^"EliteMark")).is_true()
	F2Tunables.set_value(Trials.VARY_ROW, false)
	for w3: Variant in Trials.waves_for(0, 1):
		for row3: Variant in ((w3 as Dictionary)["spawn"] as Array):
			assert_int((row3 as Array).size()).is_less(4)


## The TRIALS walk found the hero at x = -3 (inside the left wall) pinned by a Gilt Duelist for 80 s; the probe saw x = -5 with three enemies on him.
## Now nobody stays in a wall: with the hero 14 px from each wall and a Duelist, a Lancer and a Hound on him for 8 s, he stays 8 px off it.
func test_nobody_is_pushed_into_a_wall() -> void:
	for room_i: int in [1, 0]:
		for side: int in [-1, 1]:
			await _load(room_i)
			var hx: float = 14.0 if side < 0 else _room.room_w - 14.0
			_room.hero.invulnerable = false
			_room.hero.hp = 999
			_room.hero.max_hp = 999
			_room.hero.global_position = Vector2(hx, float(_room.floor_y))
			for id: StringName in [&"gilt_duelist", &"thrall_lancer", &"bloat_hound"]:
				_room.spawn(id, hx - float(side) * (70.0 + 40.0 * float(_room.spawned.size())))
			var lo: float = 1e9
			var hi: float = -1e9
			for t: int in 480:
				await get_tree().physics_frame
				lo = minf(lo, _room.hero.global_position.x)
				hi = maxf(hi, _room.hero.global_position.x)
			assert_float(lo).override_failure_message("room %d side %d: the hero reached x %.1f" % [room_i, side, lo]).is_greater_equal(TrialsRoom.EDGE_HERO - 0.5)
			assert_float(hi).override_failure_message("room %d side %d: the hero reached x %.1f" % [room_i, side, hi]).is_less_equal(_room.room_w - TrialsRoom.EDGE_HERO + 0.5)
			_room.get_parent().remove_child(_room)
			_room.queue_free()
			await get_tree().physics_frame


## Lane A's live review: the Ichor Thrall began its swing at 44-46 px but the blow reaches only ~43 px, so a hero standing still was NEVER hit (and never
## got the parry the Thrall exists to teach). With engage_px 34 (and the Duelist's 54) every first blow of a standing hero lands: the enemy walks to its
## engage distance and swings from there; the swing's reach (rect edge + the hero's hurtbox half width) must cover that distance.
func test_a_standing_hero_is_hit_by_the_first_blow_of_each_melee_enemy() -> void:
	for id: StringName in [&"ichor_thrall", &"gilt_duelist"]:
		await _load(1)
		_room.hero.invulnerable = false
		_room.hero.hp = 5
		_room.hero.max_hp = 5
		_room.hero.global_position = Vector2(300.0, float(_room.floor_y))
		var hurt: Array[int] = [0]
		var cb: Callable = func(_p: Vector2, _d: int) -> void: hurt[0] += 1
		Events.hero_hurt.connect(cb)
		var e: IchorEnemy = _room.spawn(id, 420.0)
		var first_swing_at: float = -1.0
		for t: int in 420:
			_room.hero.global_position.x = 300.0  # he stands still (guard down: the test only asks whether the blow reaches him)
			await get_tree().physics_frame
			if first_swing_at < 0.0 and e.state == &"attack":
				first_swing_at = absf(e.global_position.x - _room.hero.global_position.x)
			if hurt[0] > 0:
				break
		Events.hero_hurt.disconnect(cb)
		print("R22C REACH %s: first strike at %.0f px, hero hurt %d" % [id, first_swing_at, hurt[0]])
		assert_int(hurt[0]).override_failure_message("%s never hit a hero standing still (it struck from %.0f px)" % [id, first_swing_at]).is_greater(0)
		# the geometry itself (a hit can also come from a step the enemy takes during its swing): the first blow's far edge plus the hero's hurtbox half
		# width must cover the distance it began from (Run 21: Thrall began at 46 px, reached 43; Duelist began at 58, reached 57)
		var first: Dictionary = (e.data.get("attacks", {}) as Dictionary).get("swing" if id == &"ichor_thrall" else "thrust1", {}) as Dictionary
		var rr: Array = first.get("rect", []) as Array
		var reach: float = float(rr[0]) + float(rr[2]) + 9.0
		assert_float(first_swing_at).override_failure_message("%s began its blow at %.0f px but reaches %.0f px" % [id, first_swing_at, reach]).is_less_equal(reach)
		_room.get_parent().remove_child(_room)
		_room.queue_free()
		await get_tree().physics_frame
