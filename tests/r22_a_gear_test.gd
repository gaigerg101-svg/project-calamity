extends GdUnitTestSuite
## Run 22 lane A (item 5, GG_WANTS B3/F3: "wings and boots more attached and alive"; the Run 21 critic: "the boots are dyed the same gold-orange, gold means parry only"):
##   F2 BODY > R22 GEAR OFF GOLD     Ember Greaves dyed soul-ink blue (a weapon-free ramp) with a pale sole, no gold pixel in the boots or the wings
##   F2 FX > R22 GREAVES HEEL SPARK  the sole cue at top speed: a small pale spark at the planted heel (no fire, no loop, no sound)
##   F2 BODY > R22 WING BEAT ALIVE   the flight beat: quick down-stroke, slow recovery
## OFF = Run 21 for each. The Seraph Wings layer (seraph_wings_pale) is dusk violet since Run 13: the amber wings in Run 21's strip came from the offline composer's old sheet.

const WEAPON_RAMPS: Array[String] = ["ferrum", "arcanum", "sagitta", "umbra"]

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wear(id: StringName) -> void:
	Loadout.test_mode = true
	Inventory.buy(id)
	assert_bool(Inventory.equip(id)).is_true()


## Gold means parry only: hue 30-60 degrees, saturated and bright.
static func _is_gold(c: Color) -> bool:
	var h: float = c.h * 360.0
	return h >= 30.0 and h <= 60.0 and c.s >= 0.4 and c.v >= 0.7


func _gold_in(sheet: String) -> int:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(sheet))
	assert_object(img).override_failure_message("cannot read " + sheet).is_not_null()
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a >= 0.5 and _is_gold(c):
				n += 1
	return n


func test_the_boots_dye_is_weapon_free_and_gold_free() -> void:
	_wear(&"ember_greaves")
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	var dyes: Dictionary = v.paper_doll.debug()["dyes"] as Dictionary
	assert_str(String(dyes["boots"])).is_equal("soul_ink")
	assert_bool(WEAPON_RAMPS.has(String(dyes["boots"]).split("@")[0])).is_false()
	var gold: int = 0
	for c: Color in PaperDoll.ramp(String(dyes["boots"])):
		if _is_gold(c):
			gold += 1
	gold += _is_gold(PaperDoll.ramp_top(String(dyes["boots"]))) as int  # the sole glow
	print("R22A boots dye %s: gold colours in the ramp and the sole: %d (Run 21 umbra: %d)" % [dyes["boots"], gold, _count_gold_ramp("umbra")])
	assert_int(gold).is_equal(0)
	# OFF: Run 21's umbra (amber-orange, sole #ffc890 = gold) is retired by the gold rule (RETIRE_LIST R23-A2): the OFF side is ember copper, 0 gold too
	F2Tunables.set_value(PaperDoll.OFF_GOLD_ROW, false)
	v.set_gear(Inventory.looks())
	assert_str(String((v.paper_doll.debug()["dyes"] as Dictionary)["boots"])).is_equal("ember_copper")
	print("R23A boots OFF dye ember_copper: gold %d (umbra was %d)" % [_count_gold_ramp("ember_copper"), _count_gold_ramp("umbra")])
	assert_int(_count_gold_ramp("ember_copper")).is_equal(0)


func _count_gold_ramp(name: String) -> int:
	var n: int = 0
	for c: Color in PaperDoll.ramp(name):
		if _is_gold(c):
			n += 1
	return n + (_is_gold(PaperDoll.ramp_top(name)) as int)


func test_no_gold_pixel_in_the_wings_or_the_new_cue_sheets() -> void:
	var wings: String = "res://assets/approved/hero_pl/gear/seraph_wings_pale.png"
	var look: Dictionary = (Inventory.item(&"seraph_wings").get("look", {}) as Dictionary).get("layer", {}) as Dictionary
	assert_str(String(look["sprite"])).is_equal("seraph_wings_pale")  # the layer the game draws
	var total: int = _gold_in(wings) + _gold_in("res://assets/approved/fx/loco_r22a_heel_spark/loco_r22a_heel_spark.png")
	for w: String in ["ferrum", "arcanum", "sagitta"]:
		total += _gold_in("res://assets/approved/fx/hit_r22a_tierup_%s/hit_r22a_tierup_%s.png" % [w, w])
		total += _gold_in("res://assets/approved/fx/hit_r22a_tierbig_%s/hit_r22a_tierbig_%s.png" % [w, w])
	print("R22A gold pixels in the wings layer, the heel spark and the six tier-up looks: %d" % total)
	assert_int(total).is_equal(0)


func test_the_wing_beat_has_a_quick_down_stroke_and_a_slow_recovery_and_off_is_even() -> void:
	var on: Array[int] = [0, 0, 0, 0, 0]
	var off: Array[int] = [0, 0, 0, 0, 0]
	for t: int in 40:
		on[WingPose.beat_index(t, 40, 5, true)] += 1
		off[WingPose.beat_index(t, 40, 5, false)] += 1
	print("R22A wing beat, ticks per drawing over 40 (up top, down mid, down low, recover low, recover high): even %s, now %s" % [str(off), str(on)])
	assert_array(off).is_equal([8, 8, 8, 8, 8])
	assert_int(on[1] + on[2]).override_failure_message(str(on)).is_less(on[3] + on[4])
	assert_int(on[1]).is_less(off[1])
	assert_int(on[1] + on[2] + on[3] + on[4] + on[0]).is_equal(40)


func test_the_heel_spark_flashes_at_top_speed_and_off_is_the_dust_alone() -> void:
	for on: bool in [true, false]:
		F2Tunables.set_value(&"r22a_heel_spark", on)
		_wear(&"ember_greaves")
		_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
		await get_tree().physics_frame
		var fx: AccessoryFx = _hero.find_child("AccessoryFx", true, false) as AccessoryFx
		assert_object(fx).is_not_null()
		Input.action_press(&"move_right")
		for _i: int in 170:
			await get_tree().physics_frame
		Input.action_release(&"move_right")
		print("R22A heel sparks with the row %s: %d (dust puffs %d)" % [str(on), fx.heel_sparks, fx.greaves_dust_total])
		assert_int(fx.greaves_dust_total).override_failure_message("no top speed in the test").is_greater(2)
		assert_int(fx.greaves_fire_ticks).is_equal(0)  # no fire
		if on:
			assert_int(fx.heel_sparks).is_greater(2)
		else:
			assert_int(fx.heel_sparks).is_equal(0)
		MoveKit.drop(_hero)
		_hero = null
		Inventory.reset_to_defaults()
		await get_tree().physics_frame


## Found in the live Trials capture: the grapple's latch burst was the Ichor-gold relic_hook_latch sheet (458 gold pixels) on every hook, a gold effect on a non-parry event.
func test_the_grapple_latch_burst_is_steel_and_off_is_the_gold_sheet() -> void:
	assert_str(String(Grapple.latch_fx())).is_equal("dash_hook_latch")
	assert_int(_gold_in("res://assets/approved/fx/dash_hook_latch/dash_hook_latch.png")).is_equal(0)
	assert_bool(FxSpawner.has_fx(Grapple.latch_fx())).is_true()
	F2Tunables.set_value(PaperDoll.OFF_GOLD_ROW, false)
	assert_str(String(Grapple.latch_fx())).is_equal("relic_hook_latch")  # OFF = Run 21
	assert_int(_gold_in("res://assets/approved/fx/relic_hook_latch/relic_hook_latch.png")).is_greater(100)


func test_the_rows_are_registered_on_setup() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for id: StringName in [PaperDoll.OFF_GOLD_ROW, WingPose.BEAT_ROW, &"r22a_heel_spark", TierUpFx.ROW, ArcRide.ROW, HitVariety.R22_ROW]:
		assert_dict(F2Tunables.row(id)).override_failure_message(String(id)).is_not_empty()
		assert_bool(F2Tunables.get_b(id, false)).override_failure_message(String(id) + " should default ON").is_true()
