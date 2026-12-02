extends GdUnitTestSuite
## Run 24 lane C (item 2): the chain's two new rooms after the Loft (data/trials.json, "chain_only": TRIALS never plays them). THE CHAPEL: the mixed
## room (every wave spawns, one elite, the door opens when the last wave is down). THE PROCESSIONAL: the calm walk to the Hall's door (no fight: the
## door is open at once, a last shrine). Both load in the chain with their own pictures. Plus the Gallery's hook ring (item 1): the Leviathan Line
## latches it.

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom
var _keep: Dictionary = {}


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	_keep = {"begin": Showcase.begin_run, "cp": FinaleRoom.start_checkpoint, "skip": FinaleRoom.skip_beats, "path": Chain.chain_path}
	Chain.chain_path = "user://tests/r24c_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.run_no = 0


func after_test() -> void:
	Input.action_release(&"grapple")
	_drop()
	Trials.active = false
	Trials.chain = false
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	Chain.scene_handler = Callable()
	Chain.active = false
	Chain.where = &""
	Chain.chain_path = String(_keep["path"])
	Showcase.begin_run = bool(_keep["begin"])
	FinaleRoom.start_checkpoint = int(_keep["cp"])
	FinaleRoom.skip_beats = bool(_keep["skip"])
	HeroHud.enabled = true
	F2Tunables.end_test()


func _drop() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null


## The chain's room `id` (the chain plays every room in file order, the chain_only ones too).
func _load_chain(id: String) -> void:
	Trials.active = true
	Trials.chain = true
	var i: int = -1
	for k: int in Trials.room_count():
		if String(Trials.room(k).get("id", "")) == id:
			i = k
	assert_int(i).override_failure_message("the chain has no room %s" % id).is_greater_equal(0)
	Trials.room_index = i
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	_room.hero.hp = 999
	_room.hero.max_hp = 999
	await get_tree().physics_frame


func test_the_new_rooms_are_chain_only() -> void:
	Trials.active = true
	Trials.chain = false
	var ids: Array[String] = []
	for k: int in Trials.room_count():
		ids.append(String(Trials.room(k).get("id", "")))
	assert_array(ids).not_contains(["chapel", "processional"])
	Trials.chain = true
	ids.clear()
	for k: int in Trials.room_count():
		ids.append(String(Trials.room(k).get("id", "")))
	print("R24C CHAIN ROOMS %s" % str(ids))
	assert_array(ids).contains_exactly(["yard", "gallery", "cistern", "loft", "chapel", "processional"])


## THE CHAPEL: the hero walks to each wave's trigger, the wave spawns (the elite with its mark and doubled health), it is cut down; after the last
## the door opens and walking through it leaves the room.
func test_the_chapel_spawns_every_wave_and_its_door_opens() -> void:
	await _load_chain("chapel")
	assert_object(_room.get_node_or_null(^"PlayArt")).override_failure_message("the chapel's picture did not load").is_not_null()
	var spawned_per_wave: Array[int] = []
	var elites: int = 0
	var guard: int = 0
	while _room.wave < _room.waves.size() and guard < 40:
		guard += 1
		var w: int = _room.wave
		_room.hero.global_position = Vector2(float((_room.waves[w] as Dictionary).get("at", 0)) + 4.0, float(_room.floor_y))
		var before: int = _room.spawned.size()
		for _i: int in 200:  # (Run 25 C4: the breather holds one wave for gap_f 150 ticks; RETIRE_LIST R25-C1. Was 90)
			await get_tree().physics_frame
			if _room.wave > w:
				break
		assert_int(_room.wave).override_failure_message("wave %d never started" % w).is_greater(w)
		spawned_per_wave.append(_room.spawned.size() - before)
		for e: IchorEnemy in _room.spawned:
			if is_instance_valid(e) and not e.dead:
				if e.has_meta(&"elite"):
					elites += 1
				e.die()
		for _j: int in 20:
			await get_tree().physics_frame
	print("R24C CHAPEL spawned per wave %s, elites %d" % [str(spawned_per_wave), elites])
	assert_int(spawned_per_wave.size()).is_equal(_room.waves.size())  # every wave the data lists (10 since the longer chapel)
	assert_int(_room.waves.size()).is_greater_equal(5)
	for n: int in spawned_per_wave:
		assert_int(n).is_greater(0)
	assert_int(elites).is_equal(1)
	for _k: int in 10:
		await get_tree().physics_frame
	assert_bool(_room.exit_open).override_failure_message("the chapel's door stayed shut").is_true()
	_room.hero.global_position = Vector2(float(_room.rd.get("exit_x", 0)) + 2.0, float(_room.floor_y))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_room.left).is_true()


## THE PROCESSIONAL: no fight (the door is open from the start), a last shrine, the yard's and loft's pieces in its own picture; through the door.
func test_the_processional_is_calm_and_opens_onto_the_hall() -> void:
	await _load_chain("processional")
	assert_object(_room.get_node_or_null(^"PlayArt")).is_not_null()
	for _i: int in 30:
		await get_tree().physics_frame
	assert_int(_room.waves.size()).is_equal(0)
	assert_int(_room.spawned.size()).is_equal(0)
	assert_bool(_room.exit_open).is_true()
	assert_object(_room.shrine).is_not_null()
	assert_bool(_room.shrine.lit()).is_true()
	_room.hero.global_position = Vector2(float(_room.rd.get("exit_x", 0)) + 2.0, float(_room.floor_y))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_bool(_room.left).is_true()


## The Gallery's hook ring: aimed at and thrown at, the Leviathan Line latches it (the room after the grapple is given is built to use it).
func test_the_gallery_hook_ring_is_a_grapple_anchor() -> void:
	Trials.active = true
	Trials.chain = true
	Trials.room_index = 1
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.wave = 99
	_room.hero.relics.set_on(&"line", true)
	await get_tree().physics_frame
	assert_int(_room.hooks.size()).is_greater(0)
	var ring: Node2D = _room.hooks[0]
	assert_bool(ring.is_in_group(&"grapple_ring")).is_true()
	_room.hero.global_position = Vector2(ring.global_position.x - 40.0, float(_room.floor_y))
	for _i: int in 10:
		await get_tree().physics_frame
	_room.hero.input.mouse_override = ring.global_position
	Input.action_press(&"grapple")
	var latched: bool = false
	for _j: int in 60:
		await get_tree().physics_frame
		if _j == 3:
			Input.action_release(&"grapple")
		if _room.hero.grapple.latches > 0:
			latched = true
			break
	print("R24C HOOK ring at %s, throws %d latches %d" % [str(ring.global_position), _room.hero.grapple.throws, _room.hero.grapple.latches])
	assert_bool(latched).override_failure_message("the hook never latched the Gallery's ring").is_true()


## A wave's "ichor" scale (the later rooms are longer, the chain's level curve holds): the Gallery's 6th wave (a Duelist and an Acolyte, scale 0.2)
## drops a fifth; an unscaled wave drops the data's. And the room's line shows its name only until the first wave comes (no "WAVE 0 / n").
func test_a_wave_ichor_scale_and_no_wave_zero() -> void:
	await _load_chain("gallery")
	_room.wave = 0
	_room._refresh_hint()
	assert_str(_room.hint.text).is_equal("THE GALLERY")
	var scaled: Dictionary = {}
	var plain: Dictionary = {}
	for w: Variant in _room.waves:
		if (w as Dictionary).has("ichor") and scaled.is_empty():
			scaled = w
		elif not (w as Dictionary).has("ichor") and plain.is_empty():
			plain = w
	assert_bool(scaled.is_empty()).override_failure_message("the gallery has no Ichor-scaled wave").is_false()
	var n0: int = _room.spawned.size()
	_room.spawn_wave(scaled)
	for i: int in range(n0, _room.spawned.size()):
		var e: IchorEnemy = _room.spawned[i]
		var base: int = int(e.data.get("ichor_drop", 3))
		print("R24C ICHOR %s base %d -> %d (scale %.2f)" % [e.enemy_id, base, e.ichor_drop, float(scaled["ichor"])])
		assert_int(e.ichor_drop).is_equal(maxi(0, roundi(float(base) * float(scaled["ichor"]))))
		assert_int(e.ichor_drop).is_less(base)
	var n1: int = _room.spawned.size()
	_room.spawn_wave(plain)
	for j: int in range(n1, _room.spawned.size()):
		var e2: IchorEnemy = _room.spawned[j]
		assert_int(e2.ichor_drop).is_equal(int(e2.data.get("ichor_drop", 3)))


## The doors (Run 24 C leftover: richer than a seam, one look for all): shut while the room fights; when the way on opens the gap swings from
## one pixel to its full width over OPEN_F ticks (the Hall's gate wider than a room door), never all at once.
func test_the_way_on_swings_open() -> void:
	await _load_chain("processional")  # (no fight: its door opens on the first tick)
	var g: Node2D = _room.exit_glow
	await get_tree().physics_frame
	var first: int = int(g.call(&"width_now", true))
	for _i: int in 40:
		await get_tree().physics_frame
	var full: int = int(g.call(&"width_now", true))
	print("R24C DOOR hall gap %d px -> %d px (open_f %d)" % [first, full, int(g.get(&"open_f"))])
	assert_int(first).is_less_equal(2)
	assert_int(full).is_equal(9)
	assert_int(int(g.call(&"width_now", false))).is_equal(5)


## Run 25 C3: every chain room has its reward altar (data "reward_x"): drawn into its picture (the props manifest's reward_altar, on the floor,
## clear of every ledge: tests/r25_c_props_test checks the overlap), before the way on, and in the chain the room hands lane A's pickup its
## foot point once (TRIALS: none).
func test_every_room_has_its_reward_altar() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/trials.json"))
	for rv: Variant in (d["rooms"] as Array):
		var r: Dictionary = rv
		var id: String = String(r["id"])
		if id != "chapel":  # (A, GG 15 Nov: "there shouldn't be a new upgrade after every single room": BEGIN's one reward is the Chapel's)
			assert_bool(r.has("reward_x")).override_failure_message("%s still has a reward altar" % id).is_false()
			continue
		assert_bool(r.has("reward_x")).override_failure_message("%s has no reward_x" % id).is_true()
		var x: float = float(r["reward_x"])
		assert_float(x).is_greater(float(r["start_x"]) + 200.0)
		assert_float(x).is_less(float(r["exit_x"]) - 40.0)
		if r.has("shrine_x"):
			assert_float(absf(x - float(r["shrine_x"]))).override_failure_message("%s: the altar is not beside the shrine" % id).is_less(80.0)
		for gv: Variant in (r.get("gaps", []) as Array):
			var g: Array = gv
			assert_bool(x > float(g[0]) - 14.0 and x < float(g[1]) + 14.0).override_failure_message("%s: the altar is over the gap" % id).is_false()
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/arenas/trials/%s/props.json" % id))
		var found: bool = false
		for ev: Variant in (m["items"] as Array):
			var e: Dictionary = ev
			if String(e["rule"]) == "reward_altar":
				found = true
				var rc: Array = e["rect"]
				assert_int(int(rc[0]) + int(rc[2]) / 2).is_equal(int(x))
				# Run 27 (GG's DECIDE default "take the Chapel's take"): no stone pedestal (sunk 1 px into the floor) any more, a 1 px spot marker
				# whose bottom is the floor line; the item still floats over it (Run 25's pedestal: props_r25.json).
				var bottom_ok: int = int(r["floor_y"]) + (0 if String(e.get("piece", "")) == "code:reward_spot" else 1)
				assert_int(int(rc[1]) + int(rc[3])).is_equal(bottom_ok)
				assert_str(String((e["light"] as Dictionary)["kind"])).is_equal("reward")
		assert_bool(found).override_failure_message("%s: no reward altar in its picture" % id).is_true()


func test_the_chain_hands_lane_a_the_altar_once() -> void:
	TrialsRoom.reward_calls = 0
	await _load_chain("chapel")
	print("R25C REWARD chain calls %d, node %s" % [TrialsRoom.reward_calls, str(_room.reward_node)])
	assert_int(TrialsRoom.reward_calls).is_equal(1)
	assert_object(_room.reward_node).is_not_null()
	assert_float((_room.reward_node as Node2D).global_position.x).is_equal(1340.0)
	_drop()
	Trials.chain = false
	TrialsRoom.reward_calls = 0
	Trials.active = true
	Trials.room_index = 1
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	assert_int(TrialsRoom.reward_calls).override_failure_message("TRIALS handed out a reward altar").is_equal(0)

