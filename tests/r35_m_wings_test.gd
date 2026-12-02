extends GdUnitTestSuite
## Run 35 M item 2 (F2 AIR > R35 WINGS; rule M3; GG 19 Nov: "wings should feel like Terraria wings and have some effect while you hold Jump"): the flight
## itself is Run 09's and unchanged (1 s of rise eased in, a free glide at 1/3 of the fall, refilled on landing: pinned here); the held effect is new: the wing
## lights while it lifts him and fades as the flight time drains, dims in the glide, and leaves a wake of the wing tip on each downbeat and the body bobs 1 px with it. OFF = Run 34's wings.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	R34Feel.register_f2()  # registers AIR > R35 WINGS and FEEL > R35 DASH
	F2Tunables.set_value(R36Kit.WINGS_ROW, false)  # Run 36 K: this suite pins Run 35's wing (the wake, the 11-tick beat, the tint); tests/r36_k_kit_test.gd pins the redrawn one
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Wings worn, in the air high above the floor; Jump held from the first tick. Returns one row per tick: {fly, glide, r, left}.
func _hold(ticks: int, wings: bool = true) -> Array[Dictionary]:
	Loadout.test_mode = true
	if wings:
		Inventory.buy(&"seraph_wings")
		assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await _wait(6)
	var rows: Array[Dictionary] = []
	Input.action_press(&"jump")
	for i: int in ticks:
		await _wait(1)
		rows.append({"fly": _hero.is_flying(), "glide": _hero.is_gliding(), "r": WingFlightFx.tint(_hero).r, "left": _hero.flight_left, "vy": _hero.velocity.y, "floor": _hero.is_on_floor()})
	Input.action_release(&"jump")
	return rows


func test_the_wing_lights_while_it_lifts_fades_as_it_drains_and_dims_in_the_glide() -> void:
	var rows: Array[Dictionary] = await _hold(150)
	var first: int = -1
	var last: int = -1
	for i: int in rows.size():
		if bool(rows[i]["fly"]):
			if first < 0:
				first = i
			last = i
	assert_int(first).override_failure_message("never flew").is_greater_equal(0)
	var top: float = float(rows[first]["r"])
	assert_float(top).override_failure_message("the wing at take-off should be lit (%.2f)" % top).is_greater(1.0 + WingFlightFx.glow_gain() * 0.8)
	var prev: float = top
	for i: int in range(first, last + 1):
		var r: float = float(rows[i]["r"])
		assert_float(r).override_failure_message("the glow must only fade while the flight drains (tick %d: %.3f after %.3f)" % [i, r, prev]).is_less_equal(prev + 0.001)
		prev = r
	assert_float(float(rows[last]["r"])).override_failure_message("drained = nearly today's colour").is_less(1.2)
	var glided: bool = false
	for i: int in range(last + 1, rows.size()):
		if bool(rows[i]["glide"]):
			glided = true
			assert_float(float(rows[i]["r"])).is_equal_approx(WingFlightFx.dim_glide(), 0.001)
			assert_float(float(rows[i]["vy"])).override_failure_message("a glide falls at 60 px/s, a third of a fall").is_less_equal(61.0)
			break
	assert_bool(glided).is_true()


func test_each_downbeat_leaves_a_solid_curved_wake_and_the_node_frees_itself() -> void:
	var shed0: int = WingFlightFx.spawned_total
	var rows: Array[Dictionary] = await _hold(80)
	var fly: int = 0
	for r: Dictionary in rows:
		fly += 1 if bool(r["fly"]) else 0
	var wakes: int = WingFlightFx.spawned_total - shed0
	var beat: int = WingFlightFx.beat_ticks(_hero.tuning.wing_beat_f)
	print("R35 WINGS: %d flight ticks, beat %d ticks, %d wakes" % [fly, beat, wakes])
	assert_int(beat).is_equal(11)
	assert_int(wakes).override_failure_message("%d wakes in %d flight ticks (a beat is %d)" % [wakes, fly, beat]).is_between(fly / beat - 2, fly / beat + 1)
	assert_int(WingFlightFx.alive).is_greater_equal(1)
	# every wake is one ribbon glued to the tip: its points are the tip's world position tick by tick, so neighbours are close (no jump into space),
	# and some ribbon is longer than a dot
	var node: WingFlightFx = _hero.get_meta(&"r35_wing_trail") as WingFlightFx
	var longest: float = 0.0
	for w: Dictionary in node.wakes:
		var pts: Array = w["pts"] as Array
		for i: int in pts.size():
			if i > 0:
				var gap: float = (pts[i] as Vector2).distance_to(pts[i - 1] as Vector2)
				assert_float(gap).override_failure_message("the ribbon jumps %.0f px between two ticks (it floats off the tip)" % gap).is_less_equal(30.0)
				longest = maxf(longest, (pts[i] as Vector2).distance_to(pts[0] as Vector2))
	assert_float(longest).override_failure_message("every ribbon is a dot").is_greater(4.0)
	_hero.global_position = Vector2(0, MoveKit.FLOOR_Y - 2.0)  # land: no more wakes, the node goes
	await _wait(120)
	assert_int(WingFlightFx.alive).override_failure_message("the wake node stayed after he landed").is_equal(0)


func test_the_body_bobs_one_pixel_with_the_downstroke_and_only_then() -> void:
	await _hold(40)
	assert_int(WingFlightFx.bob_px(_hero, 1, "flap")).is_equal(-1)
	assert_int(WingFlightFx.bob_px(_hero, 2, "flap")).is_equal(-1)
	assert_int(WingFlightFx.bob_px(_hero, 0, "flap")).is_equal(0)
	assert_int(WingFlightFx.bob_px(_hero, 3, "flap")).is_equal(0)
	assert_int(WingFlightFx.bob_px(_hero, 1, "glide")).is_equal(0)
	F2Tunables.set_value(WingFlightFx.ROW, false)
	assert_int(WingFlightFx.bob_px(_hero, 1, "flap")).override_failure_message("OFF: no bob").is_equal(0)


func test_the_shed_feathers_and_the_glide_streaks_give_way_to_the_wake() -> void:
	var feathers0: int = WingFeather.shed_total
	await _hold(120)
	assert_int(WingFeather.shed_total - feathers0).override_failure_message("R35 WINGS ON: the cream feather dashes are not shed").is_equal(0)
	var aura: Variant = _hero.find_child("AccessoryFx", true, false)
	if aura != null and aura.get(&"aura") != null:
		assert_bool((aura.get(&"aura") as AnimatedSprite2D).visible).override_failure_message("the glide wind streaks show over a winged glide").is_false()


func test_no_wakes_without_wings() -> void:
	var shed0: int = WingFlightFx.spawned_total
	await _hold(40, false)
	assert_int(WingFlightFx.spawned_total).override_failure_message("a hero without wings left a wake").is_equal(shed0)


func test_off_is_run_34() -> void:
	F2Tunables.set_value(WingFlightFx.ROW, false)
	var feathers0: int = WingFeather.shed_total
	var shed0: int = WingFlightFx.spawned_total
	var rows: Array[Dictionary] = await _hold(70)
	var fly: int = 0
	for r: Dictionary in rows:
		fly += 1 if bool(r["fly"]) else 0
		assert_float(float(r["r"])).override_failure_message("OFF: the wing is never tinted").is_equal(1.0)
	assert_int(fly).is_greater(30)
	assert_int(WingFlightFx.spawned_total).override_failure_message("OFF: no wakes").is_equal(shed0)
	assert_int(WingFlightFx.beat_ticks(8)).override_failure_message("OFF: the tuning's beat").is_equal(8)
	assert_int(WingFeather.shed_total).override_failure_message("OFF: Run 34 sheds its feathers again").is_greater(feathers0)


func test_the_flight_itself_is_unchanged() -> void:
	var rows: Array[Dictionary] = await _hold(220)
	var fly: int = 0
	var landed: int = -1
	for i: int in rows.size():
		fly += 1 if bool(rows[i]["fly"]) else 0
		if landed < 0 and i > 100 and bool(rows[i]["floor"]):
			landed = i
	var want: int = roundi(_hero.tuning.wing_flight_s * 60.0)
	assert_int(fly).override_failure_message("flight %d ticks, want %d" % [fly, want]).is_between(want - 3, want + 3)
	assert_float(_hero.tuning.wing_flight_s).is_equal(1.0)  # GG's locked 1 s accelerating rise
	assert_float(F2Tunables.get_f(&"glide_fall_px_s", 60.0)).is_equal(60.0)
	Input.action_release(&"jump")
	await _wait(60)
	assert_float(_hero.flight_left).override_failure_message("refilled on landing").is_equal_approx(_hero.wing_flight_time(), 0.001)


func test_the_numbers_come_from_config() -> void:
	assert_float(WingFlightFx.glow_gain()).is_equal(0.8)
	assert_float(WingFlightFx.dim_glide()).is_equal(0.7)
	assert_int(WingFlightFx.wake_life()).is_equal(7)
	assert_int(WingFlightFx.beat_ticks(8)).is_equal(11)
