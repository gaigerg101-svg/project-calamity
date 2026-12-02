extends GdUnitTestSuite
## Day 02 step C: speed juice. Run afterimages (both rig layers, dark violet, dithered, solid pixels), footfall and turn dust, the
## dash's 4 afterimages and speed lines, and the F2 rows that tune all of it. Visual only: none of it may change the hero's movement
## (the feel fingerprint test covers that; here a run with the effects on and one with them off are compared too).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const VIOLET: String = "2e2273"  ## palette arcanum_1

var _hero: Hero
var _menu: PlaytestMenu


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.set_value(&"r3_dash_v2_lines", 0.0)  # (and its extra lines and longer lines are off here: these tests are about the MOVE tab numbers)
	F2Tunables.set_value(&"r3_dash_v2_len", 1.0)
	EyeTrail.register_f2()
	F2Tunables.set_value(EyeTrail.ROW, false)  # Run 16 D: the eye trail replaces the run after-images while it is on; these pin them with it OFF


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_menu):
		_menu.set_open(false)
		_menu.queue_free()
	_menu = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	GameSettings.reset_store()
	F2Tunables.end_test()


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y))
	return _hero


func _rt() -> RunTrail:
	return _hero.get_node("RunTrail") as RunTrail


func _fx_nodes(prefix: String) -> int:
	var n: int = 0
	for c: Node in _hero.get_parent().get_node("Effects").get_children():
		if c.name.begins_with(prefix) and not c.is_queued_for_deletion():
			n += 1
	return n


## Runs right for `ticks` physics frames with the input held; returns {peak, speed_at_spawn: Array[float], xs: Array[float]}.
func _run(ticks: int) -> Dictionary:
	var rt: RunTrail = _rt()
	var peak: int = 0
	var speeds: Array[float] = []
	var xs: Array[float] = []
	Input.action_press(&"move_right")
	var seen: int = 0
	for i: int in ticks:
		await get_tree().physics_frame
		peak = maxi(peak, rt.images.size())
		if rt.spawned_total > seen:
			seen = rt.spawned_total
			speeds.append(absf(_hero.velocity.x))
		xs.append(_hero.global_position.x)
	return {"peak": peak, "speeds": speeds, "xs": xs}


# ------------------------------------------------------------------ run afterimages
func test_a_top_speed_run_leaves_at_most_three_dark_violet_afterimages_of_both_layers() -> void:
	_arena()
	await get_tree().physics_frame
	assert_object(_hero.get_node_or_null("RunTrail")).is_not_null()
	var r: Dictionary = await _run(90)
	var rt: RunTrail = _rt()
	assert_int(rt.spawned_total).is_greater(5)
	assert_int(int(r["peak"])).is_between(1, 3)
	assert_float(absf(_hero.velocity.x)).is_greater_equal(228.0)
	# every afterimage was started at >= 95% of the preset run speed
	var floor_v: float = _hero.tuning.run_speed_px_s * 0.95
	for v: float in (r["speeds"] as Array[float]):
		assert_float(v).override_failure_message("an afterimage at %.1f px/s" % v).is_greater_equal(floor_v - 0.01)
	# a live image: legs layer first, then the upper body, in the Effects layer, solid violet pixels, whole pixels, nothing scaled
	assert_int(rt.images.size()).is_greater(0)
	var layer: Node = _hero.get_parent().get_node("Effects")
	for copy: Array in rt.images:
		assert_int(copy.size()).is_equal(2)  # the legs and the upper body
		for s: Sprite2D in copy:
			assert_object(s.get_parent()).is_same(layer)
			assert_vector(s.scale).is_equal(Vector2.ONE)
			assert_float(s.rotation).is_equal(0.0)
			assert_vector(s.global_position).is_equal(s.global_position.round())
			assert_int(s.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
			assert_int(s.z_index).is_equal(-1)
			var mat: ShaderMaterial = s.material as ShaderMaterial
			assert_str((mat.get_shader_parameter(&"ink") as Color).to_html(false)).is_equal(VIOLET)
			assert_bool(s.flip_h == (_hero.facing < 0)).is_true()


func test_the_afterimage_is_a_dither_of_solid_pixels_never_translucent() -> void:
	var code: String = (load("res://game/world/speed_trail.gdshader") as Shader).code
	assert_bool(code.contains("COLOR = vec4(ink.rgb, 1.0)")).is_true()
	assert_bool(code.contains("discard")).is_true()
	assert_bool(code.contains("& 1")).is_true()  # the 2x2 checker
	var pal: Array[String] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	for e: Dictionary in ((parsed as Dictionary)["master"] as Array):
		pal.append(String(e["hex"]).trim_prefix("#").to_lower())
	assert_bool(pal.has(VIOLET)).is_true()
	assert_str(RunTrail.INK.to_html(false)).is_equal(VIOLET)


func test_a_slow_run_leaves_nothing_and_the_effect_can_be_switched_off() -> void:
	_arena()
	await get_tree().physics_frame
	GameSettings.set_value(&"fx_run_speed_pct", 100)
	GameSettings.set_value(&"fx_run_images", 0)
	var r: Dictionary = await _run(80)
	assert_int(_rt().spawned_total).override_failure_message("images were left with fx_run_images = 0").is_equal(0)
	assert_int(int(r["peak"])).is_equal(0)
	GameSettings.set_value(&"fx_run_images", 2)
	GameSettings.set_value(&"fx_run_speed_pct", 100)
	await _run(30)
	assert_int(int(_rt().images.size())).is_less_equal(2)
	GameSettings.set_value(&"fx_run_images", 6)
	GameSettings.set_value(&"fx_run_gap_f", 1)
	GameSettings.set_value(&"fx_run_life_f", 12)
	GameSettings.set_value(&"fx_run_speed_pct", 50)
	var r2: Dictionary = await _run(60)
	assert_int(int(r2["peak"])).is_between(5, 6)


func test_the_afterimages_live_their_life_and_are_gone_after_the_run() -> void:
	_arena()
	await get_tree().physics_frame
	await _run(70)
	Input.action_release(&"move_right")
	for i: int in 6:  # life 5 ticks (the hero is still sliding fast for a few frames, then stops spawning)
		await get_tree().physics_frame
	for i: int in 40:
		await get_tree().physics_frame
	assert_int(_rt().images.size()).is_equal(0)
	assert_int(_fx_nodes("RunImage")).is_equal(0)


func test_the_effects_never_change_where_the_hero_goes() -> void:
	_arena()
	await get_tree().physics_frame
	var with_fx: Dictionary = await _run(70)
	MoveKit.drop(_hero)
	Input.action_release(&"move_right")
	_arena()
	GameSettings.set_value(&"fx_run_images", 0)
	GameSettings.set_value(&"fx_dust_run_every", 0)
	GameSettings.set_value(&"fx_dust_turn", false)
	await get_tree().physics_frame
	var without: Dictionary = await _run(70)
	assert_array(with_fx["xs"] as Array[float]).is_equal(without["xs"] as Array[float])


# ------------------------------------------------------------------ dust
func test_footfall_dust_is_the_near_foot_only_by_default_and_every_step_when_asked() -> void:
	_arena()
	await get_tree().physics_frame
	await _run(40)  # up to speed
	var rt: RunTrail = _rt()
	var before: int = rt.puffs_total
	await _run(64)  # four run cycles of 16 ticks (8 drawings, 2 ticks each)
	var n: int = rt.puffs_total - before
	assert_int(n).override_failure_message("puffs in 64 ticks: %d" % n).is_between(3, 5)
	assert_str(String(rt.last_puff)).is_equal("dust_jump")
	# every step: twice as many
	GameSettings.set_value(&"fx_dust_run_every", 1)
	before = rt.puffs_total
	await _run(64)
	var n1: int = rt.puffs_total - before
	assert_int(n1).override_failure_message("every step: %d" % n1).is_between(7, 9)
	# off
	GameSettings.set_value(&"fx_dust_run_every", 0)
	before = rt.puffs_total
	await _run(48)
	assert_int(rt.puffs_total - before).is_equal(0)


func test_a_turnaround_at_speed_puffs_dust_and_the_row_can_switch_it_off() -> void:
	_arena()
	await get_tree().physics_frame
	GameSettings.set_value(&"fx_dust_run_every", 0)  # only the turn dust counts
	await _run(60)
	var rt: RunTrail = _rt()
	var before: int = rt.puffs_total
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	for i: int in 6:
		await get_tree().physics_frame
	assert_int(rt.puffs_total - before).override_failure_message("no turn dust at a reversal at speed").is_greater_equal(1)
	assert_str(String(rt.last_puff)).is_equal("dust_land")
	Input.action_release(&"move_left")
	GameSettings.set_value(&"fx_dust_turn", false)
	await _run(60)
	before = rt.puffs_total
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	for i: int in 6:
		await get_tree().physics_frame
	assert_int(rt.puffs_total - before).is_equal(0)


# ------------------------------------------------------------------ dash
func _dash(length: int) -> Dictionary:
	var peak: int = 0
	var lines_peak: int = 0
	var after_lines: int = -1
	Bridge.play(MoveKit.tape(length, {"dash": [[10, 12]], "move_right": [[10, length]]}))
	while Bridge.playing:
		await get_tree().physics_frame
		peak = maxi(peak, _hero.trail.images.size())
		if _hero.trail.streak != null:
			lines_peak = maxi(lines_peak, _hero.trail.streak.lines.size())
	return {"peak": peak, "lines_peak": lines_peak}


# ------------------------------------------------------------------ the F2 rows
func test_every_number_has_a_row_in_the_move_tab_that_steps_resets_and_says_off_at_zero() -> void:
	_arena()
	_menu = PlaytestMenu.new()
	_hero.get_parent().add_child(_menu)
	await get_tree().physics_frame
	for id: StringName in PlaytestMenu.FX_ROWS:
		assert_int(_menu.tab_of(id)).override_failure_message("%s is not on the MOVE tab" % id).is_equal(0)
		assert_bool(GameSettings.DEFAULTS.has(id)).is_true()
	for id: StringName in [&"fx_run_images", &"fx_dash_images", &"fx_dust_run_every"]:
		_menu.set_value(id, 0)
		assert_str(_menu.value_text({"id": id, "kind": &"number"})).is_equal("OFF")
	_menu.set_value(&"fx_run_life_f", 7)
	assert_str(_menu.value_text({"id": &"fx_run_life_f", "kind": &"number"})).is_equal("7 f")
	assert_str(_menu.value_text({"id": &"fx_dash_streak_len", "kind": &"number"})).is_equal("10 px")
	assert_str(_menu.value_text({"id": &"fx_run_speed_pct", "kind": &"number"})).is_equal("95%")
	assert_bool(_menu.is_default(&"fx_run_life_f")).is_false()
	_menu.set_tab(0)
	_menu.reset_tab()
	for id: StringName in PlaytestMenu.FX_ROWS:
		assert_bool(_menu.is_default(id)).override_failure_message("%s still changed after reset tab" % id).is_true()
	# the tab still fits the screen in two columns
	_menu.set_tab(0)
	assert_int(_menu.per_column()).is_less_equal(PlaytestMenu.VIEW_ROWS)
	assert_str(String(_menu.rows()[_menu.rows().size() - 1]["id"])).is_equal("reset_tab")
