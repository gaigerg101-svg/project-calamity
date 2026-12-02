extends GdUnitTestSuite
## Run 42 lane E: THE WARDEN'S EYE, phase 1 (docs/goal42/ITER_E.md, data/bosses/wasteland_eye.json).
##   * every tell >= 30 ticks first met, volleys <= 40 % of the weights, a bolt at least every 4 moves, never one move twice;
##   * the sweep: lit 30 ticks = lock, 24 ticks later the guns fire (a hit), cover (a pile between the lens and him) is never lit;
##   * mortar: marks from tick 8 (the first on his spot, 72 px apart), shells land at tick 70; pipe: bulges from 8, geysers burst at 56; drones: lines from 8, a flare each at 30, a shot drone drops none;
##   * cover: the pile sags at 8 and is rubble at 44 (it stops being a solid); bolt: gold glint 22-36, a parried bolt overheats the Eye 120 ticks (x2), outside that the lens is shuttered;
##   * the end: kill (strike the open lens), spare (hold interact at the valve); the shaft joins group light_sources with the contract fields.

var _st: Dictionary = {}
var _hero: Hero = null
var _eye: WardenEye = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	WardenEye.reset_for_test()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if is_instance_valid(n):
			n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_eye = null
	_st = {}
	Input.action_release(&"interact")
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _stage(hero_x: float, invulnerable: bool = true) -> void:
	_st = EyeStage.build(get_tree(), hero_x)
	_hero = _st["hero"] as Hero
	_eye = _st["eye"] as WardenEye
	_hero.invulnerable = invulnerable
	_eye.begin_fight()
	_eye.gap_f = 100000  # the test starts the moves itself


func _move(id: StringName) -> void:
	_eye.gap_f = 0
	_eye.forced_queue.append(id)


func test_the_numbers_hold_the_fairness_rules() -> void:
	var moves: Dictionary = WardenEye.data()["moves"] as Dictionary
	var tot: float = 0.0
	var volley: float = 0.0
	for k: String in moves.keys():
		var m: Dictionary = moves[k] as Dictionary
		assert_bool(int(m["tell_f"]) >= 30).override_failure_message("%s: a tell under 30 ticks" % k).is_true()
		tot += float(m["weight"])
		if String(m.get("group", "")) == "volley":
			volley += float(m["weight"])
	assert_float(volley / tot).override_failure_message("volleys <= 40 % of the weight").is_less_equal(0.4)
	assert_int(int((moves["bolt"] as Dictionary)["tell_f"])).is_equal(36)
	assert_int(int((moves["bolt"] as Dictionary)["gold_from"])).is_equal(22)
	for n: String in ["dark", "idle", "tell", "hot", "sky"]:
		assert_bool(ResourceLoader.exists("res://assets/bosses/wasteland/eye_%s.png" % n)).override_failure_message("no pose " + n).is_true()


func test_the_brain_never_repeats_and_gives_a_bolt_every_four_moves() -> void:
	_stage(500.0)
	_eye.opening_left.clear()
	_eye.forced_queue.clear()
	var last: StringName = &""
	var since: int = 0
	var worst: int = 0
	for i: int in 300:
		var id: StringName = _eye._pick_move()
		assert_str(String(id)).override_failure_message("a move twice in a row").is_not_equal(String(last))
		_eye.last_move = id
		_eye.since_bolt = 0 if id == &"bolt" else _eye.since_bolt + 1
		since = 0 if id == &"bolt" else since + 1
		worst = maxi(worst, since)
		last = id
	assert_int(worst).override_failure_message("a bolt at least every 4 moves").is_less_equal(4)


func test_the_shaft_is_a_light_source_with_the_contract_fields() -> void:
	_stage(500.0)
	assert_bool(_eye.shaft.is_in_group(&"light_sources")).is_true()
	for f: String in ["light_color", "light_energy", "light_radius_px", "beam_from", "beam_to", "beam_half_px", "locked"]:
		assert_bool(f in _eye.shaft).override_failure_message("shaft lacks " + f).is_true()


func test_the_sweep_locks_on_a_hero_standing_in_the_open_and_the_guns_hit() -> void:
	_stage(520.0, false)
	_hero.max_hp = 9
	_hero.hp = 9
	_move(&"sweep")
	_eye.gap_f = 0
	await _wait(8)
	assert_str(String(_eye.move_id)).is_equal("sweep")
	await _wait(12)
	assert_bool(_eye.shaft.visible).override_failure_message("the shaft shows from tick 8").is_true()
	var warned: bool = false
	var locked: bool = false
	var fired_at: int = -1
	for i: int in 700:
		await get_tree().physics_frame
		warned = warned or _eye.shaft.warn
		locked = locked or _eye.shaft.locked
		if _eye.hits_on_hero > 0 and fired_at < 0:
			fired_at = i
	assert_bool(warned).override_failure_message("crimson warning before the lock").is_true()
	assert_bool(locked).override_failure_message("a hero who stays in the light is locked").is_true()
	assert_int(_eye.hits_on_hero).override_failure_message("the guns fire along the shaft 24 ticks after the lock").is_greater_equal(1)


func test_cover_between_the_lens_and_him_is_never_lit() -> void:
	_stage(335.0)
	var d: Dictionary = WardenEye.move_data(&"sweep")
	var t: Vector2 = _eye.torso()
	assert_bool(_eye.lit(t, _eye.lens + (t - _eye.lens).normalized() * 100.0, d)).override_failure_message("behind pile_0 the torso is shaded").is_false()
	_hero.global_position = Vector2(560.0, 336.0)
	t = _eye.torso()
	assert_bool(_eye.lit(t, _eye.lens + (t - _eye.lens).normalized() * 100.0, d)).override_failure_message("in the open it is lit").is_true()


func test_mortar_marks_from_tick_8_land_at_70() -> void:
	_stage(520.0, false)
	_hero.max_hp = 9
	_hero.hp = 9
	_move(&"mortar")
	await _wait(10)
	assert_str(String(_eye.move_id)).is_equal("mortar")
	assert_bool(_eye._gmarks.size() >= 3).override_failure_message("three marks from tick 8").is_true()
	var xs: Array[float] = []
	for m: Dictionary in _eye._gmarks:
		xs.append((float(m["x0"]) + float(m["x1"])) * 0.5)
	xs.sort()
	assert_float(absf(xs[1] - xs[0])).is_between(70.0, 74.0)
	assert_bool(xs[0] <= 540.0 and xs[2] >= 500.0).override_failure_message("the line starts on his spot").is_true()
	await _wait(70)
	assert_int(_eye.hits_on_hero).override_failure_message("standing on the first mark = a hit").is_greater_equal(1)


func test_pipe_bulges_from_8_and_bursts_at_56() -> void:
	_stage(900.0, false)
	_hero.max_hp = 9
	_hero.hp = 9
	_move(&"pipe")
	await _wait(10)
	assert_str(String(_eye.move_id)).is_equal("pipe")
	assert_bool(_eye._gmarks.size() >= 2).override_failure_message("two bulges marked from tick 8").is_true()
	await _wait(60)
	assert_int(_eye.hits_on_hero).override_failure_message("standing on a geyser = a hit").is_greater_equal(1)


func test_drones_show_their_lines_drop_a_flare_each_and_a_shot_drone_drops_none() -> void:
	_stage(700.0)
	_move(&"drones")
	await _wait(12)
	assert_int(_eye.drones.size()).is_equal(2)
	assert_bool(_eye._lines.size() >= 2).override_failure_message("a solid line each from tick 8").is_true()
	var d1: WardenEye.Drone = _eye.drones[1]
	d1._on_hit(null)
	await _wait(24)
	var flares: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		if n is KiteFlare:
			flares += 1
	assert_int(flares).override_failure_message("one flare from the surviving drone").is_equal(1)


func test_cover_sags_at_8_and_is_rubble_at_44() -> void:
	_stage(790.0)
	var before: int = _eye.solid_polys.size()
	_move(&"cover")
	await _wait(12)
	assert_str(String(_eye.move_id)).is_equal("cover")
	var i: int = int(_eye.mv["pile"])
	assert_int(int(_eye.piles[i]["state"])).override_failure_message("the pile sags from tick 8").is_equal(1)
	await _wait(40)
	assert_int(int(_eye.piles[i]["state"])).override_failure_message("rubble at 44").is_equal(2)
	assert_int(_eye.solid_polys.size()).override_failure_message("rubble is not a solid").is_equal(before - 1)


func test_the_bolt_glints_gold_from_22_and_a_parry_overheats_the_eye() -> void:
	_stage(700.0)
	_move(&"bolt")
	await _wait(25)
	assert_str(String(_eye.move_id)).is_equal("bolt")
	var gold: bool = false
	for r: Dictionary in _eye._rects:
		if (r["c"] as Color) == WardenEye.GOLD_MID:
			gold = true
	assert_bool(gold).override_failure_message("the gold glint at the muzzle from tick 22").is_true()
	await _wait(16)
	assert_bool(_eye.bolt != null and is_instance_valid(_eye.bolt)).override_failure_message("the bolt leaves at 36").is_true()
	var hp: int = _eye.health.hp
	# a blow on the shuttered lens is a tink
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 3
	info.contact = _eye.lens
	_eye.hurtbox.receive(info)
	assert_int(_eye.health.hp).override_failure_message("the lens is shuttered outside an overheat").is_equal(hp)
	_eye.bolt.on_parried(_hero)
	await _wait(120)
	assert_str(String(_eye.state)).override_failure_message("a parried bolt overheats the Eye").is_equal("overheat")
	assert_int(_eye.parries).is_equal(1)
	hp = _eye.health.hp
	_eye.hurtbox.receive(info)
	assert_int(hp - _eye.health.hp).override_failure_message("overheated: x2").is_equal(6)


func test_an_unparried_bolt_hits_for_two() -> void:
	_stage(660.0, false)  # (a pile between the mast and him would stop the bolt: cover works against it too)
	_hero.max_hp = 9
	_hero.hp = 9
	_move(&"bolt")
	await _wait(36 + 200)
	assert_int(9 - _hero.hp).override_failure_message("a heavy bolt: 2").is_equal(2)


func test_kill_strikes_the_open_lens_and_spare_holds_interact_at_the_valve() -> void:
	F2Tunables.set_value(BossDeath.ROW, false)  # Run 45 lead: this case pins the pre-BossDeath kill (the OFF side); the Eye's BossDeath is r45_b_eye_death_test
	_stage(700.0)
	_eye._begin_overheat()
	_eye.health.hp = 1
	_eye._begin_choice()
	assert_str(String(_eye.state)).is_equal("choice")
	var res: Array[StringName] = []
	_eye.fight_ended.connect(func(r: StringName) -> void: res.append(r))
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = 3
	_eye.hurtbox.receive(info)
	await _wait(_eye_kill_f() + 4)
	assert_bool(res == [&"killed"]).override_failure_message("a blow on the open lens ends it").is_true()


func test_spare_holds_interact_near_the_valve() -> void:
	_stage(700.0)
	_eye.health.hp = 1
	_eye._begin_choice()
	var res: Array[StringName] = []
	_eye.fight_ended.connect(func(r: StringName) -> void: res.append(r))
	_hero.global_position = _eye.valve_pos() + Vector2(-30.0, 28.0)
	Input.action_press(&"interact")
	await _wait(80)
	Input.action_release(&"interact")
	assert_str(String(_eye.state)).override_failure_message("holding interact at the valve spares it").is_equal("spare")
	await _wait(int(WardenEye.data().get("spare_f", 120)) + 4)
	assert_bool(res == [&"spared"]).is_true()


func _eye_kill_f() -> int:
	return int(WardenEye.data().get("kill_f", 100))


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
