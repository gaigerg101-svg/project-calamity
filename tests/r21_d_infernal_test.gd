extends GdUnitTestSuite
## Run 21 lane D (GG, 13 Nov 20:46: "attack are too easy to doge need to feel like terraria calamity or infernum"):
## F2 DESIRE > R21 INFERNAL. ON: the pressure numbers rise in every phase (shots a second, the mean breath between attacks falls);
## OFF: Run 20's numbers (caps 90 deg/s, 0.4 s, 0.7x run, budgets 10/12/16, breath unchanged). DAMAGE x10, god mode.

const ROOM: String = "res://rooms/finale/finale.tscn"
const SIM_TICKS: int = 1200

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.skip_beats = true
	DesireGallery.phase = 0


func after_test() -> void:
	_free_room()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _free_room() -> void:
	if is_instance_valid(_room):
		DesireShot.clear_all(get_tree())
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_numbers_on_and_off() -> void:
	F2Tunables.set_value(&"r21_infernal", false)
	assert_float(DesireShot.turn_cap_deg_s()).is_less_equal(90.0)
	assert_float(DesireShot.home_stop_s()).is_greater_equal(0.4)
	assert_float(DesireShot.speed_cap_px_t(null)).is_less_equal(0.7 * 150.0 / 60.0 + 0.001)
	assert_int(DesireShot.cap(1)).is_equal(10)
	assert_int(DesireShot.cap(2)).is_equal(12)
	assert_int(DesireShot.cap(3)).is_equal(16)
	assert_int(DesireInfernal.count(4)).is_equal(4)
	assert_int(DesireInfernal.gap(70)).is_equal(70)
	assert_float(DesireInfernal.speed_x(false)).is_equal(1.0)
	F2Tunables.set_value(&"r21_infernal", true)
	assert_bool(DesireInfernal.on()).is_true()
	assert_float(DesireShot.turn_cap_deg_s()).is_equal(150.0)
	assert_float(DesireShot.home_stop_s()).is_less(0.4)
	assert_float(DesireShot.speed_cap_px_t(null)).is_greater(0.7 * 150.0 / 60.0)
	assert_int(DesireShot.cap(1)).is_equal(15)
	assert_int(DesireShot.cap(3)).is_equal(24)
	assert_int(DesireInfernal.count(4)).is_equal(6)
	assert_int(DesireInfernal.gap(70)).is_equal(42)
	assert_float(DesireInfernal.speed_x(false)).is_greater_equal(1.3)
	assert_float(DesireInfernal.speed_x(true)).is_equal(1.0)  # gold = parry only: its speed (the parry's read) unchanged
	assert_int(DesireInfernal.gap(10)).is_greater_equal(12)  # a breath never collapses to 0


## Runs one phase for SIM_TICKS with the row ON or OFF: shots a second, the mean breath between attacks (ticks with no move / moves).
func _pressure(cp: int, form: StringName, on: bool) -> Dictionary:
	F2Tunables.set_value(&"r21_infernal", on)
	FinaleRoom.start_checkpoint = cp
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	if cp == 2:
		_hero.global_position = Vector2(1900.0, float(FinaleRoom.LEDGE_Y) - 1.0)
	for i: int in 300:
		await _wait(1)
		if _d.state == form:
			break
	if cp == 3:
		_d.fall_open_left = 0
	var shots0: int = DesireShot.spawned
	var idle: int = 0
	var moves: int = 0
	var last: StringName = &""
	for i: int in SIM_TICKS:
		await _wait(1)
		var m: StringName = &""
		match form:
			&"tall":
				m = _d.tall.move
			&"crawl":
				m = _d.crawl.move
			&"sky":
				m = _d.sky.move
		if m == &"":
			idle += 1
		elif m != last:
			moves += 1
		last = m
	var shots: int = DesireShot.spawned - shots0
	_free_room()
	await _wait(2)
	var r: Dictionary = {"shots_s": float(shots) * 60.0 / float(SIM_TICKS), "gap": float(idle) / float(maxi(1, moves)), "moves": moves}
	print("[r21d infernal] %s %s: %.2f shots/s, mean breath %.0f ticks, %d moves" % [form, "ON" if on else "OFF", r["shots_s"], r["gap"], moves])
	return r


func _compare(cp: int, form: StringName) -> void:
	var off: Dictionary = await _pressure(cp, form, false)
	var on: Dictionary = await _pressure(cp, form, true)
	assert_float(float(on["shots_s"])).override_failure_message("%s: shots/s ON %.2f vs OFF %.2f" % [form, on["shots_s"], off["shots_s"]]).is_greater(float(off["shots_s"]) * 1.15)
	assert_float(float(on["gap"])).override_failure_message("%s: breath ON %.0f vs OFF %.0f" % [form, on["gap"], off["gap"]]).is_less(float(off["gap"]))


func test_hall_pressure() -> void:
	await _compare(1, &"tall")


func test_cloister_pressure() -> void:
	await _compare(2, &"crawl")


func test_fall_pressure() -> void:
	await _compare(3, &"sky")
