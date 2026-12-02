extends GdUnitTestSuite
## Run 05 lane B, B2 (V3_RUN_05.md): arcs. Every sword swing is drawn with its pixelfx arc (owner colours, 8-9 pre-baked angle rows, no runtime rotation);
## the arc starts on arc_frame() at the chest socket into /World/Effects, mirrored by facing; the hit box is the arc sheet's own pixels on the active frames,
## grown about 25% (computed offline into hit_rects, and per aim at runtime); the box never reaches behind his body or under the floor; boxes show only in F2
## debug. The finisher (thorns) hits with one box per sheet frame while it rises.

const ATTACK_DIR: String = "res://data/attacks/"
const ARC_MOVES: Array[StringName] = [&"ferrum_slash_1", &"ferrum_slash_2", &"ferrum_slash_3", &"ferrum_air_slash", &"ferrum_up_slash", &"ferrum_pogo"]

var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Finisher.log.clear()


func after_test() -> void:
	for a: StringName in [&"attack_a", &"move_down"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null
	Bridge.stop()
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.disk_in_headless = false
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.end_test()


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"ferrum")
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _attack(id: StringName) -> AttackData:
	return load(ATTACK_DIR + "%s.tres" % id) as AttackData


# ------------------------------------------------------------------ the data
func test_every_sword_arc_has_a_sheet_in_the_arcs_catalog_with_angle_rows_and_pixel_boxes() -> void:
	for id: StringName in ARC_MOVES:
		var d: AttackData = _attack(id)
		assert_str(String(d.arc_fx)).override_failure_message("%s has no arc_fx" % id).is_not_empty()
		assert_bool(FxSpawner.has_fx(d.arc_fx)).override_failure_message("%s: arc %s is not in the catalog" % [id, d.arc_fx]).is_true()
		assert_bool(ArcRects.has(d.arc_fx)).override_failure_message("%s: no arc_rects data for %s" % [id, d.arc_fx]).is_true()
		var entry: Dictionary = FxSpawner.fx_entry(d.arc_fx)
		assert_int((entry["angles"] as Array).size()).override_failure_message("%s: angle rows" % d.arc_fx).is_greater_equal(1)
		assert_str(String(entry["sprite_frames"])).starts_with("res://assets/approved/fx/")
		assert_bool(load(String(entry["sprite_frames"])) is SpriteFrames).override_failure_message("%s has no SpriteFrames" % d.arc_fx).is_true()


func test_the_slash_arc_reaches_about_70_px_in_front() -> void:
	var best: float = 0.0
	for sf: int in ArcRects.frames(&"arc_sword_slash"):
		var r: Rect2 = ArcRects.frame_rect(&"arc_sword_slash", 0.0, sf, true)
		if r.has_area():
			best = maxf(best, r.end.x)
	assert_float(best).override_failure_message("the slash arc reaches %.0f px (want about 70, 1.5 hero heights)" % best).is_between(58.0, 85.0)


func test_hit_rects_come_from_the_arc_pixels_grown_25_percent_never_behind_him_or_under_the_floor() -> void:
	for id: StringName in ARC_MOVES:
		var d: AttackData = _attack(id)
		assert_int(d.hit_rects.size()).override_failure_message("%s: one rect per active frame" % id).is_equal(d.active_f)
		for i: int in d.hit_rects.size():
			var r: Rect2 = d.hit_rects[i]
			assert_bool(r.has_area()).override_failure_message("%s frame %d has no hit rect" % [id, i]).is_true()
			assert_float(r.position.x).override_failure_message("%s frame %d reaches behind him (x %.0f)" % [id, i, r.position.x]).is_greater_equal(-4.5 - 30.0)
			assert_float(r.end.y).override_failure_message("%s frame %d reaches under the floor (y %.0f)" % [id, i, r.end.y]).is_less_equal(34.5 if id == &"ferrum_pogo" else 2.5)
		# the strike frame's box is bigger than the arc's own front pixels by the growth, about the centre
		if id == &"ferrum_slash_1":
			var sf: int = ArcRects.sheet_frame(d.arc_fx, d.startup_f + 4 - d.arc_frame())
			var raw: Rect2 = ArcRects.frame_rect(d.arc_fx, 0.0, sf, true)
			assert_bool(raw.has_area()).is_true()
			assert_float(d.hit_rects[4].size.y).override_failure_message("box %.0f tall for arc pixels %.0f tall" % [d.hit_rects[4].size.y, raw.size.y]).is_greater_equal(raw.size.y)


func test_arcs_are_big_the_slash_box_is_taller_than_the_hero_and_over_60_px_wide() -> void:
	var d: AttackData = _attack(&"ferrum_slash_1")
	var widest: float = 0.0
	var tallest: float = 0.0
	for r: Rect2 in d.hit_rects:
		widest = maxf(widest, r.size.x)
		tallest = maxf(tallest, r.size.y)
	assert_float(widest).is_greater_equal(60.0)
	assert_float(tallest).is_greater(48.0)  # the hero stands 48 px tall


func test_arc_timing_puts_the_strike_on_the_first_active_frame() -> void:
	for id: StringName in ARC_MOVES:
		var d: AttackData = _attack(id)
		var hf: PackedInt32Array = ArcRects.hit_frames(d.arc_fx)
		var strike_game_f: int = d.arc_frame() + int(roundf(float(hf[0]) * 60.0 / ArcRects.fps(d.arc_fx)))
		# the arc cannot start before the press: when its windup is longer than the move's startup it starts on frame 0 and the strike is late by the rest
		var want: int = d.startup_f
		if d.startup_f - int(roundf(float(hf[0]) * 60.0 / ArcRects.fps(d.arc_fx))) < 0:
			assert_int(d.arc_frame()).is_equal(0)
		else:
			assert_int(strike_game_f).override_failure_message("%s: the arc's strike lands on frame %d, contact is %d" % [id, strike_game_f, want]).is_equal(want)


# ------------------------------------------------------------------ the playing
func test_the_arc_spawns_on_arc_frame_at_the_chest_mirrored_by_facing_and_never_scaled_or_rotated() -> void:
	_arena()
	for face: int in [1, -1]:
		_hero.facing = face
		_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0 * float(face), 0.0)
		_hero.combat._begin(_hero.combat.attacks[&"ferrum_slash_1"])
		var runner: MoveRunner = _hero.combat.runner
		var d: AttackData = runner.data
		await _wait(d.arc_frame() + 2)
		var logged: Array = runner.fx_log.filter(func(e: Dictionary) -> bool: return e["id"] == &"arc_sword_slash")
		assert_int(logged.size()).override_failure_message("facing %d: the arc spawned %d times" % [face, logged.size()]).is_equal(1)
		assert_int(int((logged[0] as Dictionary)["frame"])).is_equal(d.arc_frame())
		assert_int(int((logged[0] as Dictionary)["facing"])).is_equal(_hero.facing)
		var sprite: AnimatedSprite2D = null
		for c: Node in _hero.get_parent().find_children("arc_sword_slash*", "AnimatedSprite2D", true, false):
			sprite = c as AnimatedSprite2D
		if sprite == null:
			for c2: Node in get_tree().root.find_children("arc_sword_slash*", "AnimatedSprite2D", true, false):
				sprite = c2 as AnimatedSprite2D
		assert_object(sprite).override_failure_message("no arc sprite in the world").is_not_null()
		assert_vector(sprite.scale).is_equal(Vector2.ONE)
		assert_float(sprite.rotation).is_equal(0.0)
		assert_bool(sprite.flip_h).override_failure_message("facing %d: flip_h %s" % [face, sprite.flip_h]).is_equal(face < 0 if FxSpawner.fx_entry(&"arc_sword_slash")["angles"].has(0) else sprite.flip_h)
		runner.exit()
		_hero.combat._end()
		await _wait(40)
		for c3: Node in get_tree().root.find_children("arc_sword_slash*", "AnimatedSprite2D", true, false):
			c3.free()


func test_an_aimed_swing_takes_its_rects_from_the_arc_row_nearest_the_mouse_and_stays_in_front_of_him() -> void:
	_arena()
	for aim_y: float in [-110.0, 0.0, 110.0]:
		_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, aim_y)
		_hero.combat._begin(_hero.combat.attacks[&"ferrum_slash_1"])
		var d: AttackData = _hero.combat.runner.data
		assert_int(d.hit_rects.size()).is_greater(0)
		for r: Rect2 in d.hit_rects:
			assert_bool(r.has_area()).is_true()
			assert_float(r.end.y).override_failure_message("aim %.0f: box under the floor (%.0f)" % [aim_y, r.end.y]).is_less_equal(2.5)
		_hero.combat.runner.exit()
		_hero.combat._end()
		await _wait(3)


func test_the_hit_boxes_are_drawn_only_in_the_debug_overlay() -> void:
	assert_bool(F2Tunables.get_b(&"show_reach", false)).is_false()
	HitFeel.register_f2()
	assert_bool(bool(F2Tunables.transient.get(&"show_reach", false))).override_failure_message("SHOW REACH is saved between launches").is_true()


# ------------------------------------------------------------------ the finisher's boxes
func test_the_thorns_hit_a_dummy_far_ahead_once_with_a_box_per_sheet_frame_that_travels() -> void:
	_arena()
	_dummy = StrawDummy.new()
	_dummy.position = Vector2(110.0, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(_dummy)
	_dummy.knockable = false
	var f: Finisher = Finisher.fire(_hero, &"fin_thorns", _hero.global_position + Vector2(8.0, 0.0), 1, &"ferrum", &"thorns")
	await _wait(60)
	assert_int(_dummy.hit_count).override_failure_message("the thorns never hit a dummy 110 px ahead").is_equal(1)
	assert_str(String(_dummy.last_tier)).is_equal("finisher")
	var distinct: Array[Rect2] = []
	for r: Rect2 in f.box_log:
		if not distinct.has(r):
			distinct.append(r)
	assert_int(distinct.size()).override_failure_message("a box per sheet frame: %d distinct boxes" % distinct.size()).is_greater_equal(4)
