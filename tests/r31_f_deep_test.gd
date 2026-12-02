extends GdUnitTestSuite
## Run 31 F item 3-4: the Deep Forest (F2 WORLD > R31 DEEP FOREST). ON: the Forest's far edge walks into rooms/forest/deep.tscn and the
## Deep's edge goes on as the Forest's did; OFF = Run 30 (the edge -> the Sapheart or the card). The flooded stretch's log carries him.
## The Forest's re-skins load with their own art and a first-met tell >= 30 ticks.

const RESKINS: Array[String] = ["sporemoth", "root_thrall", "burrow_maw"]

var _room: ForestRoom = null
var _went: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	ForestRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.log.clear()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	_went.clear()
	ForestRoute.scene_handler = func(p: String) -> void: _went.append(p)
	Mawroot.parry_taught = false
	Kit.force_active = 1
	Kit.reset_story()
	for n: Node in get_tree().root.get_children():
		if n is ForestRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	ForestRoom.data_override = {}
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(path: String) -> void:
	_room = (load(path) as PackedScene).instantiate() as ForestRoom
	get_tree().root.add_child(_room)
	await _wait(2)


func _to_edge() -> void:
	_room.hero.global_position = Vector2(_room.room_w - 4.0, 300.0)
	await _wait(3)


func test_the_forest_edge_walks_into_the_deep_on() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	await _load("res://rooms/forest/forest.tscn")
	await _to_edge()
	assert_array(ForestRoute.log).contains(["deep"])
	assert_array(_went).contains([DeepForest.SCENE])


func test_off_is_run_30_the_edge_goes_on() -> void:
	F2Tunables.set_value(DeepForest.ROW, false)
	await _load("res://rooms/forest/forest.tscn")
	await _to_edge()
	assert_array(ForestRoute.log).not_contains(["deep"])
	assert_bool(ForestRoute.log.has("boss") or ForestRoute.log.has("card") or ForestRoute.log.has("join")).is_true()


func test_the_deeps_edge_goes_on_to_the_sapheart_or_the_card() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	await _load(DeepForest.SCENE)
	assert_object(_room.level).override_failure_message("the Forest's beats never run in the Deep").is_null()
	await _to_edge()
	assert_array(ForestRoute.log).not_contains(["deep"])
	assert_bool(ForestRoute.log.has("boss") or ForestRoute.log.has("card") or ForestRoute.log.has("join")).is_true()


func test_the_log_carries_him_over_the_water() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	await _load(DeepForest.SCENE)
	var lg: FloatingLog = null
	for i: int in 60:  # the flooded stretch streams in
		_room.hero.global_position = Vector2(820.0, 300.0)
		_room.hero.velocity = Vector2.ZERO
		_room.cam.snap_now()
		await _wait(1)
		var logs: Array[Node] = get_tree().get_nodes_in_group(&"floating_logs")
		if not logs.is_empty():
			lg = logs[0] as FloatingLog
			break
	assert_object(lg).override_failure_message("no log in the flooded stretch").is_not_null()
	lg._rest = 0
	lg.dir = 1.0
	_room.hero.global_position = lg.global_position + Vector2(30.0, -2.0)
	_room.hero.velocity = Vector2.ZERO
	await _wait(6)
	var x0: float = _room.hero.global_position.x
	await _wait(40)
	assert_bool(_room.hero.is_on_floor()).override_failure_message("he fell off the log").is_true()
	assert_float(_room.hero.global_position.x - x0).override_failure_message("the log did not carry him").is_greater(20.0)


func test_the_reskins_load_with_their_art_and_a_30_tick_tell() -> void:
	for n: String in RESKINS:
		var e: IchorEnemy = (load("res://game/enemies/forest/%s.tscn" % n) as PackedScene).instantiate() as IchorEnemy
		get_tree().root.add_child(e)
		assert_bool(e.art != null and e.art.ok).override_failure_message("%s has no art" % n).is_true()
		assert_str(String(e.data.get("id", ""))).is_equal("forest_" + n)
		for id: Variant in (e.data.get("attacks", {}) as Dictionary).keys():
			assert_int(int(((e.data["attacks"] as Dictionary)[id] as Dictionary).get("tell_f", 0))).override_failure_message("%s %s tell" % [n, id]).is_greater_equal(30)
		e.free()


## W's join (rot creatures hunt Ichor): ON, a Mawroot holds SNIFF_F ticks facing him before its first bite; OFF = Run 30 (at once).
func test_the_mawroot_sniffs_before_its_first_bite_and_off_is_run_30() -> void:
	for on: bool in [true, false]:
		F2Tunables.set_value(Mawroot.SNIFF_ROW, on)
		var hero: Hero = MoveKit.arena(get_tree(), Vector2(200.0, MoveKit.FLOOR_Y))
		var m: Mawroot = (load("res://game/enemies/forest/mawroot.tscn") as PackedScene).instantiate() as Mawroot
		hero.get_parent().add_child(m)
		m.global_position = Vector2(250.0, MoveKit.FLOOR_Y)
		var first_tell: int = -1
		for t: int in 120:
			await get_tree().physics_frame
			if m.state == &"tell":
				first_tell = t
				break
		m.free()
		MoveKit.drop(hero)
		if on:
			assert_int(first_tell).is_greater_equal(IchorEnemy.SPAWN_F + Mawroot.SNIFF_F)
		else:
			assert_int(first_tell).is_between(0, IchorEnemy.SPAWN_F + 4)


## The walk's seam: the room's own bot (as tools/bots/walkthrough drives it) gets from the Deep's start to its edge: the ferry log, the root
## shaft, the canopy's dash gap (the dash is his: the Forest's crossing gave it). Enemies off (the space alone), god mode.
func test_the_walk_bot_gets_through_the_deep() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	Kit.unlock(&"weapon")
	Kit.unlock(&"dash")
	ForestChunk.spawn_on = false
	await _load(DeepForest.SCENE)
	var t: int = 0
	while t < 3600 and not _room.left:
		_room.bot_tick(null)
		await get_tree().physics_frame
		t += 1
	ForestChunk.spawn_on = true
	_room._exit_tree()
	assert_bool(_room.left).override_failure_message("the bot stalled at x %d (%d ticks)" % [int(_room.hero.global_position.x), t]).is_true()


## The log is a ferry: moored at the near bank it waits for him (nobody on it: it never leaves).
func test_the_ferry_waits_at_the_near_bank() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	await _load(DeepForest.SCENE)
	for i: int in 60:
		_room.hero.global_position = Vector2(700.0, 316.0)
		_room.hero.velocity = Vector2.ZERO
		_room.cam.snap_now()
		await _wait(1)
	var lg: FloatingLog = get_tree().get_first_node_in_group(&"floating_logs") as FloatingLog
	assert_object(lg).is_not_null()
	var x0: float = lg.global_position.x
	await _wait(300)
	assert_float(lg.global_position.x).is_equal(x0)


## The canopy's dash gap has its DASH cap (F2 WORLD > R31 DASH CAP AT THE GAP): shown only standing at its lip, facing it.
func test_the_canopy_gap_shows_the_dash_cap_at_its_lip() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	F2Tunables.set_value(ForestLevel.DASH_CAP_ROW, true)
	await _load(DeepForest.SCENE)
	for i: int in 400:  # pinned on the canopy until the rookery (d4) has streamed in
		_room.hero.global_position = Vector2(2880.0 + 120.0, 25.0)
		_room.hero.velocity = Vector2.ZERO
		_room.cam.snap_now()
		await _wait(1)
		if not get_tree().root.find_children("DashCap", "", true, false).is_empty():
			break
	var cap: GapCap = null
	for n: Node in get_tree().root.find_children("DashCap", "", true, false):
		cap = n as GapCap
	if cap == null:
		print("R31F CHUNKS ", _room.chunks_host.get_children().map(func(c: Node) -> String: return String(c.name)), " hero ", _room.hero.global_position)
	assert_object(cap).override_failure_message("no DashCap in d4").is_not_null()
	await _wait(20)
	assert_object(cap._keys).override_failure_message("a cap far from the lip").is_null()
	for i: int in 30:
		_room.hero.global_position = Vector2(2880.0 + 250.0, 25.0)
		_room.hero.velocity = Vector2.ZERO
		_room.hero.facing = 1
		await _wait(1)
	await _wait(10)
	assert_object(cap._keys).override_failure_message("no cap at the lip").is_not_null()


## The encounters (rooms/forest/deep_encounters.json): passing the trigger spawns wave 0; each next wave when the last is all dead; the
## gate holds him until the last wave dies, then withers. In god mode (the walkthrough) the gate never holds.
func test_an_encounter_waves_then_its_gate_withers() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, false)
	await _load(DeepForest.SCENE)
	var enc: DeepEncounters = _room.encounters
	assert_object(enc).is_not_null()
	var e: Dictionary = enc.encs[0]
	var gate: RootGate = e["gate"] as RootGate
	assert_bool(gate.is_open).is_false()
	_room.hero.global_position = Vector2(float(e["x0"]) + float(e["trigger_x"]) + 10.0, 300.0)
	await _wait(3)
	for w: int in (e["waves"] as Array).size():
		assert_int(int(e["wave"])).is_equal(w)
		assert_bool(gate.is_open).override_failure_message("open before the last wave").is_false()
		for n: Variant in (e["alive"] as Array):
			if is_instance_valid(n):
				(n as IchorEnemy).die()
		await _wait(3)
	assert_bool(gate.is_open).is_true()
	assert_array(enc.log).contains(["open:" + String(e["id"])])


func test_god_mode_never_holds_a_gate() -> void:
	F2Tunables.set_value(DeepForest.ROW, true)
	CheatsPage.register_f2()
	F2Tunables.set_value(CheatsPage.GOD, true)
	await _load(DeepForest.SCENE)
	var e: Dictionary = _room.encounters.encs[0]
	_room.hero.global_position = Vector2(float(e["x0"]) + float(e["trigger_x"]) + 10.0, 300.0)
	await _wait(5)
	assert_bool((e["gate"] as RootGate).is_open).is_true()
