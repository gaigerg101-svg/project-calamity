extends GdUnitTestSuite
## Run 06 lane A, session 2: Arcanum is a PixelLab body. With the PixelLab body on, the casts and beams are upper-layer clips (data/anim/hero_pl/upper_clips.json,
## tools/pixellab/adopt_upper.py): the legs keep running / falling under the cast, the mouse (8 ranged directions, snapped at the press) picks the drawing's direction,
## a missing direction is the closest one, the shot leaves the drawn hand, and a NEW upper clip needs data only (the manifest, its JSON, the move's body_clip).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _new_body(weapon: StringName = &"arcanum", y_off: float = 30.0) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.set_value(&"r7a_attack_body", false)  # Run 07 B: this suite pins the Run 06 upper-cut casts (F2 BODY > ATTACK BODY = OLD); the full-body casts are tests/r7_b1_test.gd
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - y_off), "crisp")
	_hero.combat.set_slot(&"a", weapon)
	_hero.combat.mana = _hero.combat.mana_max


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _move_id() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running and _hero.combat.runner.data != null else ""


## Aim the mouse at `deg` degrees (+ up) from the chest, in front of him.
func _aim(deg: float) -> void:
	var chest: Vector2 = _hero.global_position + Vector2(0.0, -28.0)
	_hero.input.mouse_override = chest + Vector2(cos(deg_to_rad(deg)) * float(_hero.facing), -sin(deg_to_rad(deg))) * 120.0


func test_every_upper_clip_in_the_manifest_loads_with_all_its_directions() -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/upper_clips.json")) as Dictionary
	var clips: Array = man["clips"] as Array
	for need: String in ["cast_r", "cast_l", "cast_two", "beam_charge", "beam_fire"]:
		assert_bool(clips.has(need)).override_failure_message("%s is not in the manifest" % need).is_true()
	_new_body()
	var pl: HeroPLVisual = _pl()
	var seen_dirs: int = 0
	for cn: Variant in clips:
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % String(cn))) as Dictionary
		assert_str(String(info["layer"])).is_equal("upper")
		assert_bool((info["dirs"] as Dictionary).has("fwd")).override_failure_message("%s has no forward strip" % String(cn)).is_true()
		for d: Variant in (info["dirs"] as Dictionary).keys():
			var an: StringName = StringName("U_%s@%s" % [String(cn), String(d)])
			assert_bool(pl.sprite.sprite_frames.has_animation(an)).override_failure_message("%s was not loaded" % String(an)).is_true()
			var n: int = pl.sprite.sprite_frames.get_frame_count(an)
			assert_int(n).is_equal(((info["rows"] as Dictionary)[d] as Array).size())
			assert_int(((info["tips"] as Dictionary)[d] as Array).size()).is_equal(n)
			seen_dirs += 1
		for alias: Variant in (info["for"] as Dictionary).keys():
			assert_bool(pl.has_anim(StringName(String(alias)))).override_failure_message("move drawing %s has no clip" % String(alias)).is_true()
	assert_int(seen_dirs).is_greater_equal(16)


func test_every_arcanum_move_with_a_body_clip_has_a_drawing_and_holds_that_cover_it() -> void:
	_new_body()
	var pl: HeroPLVisual = _pl()
	var bad: Array[String] = []
	var n: int = 0
	for id: StringName in _hero.combat.attacks:
		var d: AttackData = _hero.combat.attacks[id] as AttackData
		if d.type != &"arcanum" or d.body_clip == &"" or d.is_parry() or d.is_parry_catch():  # Run 06 A s3: the parry's body_clip is a full-body clip (parry_arcanum, the plant needs it), tested in r6_a4
			continue
		n += 1
		if not pl.has_anim(d.sprite_anim):
			bad.append("%s: sprite_anim %s has no upper clip" % [d.id, d.sprite_anim])
			continue
		if d.layer != &"upper":
			bad.append("%s: body_clip %s but layer %s" % [d.id, d.body_clip, d.layer])
		var m: PackedInt32Array = _hero.combat._tick_map(d.sprite_anim)
		var need: int = d.hold_f + 1 if d.is_hold() else d.total_f()
		if m.size() < need:
			bad.append("%s: tick map %d ticks, the move needs %d (the last ticks would fall back to drawing 0)" % [d.id, m.size(), need])
	assert_int(n).is_greater_equal(8)
	assert_array(bad).override_failure_message("Arcanum moves and their clips: %s" % str(bad)).is_empty()


func test_standing_cast_shows_the_upper_cut_on_the_legs_in_the_aimed_direction() -> void:
	_new_body()
	await _wait(30)
	var want: Dictionary = {0.0: "fwd", 45.0: "upfwd", 90.0: "up", -45.0: "downfwd"}
	var got: Dictionary = {}
	for deg: float in want.keys():
		_aim(deg)
		Input.action_press(&"attack_a")
		await _wait(8)
		var pl: HeroPLVisual = _pl()
		got[deg] = String(pl.sprite.animation)
		assert_bool(_move_id().begins_with("arcanum_bolt")).override_failure_message("move %s" % _move_id()).is_true()
		assert_bool(pl.legs.visible).override_failure_message("legs layer hidden during the cast at %d deg" % int(deg)).is_true()
		assert_str(String(_hero.visual.aim_dir)).override_failure_message("aim_dir at %d deg" % int(deg)).is_equal(want[deg])
		Input.action_release(&"attack_a")
		await _wait(40)
	for deg: float in want.keys():
		var a: String = got[deg]
		assert_bool(a.begins_with("U_cast_") and a.ends_with("@" + String(want[deg]))).override_failure_message("%d deg shows %s, wanted ...@%s" % [int(deg), a, want[deg]]).is_true()
	print("R6 A2 aimed casts on the ground: %s" % str(got))


func test_the_shot_leaves_the_drawn_hand() -> void:
	_new_body()
	await _wait(30)
	var before: int = _hero.combat.shots
	_aim(45.0)
	Input.action_press(&"attack_a")
	await _wait(10)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.shots).is_equal(before + 1)
	var row: Dictionary = _hero.combat.shot_log[_hero.combat.shot_log.size() - 1] as Dictionary
	var dx: float = (float(row["x"]) - _hero.global_position.x) * float(_hero.facing)
	var dy: float = float(row["y"]) - _hero.global_position.y
	assert_float(dx).override_failure_message("the bolt left at dx %.1f, dy %.1f: not out at the hand" % [dx, dy]).is_greater(14.0)
	assert_float(dy).override_failure_message("a 45 degree cast leaves above the chest, left at dy %.1f" % dy).is_less(-30.0)
	print("R6 A2 bolt origin for a 45 degree cast: dx %.1f dy %.1f px from the feet" % [dx, dy])


func test_running_cast_keeps_the_run_on_the_legs_and_his_speed() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var v0: float = _hero.velocity.x
	assert_float(v0).is_greater(200.0)
	_aim(0.0)
	Input.action_press(&"attack_a")
	var legs_frames: Dictionary = {}
	var min_v: float = v0
	var seen: int = 0
	var bad: Array[String] = []
	for t: int in 40:
		await _wait(1)
		if _move_id().begins_with("arcanum_bolt"):
			seen += 1
			var pl: HeroPLVisual = _pl()
			legs_frames[pl.legs.frame] = true
			min_v = minf(min_v, _hero.velocity.x)
			if not pl.legs.visible or pl.legs.animation != &"run":
				bad.append("t%d legs %s %s" % [t, str(pl.legs.visible), pl.legs.animation])
			if not String(pl.sprite.animation).begins_with("U_cast_"):
				bad.append("t%d body %s" % [t, pl.sprite.animation])
	assert_int(seen).is_greater(20)
	assert_array(bad).override_failure_message("running cast: %s" % str(bad.slice(0, 4))).is_empty()
	assert_int(legs_frames.size()).is_greater(4)
	assert_float(min_v).override_failure_message("speed fell from %.0f to %.0f during a cast" % [v0, min_v]).is_greater(v0 * 0.95)
	print("R6 A2 running cast: %d cast ticks, %d run drawings on the legs, speed %.0f -> min %.0f px/s" % [seen, legs_frames.size(), v0, min_v])


func test_air_casts_aimed_up_and_down_pick_a_bolt_not_the_burst_or_the_dive() -> void:
	_new_body(&"arcanum", 400.0)
	await _wait(6)
	var picked: Array[String] = []
	var dirs: Array[String] = []
	for deg: float in [90.0, -90.0, 45.0, -45.0]:
		if _hero.is_on_floor():
			break
		_aim(deg)
		Input.action_press(&"attack_a")
		await _wait(4)
		picked.append(_move_id())
		dirs.append("%s %s" % [String(_pl().sprite.animation), "falling" if _hero.velocity.y > 0.0 else "rising"])
		Input.action_release(&"attack_a")
		await _wait(16)
	assert_int(picked.size()).is_greater(1)
	for id: String in picked:
		assert_bool(id.begins_with("arcanum_air") or id.begins_with("arcanum_bolt")).override_failure_message("mouse aim picked '%s' (a bolt was wanted)" % id).is_true()
	print("R6 A2 air casts: moves %s drawings %s" % [str(picked), str(dirs)])


func test_a_missing_direction_is_the_closest_one_never_a_rotated_sprite() -> void:
	_new_body()
	var pl: HeroPLVisual = _pl()
	# beam_fire has no `down`: down falls back to downfwd; cast_two has only fwd
	_hero.visual.aim_dir = &"down"
	pl.show_drawing(&"beam_fire", 1)
	assert_str(String(pl.sprite.animation)).is_equal("U_beam_fire@downfwd")
	_hero.visual.aim_dir = &"up"
	pl.show_drawing(&"sigil_burst", 1)
	assert_str(String(pl.sprite.animation)).is_equal("U_cast_two@fwd")
	_hero.visual.aim_dir = &"upfwd"
	pl.show_drawing(&"bolt_l", 2)
	assert_str(String(pl.sprite.animation)).is_equal("U_cast_l@upfwd")
	assert_float(pl.sprite.rotation).is_equal(0.0)
	assert_float(pl.sprite.scale.x).is_equal(1.0)
	pl.release_drawing()


func test_body_layers_old_gives_the_normal_drawing_not_half_a_body() -> void:
	_new_body()
	F2Tunables.set_value(&"r6a_layers", false)
	var pl: HeroPLVisual = _pl()
	assert_bool(pl.has_anim(&"bolt_r")).is_false()
	await _wait(30)
	Input.action_press(&"attack_a")
	await _wait(6)
	var px: int = 0
	for s: CanvasItem in _hero.visual.body_sprites():
		var a: AnimatedSprite2D = s as AnimatedSprite2D
		var img: Image = a.sprite_frames.get_frame_texture(a.animation, a.frame).get_image()
		for y: int in img.get_height():
			for x: int in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					px += 1
	Input.action_release(&"attack_a")
	assert_int(px).override_failure_message("a cast with BODY LAYERS OLD shows only %d body pixels" % px).is_greater(300)
