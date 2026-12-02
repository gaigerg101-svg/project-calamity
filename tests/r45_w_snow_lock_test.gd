extends GdUnitTestSuite
## Run 45 W (the lead 15:20: "a Snow lock: ice spires rising in snow dust, a heavy shake, waves, a checkpoint inside, 20-45 s"): IceGate (two ice spires: a collider that is on at once when it closes and off at once when
## it opens, a rise of >= 20 ticks, the second spire 6 ticks behind the first, snow dust in the ICE palette and a heavy shake) and SnowLock (the arena controller of data/snow/locks.json): the exit gate stands from the
## start, passing trigger_x closes the entry gate and sets a checkpoint inside, waves come in one at a time after a breather, a death frees the waves that came in and puts them back, the last one down opens
## both gates; arriving inside the span leaves it open; god mode never holds; F2 WORLD > R45 ARENA LOCKS OFF = no node.

const SCENE: String = "res://rooms/snow/trail.tscn"
const DATA: String = "res://data/snow/trail_r38.json"

var _room: SnowRoom = null
var _host: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	LockTrunk.register_f2()
	F2Tunables.set_value(LockTrunk.ROW, true)
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	SnowLock.path_override = ""
	Juice.reset()
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	if _host != null and is_instance_valid(_host):
		_host.free()
	_host = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	for n2: Node in get_tree().get_nodes_in_group(&"lock_dust"):
		n2.free()
	SnowRoom.reset_for_test()
	SnowLock.path_override = ""
	Juice.reset()
	JumpTo.reset_for_test()
	Chain.leave()
	Story.reset_for_test()
	Kit.force_active = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(x: float) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA)) as Dictionary
	data["start_x"] = x
	data["start_y"] = -40.0
	SnowRoom.data_override = data
	SnowRoom.spawn_on = false
	_room = (load(SCENE) as PackedScene).instantiate() as SnowRoom
	_room.name = "SnowLockTest"
	get_tree().root.add_child(_room)
	await _wait(3)


func _lock() -> SnowLock:
	return _room.get_node_or_null(^"SnowLock") as SnowLock


func _gate(name_: String) -> IceGate:
	return _lock().get_node_or_null(NodePath(name_)) as IceGate


func _collider_on(g: IceGate) -> bool:
	for c: Node in g.get_children():
		if c is CollisionShape2D and not (c as CollisionShape2D).disabled:
			return true
	return false


func _put(x: float) -> void:
	_room.hero.global_position = Vector2(x, -42.0)
	_room.hero.velocity = Vector2.ZERO


## Kills what the lock sent in (it counts only enemies that are alive).
func _clear_wave() -> void:
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n.has_meta(&"snow_lock"):
			(n as IchorEnemy).dead = true


func test_a_the_ice_gate_closes_with_the_collider_on_at_once_a_staggered_rise_dust_and_a_heavy_shake() -> void:
	_host = Node2D.new()
	add_child(_host)
	var g: IceGate = IceGate.new()
	g.start_open = true
	g.position = Vector2(100.0, 320.0)
	_host.add_child(g)
	await _wait(2)
	assert_bool(g.is_open).is_true()
	assert_bool(_collider_on(g)).override_failure_message("an open entry gate has no collider at all").is_false()
	g.close()
	await _wait(3)
	assert_bool(_collider_on(g)).override_failure_message("the collider is on at once").is_true()
	assert_float(g.px_of(0)).override_failure_message("the lead spire has left the floor").is_greater(0.0)
	assert_float(g.px_of(1)).override_failure_message("the second spire is 6 ticks behind").is_equal(0.0)
	var dust: Array[Node] = get_tree().get_nodes_in_group(&"lock_dust")
	assert_int(dust.size()).is_equal(1)
	assert_int((dust[0] as LockTrunk.LowDust).pal_id).override_failure_message("snow dust and ice chips, never brown").is_equal(1)
	var heavy: bool = false
	for e: Dictionary in Juice.log:
		if e["kind"] == "shake_w" and String(e["source"]) == "w_heavy":
			heavy = true
	assert_bool(heavy).is_true()
	assert_int(IceGate.RISE_F).is_greater_equal(20)
	await _wait(IceGate.END_F + 2)
	assert_float(g.px_of(0)).is_equal(roundf(IceGate.HEIGHT * IceGate.HEIGHTS[0]))
	assert_float(g.px_of(1)).is_equal(roundf(IceGate.HEIGHT * IceGate.HEIGHTS[1]))
	g.open()
	await _wait(2)
	assert_bool(_collider_on(g)).override_failure_message("the collider goes at once").is_false()
	await _wait(IceGate.SINK_END_F + 2)
	assert_float(g.px_of(0)).is_equal(0.0)
	assert_float(g.px_of(1)).is_equal(0.0)


func test_b_the_lock_runs_from_the_trigger_to_the_open_gates() -> void:
	await _load(9800.0)
	var lk: SnowLock = _lock()
	assert_object(lk).override_failure_message("the trail's lock is built where data/snow/locks.json says").is_not_null()
	assert_bool(_gate("Exit_s2_lock").is_open).override_failure_message("the exit gate stands from the start").is_false()
	assert_bool(_gate("Entry_s2_lock").is_open).is_true()
	_put(9920.0)
	await _wait(4)
	assert_bool(lk.log.has("close:s2_lock")).override_failure_message("passing the trigger closes the arena: %s" % [lk.log]).is_true()
	assert_bool(_gate("Entry_s2_lock").is_open).is_false()
	assert_bool(_collider_on(_gate("Entry_s2_lock"))).is_true()
	assert_float(_room.cp_pos.x).override_failure_message("a checkpoint INSIDE the arena").is_equal_approx(9950.0, 1.0)
	await _wait(SnowLock.BREATHER_F + 6)
	assert_bool(lk.log.has("spawn:s2_lock:1")).override_failure_message("wave 1 comes in after the breather: %s" % [lk.log]).is_true()
	var came: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n.has_meta(&"snow_lock"):
			came += 1
	assert_int(came).override_failure_message("wave 1 is a pilgrim and a wisp").is_equal(2)
	assert_bool(lk.log.has("spawn:s2_lock:2")).override_failure_message("wave 2 waits for wave 1").is_false()
	_clear_wave()
	await _wait(SnowLock.BREATHER_F + 6)
	assert_bool(lk.log.has("spawn:s2_lock:2")).is_true()
	_clear_wave()
	await _wait(SnowLock.BREATHER_F + 6)
	assert_bool(lk.log.has("open:s2_lock")).override_failure_message("the last one down opens both gates: %s" % [lk.log]).is_true()
	assert_bool(_gate("Exit_s2_lock").is_open).is_true()
	assert_bool(_collider_on(_gate("Exit_s2_lock"))).is_false()
	assert_bool(_gate("Entry_s2_lock").is_open).is_true()


func test_c_a_death_frees_the_waves_that_came_in_and_puts_them_back() -> void:
	await _load(9800.0)
	var lk: SnowLock = _lock()
	_put(9920.0)
	await _wait(SnowLock.BREATHER_F + 8)
	assert_bool(lk.log.has("spawn:s2_lock:1")).is_true()
	Events.hero_died.emit(Vector2(9930.0, -40.0))
	await _wait(3)
	assert_bool(lk.log.has("reset:s2_lock")).is_true()
	var left: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"enemies"):
		if n.has_meta(&"snow_lock") and not n.is_queued_for_deletion():
			left += 1
	assert_int(left).override_failure_message("the enemies that came in are freed").is_equal(0)
	assert_bool(_gate("Entry_s2_lock").is_open).override_failure_message("the gates stay closed after a death").is_false()
	await _wait(SnowLock.BREATHER_F * 2 + 8)
	var spawns: int = 0
	for s: String in lk.log:
		if s == "spawn:s2_lock:1":
			spawns += 1
	assert_int(spawns).override_failure_message("wave 1 comes in again after a longer breather: %s" % [lk.log]).is_equal(2)


func test_d_arriving_inside_leaves_it_open_god_mode_never_holds_and_row_off_builds_nothing() -> void:
	await _load(10100.0)
	await _wait(3)
	var lk: SnowLock = _lock()
	assert_object(lk).is_not_null()
	assert_bool(lk.locks[0]["done"]).override_failure_message("JUMP TO / a later checkpoint inside the span: the lock is open").is_true()
	_room.free()
	_room = null
	F2Tunables.set_value(CheatsPage.GOD, true)
	await _load(9800.0)
	_put(9920.0)
	await _wait(4)
	assert_bool(_gate("Exit_s2_lock").is_open).override_failure_message("god mode (the walkthrough): the gates never hold").is_true()
	_room.free()
	_room = null
	F2Tunables.set_value(CheatsPage.GOD, false)
	F2Tunables.set_value(LockTrunk.ROW, false)
	await _load(9800.0)
	assert_object(_lock()).override_failure_message("OFF = Run 44: no lock").is_null()
