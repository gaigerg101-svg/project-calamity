extends GdUnitTestSuite
## Run 25 lane A (item 2): one big-moment grammar for weapons and gear (BigMoment). Each grant plays once, ends by 2.0 s, any input after
## 0.5 s ends it, he is never frozen (enemies and shots are, 0.25 s, shorter on a repeat), the room dims (a fall: L's RoomLights.dim or the
## fallback on the room's pictures, never a screen-wide layer), nothing gold, the smash zoom OFF by default, the rows registered in setup.
## F2 FX > R25 BIG MOMENTS OFF = the Run 24 moments (the weapon's column and drawing), the rewards a card only. A real Trials room, headless.

const ROOM: String = "res://rooms/trials/trials_room.tscn"

var _room: TrialsRoom
var hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r34u_short_hints", false)  # Run 34 lead (gate): this old suite pins Run 33's card text, the OFF side of F2 FEEL > R34 SHORT HINTS (ON side: tests/r34_u_hints_test.gd)
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = false
	Trials.room_index = 1
	Trials.run_no = 0
	BigMoment.reset_for_test()
	BigMoment.moments = 0
	BigMoment.style = &"E"
	WeaponMoment.reset_for_test()
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)  # the PixelLab body (the game's): headless suites default to the old rig
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	add_child(_room)
	await _ticks(3)
	hero = _room.hero
	hero.invulnerable = true
	if Loadout.moment != null:
		Loadout.moment.clear_card()


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	Trials.active = false
	Trials.room_index = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _wm() -> WeaponMoment:
	return hero.get_node("WeaponMoment") as WeaponMoment


func test_the_rows_are_registered_in_setup_and_the_zoom_is_off() -> void:
	WeaponMoment.register_f2()
	assert_bool(F2Tunables.has(BigMoment.ROW)).is_true()
	assert_bool(F2Tunables.has(BigMoment.ZOOM_ROW)).is_true()
	assert_bool(BigMoment.on()).is_true()
	assert_bool(BigMoment.zoom_on()).is_false()


func test_a_weapon_plays_once_under_2_s_and_he_is_never_frozen() -> void:
	assert_bool(_wm().play(&"sagitta")).is_true()
	assert_bool(_wm().play(&"sagitta")).is_false()  # the same grant again inside a second: once
	assert_object(BigMoment.current).is_not_null()
	assert_str(String(BigMoment.last["key"])).is_equal("sagitta")
	assert_bool(bool(BigMoment.last["zoom"])).is_false()
	var gone_at: int = -1
	for t: int in 130:
		await _ticks(1)
		assert_int(hero.hitstop_f).override_failure_message("he froze at tick %d" % t).is_equal(0)
		if gone_at < 0 and (BigMoment.current == null or not is_instance_valid(BigMoment.current)):
			gone_at = t + 1
	assert_int(gone_at).is_greater(0)
	assert_int(gone_at).is_less_equal(BigMoment.MAX_F + 1)
	assert_int(int(WeaponMoment.plays_by_key.get(&"sagitta", 0))).is_equal(1)



func test_any_input_after_half_a_second_ends_it() -> void:
	_wm().play(&"arcanum")
	await _ticks(10)
	Input.action_press(&"move_left")
	await _ticks(15)
	assert_bool(is_instance_valid(BigMoment.current)).override_failure_message("ended before 0.5 s").is_true()
	await _ticks(8)
	assert_bool(BigMoment.current == null or not is_instance_valid(BigMoment.current)).is_true()
	assert_bool(bool(BigMoment.last["skipped"])).is_true()
	assert_int(int(BigMoment.last["ended_f"])).is_between(BigMoment.SKIP_AFTER_F, BigMoment.SKIP_AFTER_F + 2)
	Input.action_release(&"move_left")


func test_enemies_freeze_never_him_and_shorter_on_a_repeat() -> void:
	var e: IchorEnemy = _room.spawn(&"ichor_thrall", hero.global_position.x + 160.0)
	await _ticks(2)
	_wm().play(&"grapple")
	assert_int(e.hitstop_f).is_equal(BigMoment.FREEZE_F)
	assert_int(hero.hitstop_f).is_equal(0)
	assert_int(BigMoment.FREEZE_F).is_less_equal(15)  # 0.25 s at most
	await _ticks(20)
	BigMoment.reward(hero, &"storm_choker", &"worn", hero.global_position + Vector2(30.0, -30.0))
	assert_int(int(BigMoment.last["freeze_f"])).is_equal(BigMoment.FREEZE_REPEAT_F)
	assert_int(BigMoment.FREEZE_REPEAT_F).is_less(BigMoment.FREEZE_F)
	assert_int(e.hitstop_f).is_less_equal(BigMoment.FREEZE_REPEAT_F)


func test_the_room_dims_and_comes_back_never_a_screen_layer() -> void:
	var art: Array[CanvasItem] = []
	for c: Node in _room.get_children():
		if c is CanvasItem and (String(c.name).begins_with("Backdrop_") or c.name == &"PlayArt" or c.name == &"PlainArt"):
			art.append(c as CanvasItem)
	assert_int(art.size()).is_greater(0)
	var before: Array[Color] = []
	for a: CanvasItem in art:
		before.append(a.self_modulate)
	var layers_before: int = _layers()
	BigMoment.reward(hero, &"anchor_greaves", &"worn", hero.global_position + Vector2(20.0, -30.0))
	await _ticks(12)
	assert_int(_layers()).is_equal(layers_before)  # no full-screen layer: the dim is on the room's pictures
	var how: String = String(BigMoment.last["dim"])
	assert_str(how).is_not_equal("none")
	if how == "fallback":
		for i: int in art.size():
			assert_float(art[i].self_modulate.r).is_less(before[i].r)  # a fall, never a rise
			assert_float(art[i].self_modulate.r).is_greater_equal(before[i].r * BigMoment.DIM_K - 0.01)
	assert_float(BigMoment.DIM_K).is_less(1.0)
	await _ticks(BigMoment.MAX_F)
	for i: int in art.size():
		assert_float(art[i].self_modulate.r).is_equal_approx(before[i].r, 0.001)


func _layers() -> int:
	var n: int = 0
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		if x is CanvasLayer or (x is ColorRect and (x as ColorRect).size.x >= 600.0):
			n += 1
		stack.append_array(x.get_children())
	return n


func test_nothing_gold() -> void:
	for k: StringName in [&"grapple", &"arcanum", &"sagitta", &"anchor_greaves", &"storm_choker", &"well_stone_1", &"well_stone_2", &"well_stone_3", &"whisper_rapier"]:
		for c: Color in BigMoment.ramp(k):
			assert_bool(BigMoment._goldish(c)).override_failure_message("%s ramp has gold" % k).is_false()
		for c2: Variant in BigMoment.hue(k):
			assert_bool(BigMoment._goldish(c2 as Color)).is_false()


func test_a_reward_plays_the_same_moment() -> void:
	BigMoment.reward(hero, &"well_stone_1", &"kept", hero.global_position + Vector2(24.0, -30.0))
	assert_object(BigMoment.current).is_not_null()
	assert_str(String(BigMoment.last["key"])).is_equal("well_stone_1")
	assert_str(BigMoment.last_card).is_equal("WELL STONE: +20 MANA")
	assert_int(BigMoment.mana_gain_at).is_greater_equal(0)
	await _ticks(3)
	assert_float(float(hero.combat.mana)).is_equal_approx(float(hero.combat.mana_max), 0.5)  # the gain is felt: full mana
	var lights: Array = BigMoment.current.get(&"_lights") as Array
	assert_int(lights.size()).is_equal(2)  # a tight glow on the item + a floor pool (L's shapes), never one round disc
	for l: Variant in lights:
		assert_bool((l as BandedLight).pixel_style).is_false()
	await _ticks(BigMoment.MAX_F + 2)
	assert_bool(BigMoment.current == null or not is_instance_valid(BigMoment.current)).is_true()


func test_off_is_the_run_24_moment_and_a_plain_card() -> void:
	F2Tunables.set_value(BigMoment.ROW, false)
	_wm().play(&"arcanum")
	assert_object(BigMoment.current).is_null()
	assert_array(WeaponMoment.last_parts).contains([&"column"])
	BigMoment.reward(hero, &"storm_choker", &"worn", hero.global_position)
	assert_object(BigMoment.current).is_null()
	assert_str(BigMoment.last_card).is_equal("STORM CHOKER: A PERFECT PARRY THUNDERS")


func test_he_takes_it_in_the_cast_up_drawing_standing_still() -> void:
	await _ticks(20)
	BigMoment.reward(hero, &"storm_choker", &"worn", hero.global_position + Vector2(30.0, -36.0))
	var took: bool = false
	for t: int in 80:
		await _ticks(1)
		if BigMoment.current != null and is_instance_valid(BigMoment.current) and (BigMoment.current.get(&"parts") as Array).has(&"take"):
			took = true
	print("R25A take: has_anim %s, parts %s" % [str(hero.visual.call(&"has_anim", BigMoment.TAKE_CLIP)), str(BigMoment.last.get("parts", []))])
	assert_bool(took).is_true()


func test_playing_is_true_only_while_a_moment_is_up() -> void:  # the shrine hides its Q prompt meanwhile (GG's screenshot)
	assert_bool(BigMoment.playing()).is_false()
	BigMoment.reward(hero, &"anchor_greaves", &"worn", hero.global_position + Vector2(20.0, -30.0))
	assert_bool(BigMoment.playing()).is_true()
	await _ticks(BigMoment.MAX_F + 2)
	assert_bool(BigMoment.playing()).is_false()
