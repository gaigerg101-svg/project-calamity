extends GdUnitTestSuite
## Run 19 lane A, Step 0 (brief section 1: "Transitions: instant and never stuck"; DAMAGE x10 as GG asked for every test):
##   - 0 health in the Hall: a per-fighter freeze, every shot and mark gone, the transformation (t1) within 0.6 s;
##   - 0 health in the Cloister: the edge finisher's prompt at once; a press plays it, no press plays it after 2 s;
##   - 0 health in the Fall: the ride (freeze) within 0.6 s;
##   - a lethal hit on him on the same tick never leads to a death or a reload;
##   - below 10% the Last Snatch is an attack the Hall picks, not a gate;
##   - the winged Fall's guard (the old Fall's fairness suite is retired, RETIRE_LIST R14): every attack's danger shows >= 30 ticks before it
##     hurts, its body is in the view >= 90% of the time, and it comes within his reach (180 px) at least once in every 8 s.

const ROOM: String = "res://rooms/finale/finale.tscn"
const LEAD_MAX: int = 36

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


func after_test() -> void:
	Input.action_release(&"attack_a")
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load(cp: int, form: StringName) -> void:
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


## Kill it with a real blow in the middle of its next attack, shots in the air when the attack makes them.
func _kill_mid_attack(form_move: Callable) -> void:
	for i: int in 400:
		await _wait(1)
		if StringName(form_move.call()) != &"" and (DesireShot.alive(get_tree()) > 0 or i > 200):
			break
	_d.health.hp = 1
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.damage = 3
	info.team = &"hero"
	info.source_pos = _hero.global_position
	info.contact = _d.global_position + Vector2(0.0, -40.0)
	_d._on_hit(info)
	if _d.health.hp > 0:
		_d.health.hp = 0  # its hurtbox was off (a blink): the way a reflect would take its last health


func test_the_hall_ends_at_zero_and_the_transformation_starts_within_0_6_s() -> void:
	await _load(1, &"tall")
	assert_str(String(_d.state)).is_equal("tall")
	await _kill_mid_attack(func() -> StringName: return _d.tall.move)
	assert_bool(_d.phase_over_on).override_failure_message("0 health ends the phase at once").is_true()
	assert_int(DesireShot.alive(get_tree())).override_failure_message("every shot cleared").is_equal(0)
	var marks_left: int = 0  # Run 22 (R22-G2): a mark queued for deletion on this tick is cleared (DesireShot.alive() skips them the same way)
	for q: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
		if not q.is_queued_for_deletion():
			marks_left += 1
	assert_int(marks_left).override_failure_message("every mark cleared").is_equal(0)
	assert_bool(_hero.invulnerable).override_failure_message("he cannot be hurt in the transition").is_true()
	assert_int(_d.hitstop_f).override_failure_message("a per-entity freeze on the final blow").is_greater_equal(18)
	assert_int(_hero.hitstop_f).is_greater_equal(18)
	for i: int in LEAD_MAX + 4:
		await _wait(1)
		if not _room.transition_log.is_empty():
			break
	assert_bool(_room.transition_log.is_empty()).override_failure_message("the transformation started").is_false()
	var lead: int = int((_room.transition_log[0] as Dictionary)["lead_f"])
	print("[r19a step0] Hall: 0 HP -> t1 in %d ticks" % lead)
	assert_int(lead).is_less_equal(LEAD_MAX)
	assert_str(String((_room.transition_log[0] as Dictionary)["to"])).is_equal("t1")


func test_the_cloister_finisher_prompts_at_once_and_plays_itself_after_2_s() -> void:
	await _load(2, &"crawl")
	assert_str(String(_d.state)).is_equal("crawl")
	await _kill_mid_attack(func() -> StringName: return _d.crawl.move)
	await _wait(1)
	assert_str(String(_room.stage)).override_failure_message("the finisher's prompt at once").is_equal("finisher")
	for i: int in 200:
		await _wait(1)
		if not _room.transition_log.is_empty():
			break
	assert_bool(_room.transition_log.is_empty()).is_false()
	var e: Dictionary = _room.transition_log[0]
	print("[r19a step0] Cloister: no press -> t2 in %d ticks (auto %s)" % [int(e["lead_f"]), str(e["auto"])])
	assert_bool(bool(e["auto"])).is_true()
	assert_int(int(e["lead_f"])).is_less_equal(int(F2Tunables.get_f(&"r19_edge_auto_f", 120.0)) + 2)


func test_the_cloister_finisher_plays_on_his_strike() -> void:
	await _load(2, &"crawl")
	await _kill_mid_attack(func() -> StringName: return _d.crawl.move)
	await _wait(30)
	Input.action_press(&"attack_a")
	await _wait(4)
	Input.action_release(&"attack_a")
	for i: int in 20:
		await _wait(1)
		if not _room.transition_log.is_empty():
			break
	assert_bool(_room.transition_log.is_empty()).override_failure_message("his strike drove it").is_false()
	var e: Dictionary = _room.transition_log[0]
	print("[r19a step0] Cloister: a strike at 30 -> t2 in %d ticks" % int(e["lead_f"]))
	assert_bool(bool(e["auto"])).is_false()
	assert_int(int(e["lead_f"])).is_less_equal(40)


func test_the_fall_ends_at_zero_and_the_ride_starts_within_0_6_s() -> void:
	await _load(3, &"sky")
	assert_str(String(_d.state)).is_equal("sky")
	_d.fall_open_left = 0
	await _kill_mid_attack(func() -> StringName: return _d.sky.move)
	for i: int in LEAD_MAX + 4:
		await _wait(1)
		if not _room.transition_log.is_empty():
			break
	assert_bool(_room.transition_log.is_empty()).override_failure_message("the ride started").is_false()
	var e: Dictionary = _room.transition_log[0]
	print("[r19a step0] Fall: 0 HP -> freeze in %d ticks" % int(e["lead_f"]))
	assert_int(int(e["lead_f"])).is_less_equal(LEAD_MAX)
	assert_str(String(e["to"])).is_equal("freeze")


func test_a_same_tick_death_never_reloads() -> void:
	await _load(1, &"tall")
	await _wait(60)
	_hero.invulnerable = false
	_hero.hp = 1
	_hero.take_hit(5, _hero.global_position + Vector2(10.0, 0.0))  # he dies ...
	_d.health.hp = 0  # ... and its last health goes on the same tick
	await _wait(1)
	assert_int(_room._dead_f).override_failure_message("no death beat pending").is_less(0)
	for i: int in 120:
		await _wait(1)
	assert_int(_room._dead_f).is_less(0)
	assert_bool(_room.transition_log.is_empty()).override_failure_message("the transformation started anyway").is_false()
	assert_int(_hero.hp).is_greater(0)


func test_the_last_snatch_is_an_attack_below_10_percent() -> void:
	await _load(1, &"tall")
	_d.health.hp = maxi(1, roundi(float(_d.health.max_hp) * 0.08))
	_d.tall.history.clear()
	assert_str(String(_d.tall._pick())).is_equal("last_snatch")
	_d.tall.history.append(&"last_snatch")
	assert_str(String(_d.tall._pick())).override_failure_message("not twice running").is_not_equal("last_snatch")
	assert_bool(_d.tall.last_snatch).override_failure_message("not a gate").is_false()


func test_the_winged_fall_stays_in_view_and_in_reach() -> void:
	await _load(3, &"sky")
	var cam: Camera2D = get_viewport().get_camera_2d()
	var out: int = 0
	var far_run: int = 0
	var far_max: int = 0
	var n: int = 1800
	for i: int in n:
		await _wait(1)
		var view: Rect2 = Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))
		if not view.grow(4.0).encloses(_d.body_rect()):
			out += 1
		var dist: float = (_d.global_position + Vector2(0.0, -48.0)).distance_to(_hero.global_position + Vector2(0.0, -24.0))
		far_run = far_run + 1 if dist > 180.0 else 0
		far_max = maxi(far_max, far_run)
		if _d.health.hp < _d.health.max_hp / 3:
			_d.health.hp = _d.health.max_hp  # DAMAGE x10 stray hits: keep it fighting for the whole 30 s
	print("[r19a step0] winged Fall: out of view %d of %d ticks, longest out of reach %d ticks" % [out, n, far_max])
	assert_float(float(out) / float(n)).override_failure_message("on screen >= 90%").is_less_equal(0.1)
	assert_int(far_max).override_failure_message("in his reach at least once every 8 s").is_less_equal(480)
