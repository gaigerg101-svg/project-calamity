extends GdUnitTestSuite
## Run 44 lane E (LADDERS.md, D's cards): per-spawn props that data/wasteland/spawns44.json sets on place44's enemies (place41 never sets them: Run 43 exactly).
##   * Trooper first_tell_f 48 (the teach room): its FIRST lunge coils 48 ticks, the next one the data's 36; no coil drawing held over 12 ticks; 0 = 36 both times.
##   * Grenadier wake_cd_f 60 (slot 1): its first spit's tell starts >= 60 ticks after it wakes.
##   * Grenadier lob_any_foot (D's 3s shelf): a blowing column whose foot is far below its shelf (it spans its height) turns the spit into the heat lob; without the prop it spits.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _t: WlTrooper = null
var _g: WlGrenadier = null
var _vent: FakeVent = null


class FakeVent extends Node2D:
	var column: Rect2 = Rect2(-24.0, -300.0, 48.0, 300.0)

	func _ready() -> void:
		add_to_group(&"hot_vent")

	func state() -> int:
		return 2


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()


func after_test() -> void:
	for o: Node in [_t, _g, _vent]:
		if is_instance_valid(o):
			o.free()
	_t = null
	_g = null
	_vent = null
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


## The lunge tells' lengths and the coil drawings (index per tick) over the first two lunges.
func _two_lunges(first_tell: int) -> Dictionary:
	_hero = MoveKit.arena(get_tree(), Vector2(220.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	_t = (load("res://game/enemies/wasteland/trooper.tscn") as PackedScene).instantiate() as WlTrooper
	_t.position = Vector2(0.0, FLOOR_Y)
	_t.set(&"first_tell_f", float(first_tell))  # as wasteland_items.gd sets a spawns44.json prop: JSON numbers are floats
	_hero.get_parent().add_child(_t)
	var tells: Array[int] = []
	var cur: int = 0
	var worst: int = 0
	var run: int = 0
	var last: int = -1
	for _i: int in 900:
		await get_tree().physics_frame
		if _t.state == &"tell" and _t.atk_id == &"lunge":
			cur += 1
			var fi: int = _t._frame_index()
			run = run + 1 if fi == last else 1
			last = fi
			worst = maxi(worst, run)
		elif cur > 0:
			tells.append(cur)
			cur = 0
			last = -1
			if tells.size() >= 2:
				break
	return {"tells": tells, "worst": worst}


func test_a_teach_trooper_coils_48_the_first_time_then_36() -> void:
	var r: Dictionary = await _two_lunges(48)
	var tells: Array[int] = r["tells"]
	assert_int(tells.size()).override_failure_message("two lunges: %s" % str(r)).is_equal(2)
	assert_int(tells[0]).override_failure_message("the first coil: %s" % str(r)).is_between(47, 50)
	assert_int(tells[1]).override_failure_message("the second coil: %s" % str(r)).is_between(35, 38)
	assert_int(int(r["worst"])).override_failure_message("a coil drawing held over 12 ticks: %s" % str(r)).is_less_equal(12)


func test_without_the_prop_both_coils_are_36() -> void:
	var r: Dictionary = await _two_lunges(0)
	var tells: Array[int] = r["tells"]
	assert_int(tells.size()).is_equal(2)
	assert_int(tells[0]).override_failure_message("Run 43: %s" % str(r)).is_between(35, 38)
	assert_int(tells[1]).is_between(35, 38)


func _gren(wake_cd: int, shelf: bool, any_foot: bool) -> Dictionary:
	var gy: float = FLOOR_Y - 120.0 if shelf else FLOOR_Y
	_hero = MoveKit.arena(get_tree(), Vector2(60.0, gy), "crisp", false)
	_hero.invulnerable = true
	var world: Node2D = _hero.get_parent() as Node2D
	if shelf:  # the shelf he and it stand on, 120 px over the floor; the column rises from the floor through the gap between them
		MoveKit.box(world, Rect2(-200.0, gy, 140.0, 16.0))
		MoveKit.box(world, Rect2(20.0, gy, 140.0, 16.0))
		_vent = FakeVent.new()
		_vent.position = Vector2(-30.0, FLOOR_Y)
		world.add_child(_vent)
	_g = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).instantiate() as WlGrenadier
	_g.position = Vector2(-140.0, gy)
	_g.set(&"wake_cd_f", float(wake_cd))
	_g.lob_any_foot = any_foot
	world.add_child(_g)
	var first_tell: int = -1
	var kind: StringName = &""
	for i: int in 400:
		await get_tree().physics_frame
		if _g.state == &"tell":
			first_tell = i
			kind = _g.atk_id
			break
	return {"first_tell": first_tell, "kind": kind}


func test_a_slot_one_grenadier_waits_after_it_wakes() -> void:
	var r0: Dictionary = await _gren(0, false, false)
	after_test()
	before_test()
	var r1: Dictionary = await _gren(60, false, false)
	assert_int(int(r1["first_tell"])).override_failure_message("wake_cd 60: %s vs %s" % [str(r1), str(r0)]).is_greater_equal(60)
	assert_int(int(r1["first_tell"])).override_failure_message("later than without: %s vs %s" % [str(r1), str(r0)]).is_greater(int(r0["first_tell"]))


func test_a_column_from_far_below_lobs_only_with_the_prop() -> void:
	var r1: Dictionary = await _gren(0, true, true)
	assert_str(String(r1["kind"])).override_failure_message("lob_any_foot: %s" % str(r1)).is_equal("heat_lob")
	after_test()
	before_test()
	var r0: Dictionary = await _gren(0, true, false)
	assert_str(String(r0["kind"])).override_failure_message("Run 43: the column's foot is 120 px under it: %s" % str(r0)).is_equal("spit")


## The show lob (D's 3s, the lead's note): it holds fire while he stands before show_lob_at; once he is past it, its first attack is a heat lob that lands near the pit point, not on him.
func test_the_show_lob_waits_for_him_then_lands_in_the_pit() -> void:
	HeatLob.last_landed_at = Vector2.INF
	_hero = MoveKit.arena(get_tree(), Vector2(-160.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var world: Node2D = _hero.get_parent() as Node2D
	MoveKit.box(world, Rect2(240.0, FLOOR_Y - 150.0, 140.0, 16.0))
	_g = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).instantiate() as WlGrenadier
	_g.position = Vector2(300.0, FLOOR_Y - 150.0)
	_g.show_lob_x = 90.0
	_g.show_lob_y = FLOOR_Y
	_g.show_lob_at = -60.0
	world.add_child(_g)
	var early: int = 0
	for _i: int in 150:
		await get_tree().physics_frame
		if _g.state == &"tell" or _g.state == &"attack":
			early += 1
	assert_int(early).override_failure_message("it must hold fire while he stands before x -60").is_equal(0)
	_hero.global_position.x = -20.0
	var kind: StringName = &""
	for _i: int in 300:
		await get_tree().physics_frame
		if kind == &"" and _g.state == &"tell":
			kind = _g.atk_id
		if HeatLob.last_landed_at != Vector2.INF:
			break
	assert_str(String(kind)).override_failure_message("the show is a heat lob").is_equal("heat_lob")
	assert_bool(HeatLob.last_landed_at != Vector2.INF).override_failure_message("the show lob landed").is_true()
	assert_float(absf(HeatLob.last_landed_at.x - 90.0)).override_failure_message("it lands near the pit point x 90, not on him (x -20): %s" % str(HeatLob.last_landed_at)).is_less(40.0)


## The exam Kite's own leash (place44's w4_kite: it keeps to the bridge, off the Mule's floor): it follows him no further than leash_override_px from home; without the prop the data's 150.
func _kite_reach(leash: float) -> float:
	_hero = MoveKit.arena(get_tree(), Vector2(300.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var k: FlareKite = (load("res://game/enemies/wasteland/flare_kite.tscn") as PackedScene).instantiate() as FlareKite
	k.position = Vector2(0.0, FLOOR_Y)
	k.set(&"leash_override_px", leash)
	_hero.get_parent().add_child(k)
	var far: float = 0.0
	for _i: int in 240:
		await get_tree().physics_frame
		far = maxf(far, k.global_position.x - k.home.x)
	k.free()
	return far


func test_the_exam_kite_keeps_to_its_own_leash() -> void:
	var short: float = await _kite_reach(70.0)
	after_test()
	before_test()
	var normal: float = await _kite_reach(0.0)
	assert_float(short).override_failure_message("leash 70: it drifted %.0f px" % short).is_less_equal(72.0)
	assert_float(normal).override_failure_message("Run 43 leash 150: it drifted %.0f px" % normal).is_greater(120.0)


## The show lob is never lifted (the lead, D's still: a vent that started to blow mid-flight carried its ring onto his feet): a blowing column right on its path leaves its landing in the pit.
func test_the_show_lob_is_not_carried_by_a_blowing_column() -> void:
	HeatLob.last_landed_at = Vector2.INF
	_hero = MoveKit.arena(get_tree(), Vector2(-160.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var world: Node2D = _hero.get_parent() as Node2D
	MoveKit.box(world, Rect2(240.0, FLOOR_Y - 150.0, 140.0, 16.0))
	_vent = FakeVent.new()
	_vent.position = Vector2(170.0, FLOOR_Y)  # a column (146-194) between the shelf and the pit point, blowing the whole time
	world.add_child(_vent)
	_g = (load("res://game/enemies/wasteland/grenadier.tscn") as PackedScene).instantiate() as WlGrenadier
	_g.position = Vector2(300.0, FLOOR_Y - 150.0)
	_g.show_lob_x = 90.0
	_g.show_lob_y = FLOOR_Y
	_g.show_lob_at = -200.0
	world.add_child(_g)
	var lifted: int = 0
	for _i: int in 300:
		await get_tree().physics_frame
		for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
			if n is HeatLob:
				lifted = maxi(lifted, (n as HeatLob).lifted_ticks)
		if HeatLob.last_landed_at != Vector2.INF:
			break
	assert_int(lifted).override_failure_message("the show lob must not be carried").is_equal(0)
	assert_float(absf(HeatLob.last_landed_at.x - 90.0)).override_failure_message("it lands near the pit point x 90 (he stands at -160): %s" % str(HeatLob.last_landed_at)).is_less(40.0)


## The teach Mule's leash (place44 w4_m, leash_px 60): it follows him no further than 60 px from where it stood, so the exam's lamp never respawns him beside it; 0 = Run 43.
func _mule_reach(leash: float) -> float:
	_hero = MoveKit.arena(get_tree(), Vector2(300.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var m: WlMule = (load("res://game/enemies/wasteland/mule.tscn") as PackedScene).instantiate() as WlMule
	m.position = Vector2(0.0, FLOOR_Y)
	m.set(&"leash_px", leash)
	_hero.get_parent().add_child(m)
	var far: float = 0.0
	for _i: int in 420:
		await get_tree().physics_frame
		far = maxf(far, m.global_position.x)
	m.free()
	return far


func test_the_teach_mule_keeps_to_its_leash() -> void:
	var short: float = await _mule_reach(60.0)
	after_test()
	before_test()
	var normal: float = await _mule_reach(0.0)
	assert_float(short).override_failure_message("leash 60: it walked %.0f px" % short).is_less_equal(64.0)
	assert_float(normal).override_failure_message("Run 43: it follows him (walked %.0f px)" % normal).is_greater(100.0)
