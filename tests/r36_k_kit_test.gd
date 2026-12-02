extends GdUnitTestSuite
## Run 36 lane K items 1 + 2 (rules K1-K3; GG 19 Nov: "the wing animation needs to be redone, full big swoops, and the trail behind it looks really ugly" and
## "your dash can also recharge in the air, like Terraria / Calamity").
##   F2 AIR > R36 WINGS: 10 flap drawings, a 130 degree stroke, a far wing, a wide glide, the body pulled up on the downstroke, NO wake and NO shed feathers; flight numbers unchanged.
##   F2 FEEL > R36 AIR DASH RECHARGE: the dash's breath runs in the air and the one-air-dash-per-jump limit is gone. OFF = Run 35 exactly.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const JSON_PATH: String = "res://data/anim/hero_pl/gear/seraph_wings_pale_r36.json"

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Kit.reset_for_test()
	Kit.register_f2()
	R34Feel.register_f2()  # registers AIR > R36 WINGS and FEEL > R36 AIR DASH RECHARGE (and the Run 35 rows)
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
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	Loadout.persist = false
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _json() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH)) as Dictionary


func _doll() -> PaperDoll:
	for d: Node in _hero.find_children("*", "", true, false):
		if d is PaperDoll:
			return d as PaperDoll
	return null


func _wing_layer() -> Dictionary:
	var d: PaperDoll = _doll()
	if d == null:
		return {}
	for L: Dictionary in d.debug().get("layers", []) as Array:
		if String(L.get("id", "")) == "seraph_wings":
			return L
	return {}


## Wings worn, Jump held from the floor for `ticks`. Rows per tick: {fly, glide, cell, pose, vy, variant, floor}.
func _hold(ticks: int) -> Array[Dictionary]:
	Loadout.test_mode = true
	Inventory.buy(&"seraph_wings")
	assert_bool(Inventory.equip(&"seraph_wings")).is_true()
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(6)
	var rows: Array[Dictionary] = []
	Input.action_press(&"jump")
	for i: int in ticks:
		await _wait(1)
		var L: Dictionary = _wing_layer()
		rows.append({"fly": _hero.is_flying(), "glide": _hero.is_gliding(), "cell": int(L.get("cell", -1)), "pose": String(L.get("pose", "")),
			"vy": _hero.velocity.y, "variant": String(L.get("variant", "")), "feathers": int(L.get("feathers", 0))})
	Input.action_release(&"jump")
	return rows


# ------------------------------------------------------------------ wings
func test_the_new_sheet_is_big_and_complete() -> void:
	var d: Dictionary = _json()
	var anims: Dictionary = d["anims"] as Dictionary
	var flap: Dictionary = anims["flap"] as Dictionary
	assert_int((flap["frames"] as Array).size()).override_failure_message("rule K1: at least 8 flap drawings (was 5)").is_greater_equal(8)
	var total: int = 0
	for h: Variant in flap["holds"] as Array:
		total += int(h)
	assert_int(total).override_failure_message("holds sum to the 16-tick beat").is_equal(R36Kit.beat_ticks())
	assert_float(float(d["tip_travel_px"])).override_failure_message("rule K1: the wing tip travels at least 30 px between its extremes").is_greater(60.0)
	assert_int((anims["glide"] as Dictionary)["frames"].size()).override_failure_message("a pair of glide drawings that breathe").is_equal(2)
	assert_int((d["bob"] as Array).size()).is_equal((flap["frames"] as Array).size())
	var pulled: int = 0
	for b: Variant in d["bob"] as Array:
		pulled = mini(pulled, int(b))
	assert_int(pulled).override_failure_message("rule K1: the body is pulled up 2 px on the downstroke").is_equal(-2)
	var so: Array = d["socket_offset"] as Array
	assert_int(int(so[1])).override_failure_message("the joint sits at the shoulder blades, below the socket").is_greater_equal(6)
	assert_int(int(so[0])).override_failure_message("and behind the spine").is_less(0)
	var tex: Texture2D = load(String(d["png"])) as Texture2D
	assert_object(tex).is_not_null()
	var cell: Array = d["cell"] as Array
	assert_int(tex.get_width()).is_equal(int(cell[0]) * (d["poses"] as Array).size())
	for key: String in ["rise", "spread", "land", "dash", "fold", "glide"]:
		assert_bool((d["cells"] as Dictionary).has(key)).override_failure_message("cells." + key).is_true()


func test_the_beat_walks_every_drawing_in_order_by_its_holds() -> void:
	var holds: Array = (_json()["anims"] as Dictionary)["flap"]["holds"] as Array
	var seen: Array[int] = []
	for t: int in R36Kit.beat_ticks():
		var i: int = R36Kit.beat_index_holds(t, R36Kit.beat_ticks(), holds)
		if seen.is_empty() or seen[seen.size() - 1] != i:
			seen.append(i)
	assert_int(seen.size()).is_equal(holds.size())
	for k: int in seen.size():
		assert_int(seen[k]).is_equal(k)
	assert_int(R36Kit.bob_px([0, -1, -2, -2, 0], 2, true, "flap")).is_equal(-2)
	assert_int(R36Kit.bob_px([0, -1, -2, -2, 0], 2, false, "flap")).override_failure_message("no pull when he is not flying").is_equal(0)
	assert_int(R36Kit.bob_px([0, -1, -2, -2, 0], 2, true, "glide")).is_equal(0)


func test_on_the_flight_uses_the_new_wing_with_no_wake_and_no_feathers() -> void:
	var wake0: int = WingFlightFx.spawned_total
	var rows: Array[Dictionary] = await _hold(120)
	var cells: Dictionary = {}
	var flew: int = 0
	var glided: bool = false
	for r: Dictionary in rows:
		assert_str(String(r["variant"])).is_equal("r36")
		if bool(r["fly"]):
			flew += 1
			if String(r["pose"]) == "flap":
				cells[int(r["cell"])] = true
		if bool(r["glide"]):
			if String(r["pose"]) == "glide":  # a beat that began before the flight ended finishes first
				glided = true
		assert_int(int(r["feathers"])).override_failure_message("rule K1: no shed feathers").is_equal(0)
	assert_int(cells.size()).override_failure_message("a climb shows all 10 flap drawings, saw %d" % cells.size()).is_equal(10)
	assert_int(WingFlightFx.spawned_total).override_failure_message("rule K1: the ribbon wake behind the wing is gone").is_equal(wake0)
	assert_int(flew).override_failure_message("flight is GG's 1 s (about 60 ticks), flew %d" % flew).is_between(52, 70)
	assert_bool(glided).is_true()


func test_off_is_runs_35_wing_with_its_wake() -> void:
	F2Tunables.set_value(R36Kit.WINGS_ROW, false)
	var wake0: int = WingFlightFx.spawned_total
	var rows: Array[Dictionary] = await _hold(80)
	for r: Dictionary in rows:
		assert_str(String(r["variant"])).is_equal("r35")
	assert_int(WingFlightFx.spawned_total).override_failure_message("OFF: Run 35's wake is back").is_greater(wake0)


# ------------------------------------------------------------------ the air dash
func _tap() -> void:
	Input.action_press(&"dash")
	await _wait(1)
	Input.action_release(&"dash")


## BEGIN's story hero who has earned the dash (and the second charge when `second`), high in the air (he cannot land during the test).
func _airborne(second: bool) -> void:
	Kit.force_active = 1
	Kit.unlock(&"dash")
	if second:
		Kit.unlock(&"dash2")
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 2600.0), "crisp")
	await _wait(8)
	assert_bool(_hero.is_on_floor()).is_false()


func test_on_a_second_dash_after_the_breath_works_without_landing() -> void:
	await _airborne(false)
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).override_failure_message("the first air dash").is_equal("dash")
	assert_int(_hero.dash_charges).is_equal(0)
	await _wait(30)  # the dash is over, the breath (1.0 s) is not
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).override_failure_message("inside the breath a second dash is refused").is_not_equal("dash")
	await _wait(50)  # past 1.0 s since the first dash, still in the air
	assert_bool(_hero.is_on_floor()).is_false()
	assert_int(_hero.dash_charges).override_failure_message("rule K3: the charge came back in the AIR").is_equal(1)
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).override_failure_message("rule K3: the second air dash after the breath, no landing").is_equal("dash")
	assert_bool(_hero.is_on_floor()).is_false()


func test_on_two_charges_two_air_dashes_in_a_row_the_per_jump_limit_is_gone() -> void:
	await _airborne(true)
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).is_equal("dash")
	await _wait(24)  # past the dash and its short cooldown, still airborne
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).override_failure_message("a second charge is a second air dash (was: one per jump)").is_equal("dash")
	assert_int(_hero.dash_charges).is_equal(0)


func test_off_is_run_35_the_breath_waits_for_the_ground_and_one_air_dash_per_jump() -> void:
	F2Tunables.set_value(R36Kit.AIR_DASH_ROW, false)
	await _airborne(true)
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).is_equal("dash")
	await _wait(24)
	await _tap()
	await _wait(2)
	assert_str(String(_hero.state)).override_failure_message("OFF: one air dash per jump even with a charge left").is_not_equal("dash")
	assert_int(_hero.dash_charges).is_equal(1)
	await _wait(120)  # 2 s in the air
	assert_bool(_hero.is_on_floor()).is_false()
	assert_int(_hero.dash_charges).override_failure_message("OFF: the breath waits in the air").is_equal(1)


func test_the_rows_are_registered_and_default_on_and_a_suite_without_them_runs_run_35() -> void:
	assert_bool(F2Tunables.has(R36Kit.WINGS_ROW)).is_true()
	assert_bool(F2Tunables.has(R36Kit.AIR_DASH_ROW)).is_true()
	assert_bool(R36Kit.wings_on()).is_true()
	assert_bool(R36Kit.air_dash_free()).is_true()
	F2Tunables.clear_for_test()
	assert_bool(R36Kit.wings_on()).override_failure_message("an unregistered row is OFF").is_false()
	assert_bool(R36Kit.air_dash_free()).is_false()
