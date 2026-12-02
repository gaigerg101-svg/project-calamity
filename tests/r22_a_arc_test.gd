extends GdUnitTestSuite
## Run 22 lane A (the lead's note on the critic's dotted slash trail in the landing room): the sword's slash arc is a world effect spawned at the smear drawing; a hero who runs on
## left it hanging in mid-air about 60 px behind him. F2 FX > R22 ARC RIDES WITH HIM: the arc moves with the hero's own displacement for its whole life; OFF = Run 21.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"attack_a")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


## Run, swing once; how far the arc drifted from where it started relative to him (px, the biggest over its life), and whether it lived.
func _drift(ride: bool) -> Array:
	F2Tunables.set_value(ArcRide.ROW, ride)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	_hero.combat.set_slot(&"a", &"ferrum")
	for _i: int in 30:
		await get_tree().physics_frame
	Input.action_press(&"move_right")
	for _i2: int in 25:
		await get_tree().physics_frame
	Input.action_press(&"attack_a")
	var arc: Node2D = null
	var rel0: Vector2 = Vector2.ZERO
	var worst: float = 0.0
	var seen: int = 0
	for _t: int in 40:
		await get_tree().physics_frame
		if _t == 2:
			Input.action_release(&"attack_a")
		if arc == null:
			for n: Node in _hero.combat.runner.live_fx():
				if n is Node2D and n.get_node_or_null(^"ArcRide") != null or (n is Node2D and not ride and String(n.name).begins_with("fx")):
					arc = n as Node2D
					break
			if arc == null:
				for n2: Node in _hero.combat.runner.live_fx():
					if n2 is AnimatedSprite2D and String((n2 as AnimatedSprite2D).sprite_frames.resource_path).contains("arc"):
						arc = n2 as Node2D
						break
			if arc != null:
				rel0 = arc.global_position - _hero.global_position
		if arc != null and is_instance_valid(arc) and not arc.is_queued_for_deletion():
			seen += 1
			worst = maxf(worst, ((arc.global_position - _hero.global_position) - rel0).length())
	Input.action_release(&"move_right")
	return [worst, seen]


func test_the_arc_goes_with_him_and_off_leaves_it_behind() -> void:
	var on: Array = await _drift(true)
	MoveKit.drop(_hero)
	_hero = null
	var off: Array = await _drift(false)
	print("R22A slash arc drift while running (px, ticks seen): OFF %.0f (%d), ON %.0f (%d)" % [off[0], off[1], on[0], on[1]])
	assert_int(int(on[1])).override_failure_message("no arc was seen with the row ON").is_greater(3)
	assert_float(float(on[0])).override_failure_message("ON: the arc drifted %.1f px" % on[0]).is_less_equal(2.0)
	assert_float(float(off[0])).override_failure_message("OFF should leave it behind: %.1f px" % off[0]).is_greater_equal(15.0)


func test_the_row_is_registered_on_setup() -> void:
	HitVariety.register_f2()
	assert_dict(F2Tunables.row(ArcRide.ROW)).is_not_empty()
	assert_bool(F2Tunables.get_b(ArcRide.ROW, false)).is_true()
