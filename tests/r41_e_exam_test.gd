extends GdUnitTestSuite
## Run 41 lane E (the Snow's exam, game/enemies/snow/snow_exam.gd, F2 BOSSES > R41 SNOW EXAM):
##   * every member stands in the yard from the first frame, asleep and frozen in its crust: awake_count 0, a blow glances off (no damage, no wake);
##   * wave 0 stirs only once he crosses the post (trigger_dx), after STIR_F ticks; the next wave waits for the last of this one and the gap, so only one wave is ever awake;
##   * a death sends the awake wave back to its places, asleep, at full health; a member put down stays down;
##   * a member that leaves the yard's floor is put down (the exam is never held open);
##   * row OFF: the yard stands empty.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CFG: Dictionary = {"t_exam": {"trigger_dx": 60, "gap_f": 30, "waves": [
	[{"kind": "pilgrim", "dx": 300, "face": -1}],
	[{"kind": "pilgrim", "dx": 400, "face": -1}, {"kind": "pilgrim", "dx": 460, "face": -1}],
	[{"kind": "pilgrim", "dx": 540, "face": -1}]]}}

var _hero: Hero = null
var _exam: SnowExam = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowExam.reset_for_test()
	SnowRoom.reset_for_test()
	SnowEnemies.reset_overlay_for_test()
	SnowEnemies.busy_until = 0
	SnowEnemies.overlay_override = {"_exam": CFG}


func after_test() -> void:
	if is_instance_valid(_exam):
		_exam.free()
	_exam = null
	if is_instance_valid(_hero):
		var w: Node = _hero.get_parent()
		for n: Node in w.get_children():
			if n is IchorEnemy:
				n.free()
		MoveKit.drop(_hero)
	_hero = null
	SnowRoom.reset_for_test()
	SnowEnemies.reset_overlay_for_test()
	SnowEnemies.busy_until = 0
	HeroHud.enabled = true
	F2Tunables.end_test()


func _yard(hero_x: float = 0.0) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	_exam = SnowExam.new()
	_exam.set_meta(&"snow_key", "test_chunk:t_exam")
	_exam.position = Vector2(0.0, FLOOR_Y)
	_hero.get_parent().add_child(_exam)
	for _i: int in 4:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _members() -> Array[IchorEnemy]:
	var out: Array[IchorEnemy] = []
	for row: Array in _exam.waves:
		for v: Variant in row:
			var e: IchorEnemy = SnowExam._m(v)
			if e != null:
				out.append(e)
	return out


func test_every_member_stands_asleep_from_the_first_frame() -> void:
	await _yard()
	assert_int(_members().size()).is_equal(4)
	for e: IchorEnemy in _members():
		assert_float(e.wake_px).is_equal(SnowExam.ASLEEP_PX)
		assert_bool(e.visible).is_true()
	assert_int(_exam.awake_count()).is_equal(0)
	assert_int(_exam.wave_i).is_equal(-1)
	await _frames(90)
	assert_int(_exam.awake_count()).override_failure_message("nothing wakes before he crosses the post").is_equal(0)


func test_a_blow_glances_off_a_frozen_member() -> void:
	await _yard()
	var e: IchorEnemy = _members()[0]
	for _i: int in 200:  # a member is untouchable in its spawn state: wait it out so the blow really reaches the crust
		if e.state != &"spawn":
			break
		await get_tree().physics_frame
	assert_bool(e.state != &"spawn").is_true()
	var hp0: int = e.health.hp
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = 5
	info.team = &"hero"
	info.source_pos = _hero.global_position
	info.contact = e.global_position + Vector2(0.0, -20.0)
	e.on_hit(info)
	assert_int(e.health.hp).override_failure_message("a blow must not hurt a member that has not stirred").is_equal(hp0)
	assert_float(e.wake_px).override_failure_message("a blow must not wake it").is_equal(SnowExam.ASLEEP_PX)


func test_wave_zero_stirs_after_the_post_and_the_next_waits() -> void:
	await _yard(100.0)  # past the post (trigger_dx 60)
	await _frames(SnowExam.STIR_F + 4)
	assert_int(_exam.wave_i).is_equal(0)
	assert_int(_exam.awake_count()).is_equal(1)
	await _frames(120)
	assert_int(_exam.awake_count()).override_failure_message("wave 1 must wait for wave 0 to go down").is_equal(1)
	assert_int(_exam._awake_peak).is_less_equal(1)


func test_the_next_wave_comes_after_the_last_is_down_and_the_gap() -> void:
	await _yard(100.0)
	await _frames(SnowExam.STIR_F + 4)
	var first: IchorEnemy = _exam.awake_members()[0]
	first.die()
	await _frames(10)
	assert_int(_exam.awake_count()).override_failure_message("the gap (30 ticks) has not passed").is_equal(0)
	await _frames(30 + SnowExam.STIR_F + 6)
	assert_int(_exam.wave_i).is_equal(1)
	assert_int(_exam.awake_count()).is_equal(2)
	assert_int(_exam._awake_peak).override_failure_message("never more than the biggest wave awake").is_less_equal(2)


func test_a_death_sends_the_awake_wave_back_to_sleep_at_full_health() -> void:
	await _yard(100.0)
	await _frames(SnowExam.STIR_F + 4)
	var e: IchorEnemy = _exam.awake_members()[0]
	var home: Vector2 = _exam.home[e.get_instance_id()]
	e.health.hp = 1
	e.position += Vector2(40.0, 0.0)
	Events.hero_died.emit(_hero.global_position)
	assert_float(e.wake_px).is_equal(SnowExam.ASLEEP_PX)
	assert_int(e.health.hp).is_equal(e.health.max_hp)
	assert_vector(e.position).is_equal(home)
	assert_int(_exam.wave_i).is_equal(-1)


func test_a_member_that_leaves_the_floor_is_put_down_and_the_exam_can_end() -> void:
	await _yard(100.0)
	await _frames(SnowExam.STIR_F + 4)
	var e: IchorEnemy = _exam.awake_members()[0]
	e.position += Vector2(0.0, SnowExam.FALL_PX + 20.0)
	await _frames(3)
	assert_bool(e.dead).override_failure_message("a foe below the yard's floor is put down").is_true()


func test_a_put_down_member_stays_down_and_the_last_one_clears_it() -> void:
	await _yard(100.0)
	for _w: int in 3:
		await _frames(SnowExam.STIR_F + 40)
		for e: IchorEnemy in _exam.awake_members():
			e.die()
		await _frames(4)
	await _frames(60)
	assert_bool(_exam.cleared).is_true()
	assert_bool(SnowExam.cleared_flag).override_failure_message("Run 42 E: the seal's trigger (lane A's ice) is set when the last wave falls").is_true()
	assert_int(_exam.awake_count()).is_equal(0)


func test_row_off_stands_empty() -> void:
	F2Tunables.set_value(SnowEnemies.EXAM_ROW, false)
	await _yard(100.0)
	await _frames(4)
	assert_bool(is_instance_valid(_exam) and not _exam.is_queued_for_deletion()).override_failure_message("the exam frees itself with the row OFF").is_false()
	_exam = null
	var n: int = 0
	for c: Node in _hero.get_parent().get_children():
		if c is IchorEnemy:
			n += 1
	assert_int(n).is_equal(0)


## The Bell shows its toll's reach during its tell (a solid line + a post each way, rule P9): both sides on a long floor, the ledge's end on a short one; row OFF: nothing.
func _bell_on(path_row_on: bool, floor_w: float) -> Node:
	F2Tunables.set_value(SnowEnemies.EXAM_ROW, path_row_on)
	_hero = MoveKit.arena(get_tree(), Vector2(0.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var b: IchorEnemy = (load("res://game/enemies/snow/prayer_bell.tscn") as PackedScene).instantiate() as IchorEnemy
	b.position = Vector2(300.0, FLOOR_Y)
	_hero.get_parent().add_child(b)
	for _i: int in 4:
		await get_tree().physics_frame
	b.begin_attack(&"toll")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mark: Node = null
	for c: Node in b.get_parent().get_children():
		if c is PrayerBell.ReachMark:
			mark = c
	return mark


func test_the_bell_shows_its_reach_before_it_tolls() -> void:
	var mark: Node = await _bell_on(true, 6000.0)
	assert_object(mark).override_failure_message("a Bell's tell must show its reach on the ledge").is_not_null()
	var rm: PrayerBell.ReachMark = mark as PrayerBell.ReachMark
	assert_int(rm.segs.size()).is_equal(2)
	for sg: Vector3 in rm.segs:
		assert_float(absf(sg.y - sg.x)).override_failure_message("the line runs the shock's 120 px on a long floor, got %.0f" % absf(sg.y - sg.x)).is_between(100.0, 124.0)


func test_the_bell_shows_nothing_with_the_row_off() -> void:
	var mark: Node = await _bell_on(false, 6000.0)
	assert_object(mark).is_null()


## The overlay's "grounded" (lead 02:55): a sleeper in range wakes only after he has stood on the ground that many ticks in a row; the air resets the count.
func test_a_grounded_sleeper_wakes_only_after_he_has_stood_on_the_ground() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0.0, FLOOR_Y), "crisp", false)
	_hero.invulnerable = true
	var e: IchorEnemy = (load("res://game/enemies/snow/frozen_pilgrim.tscn") as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(120.0, FLOOR_Y)
	e.wake_px = 200.0
	e.wake_grounded_f = 30
	_hero.get_parent().add_child(e)
	for _i: int in 300:  # a sleeper is not asked to wake during its spawn state
		await get_tree().physics_frame
		if e.state != &"spawn":
			break
	await _frames(12)
	assert_float(e.wake_px).override_failure_message("12 ticks on the ground is not 30").is_equal(200.0)
	_hero.global_position = Vector2(0.0, FLOOR_Y - 80.0)  # in the air: the count starts over
	_hero.velocity = Vector2.ZERO
	await _frames(3)
	assert_float(e.wake_px).is_equal(200.0)
	await _frames(70)
	assert_float(e.wake_px).override_failure_message("after 30 ticks on the ground it wakes").is_equal(0.0)


## The crust: every member standing in the yard wears it, and it is gone the tick the member wakes.
func test_a_frozen_member_wears_a_crust_that_goes_when_it_wakes() -> void:
	await _yard(100.0)
	var sleepers: Array[IchorEnemy] = []
	for e: IchorEnemy in _members():
		if e.wake_px == SnowExam.ASLEEP_PX:
			sleepers.append(e)
			assert_bool(e.has_node("Crust")).override_failure_message("a sleeping member must wear the crust").is_true()
	assert_int(sleepers.size()).is_greater(0)
	await _frames(SnowExam.STIR_F + 6)
	var woken: IchorEnemy = _exam.awake_members()[0]
	await _frames(2)
	assert_bool(woken.has_node("Crust") and not woken.get_node("Crust").is_queued_for_deletion()).override_failure_message("the crust must be gone from the member that woke").is_false()
