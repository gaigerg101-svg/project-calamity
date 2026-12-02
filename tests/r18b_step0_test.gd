extends GdUnitTestSuite
## Run 18 lane B, Step 0 (GG's Run 17 notes, the lead's double-jump check after the tag; brief "Step 0" items 2 and 4):
##   a. the eye (and its trail) turns with the body on the upside-down double-jump drawings (Run 17's two lossless 180-degree turns kept
##      the eye sockets of the drawings they replaced: the white ribbon stuck out sideways like a blade);
##   b. the double jump's puff is a pixelfx air burst (streaks + puffs), not a dotted ring with gold specks;
##   c. an air swing he lands in plays out on the floor instead of snapping to idle;
##   d. a ground slash he jumps out of shows its air drawing at once;
##   e. no black-and-white impact frame (Juice's frame, the beats' silhouette frame) unless its F2 row is turned on;
##   f. the first grapple latch has no round implosion.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const DJ_SOCKETS: String = "res://data/anim/hero_pl/sockets/double_jump_sockets.json"
const DJ_STRIP: String = "res://assets/approved/hero_pl/double_jump.png"

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	LocoFx.spawned.clear()


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"attack_a", &"attack_b"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> Hero:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	return _hero


func _dj_drawings() -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DJ_SOCKETS)) as Dictionary
	return ((d["strips"] as Dictionary)["double_jump"] as Dictionary)["drawings"] as Array


# ------------------------------------------------------------------ a. the eye turns with the body
func test_a_the_eye_of_each_turned_double_jump_drawing_is_its_source_eye_turned() -> void:
	var dr: Array = _dj_drawings()
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(DJ_STRIP))
	assert_object(img).is_not_null()
	var boxes: Array[Rect2i] = []
	for i: int in 7:
		boxes.append(img.get_region(Rect2i(i * 64, 0, 64, 64)).get_used_rect())
	for pair: Array in [[4, 1], [5, 2]]:
		var dst: int = pair[0]
		var src: int = pair[1]
		var b: Rect2i = boxes[src]
		var e: Array = (dr[src] as Dictionary)["eye"]
		var want: Vector2i = Vector2i(b.position.x + b.end.x - 1 - int(e[0]), b.position.y + b.end.y - 1 - int(e[1]))
		var got: Array = (dr[dst] as Dictionary)["eye"]
		assert_vector(Vector2i(int(got[0]), int(got[1]))).override_failure_message("drawing %d's eye %s; its source %d turned 180 puts it at %s" % [dst, got, src, want]).is_equal(want)
	for i: int in 7:  # every eye sits on the drawing (an opaque pixel), never in the air beside him
		var e2: Array = (dr[i] as Dictionary)["eye"]
		assert_float(img.get_pixel(i * 64 + int(e2[0]), int(e2[1])).a).override_failure_message("drawing %d: the eye %s is off the body" % [i, e2]).is_equal(1.0)


# ------------------------------------------------------------------ b. the air burst
func test_b_the_double_jump_air_burst_is_pixelfx_with_no_gold_and_no_ring() -> void:
	_arena()
	for id: StringName in [&"loco_dj_streaks", &"loco_dj_puffs"]:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s is not in the catalog" % id).is_true()
		var e: Dictionary = FxSpawner.fx_entry(id)
		assert_bool(String(e["pixelfx_id"]).begins_with("calamity/")).is_true()  # dash-wind streaks + air-push (Run 18)
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(e["sheet"])))
		assert_int(img.detect_alpha()).is_not_equal(Image.ALPHA_BLEND)
		var gold: int = 0
		for y: int in img.get_height():
			for x: int in img.get_width():
				var c: Color = img.get_pixel(x, y)
				if c.a > 0.5 and c.r > 0.7 and c.g > 0.5 and c.b < 0.45 and c.r - c.b > 0.3:
					gold += 1
		assert_int(gold).override_failure_message("%s has %d gold pixels (gold means parry only)" % [id, gold]).is_equal(0)
	_hero.has_double_jump = true
	_hero.refresh_air_dash()
	await _wait(3)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(20)
	Input.action_press(&"jump")  # the air jump
	var et: EyeTrail = EyeTrail.of(_hero)
	var flip_ticks: int = 0
	var longest: float = 0.0
	for i: int in 14:
		await _wait(1)
		if i == 2:
			Input.action_release(&"jump")
		if et != null and et.flipping:
			flip_ticks += 1
			longest = maxf(longest, et.length_px)
	# a. the eye's ribbon in the flip: never a blade sticking out (at most a run's length; it trails the eye's own path)
	assert_int(flip_ticks).override_failure_message("the flip was never seen by the eye trail").is_greater(4)
	assert_float(longest).is_less_equal(EyeTrail.RUN_PX + 0.01)
	assert_int(int(LocoFx.spawned.get(&"loco_dj_streaks", 0))).override_failure_message("spawned %s" % LocoFx.spawned).is_equal(1)
	assert_int(int(LocoFx.spawned.get(&"loco_dj_puff", 0))).is_equal(0)
	var rings: int = 0  # the Bottled Sigh's gold ring is gone (gold means parry)
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		if String(c.name).begins_with(String(BottledSigh.FX_RING)):
			rings += 1
	assert_int(rings).override_failure_message("the Sigh's gold ring still puffs out").is_equal(0)


# ------------------------------------------------------------------ c. the air swing carries through the landing
func test_c_an_air_swing_he_lands_in_plays_out_on_the_floor() -> void:
	_arena()
	var vis: HeroPLVisual = _hero.visual as HeroPLVisual
	assert_object(vis).is_not_null()
	await _wait(5)
	Input.action_press(&"jump")
	await _wait(4)
	Input.action_release(&"jump")
	var pressed: bool = false
	for i: int in 120:  # falling, about 14 px above the floor: swing (a few ticks before he lands)
		await _wait(1)
		if not pressed and _hero.velocity.y > 0.0 and _hero.global_position.y > FLOOR_Y - 14.0:
			Input.action_press(&"attack_a")
			pressed = true
		elif pressed:
			Input.action_release(&"attack_a")
		if pressed and _hero.is_on_floor():
			break
	assert_bool(pressed).override_failure_message("never swung in the air").is_true()
	assert_bool(_hero.is_on_floor()).is_true()
	var shown: Array[String] = []
	for i: int in 4:
		await _wait(1)
		shown.append(String(vis.sprite.animation))
	print("r18b step0 c: after the landing %s (carries %d)" % [shown, vis.carries_total])
	for a: String in shown.slice(0, 3):
		assert_bool(a.begins_with("sword_")).override_failure_message("snapped to %s on landing: %s" % [a, shown]).is_true()


# ------------------------------------------------------------------ d. a jump out of a ground slash
func test_d_a_jump_during_a_ground_slash_shows_the_air_drawing_at_once() -> void:
	_arena()
	var vis: HeroPLVisual = _hero.visual as HeroPLVisual
	await _wait(5)
	Input.action_press(&"attack_a")
	await _wait(2)
	Input.action_release(&"attack_a")
	Input.action_press(&"jump")
	var air_ticks: int = 0
	var seen: Array[String] = []
	for i: int in 16:
		await _wait(1)
		if not _hero.is_on_floor():
			air_ticks += 1
			seen.append("%s:%s" % [vis.sprite.animation, _hero.state])
	Input.action_release(&"jump")
	print("r18b step0 d: in the air %s (swaps %d)" % [seen, vis.swaps_total])
	assert_int(air_ticks).override_failure_message("he never left the floor during the slash").is_greater(0)
	for k: int in mini(seen.size(), 6):
		var parts: PackedStringArray = seen[k].split(":")
		if parts[1] == "attack" and k >= 1:
			assert_bool(HeroPLVisual.GROUND_TO_AIR.has(StringName(parts[0]))).override_failure_message("a ground slash drawing in the air: %s" % [seen]).is_false()


# ------------------------------------------------------------------ e. no black-and-white impact frame
func test_e_no_impact_frame_and_no_beat_silhouette_by_default() -> void:
	Juice.register_f2()
	Juice.reset()
	assert_bool(F2Tunables.get_b(&"r12c_impact_frames", false)).is_false()
	assert_bool(Juice.impact_frame(0, 1.0, &"beat")).is_false()
	assert_bool(Juice.impact_frame(3, 2.0, &"hit")).is_false()
	assert_int(Juice.impacts).is_equal(0)


# ------------------------------------------------------------------ f. no implosion on the first grapple
func test_f_the_first_latch_has_no_round_implosion() -> void:
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beats/first_latch.json")) as Dictionary
	for st: Variant in b["steps"] as Array:
		var s: Dictionary = st as Dictionary
		assert_bool(str(s.get("id", "")).contains("implosion")).override_failure_message("first_latch still plays %s" % s).is_false()
		assert_str(str(s.get("op", ""))).is_not_equal("silhouette")


# ------------------------------------------------------------------ stretch: movement feel (run dust, jump dust), silent
func test_run_and_jump_dust_are_silent_pixelfx() -> void:
	_arena()
	for id: StringName in [&"loco_run_dust", &"loco_jump_dust"]:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s missing" % id).is_true()
	await _wait(4)
	SoundCues.log.clear()
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(40)
	assert_int(int(LocoFx.spawned.get(&"loco_jump_dust", 0))).is_equal(1)
	Input.action_press(&"move_right")
	await _wait(110)
	Input.action_release(&"move_right")
	assert_int(int(LocoFx.spawned.get(&"loco_run_dust", 0))).override_failure_message("no run dust: %s" % LocoFx.spawned).is_greater_equal(1)
	assert_int(int(LocoFx.spawned.get(&"loco_run_dust", 0))).is_less_equal(6)
	for e: Variant in SoundCues.log:
		assert_bool(str(e).contains("run_dust") or str(e).contains("jump_dust")).is_false()
