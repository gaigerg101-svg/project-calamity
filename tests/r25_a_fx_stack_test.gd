extends GdUnitTestSuite
## Run 25 lane A (item 3): the hit effects stop stacking (HitFxCap, F2 FX > R25 HIT FX CAP). At most 2 hit layers alive on one hit point
## (RADIUS px, still playing), the strongest wins; each layer's drawing centred on its contact point (<= 3 px); tier-up looks
## and world pieces are not hit layers. OFF = Run 24 (every layer where its pivot puts it). The live before/after table per weapon x hit
## kind is tools/r25/a_fx_stack_probe.gd (docs/goal25/ITER_A.md); this suite pins the rule and prints each hit sheet's offset before/after.

const HIT_IDS: Array[StringName] = [&"hit_impact", &"hit_impact_arcanum", &"hit_impact_sagitta", &"hit_impact_steel", &"hit_spark", &"hit_spark_warm",
	&"crit_hit", &"hit_r21_ferrum_b", &"hit_r21_ferrum_big", &"hit_r22a_ferrum_big", &"hit_r23a_ferrum_big", &"hit_r22a_ferrum_cleave_full", &"hit_r22a_arcanum_big",
	&"hit_r23a_arcanum_big", &"hit_r24a_sagitta_big", &"hit_r23a_block_steel", &"parry_flash", &"parry_flash_r23"]

var _root: Node2D


func before_test() -> void:
	F2Tunables.clear_for_test()
	HitFxCap.register_f2()
	HitFxCap.reset_for_test()
	_root = Node2D.new()
	_root.name = "World"
	add_child(_root)


func after_test() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	HitFxCap.reset_for_test()
	F2Tunables.end_test()


func _spawn(id: StringName, at: Vector2) -> AnimatedSprite2D:
	return FxSpawner.spawn_in(get_tree(), id, at, 1, 0.0)


func _live_near(at: Vector2) -> int:
	var n: int = 0
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		var s: AnimatedSprite2D = c as AnimatedSprite2D
		if s != null and not s.is_queued_for_deletion() and HitFxCap.is_hit_layer(StringName(String(s.name).get_slice("@", 0))):
			var o: Variant = HitFxCap.drawn_offset(s)
			var centre: Vector2 = s.global_position + ((o as Vector2) if o != null else Vector2.ZERO)
			if centre.distance_to(at) <= HitFxCap.RADIUS:
				n += 1
	return n


func test_hit_layers_are_named_right() -> void:
	for id: StringName in HIT_IDS:
		assert_bool(HitFxCap.is_hit_layer(id)).override_failure_message(String(id)).is_true()
	for id: StringName in [&"hit_r22a_tierup_ferrum", &"hit_r22a_tierbig_arcanum", &"impacts_ground_slam", &"level_up", &"world_desire_smite_hit", &"arc_ferrum_s1"]:
		assert_bool(HitFxCap.is_hit_layer(id)).override_failure_message(String(id)).is_false()


func test_at_most_two_layers_on_one_point_the_strongest_wins() -> void:
	var at: Vector2 = Vector2(300.0, 200.0)
	var a: AnimatedSprite2D = _spawn(&"hit_impact", at)
	var b: AnimatedSprite2D = _spawn(&"hit_spark", at)
	assert_object(a).is_not_null()
	assert_object(b).is_not_null()
	var weak: AnimatedSprite2D = _spawn(&"hit_impact", at + Vector2(2.0, 1.0))  # a third, no stronger than the weakest: refused
	assert_object(weak).is_null()
	assert_int(HitFxCap.refused).is_equal(1)
	var big: AnimatedSprite2D = _spawn(&"hit_r23a_ferrum_big", at)  # a stronger third (a bigger drawing): the weakest goes
	assert_int(HitFxCap.rank_of(big) if big != null else 0).is_greater(HitFxCap.rank_of(b) if is_instance_valid(b) else 0)
	assert_object(big).is_not_null()
	assert_int(HitFxCap.replaced).is_equal(1)
	assert_bool(is_instance_valid(a) and not a.is_queued_for_deletion()).is_false()  # the weakest (the small impact) went
	await get_tree().process_frame
	assert_int(_live_near(at)).is_less_equal(HitFxCap.CAP)
	var far: AnimatedSprite2D = _spawn(&"hit_impact", at + Vector2(40.0, 0.0))  # another hit point: its own two
	assert_object(far).is_not_null()


func test_off_is_run_24_every_layer() -> void:
	F2Tunables.set_value(HitFxCap.ROW, false)
	var at: Vector2 = Vector2(300.0, 200.0)
	for i: int in 4:
		assert_object(_spawn(&"hit_spark", at)).is_not_null()
	assert_int(HitFxCap.refused).is_equal(0)


func test_each_layer_is_centred_on_its_contact_point() -> void:
	var at: Vector2 = Vector2(300.0, 200.0)
	var lines: Array[String] = []
	var worst_after: float = 0.0
	for id: StringName in HIT_IDS:
		if not FxSpawner.has_fx(id):
			continue
		for face: int in [1, -1]:
			F2Tunables.set_value(HitFxCap.ROW, false)
			var s0: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, at, face, 0.0)
			var before: float = ((s0.global_position + (HitFxCap.drawn_offset(s0) as Vector2)) - at).length() if s0 != null else -1.0
			if s0 != null:
				s0.free()
			HitFxCap.reset_for_test()
			F2Tunables.set_value(HitFxCap.ROW, true)
			var s1: AnimatedSprite2D = FxSpawner.spawn_in(get_tree(), id, at, face, 0.0)
			var after: float = ((s1.global_position + (HitFxCap.drawn_offset(s1) as Vector2)) - at).length() if s1 != null else -1.0
			if s1 != null:
				s1.free()
			HitFxCap.reset_for_test()
			worst_after = maxf(worst_after, after)
			lines.append("%s %s: %.1f -> %.1f px" % [id, "R" if face > 0 else "L", before, after])
			assert_float(after).override_failure_message("%s face %d: %.1f px off its contact" % [id, face, after]).is_less_equal(3.0)
	print("R25A ANCHOR (offset of the drawing's centre from the contact point, before -> after)\n" + "\n".join(lines))
	print("R25A ANCHOR worst after %.1f px" % worst_after)
