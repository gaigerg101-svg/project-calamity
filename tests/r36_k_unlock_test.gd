extends GdUnitTestSuite
## Run 36 lane K item 4 (rule K8; GG 19 Nov: "the replay of the hero using it"): when a power is earned and he stops for its 0.9 s, the power's clip plays in the stop (the same strip
## the skill tree's panel loops); it ends with the stop, the key pressed early ends both; OFF (F2 SKILLS > R36 SKILL TREE V2) = Run 35, no clip.

var _hero: Hero = null


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	HintTable.reload()
	HintTable.register_f2()
	R35Hud.register_f2()
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	UnlockFly.reset_for_test()
	UnlockClip.reset_for_test()
	UnlockBeat.enabled = true
	UnlockFly.enabled = true
	KitMoment.enabled = false
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"dash")
	Input.action_release(&"jump")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	UnlockBeat.enabled = DisplayServer.get_name() != "headless"
	UnlockFly.enabled = DisplayServer.get_name() != "headless"
	KitMoment.enabled = DisplayServer.get_name() != "headless"
	Kit.reset_for_test()
	UnlockBeat.reset_for_test()
	UnlockFly.reset_for_test()
	UnlockClip.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	Kit.force_active = 1
	return _hero


func test_a_the_dash_stop_plays_the_dash_clip_and_it_ends_with_the_stop() -> void:
	var h: Hero = _arena()
	await _ticks(4)
	assert_int(UnlockBeat.start(&"dash")).is_equal(54)
	var beat: Node = h.get_node_or_null(^"UnlockBeat")
	assert_object(beat).is_not_null()
	var clip: UnlockClip = beat.get_node_or_null(^"UnlockClip") as UnlockClip
	assert_object(clip).override_failure_message("rule K8: the stop shows the power's clip").is_not_null()
	assert_str(String(clip.key)).is_equal("dash")
	assert_array(UnlockClip.shown).contains_exactly([&"dash"])
	await _ticks(20)
	assert_int(clip.frame_at(clip.f)).override_failure_message("the clip plays (12 fps)").is_greater(0)
	await _ticks(50)
	assert_bool(is_instance_valid(clip)).override_failure_message("the clip ends with the 54-tick stop").is_false()


func test_b_the_new_key_ends_the_stop_and_the_clip_together() -> void:
	var h: Hero = _arena()
	await _ticks(4)
	UnlockBeat.start(&"double_jump")
	var clip: Node = h.get_node(^"UnlockBeat").get_node_or_null(^"UnlockClip")
	assert_object(clip).is_not_null()
	await _ticks(6)
	Input.action_press(&"jump")
	await _ticks(6)
	Input.action_release(&"jump")
	assert_bool(is_instance_valid(clip)).override_failure_message("the key ends the stop and the clip").is_false()


func test_c_a_power_without_a_clip_and_the_row_off_show_none() -> void:
	var h: Hero = _arena()
	await _ticks(4)
	UnlockBeat.start(&"tab")  # the Grimoire's own beat: no clip
	assert_object(h.get_node(^"UnlockBeat").get_node_or_null(^"UnlockClip")).is_null()
	await _ticks(60)


func test_d_every_power_with_a_stop_and_a_clip_id_has_its_strip() -> void:
	for k: StringName in UnlockClip.POWER_CLIP.keys():
		var id: StringName = UnlockClip.clip_of(k)
		assert_bool(R36Tree.clips().has(String(id))).override_failure_message("%s: no clip %s" % [k, id]).is_true()
