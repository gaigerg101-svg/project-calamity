extends GdUnitTestSuite
## Run 20 lane A: the feel gates (docs/design/FEEL_AUDIT.md). Every action answers on tick 0 (or inside its buffer), a hit gives
## grace and control back, the camera never wobbles him in a fall, a jump out of a slash shows the air drawing at once. Each new
## switch OFF gives back the Run 19 behaviour.

const Probe := preload("res://tests/r20_a_feel_probe.gd")

var p: Probe


func before_test() -> void:
	HitVariety.force_old_for_test = true  # Run 41 E: this suite pins Run 21-23's hit looks; the lead's Run 41 picks (data/config.json r41e hit_picks) are OFF here and tested in r41_e_hit_picks_test
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	F2Tunables.set_value(R35Combat.HIT_ROW, false)  # Run 35 C: this suite counts the hurt timeline in physics frames (grace 48, control 14); R35 HIT FEEL's 3-tick freeze when hit is pinned in r35_c_hit_feel_test
	p = Probe.new(get_tree())


func after_test() -> void:
	HitVariety.force_old_for_test = false
	p.teardown()
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_every_action_answers_on_tick_0() -> void:
	for n: StringName in [&"run", &"turn", &"jump", &"double_jump", &"dash", &"air_dash", &"attack_ground", &"attack_air", &"parry", &"grapple", &"cast", &"shoot",
			&"attack_during_dash", &"double_jump_during_air_attack"]:
		var r: Dictionary = await Callable(p, n).call()
		assert_int(int(r["resp_f"])).override_failure_message("%s answered on tick %d (%s)" % [r["name"], int(r["resp_f"]), r["note"]]).is_equal(0)


func test_buffers_keep_the_press() -> void:
	for at: int in [2, 8]:
		var d: Dictionary = await p.dash_during_slash(at)
		assert_int(int(d["resp_f"])).override_failure_message(str(d)).is_equal(0)
	var rec: Dictionary = await p.attack_in_recovery()
	assert_bool(bool(rec["swallowed"])).override_failure_message(str(rec)).is_false()
	var hs: Dictionary = await p.dash_in_hitstop()
	assert_int(int(hs["resp_f"])).override_failure_message(str(hs)).is_between(0, 6)  # the first unfrozen tick


func test_a_hit_gives_grace_and_flickers() -> void:
	var r: Dictionary = await p.hurt()
	assert_bool(bool(r["second_lands"])).override_failure_message(str(r)).is_false()
	assert_int(int(r["inv_ticks"])).is_between(40, 50)
	assert_int(int(r["ctrl_f"])).is_between(12, 15)
	assert_int(int(r["hold_f"])).override_failure_message("a hurt drawing is held over 12 ticks").is_less_equal(12)
	# the flicker: alpha 0 or 1 only, both seen during the grace
	await p.setup()
	p.hero.take_hit(1, p.hero.global_position + Vector2(20, 0))
	var seen: Dictionary = {}
	for i: int in 30:
		await p.frames(1)
		seen[p.hero.modulate.a] = true
	assert_bool(seen.has(0.0) and seen.has(1.0) and seen.size() == 2).override_failure_message(str(seen)).is_true()
	await p.frames(30)
	assert_float(p.hero.modulate.a).is_equal(1.0)
	assert_bool(p.hero.invulnerable).is_false()


func test_hurt_switches_off_give_run_19() -> void:
	F2Tunables.set_value(&"r20a_hurt_iframes", false)
	F2Tunables.set_value(&"r20a_hurt_control", false)
	var r: Dictionary = await p.hurt()
	assert_bool(bool(r["second_lands"])).is_true()
	var j: Dictionary = await p.jump_in_stagger()
	assert_bool(bool(j["swallowed"])).is_true()


func test_a_jump_pressed_while_reeling_fires_when_control_returns() -> void:
	var r: Dictionary = await p.jump_in_stagger()
	assert_bool(bool(r["swallowed"])).override_failure_message(str(r)).is_false()
	assert_int(int(r["resp_f"])).is_equal(int(r["stagger_f"]) - 4)  # pressed 4 ticks in: off the ground on the reel's last tick


func test_the_camera_never_wobbles_him_in_a_fall() -> void:
	var r: Dictionary = await p.camera_jitter(true)
	assert_int(int(r["wobbles"])).override_failure_message(str(r)).is_equal(0)
	F2Tunables.set_value(&"r20a_cam_carry", false)
	var old: Dictionary = await p.camera_jitter(true)
	assert_int(int(old["wobbles"])).override_failure_message("OFF should be the Run 19 camera").is_greater(5)


func test_a_jump_out_of_a_slash_shows_the_air_drawing_at_once() -> void:
	var r: Dictionary = await p.jump_during_slash()
	assert_str(String(r["note"])).override_failure_message(str(r)).contains("press sword_air")


func test_the_dash_iframes_light_his_outline_only_while_they_last() -> void:
	F2Tunables.set_value(&"r20a_dash_rim", true)  # default OFF: the Run 19 DASH I-FRAMES GHOST already shows them
	await p.setup()
	var spr: CanvasItem = p.hero.get_node(^"Sprite") as CanvasItem
	Input.action_press(&"dash")
	await p.frames(1)
	Input.action_release(&"dash")
	assert_int(p.hero.dash_rims).is_equal(1)
	assert_bool(HitReaction.is_flash_material(spr.material)).override_failure_message("no rim on the dash's first tick").is_true()
	await p.frames(p.hero.tuning.dash_invuln_f + 3)
	assert_bool(HitReaction.is_flash_material(spr.material)).override_failure_message("the rim outlived the i-frames").is_false()
	F2Tunables.set_value(&"r20a_dash_rim", false)
	await p.frames(30)
	Input.action_press(&"dash")
	await p.frames(1)
	Input.action_release(&"dash")
	assert_int(p.hero.dash_rims).is_equal(1)


func test_the_flicker_hides_his_eye_trail_with_him() -> void:
	await p.setup()
	p.hero.take_hit(1, p.hero.global_position + Vector2(20, 0))
	var tops: Array[CanvasItem] = []
	for n: Node in p.hero.find_children("*", "CanvasItem", true, false):
		if (n as CanvasItem).top_level:
			tops.append(n as CanvasItem)
	for i: int in 12:
		await p.frames(1)
		for c: CanvasItem in tops:
			assert_float(c.modulate.a).is_equal(p.hero.modulate.a)


func _cam() -> PixelCamera:
	var cam: PixelCamera = PixelCamera.new()
	cam.room_rect = Rect2(-4000, -4000, 12000, 8000)
	p.hero.get_parent().add_child(cam)
	cam.target_path = cam.get_path_to(p.hero)
	cam.make_current()
	cam.reset()
	return cam


func test_a_hard_landing_dips_the_view_and_a_soft_one_does_not() -> void:
	await p.setup()
	var cam: PixelCamera = _cam()
	await p.tap(&"jump", 14)  # a full jump back to the same floor: soft
	await p.frames(60)
	assert_int(cam.dips).override_failure_message("a plain jump's landing dipped the view").is_equal(0)
	await p.setup(Vector2(0, MoveKit.FLOOR_Y - 420.0))  # a long drop: the hard landing
	cam = _cam()
	var seen: int = 0
	for i: int in 90:
		await p.frames(1)
		seen = maxi(seen, roundi(cam.offset.y))
	assert_int(cam.dips).is_equal(1)
	assert_int(seen).is_between(2, 5)
	assert_float(cam.offset.y).is_equal(0.0)  # and it came back


func test_a_dash_pressed_in_a_parry_is_not_lost() -> void:
	var r: Dictionary = (await p.chains())[0]  # always on since Run 22 (RETIRE_LIST R22-A1)
	assert_bool(bool(r["swallowed"])).override_failure_message(str(r)).is_false()


func test_a_blow_that_lands_lights_his_rim_never_a_white_body() -> void:
	await p.setup()
	var spr: CanvasItem = p.hero.get_node(^"Sprite") as CanvasItem
	p.hero.take_hit(1, p.hero.global_position + Vector2(20, 0))
	assert_int(p.hero.hurt_flashes).is_equal(1)
	assert_bool(spr.material == HitReaction.material_for(false, true)).override_failure_message("the hurt flash must be the rim only (GG: no white body)").is_true()
	await p.frames(1)
	assert_bool(spr.material == HitReaction.material_for(false, true)).is_true()
	await p.frames(12)
	assert_bool(HitReaction.is_flash_material(spr.material)).override_failure_message("the hurt flash outlived its ticks").is_false()


func test_the_spark_follows_the_swing() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	var lab: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	var hero: Hero = lab.get_node("Hero") as Hero
	(lab.get("turret") as TurretDummy).enabled = false
	lab.call("apply_tape", {"walker": false})
	var dummy: Node2D = lab.get("straw_a") as Node2D
	await get_tree().physics_frame
	hero.global_position = dummy.global_position + Vector2(-26.0, 0.0)
	hero.facing = 1
	hero.combat.set_slot(&"a", &"ferrum")
	for i: int in 6:
		await get_tree().physics_frame
	var angles: Array[float] = []
	var fxs: Array[StringName] = []
	F2Tunables.set_value(HitVariety.ROW, false)  # Run 21 C: pins the one warm spark (R21 HIT VARIETY OFF); RETIRE_LIST R21-C2
	for on: bool in [true, false]:
		F2Tunables.set_value(&"r20a_spark_aim", on)
		F2Tunables.set_value(&"r20a_warm_spark", on)
		Input.action_press(&"attack_a")
		await get_tree().physics_frame
		Input.action_release(&"attack_a")
		hero.combat.aim_index = 13  # the swing aims up and forward (elevation 66 degrees)
		var hit: bool = false
		for i: int in 12:
			await get_tree().physics_frame
			if hero.combat.runner.hits > 0:
				hit = true
				break
		assert_bool(hit).override_failure_message("the swing did not hit the dummy").is_true()
		angles.append(hero.combat.runner.spark_angle)
		fxs.append(hero.combat.runner.impact_fx)
		for i: int in 40:
			await get_tree().physics_frame
	lab.queue_free()
	assert_str(String(fxs[0])).is_equal("hit_spark_warm")  # WARM HIT SPARK on
	assert_str(String(fxs[1])).is_equal("hit_impact")  # off: Run 19's
	assert_float(angles[0]).is_equal_approx(-66.0, 0.5)  # ON: up the way the sword went (negative = up)
	assert_bool(absf(angles[1] + 66.0) > 5.0).override_failure_message(str(angles)).is_true()  # OFF: the push angle (Run 19)


func test_a_beat_that_stops_him_mid_flicker_shows_him() -> void:
	await p.setup()
	p.hero.take_hit(1, p.hero.global_position + Vector2(20, 0))
	for i: int in 30:
		await p.frames(1)
		if p.hero.modulate.a == 0.0:
			break
	assert_float(p.hero.modulate.a).is_equal(0.0)
	p.hero.set_physics_process(false)  # a beat takes him over on a hidden tick
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(p.hero.modulate.a).override_failure_message("he stayed hidden through the beat").is_equal(1.0)
	p.hero.set_physics_process(true)


func _parry_then_attack() -> Array[String]:
	await p.setup()
	await p.tap(&"parry", 2)
	await p.frames(4)
	await p.tap(&"attack_a", 2)
	await p.frames(40)
	var states: Array[String] = []
	var seen_parry: bool = false
	for r: Dictionary in p.rows:
		if r["move"] == "ferrum_parry":
			seen_parry = true
		elif seen_parry:
			states.append(String(r["state"]))
			if states.size() >= 2:
				break
	return states


func test_an_attack_pressed_in_a_parry_starts_on_its_end_tick() -> void:
	var on: Array[String] = await _parry_then_attack()  # always on since Run 22 (RETIRE_LIST R22-A1)
	assert_str(on[0]).override_failure_message(str(on)).is_equal("attack")


func _up_swing_end() -> Array[String]:
	await p.setup()
	Input.action_press(&"move_up")
	await p.tap(&"attack_a", 2)
	await p.frames(34)
	Input.action_release(&"move_up")
	var after: Array[String] = []
	var seen: bool = false
	for r: Dictionary in p.rows:
		if r["move"] != "":
			seen = true
		elif seen:
			after.append("%s:%d" % [r["anim"], int(r["fr"])])
	return after


func test_a_swing_ending_in_a_wide_stance_rises_out_of_it() -> void:
	var on: Array[String] = await _up_swing_end()
	assert_str(on[0]).override_failure_message(str(on)).is_equal("jump_land:3")
	assert_bool(on.slice(0, 7).all(func(s: String) -> bool: return s.begins_with("jump_land"))).override_failure_message(str(on)).is_true()
	assert_str(on[7]).override_failure_message(str(on)).starts_with("idle")
	F2Tunables.set_value(&"r20a_swing_settle", false)
	var off: Array[String] = await _up_swing_end()
	assert_str(off[0]).override_failure_message("OFF = Run 19: %s" % str(off)).starts_with("idle")
